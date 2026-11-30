import { expect, test } from "bun:test";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { writeLayout } from "./godot-layout.js";

test("the playable Godot navigation, rail and camera data match the authored city", () => {
    const tmp = mkdtempSync(join(tmpdir(), "suborned-harbour-plan-"));
    try {
        const output = join(tmp, "harbour_plan.json");
        writeLayout(output);
        const shipped = new URL("../../airmail/game/records/harbour_plan.json", import.meta.url);
        expect(readFileSync(output).equals(readFileSync(shipped))).toBe(true);
    } finally {
        rmSync(tmp, { recursive: true, force: true });
    }
});
