// Offline only. Every input patch belongs to one mechanical joint and one atlas tile.
import { readFileSync } from "node:fs";
import { MeshoptSimplifier } from "three/addons/libs/meshopt_simplifier.module.js";

await MeshoptSimplifier.ready;
const result = JSON.parse(readFileSync(0, "utf8")).map(({ indices, points, attributes, locks }) => {
    const input = Uint32Array.from(indices);
    const target = Math.min(input.length, Math.max(12, Math.round(input.length * 0.25 / 3) * 3));
    const [reduced] = MeshoptSimplifier.simplifyWithAttributes(
        input, Float32Array.from(points), 3, Float32Array.from(attributes), 5,
        [0.009, 0.009, 0.009, 0.16, 0.16], Uint8Array.from(locks),
        target, 0.024, ["ErrorAbsolute", "Permissive"],
    );
    return Array.from(reduced);
});
process.stdout.write(JSON.stringify(result));
