import { expect, test } from "bun:test";
import rules from "../../../contracts/rules/rulebook.json";
import { shooters, shotChance, rollShot } from "./fire-order.js";

const tune = Object.fromEntries(Object.entries(rules.values).map(([k,v]) => [k,v.v]));
test("a fire order keeps the drawn members of a mixed selection and excludes downed operatives", () => {
    const agents = [{armed:false,hp:5},{armed:true,hp:5},{armed:true,hp:0},{armed:false,hp:8}];
    expect(shooters(agents,15)).toEqual([agents[1]]);
    expect(shooters(agents,9)).toEqual([agents[0],agents[3]]);
    expect(shooters(agents,4)).toEqual([]);
});
test("shot resolution uses the role and weapon sheet, including the same-target miss streak", () => {
    const a = {kind:"scout",weapon:"pistol",moving:false,seed:99887,misses:0}, target={};
    expect(shotChance(tune,a,3)).toBe(90);
    expect(shotChance(tune,a,12)).toBe(60);
    a.moving = true;
    expect(shotChance(tune,a,15.5)).toBe(10);
    a.moving = false; a.misses = tune["sheet-streak-misses"]; a.lastTarget = target;
    expect(rollShot(tune,a,target,12)).toBe(true);
    expect(a.misses).toBe(0);
});
