import * as T from "three";
import clips from "./combat-clips.json";
import { levels, nearby, route, sites } from "./streets.js";
import { shooters, rollShot } from "./fire-order.js";

const dist = (a, b) => Math.hypot(a.x-b.x, a.y-b.y, a.z-b.z);
const up = new T.Vector3(0, 0, 1);

function armedFigure(a) {
    const source = clips[a.kind];
    const mixer = new T.AnimationMixer(a.body);
    const actions = {};
    for (const name of ["draw", "aim", "shoot"]) {
        const tracks = Object.entries(source[name])
            .filter(([bone]) => a.body.getObjectByName(bone))
            .map(([bone, [times, values]]) => new T.QuaternionKeyframeTrack(bone + ".quaternion", times, values));
        const action = mixer.clipAction(new T.AnimationClip(name, -1, tracks));
        action.clampWhenFinished = true;
        action.setLoop(name === "aim" ? T.LoopRepeat : T.LoopOnce, name === "aim" ? Infinity : 1);
        actions[name] = action;
    }
    const hand = a.body.getObjectByName("RightHand");
    const geometry = new T.BufferGeometry();
    geometry.setAttribute("position", new T.Float32BufferAttribute(source.prop.xyz, 3));
    geometry.setIndex(source.prop.indices);
    geometry.computeVertexNormals();
    const prop = new T.Mesh(geometry, new T.MeshLambertMaterial({color:0x414847}));
    prop.visible = false;
    hand?.add(prop);
    if (hand) {
        geometry.computeBoundingBox();
        const socket = new T.Object3D(), box = geometry.boundingBox;
        box.getCenter(socket.position);
        socket.position.y = box.max.y;
        prop.add(socket);
        a.muzzle = socket;
    }
    let playing = "";
    return (now, dt) => {
        const key = a.down || !a.armed ? "" : now < a.drawUntil ? "draw" : now < a.flashUntil ? "shoot" : "aim";
        if (key !== playing) {
            if (playing) actions[playing].stop();
            if (key) {
                const action = actions[key];
                if (key !== "aim") action.setDuration(key === "draw" ? a.drawTime : 0.32);
                action.reset().play();
            }
            playing = key;
        }
        prop.visible = !!key;
        if (key) mixer.update(dt);
    };
}

function reportSounds(sources) {
    const sounds = new Map();
    let audio, loading;
    function unlock() {
        if (!audio) {
            const Context = globalThis.AudioContext || globalThis.webkitAudioContext;
            if (!Context) return;
            audio = new Context();
        }
        if (audio.state === "suspended") audio.resume().catch(() => {});
        loading ??= Promise.all(Object.entries(sources).map(async ([kind, url]) => {
            const raw = await (await fetch(url)).arrayBuffer();
            sounds.set(kind, await audio.decodeAudioData(raw));
        })).catch(() => {});
    }
    function play(id) {
        if (!audio || audio.state !== "running" || !sounds.has(id)) return;
        const sound = audio.createBufferSource(), gain = audio.createGain();
        sound.buffer = sounds.get(id);
        gain.gain.value = id === "rival" ? 0.13 : 0.21;
        sound.connect(gain).connect(audio.destination);
        sound.onended = () => { sound.disconnect(); gain.disconnect(); };
        sound.start();
    }
    return { unlock, play };
}

export function streetFight(scene, team, crowd, sight, lib, notice) {
    const rules = lib.tuning, audio = reportSounds(lib.audio);
    const rivals = crowd.people.slice(3, 5);
    const effects = [], animateArms = [], aim = new T.Vector3(), dir = new T.Vector3(), point = new T.Vector3();
    let now = 0, site = "court", shots = 0, hitCount = 0, lastShot = -Infinity, alert = 0, trail = 0;
    let charge = null;
    const ringShape = new T.RingGeometry(0.43, 0.51, 28);
    const ringInk = new T.MeshBasicMaterial({color: 0x9a577e, side:T.DoubleSide});
    const markers = rivals.map(() => {
        const ring = new T.Mesh(ringShape, ringInk);
        ring.rotation.x = -Math.PI / 2; scene.add(ring); return ring;
    });
    const beamShape = new T.CylinderGeometry(0.018, 0.026, 1, 4);
    beamShape.rotateX(Math.PI / 2);
    const inks = [0xffda85, 0xeeb9d9].map(color => new T.MeshBasicMaterial({color, toneMapped:false}));
    const sparkShape = new T.OctahedronGeometry(0.082);
    for (let i = 0; i < 8; i++) {
        const beam = new T.Mesh(beamShape, inks[0]), spark = new T.Mesh(sparkShape, inks[0]);
        beam.visible = spark.visible = false;
        scene.add(beam,spark); effects.push({beam,spark,until:0,flash:0});
    }
    function setup(a, kind, hp, index) {
        Object.assign(a, {kind, hp, maxHp:hp, down:false, armed:false, manual:false, target:null, enemy:null,
            seed:0x930ac + index * 393, misses:0, lastTarget:null, fireAt:0, drawUntil:0, flashUntil:0,
            lastHit:-Infinity, lowerAt:Infinity, nextLook:0, wait:false, hold:false, combatWalk:false,
            weapon:kind === "enforcer" ? "carbine" : "pistol", drawTime:rules["draw-ticks"] / 10});
    }
    function stage(name) {
        site = name; shots = hitCount = alert = trail = 0; lastShot = -Infinity; charge = null;
        for (let i = 0; i < team.agents.length; i++) {
            const a = team.agents[i], kind = a.name.toLowerCase();
            setup(a, kind, rules[kind === "enforcer" ? "health-enforcer" : "health-op"], i);
        }
        crowd.resetFight();
        for (let i = 0; i < crowd.people.length; i++) {
            const a = crowd.people[i], rival = rivals.includes(a);
            setup(a, rival ? "rival" : "civilian", rules[rival ? "health-rival":"health-civilian"], 4 + i);
        }
        // Each staging point has two repeatable, reachable people to try a new lens on.
        const p = sites[name];
        for (let i = 0; i < rivals.length; i++) {
            const dx = name === "tram" ? (i ? 1 : -1) : (i ? -5 : 4);
            const dz = name === "sky" ? (i ? 1 : -1) : (i ? -4 : -3);
            const spot = nearby(p.x + dx, p.z + dz, p.level, 6) || p;
            Object.assign(rivals[i], spot, {y:levels[p.level], yaw:Math.atan2(p.x-spot.x, p.z-spot.z), path:[], name:"Rival"});
        }
        for (const e of effects) { e.until = 0; e.flash = 0; e.beam.visible = e.spark.visible = false; }
    }
    stage(site);
    for (const a of team.agents) animateArms.push(armedFigure(a));

    function clearOrder(a) {
        if (a.combatWalk) a.path = [];
        a.target = null; a.wait = false; a.combatWalk = false;
    }
    function cancel() {
        charge = null;
        for (const [i,a] of team.agents.entries()) if (team.selected & (1 << i)) {
            clearOrder(a); a.hold = true;
        }
    }
    function arm(a, manual) {
        if (!a.armed) { a.armed = true; a.drawUntil = now + a.drawTime; }
        a.manual ||= manual;
        a.hold = false;
        a.lowerAt = Infinity;
    }
    function holster(a) {
        clearOrder(a); a.armed = a.manual = false; a.enemy = null; a.hold = true;
    }
    function toggle() {
        const selected = team.agents.filter((a,i) => a.hp > 0 && (team.selected & (1 << i)));
        if (!selected.length) return;
        const lower = selected.every(a => a.armed);
        for (const a of selected) { if (lower) holster(a); else arm(a, true); }
        notice(lower ? "Weapons holstered." : "Weapons drawn. Hold on a rival to order fire.");
    }
    function acquire(a, target) {
        if (a.target !== target) {
            a.wait = false;
            a.fireAt = Math.max(a.fireAt, Math.max(now, a.drawUntil) + rules["aim-new-ticks"] / 10);
        }
        a.target = target;
    }
    function canShoot(a, target) {
        return dist(a, target) <= rules[a.weapon+"-max-m"] && sight.line(a, target);
    }
    function approach(a, target) {
        const path = route(a, target);
        if (!path) return false;
        const stop = path.findIndex(p => {
            const from = {x:p.x, y:levels[p.level], z:p.z};
            return dist(from,target) <= rules[a.weapon+"-eff-m"] && sight.line(from,target);
        });
        if (stop < 0) return false;
        a.combatWalk = true;
        a.path = path.slice(0,stop+1);
        return true;
    }
    function order(target) {
        if (!target || target.down) return;
        const group = shooters(team.agents, team.selected);
        if (!group.length) return;
        let closing = false, blocked = true;
        for (const a of group) {
            a.path = []; a.combatWalk = false;
            arm(a, false); acquire(a, target);
            if (canShoot(a,target)) blocked = false;
            else if (approach(a,target)) closing = true;
        }
        notice(blocked && !closing ? "No clear line. Fire order waiting." : closing ? "Moving into range." :
            group.length === 1 ? group[0].name + " aiming." : "Cell focusing fire.");
    }
    function pick(camera, x, y) {
        sight.point(x,y,camera);
        const ray = sight.command.ray;
        // A rival's ground ring is an explicit second pick surface in a crowd.
        for (const rival of rivals) {
            if (rival.down || Math.abs(ray.direction.y) < 1e-5) continue;
            const t = (rival.y + 0.099 - ray.origin.y) / ray.direction.y;
            if (t <= 0) continue;
            ray.at(t,point);
            if (Math.hypot(point.x-rival.x, point.z-rival.z) < 0.54 && sight.readable(rival,camera)) return rival;
        }
        let best = null, depth = Infinity, score = Infinity, bestPriority = -1;
        for (let i = 0; i < crowd.density; i++) {
            const a = crowd.people[i];
            if (a.down) continue;
            point.set(a.x, a.y+0.30, a.z);
            aim.set(a.x, a.y+1.48, a.z);
            const miss = Math.sqrt(ray.distanceSqToSegment(point,aim));
            if (miss > 0.40) continue;
            const along = dir.copy(aim).sub(ray.origin).dot(ray.direction);
            if (along <= 0) continue;
            // A precise press on the marked rival beats a bystander's wider hit area.
            const priority = a.kind === "rival" && miss < 0.22 ? 1 : 0;
            const error = miss / along;
            if (priority < bestPriority || (priority === bestPriority &&
                (error > score || (error === score && along >= depth)))) continue;
            if (sight.readable(a,camera)) { best = a; depth = along; score = error; bestPriority = priority; }
        }
        return best;
    }
    function light(a, target, hit) {
        const e = effects[shots % effects.length];
        const angle = Math.atan2(target.x-a.x,target.z-a.z);
        aim.set(a.x + Math.sin(angle)*0.40, a.y+1.25, a.z+Math.cos(angle)*0.40);
        if (a.muzzle) a.muzzle.getWorldPosition(aim);
        point.set(target.x, target.y+1.02, target.z);
        if (!hit) { point.x += Math.cos(angle)*0.55; point.y -= 0.38; point.z -= Math.sin(angle)*0.55; }
        dir.subVectors(point,aim);
        e.beam.position.copy(aim).addScaledVector(dir,0.5);
        e.beam.scale.set(1,1,dir.length());
        e.beam.quaternion.setFromUnitVectors(up, dir.normalize());
        e.beam.material = inks[a.kind === "rival" ? 1 : 0];
        e.beam.visible = true; e.until = now + 0.12;
        e.spark.position.copy(aim); e.spark.material = e.beam.material;
        e.spark.visible = true; e.flash = now + 0.07;
    }
    function fire(a, target) {
        if (!Number.isFinite(lastShot) || now-lastShot > rules["line-lapse-s"]) trail += rules["gunfire-trail"];
        alert = rules["gunfire-alert"]; lastShot = now; shots++;
        let hit = rollShot(rules, a, target, dist(a,target));
        if (team.agents.includes(target) && now - target.lastHit < rules["sheet-intake-ticks"]/10) hit = false;
        if (hit) {
            hitCount++;
            target.hp = Math.max(0, target.hp - rules[a.weapon+"-damage"]); target.lastHit = now;
            if (target.hp === 0) { target.down = true; target.path = []; clearOrder(target); }
        }
        a.flashUntil = now+0.32; a.fireAt = now + rules[a.weapon+"-every-ticks"]/10;
        light(a,target,hit);
        audio.play(a.kind === "rival" ? "rival" : a.weapon);
        if (a.kind !== "rival") {
            for (const rival of rivals) if (!rival.down && !rival.enemy && canShoot(rival,a)) {
                arm(rival, false); rival.enemy = a; acquire(rival,a);
            }
        }
        crowd.startle(a, rules["crowd-scatter-m"], now, rules["crowd-startle-ticks"]/10);
        if (target.down) notice(target.kind === "rival" ? "Rival down." : (target.name || "Resident") + " down.");
    }
    function updateFighter(a) {
        if (a.down || !a.armed) return;
        if (a.target?.down || (a.target && crowd.people.indexOf(a.target) >= crowd.density)) clearOrder(a);
        if (!a.target && !a.hold && now < lastShot + rules["line-lapse-s"] && now >= a.nextLook) {
            a.nextLook = now + 0.20;
            const possible = a.kind === "rival" ? team.agents.filter(op => op.armed && !op.down) :
                rivals.filter(r => r.enemy && !r.down);
            let closest = null;
            for (const t of possible) if (canShoot(a,t) && (!closest || dist(a,t) < dist(a,closest))) closest = t;
            if (closest) acquire(a, closest);
        }
        const target = a.target;
        if (!target) {
            if (!a.manual) {
                if (a.lowerAt === Infinity) a.lowerAt = Math.max(now,lastShot+rules["line-lapse-s"]) + rules["auto-holster-s"];
                if (now >= a.lowerAt) holster(a);
            }
            return;
        }
        a.yaw = Math.atan2(target.x-a.x,target.z-a.z);
        if (a.body) a.body.rotation.y = a.yaw;
        if (now < a.fireAt || a.combatWalk && a.path.length) return;
        if (!canShoot(a,target)) { a.wait = true; a.fireAt = now+0.15; return; }
        if (a.wait) { a.wait = false; a.fireAt = now + rules["aim-new-ticks"]/10; return; }
        fire(a,target);
    }
    function update(time, dt) {
        now = time;
        if (dt > 0) {
            for (const a of team.agents) updateFighter(a);
            for (const r of rivals) updateFighter(r);
        }
        for (let i=0; i<4; i++) animateArms[i](now,dt);
        for (const e of effects) {
            if (e.until <= now) e.beam.visible = false;
            if (e.flash <= now) e.spark.visible = false;
        }
        for (let i=0; i<rivals.length; i++) {
            const a = rivals[i];
            markers[i].position.set(a.x, a.y+0.099, a.z);
            markers[i].visible = !a.down;
        }
    }
    return {stage, toggle, cancel, order, pick, update, unlock:audio.unlock,
        reset:() => stage(site), get live() { return now < lastShot + rules["line-lapse-s"]; },
        get charge() { return charge; }, set charge(value) { charge = value; },
        snapshot:(camera) => ({shots,hits:hitCount,alert,trail, rivals:rivals.map(a=>({x:a.x,y:a.y,z:a.z,hp:a.hp,inSight:sight.readable(a,camera)})),
            targets:team.agents.map(a=>a.target?.name || (a.target ? "Resident" : "")),
            armed:team.agents.map(a=>a.armed), health:team.agents.map(a=>a.hp)})};
}
