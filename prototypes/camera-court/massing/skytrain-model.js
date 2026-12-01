import * as T from "three";
import { rollingStock } from "./skytrain-stock.js";
import { carriagePitch } from "./skytrain-route.js";

export function skytrainCars(trains, { pool, place, mat }) {
    const stock = rollingStock();
    const glass = new T.MeshStandardMaterial({
        color: 0x706a61,
        transparent: true,
        opacity: 0.43,
        roughness: 0.16,
        metalness: 0.32,
        depthWrite: false,
    });
    const paint = mat.clone();
    const ink = new T.TextureLoader().load(SKYTRAIN_SIGNWRITING);
    ink.flipY = false;
    ink.colorSpace = T.SRGBColorSpace;
    paint.onBeforeCompile = (shader) => {
        shader.uniforms.coachwork = { value: ink };
        shader.vertexShader =
            "attribute float finish; attribute float railwayLine; varying vec2 railwayUV; varying float enamelPanel;\n" +
            shader.vertexShader.replace(
                "#include <color_vertex>",
                `#include <color_vertex>
            enamelPanel=abs(finish-5.)<.1?1.:0.; railwayUV=uv;
            if(railwayUV.y>=.75) railwayUV.y=.75+(railwayLine+(uv.y-.75)*4.)/12.;`,
            );
        shader.fragmentShader =
            "uniform sampler2D coachwork; varying vec2 railwayUV; varying float enamelPanel;\n" +
            shader.fragmentShader.replace(
                "#include <color_fragment>",
                "#include <color_fragment>\n if(enamelPanel>.5) diffuseColor.rgb=texture2D(coachwork,railwayUV).rgb;",
            );
    };
    glass.onBeforeCompile = (shader) => {
        shader.vertexShader =
            "attribute float finish; attribute float leafTravel;\n" +
            shader.vertexShader.replace(
                "#include <begin_vertex>",
                "#include <begin_vertex>\n if(abs(finish-7.)<.1) transformed.z+=sign(position.z)*leafTravel;",
            );
    };
    const pools = {},
        sizes = {};
    for (const [name, g] of Object.entries(stock)) {
        const key = name.replace(/^(mid|far)/, "").toLowerCase();
        const size = key === "car" || key === "windows" ? 3 : key === "door" ? 6 : 2;
        pools[name] = pool(g, key === "windows" || key === "windshield" ? glass : paint, trains.length * size);
        const attribute = pools[name].material === paint ? "railwayLine" : "leafTravel";
        g.setAttribute(
            attribute,
            new T.InstancedBufferAttribute(new Float32Array(trains.length * size), 1).setUsage(T.DynamicDrawUsage),
        );
        sizes[name] = size;
    }
    const tiers = trains.map(() => 2);
    const frustum = new T.Frustum(),
        proj = new T.Matrix4(),
        bounds = new T.Sphere(new T.Vector3(), 14);
    const poses = [{}, {}, {}];
    return function update(camera) {
        if (!camera) return;
        frustum.setFromProjectionMatrix(proj.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse));
        const counts = [0, 0, 0];
        trains.forEach((t, ti) => {
            bounds.center.set(t.x, t.line.height + 1, t.z);
            if (!frustum.intersectsSphere(bounds)) return;
            const span = camera.isOrthographicCamera
                ? (camera.top - camera.bottom) / camera.zoom
                : 2 *
                  Math.max(1, bounds.center.distanceTo(camera.position)) *
                  Math.tan(T.MathUtils.degToRad(camera.fov) / 2);
            const px = (720 * 3.75) / span,
                previous = tiers[ti];
            const tier = px >= (previous === 0 ? 51 : 63) ? 0 : px >= (previous === 1 ? 14 : 18) ? 1 : 2;
            tiers[ti] = tier;
            const i = counts[tier]++,
                prefix = ["", "mid", "far"][tier];
            function put(name, index, ...args) {
                const id = prefix ? prefix + name[0].toUpperCase() + name.slice(1) : name,
                    mesh = pools[id];
                place(mesh, index, ...args);
                if (mesh.material === paint)
                    mesh.geometry.attributes.railwayLine.setX(index, ["civic", "sphere", "sunset"].indexOf(t.line.id));
                else mesh.geometry.attributes.leafTravel.setX(index, t.door * 0.81);
            }
            for (let j = 0; j < 3; j++) {
                const q = t.line.pose(t.distance + (1 - j) * carriagePitch, poses[j]),
                    h = t.line.height;
                put("car", i * 3 + j, q.x, h, q.z, q.heading);
                if (tier === 0) put("windows", i * 3 + j, q.x, h, q.z, q.heading);
                if (j !== 1) {
                    const yaw = q.heading + (j === 2 ? Math.PI : 0),
                        idx = i * 2 + Number(j === 2);
                    put("nose", idx, q.x, h, q.z, yaw);
                    if (tier === 0) put("windshield", idx, q.x, h, q.z, yaw);
                }
                if (tier === 2) continue;
                for (let n = 0; n < 2; n++) {
                    const along = (2 * n - 1) * (0.4 + t.door * 0.81);
                    put(
                        "door",
                        (i * 3 + j) * 2 + n,
                        q.x + q.dx * along - q.dz * 1.54,
                        h,
                        q.z + q.dz * along + q.dx * 1.54,
                        q.heading,
                    );
                }
                if (j) {
                    const a = poses[j - 1];
                    put("joint", i * 2 + j - 1, (a.x + q.x) / 2, h, (a.z + q.z) / 2, Math.atan2(a.x - q.x, a.z - q.z));
                }
            }
        });
        for (const [name, m] of Object.entries(pools)) {
            m.count = sizes[name] * counts[name.startsWith("mid") ? 1 : name.startsWith("far") ? 2 : 0];
            m.visible = m.count > 0;
            if (m.visible) {
                m.instanceMatrix.needsUpdate = true;
                m.geometry.attributes[m.material === paint ? "railwayLine" : "leafTravel"].needsUpdate = true;
            }
        }
    };
}
