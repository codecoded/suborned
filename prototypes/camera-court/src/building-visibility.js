import * as T from "three";

// District geometry is already batched by material and sector. Keep those draws and
// omit the hidden buildings' triangle ranges only when the set of blockers changes.
function batchRanges(mesh, geometries, owners) {
    let total = 0;
    const spans = [];
    for (let i = 0; i < geometries.length; i++) {
        const count = geometries[i].attributes.position.count;
        const last = spans.at(-1);
        if (last && last.owner === owners[i]) last.count += count;
        else spans.push({ owner: owners[i], start: total, count });
        total += count;
    }
    let index;
    function refresh() {
        let count = 0, first = total, end = 0;
        for (const span of spans) {
            if (span.owner?.hidden) continue;
            first = Math.min(first, span.start);
            end = span.start + span.count;
            count += span.count;
        }
        mesh.visible = count > 0;
        if (!count) return;
        if (end - first === count) {
            mesh.geometry.setIndex(null);
            mesh.geometry.setDrawRange(first, count);
            return;
        }
        if (!index) {
            const Indices = total <= 65535 ? Uint16Array : Uint32Array;
            index = new T.BufferAttribute(new Indices(total), 1).setUsage(T.DynamicDrawUsage);
        }
        let at = 0;
        for (const span of spans) {
            if (span.owner?.hidden) continue;
            const limit = span.start + span.count;
            for (let v = span.start; v < limit; v++) index.array[at++] = v;
        }
        index.clearUpdateRanges();
        index.addUpdateRange(0, count);
        index.needsUpdate = true;
        mesh.geometry.setIndex(index);
        mesh.geometry.setDrawRange(0, count);
    }
    for (const owner of new Set(owners)) if (owner) owner.batches.add(refresh);
}

export function buildingVisibility() {
    const buildings = [], dirty = new Set(), probes = [], intersections = [];
    const material = new T.MeshBasicMaterial({ side: T.DoubleSide });
    const hit = new T.Vector3(), target = new T.Vector3(), ndc = new T.Vector3();
    const matrix = new T.Matrix4(), previousMatrix = new T.Matrix4();
    const previousActors = [];
    let nextScan = -Infinity, nextReturn = Infinity, count = 0;

    function create(name, deckHeight = null) {
        const building = { name, deckHeight, bounds: new T.Box3(), parts: [], singles: [], batches: new Set(),
            hidden: false, clearSince: Infinity };
        buildings.push(building);
        return building;
    }
    function part(building, geometry, worldMatrix, boxShape = false) {
        if (!building) return;
        if (!geometry.boundingBox) geometry.computeBoundingBox();
        const box = geometry.boundingBox.clone().applyMatrix4(worldMatrix);
        building.bounds.union(box);
        let mesh = null;
        if (!boxShape) {
            mesh = new T.Mesh(geometry, material);
            mesh.matrixWorld.copy(worldMatrix);
        }
        building.parts.push({ box, mesh });
    }
    function standalone(building, mesh, includeInSightTest = true) {
        mesh.updateMatrixWorld();
        building.singles.push(mesh);
        if (includeInSightTest) part(building, mesh.geometry, mesh.matrixWorld);
    }
    function closest(point, maxDistance) {
        let best = null;
        for (const b of buildings) {
            const d = b.bounds.distanceToPoint(point);
            if (d < maxDistance) {
                maxDistance = d;
                best = b;
            }
        }
        return best;
    }
    function crosses(box, probe) {
        const ray = probe.ray;
        return box.containsPoint(ray.origin) ||
            (ray.intersectBox(box, hit) !== null && ray.origin.distanceToSquared(hit) < probe.far * probe.far);
    }
    function hitBuilding(b, probe) {
        if (!crosses(b.bounds, probe)) return false;
        for (const part of b.parts) {
            if (!crosses(part.box, probe)) continue;
            if (!part.mesh) return true;
            intersections.length = 0;
            part.mesh.raycast(probe, intersections);
            if (intersections.length) return true;
        }
        return false;
    }
    function blocks(b, n) {
        for (let i = 0; i < n; i++) if (hitBuilding(b, probes[i])) return true;
        return false;
    }
    function blocksRay(probe, includeHidden = false) {
        return buildings.some(b => (includeHidden || !b.hidden) && hitBuilding(b, probe));
    }
    function carries(b, a) {
        return b.deckHeight !== null && Math.abs(a.y - b.deckHeight) < 0.25 &&
            a.x >= b.bounds.min.x && a.x <= b.bounds.max.x && a.z >= b.bounds.min.z && a.z <= b.bounds.max.z;
    }
    function update(camera, actors, now) {
        if (now < nextScan) return false;
        nextScan = now + 50;
        matrix.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse);
        let changed = !matrix.equals(previousMatrix);
        for (let i = 0; i < actors.length; i++) {
            const a = actors[i], last = previousActors[i] ??= new T.Vector3(Infinity, Infinity, Infinity);
            if (last.x !== a.x || last.y !== a.y || last.z !== a.z) changed = true;
            last.set(a.x, a.y, a.z);
        }
        if (!changed && now < nextReturn) return false;
        previousMatrix.copy(matrix);
        let n = 0;
        for (const a of actors) {
            for (const height of [0.22, 0.98, 1.70]) {
                target.set(a.x, a.y + height, a.z);
                ndc.copy(target).project(camera);
                if (Math.abs(ndc.x) > 1.01 || Math.abs(ndc.y) > 1.01 || Math.abs(ndc.z) > 1) continue;
                const probe = probes[n++] ??= new T.Raycaster();
                probe.setFromCamera(ndc, camera);
                probe.far = Math.max(0, probe.ray.origin.distanceTo(target) - 0.10);
            }
        }
        nextReturn = Infinity;
        let visibilityChanged = false;
        for (const b of buildings) {
            const supportsCell = b.deckHeight !== null && actors.some(a => carries(b, a));
            const blocked = !supportsCell && blocks(b, n);
            if (blocked) b.clearSince = Infinity;
            else if (b.hidden && b.clearSince === Infinity) b.clearSince = now;
            // Hold a cleared façade briefly while heads and feet cross a roof edge.
            const restoreAt = b.clearSince + 340;
            const hide = blocked || (b.hidden && !supportsCell && now < restoreAt);
            if (hide && !blocked) nextReturn = Math.min(nextReturn, restoreAt);
            if (hide === b.hidden) continue;
            visibilityChanged = true;
            b.hidden = hide;
            count += hide ? 1 : -1;
            for (const mesh of b.singles) mesh.visible = !hide;
            for (const rebuild of b.batches) dirty.add(rebuild);
        }
        for (const rebuild of dirty) rebuild();
        dirty.clear();
        return visibilityChanged;
    }
    return { create, part, standalone, closest, batch: batchRanges, update, blocksRay, get count() { return count; } };
}
