import * as T from "three";

export function streetView(canvas, world, buildings) {
    const pointer = new T.Vector2(), probe = new T.Raycaster(), command = new T.Raycaster();
    const hits = [], screen = new T.Vector3(), chest = new T.Vector3();

    function point(x, y, camera) {
        const r = canvas.getBoundingClientRect();
        pointer.set((x - r.left) / r.width * 2 - 1, 1 - (y - r.top) / r.height * 2);
        command.setFromCamera(pointer, camera);
    }
    function clear(raycaster, distance, physical = false) {
        raycaster.far = Math.max(0, distance - 0.10);
        hits.length = 0;
        const blocked = buildings.blocksRay(raycaster, physical) ||
            raycaster.intersectObjects(world.streetProps, false, hits).length > 0;
        raycaster.far = Infinity;
        return !blocked;
    }
    function readable(actor, camera) {
        chest.set(actor.x, actor.y + 0.98, actor.z);
        screen.copy(chest).project(camera);
        if (Math.abs(screen.x) > 1 || Math.abs(screen.y) > 1 || Math.abs(screen.z) > 1) return false;
        probe.setFromCamera(screen, camera);
        return clear(probe, probe.ray.origin.distanceTo(chest));
    }
    function movePoint() {
        // Raycaster also intersects invisible meshes. Omit a suppressed span to reach the street below.
        hits.length = 0;
        for (const floor of world.picks) if (floor.visible) floor.raycast(command, hits);
        let first = null;
        for (const h of hits) if (!first || h.distance < first.distance) first = h;
        if (!first || !clear(command, first.distance)) return null;
        return { point: first.point, level: first.object.userData.level };
    }
    const worldRay = new T.Raycaster(), end = new T.Vector3();
    function line(a, b) {
        worldRay.ray.origin.set(a.x, a.y + 1.23, a.z);
        end.set(b.x, b.y + 1.0, b.z).sub(worldRay.ray.origin);
        const length = end.length();
        worldRay.ray.direction.copy(end).normalize();
        return clear(worldRay, length, true);
    }
    return { point, readable, movePoint, command, line };
}
