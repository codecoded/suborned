import { openingView, positionWalkCamera, startingFocus, walkLens } from "./view.js";
import { bindControls } from "./controls.js";
import * as T from "three";
import { pt, heights, sites, floorNames, network, lifts } from "./plan.js";
import { buildDistrict } from "./district.js";
import { createCell } from "./cell.js";
import { populate } from "./life.js";
import { planView } from "./map.js";
import { streetTops, inRect } from "./terraces.js";
import { gardensEntry } from "./orbit-plan.js";
import { platforms, lineOf } from "./city-rail.js";
import { regionAt, civicArea } from "./rail-precincts.js";
import { stationSigns } from "./station-signs.js";
import { trainControls } from "./rail-controls.js";

const $ = (id) => document.getElementById(id);
import { quarters } from "./three-districts.js";
import { landmarkPicker, areaTitle, startStation } from "./landmark-views.js";
import { surveyCamera } from "./survey-camera.js";
import { districtInterests } from "./quarter-interests.js";
function launch() {
    const entry = new URLSearchParams(location.search).get("start");
    const quarter = quarters.find((d) => d.id === entry);
    const stationStart = startStation(entry);
    const gardenStart = entry === "gardens";
    const canvas = $("city"),
        paper = $("plan"),
        grid = network(),
        cell = createCell(grid, stationStart, quarter?.entry || (gardenStart ? gardensEntry : null)),
        map = planView(paper, cell, Boolean(stationStart), gardenStart);
    const renderer = new T.WebGLRenderer({
        canvas,
        antialias: true,
        alpha: false,
        stencil: false,
        powerPreference: "high-performance",
    });
    renderer.setPixelRatio(Math.min(devicePixelRatio || 1, 1.25));
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = T.PCFShadowMap;
    renderer.shadowMap.autoUpdate = false;
    renderer.shadowMap.needsUpdate = true;
    renderer.toneMapping = T.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.02;
    const scene = new T.Scene();
    const district = buildDistrict(scene);
    stationSigns(scene);
    const interests = districtInterests(scene);
    const life = populate(scene, grid, cell),
        cam = new T.PerspectiveCamera(walkLens.fov, 1, walkLens.near, walkLens.far);
    const aim = startingFocus(new T.Vector3()),
        target = new T.Vector3(),
        ray = new T.Raycaster(),
        pointer = new T.Vector2(),
        plane = new T.Plane(new T.Vector3(0, 1, 0)),
        intersection = new T.Vector3(),
        project = new T.Vector3();
    const view = { ...openingView, level: 0, follow: true, map: false, atlas: false, clay: false };
    let skylineBias = stationStart ? 8 : 18,
        surveyBias = null;
    if (stationStart) {
        aim.set(stationStart.at.x, heights[stationStart.at.level] + 1.12, stationStart.at.z + 0.75);
        Object.assign(view, { yaw: 32, pitch: 27, distance: 28 });
        if (stationStart.area === "crown") Object.assign(view, { yaw: -146, pitch: 18, distance: 33 });
        setFloor(stationStart.at.level);
        map.state.x = stationStart.x;
        map.state.z = stationStart.z;
    }
    if (gardenStart) {
        aim.set(gardensEntry.x, 1.12, gardensEntry.z + 0.75);
        Object.assign(view, { yaw: -82, pitch: 24, distance: 19.5 });
    }
    if (quarter) {
        aim.set(quarter.entry.x, 1.12, quarter.entry.z);
        Object.assign(view, quarter.opening);
        Object.assign(map.state, { x: quarter.entry.x, z: quarter.entry.z, span: 94 });
    }
    const keys = new Set();
    let width = 1,
        height = 1,
        destination = null,
        noticeUntil = 0,
        display = "",
        last = performance.now(),
        sampleAt = last,
        frames = 0;
    const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
    const survey = surveyCamera(cam, view, aim, map, follow, () => ({
        width,
        height,
        floor: view.follow ? aim.y - 1.12 : heights[view.level],
        reducedMotion: reducedMotion.matches,
    }));
    landmarkPicker($("lookout"), (landmark) => {
        if (view.map) plan(false);
        surveyBias = landmark.camera.bias ?? 5;
        view.skyTilt = landmark.camera.skyTilt ?? 0;
        survey.look(landmark.camera);
        notice(landmark.name + " · F returns to the cell", 3800);
    });
    const placeName = () =>
        visibleSites.find((s) => {
            const a = cell.agents[Math.max(0, cell.selected)];
            return a.level === s.at.level && Math.hypot(a.x - s.at.x, a.z - s.at.z) < 3.8;
        })?.name;
    function status(s) {
        if (display !== s) {
            $("status").textContent = s;
            display = s;
        }
    }
    function notice(s, duration = 2100) {
        status(s);
        noticeUntil = performance.now() + duration;
    }
    function setFloor(l) {
        view.level = l;
        document
            .querySelectorAll("[data-level]")
            .forEach((b) => b.setAttribute("aria-pressed", +b.dataset.level === l));
    }
    function follow(on) {
        view.follow = on;
        if (on) {
            survey.resume();
            surveyBias = null;
            view.skyTilt = 0;
        }
        $("follow").setAttribute("aria-pressed", on);
    }
    function select(i) {
        cell.choose(i);
        $("team").value = String(i);
        if (i >= 0) setFloor(cell.agents[i].level);
    }
    function plan(on, atlas = false) {
        if (view.map && !view.atlas && !on && !view.follow)
            aim.set(map.state.x, heights[view.level] + 1.12, map.state.z);
        survey.cancel();
        view.map = on;
        view.atlas = on && atlas;
        $("floorbar").hidden = view.atlas;
        $("rail-map").setAttribute("aria-pressed", view.atlas);
        if (on && !atlas) {
            focus();
            map.state.x = view.follow ? target.x : aim.x;
            map.state.z = view.follow ? target.z : aim.z;
        }
        paper.hidden = !on;
        canvas.hidden = on;
        $("clay").hidden = on;
        $("walk").setAttribute("aria-pressed", !on);
        $("map").setAttribute("aria-pressed", on && !atlas);
        if (on) map.draw(view.level, view.atlas);
    }
    function order(p, name) {
        if (!p || !cell.order(p)) {
            notice("Choose open pavement or a landing on " + floorNames[view.level].toLowerCase() + ".");
            return false;
        }
        destination = name || floorNames[p.level];
        setFloor(p.level);
        notice("Walking to " + destination);
        return true;
    }
    let nearestLift = null;
    const liftButtons = $("lift-stops");
    function liftControls() {
        const a = cell.agents[Math.max(0, cell.selected)];
        const l =
            !a.ride &&
            !a.trainTrip &&
            !a.path.length &&
            lifts.find((l) => l.stops.includes(a.level) && Math.hypot(l.x - a.x, l.z - a.z) < 4.2);
        const key = l ? l.name + "/" + a.level : "";
        if (liftButtons.dataset.site === key) return;
        nearestLift = l || null;
        liftButtons.replaceChildren();
        liftButtons.dataset.site = key;
        liftButtons.hidden = !l;
        if (!l) return;
        const label = document.createElement("span");
        label.textContent = l.name + " lift";
        liftButtons.append(label);
        for (const stop of l.stops.filter((v) => v !== a.level)) {
            const b = document.createElement("button");
            b.textContent = floorNames[stop];
            b.onclick = () => {
                if (nearestLift === l) order(pt(l.x, l.z, stop), l.name + " · " + floorNames[stop]);
            };
            liftButtons.append(b);
        }
    }
    const rail = trainControls(cell, setFloor, notice);
    const speak = $("speak");
    const speaker = () => cell.agents[Math.max(0, cell.selected)];
    function gardenControls() {
        const line = interests.prompt(speaker()) || life.errand.prompt(speaker());
        if (speak.textContent === line) return;
        speak.textContent = line;
        speak.hidden = !line;
    }
    speak.onclick = () => {
        const line = interests.speak(speaker()) || life.errand.speak(speaker());
        if (line) notice(line, 6500);
    };
    function walkTo(i) {
        const site = visibleSites[i];
        if (site) order(site.at, site.name);
    }
    let visibleSites = [],
        shownArea;
    function places() {
        const agent = speaker(),
            area = regionAt(agent.x, agent.z);
        if (area === shownArea) return;
        shownArea = area;
        visibleSites =
            area === civicArea
                ? sites
                : area
                  ? [
                        { name: area.exitName, at: area.exit },
                        ...(area.places || []),
                        ...platforms
                            .filter((p) => p.area === area.id)
                            .map((p) => ({ name: lineOf(p).name + " platform", at: p.at })),
                    ]
                  : [];
        $("places").replaceChildren(
            new Option("Choose place…", ""),
            ...visibleSites.map((s, i) => new Option(s.name, i)),
        );
    }
    places();
    $("places").onchange = (e) => {
        if (e.target.value !== "") {
            walkTo(+e.target.value);
            e.target.value = "";
        }
    };
    $("team").onchange = (e) => select(+e.target.value);
    $("follow").onclick = () => {
        follow(!view.follow);
        if (view.map && view.follow) {
            focus();
            map.state.x = target.x;
            map.state.z = target.z;
        }
    };
    $("walk").onclick = () => plan(false);
    $("map").onclick = () => plan(true);
    $("rail-map").onclick = () => plan(!view.atlas, !view.atlas);
    function setClay(on) {
        view.clay = on;
        district.setClay(on);
        $("clay").setAttribute("aria-pressed", on);
    }
    $("clay").onclick = () => setClay(!view.clay);
    setClay(new URLSearchParams(location.search).get("clay") === "1");
    $("help").onclick = () => {
        $("keys").hidden = !$("keys").hidden;
        $("help").setAttribute("aria-expanded", !$("keys").hidden);
    };
    document.querySelectorAll("[data-level]").forEach((b) => (b.onclick = () => setFloor(+b.dataset.level)));
    function resize() {
        width = window.innerWidth;
        height = window.innerHeight;
        renderer.setSize(width, height, false);
        cam.aspect = width / height;
        cam.updateProjectionMatrix();
        map.resize(width, height);
    }
    function focus() {
        target.set(0, 0, 0);
        if (cell.selected >= 0) {
            const a = cell.agents[cell.selected];
            target.set(a.x, a.y, a.z);
        } else
            for (const a of cell.agents) {
                target.x += a.x * 0.25;
                target.y += a.y * 0.25;
                target.z += a.z * 0.25;
            }
        target.y += 1.12;
    }
    function orbit(turn, tilt) {
        if (!turn && !tilt) return;
        survey.cancel();
        view.yaw = ((view.yaw + turn + 540) % 360) - 180;
        view.pitch = T.MathUtils.clamp(view.pitch + tilt, 11, 70);
    }
    function zoom(f, u, v) {
        if (view.atlas) return;
        survey.cancel();
        if (view.map) map.zoom(f, u, v);
        else view.distance = T.MathUtils.clamp(view.distance * f, 10, 125);
    }
    function camera(dt) {
        if (!view.map) orbit(((keys.has("e") ? 1 : 0) - (keys.has("q") ? 1 : 0)) * dt * 85, 0);
        survey.step(dt, keys);
        if (view.follow) {
            focus();
            aim.lerp(target, 1 - Math.exp(-6.5 * dt));
        }
        const agent = cell.agents[Math.max(0, cell.selected)];
        const atRail =
            agent.trainTrip ||
            (agent.level >= 2 &&
                platforms.some((s) => s.at.level === agent.level && inRect(s.platform, agent.x, agent.z)));
        skylineBias += ((surveyBias ?? (atRail ? 8 : 18)) - skylineBias) * (1 - Math.exp(-4 * dt));
        positionWalkCamera(cam, aim, view, skylineBias);
    }
    function click(x, y) {
        if (view.atlas) {
            const label = map.stationAt(x, y);
            if (label) notice(label, 3500);
            return;
        }
        if (!view.map) {
            let closest = -1,
                best = 14;
            for (let i = 0; i < 4; i++) {
                const a = cell.agents[i];
                project.set(a.x, a.y + 1, a.z).project(cam);
                if (project.z > 1 || project.z < -1) continue;
                const d = Math.hypot((project.x * 0.5 + 0.5) * width - x, (0.5 - project.y * 0.5) * height - y);
                if (d < best) {
                    best = d;
                    closest = i;
                }
            }
            if (closest >= 0) {
                select(closest);
                notice(cell.agents[closest].name + " selected");
                return;
            }
        }
        let p;
        if (view.map) p = map.world(x, y);
        else {
            pointer.set((x / width) * 2 - 1, 1 - (y / height) * 2);
            ray.setFromCamera(pointer, cam);
            plane.constant = -heights[view.level];
            if (ray.ray.intersectPlane(plane, intersection)) p = intersection.clone();
            if (view.level === 0 && ray.ray.direction.y < 0) {
                for (const top of streetTops) {
                    if (p && p.y >= top.h) continue;
                    plane.constant = -top.h;
                    if (ray.ray.intersectPlane(plane, intersection) && inRect(top.rect, intersection.x, intersection.z))
                        p = intersection.clone();
                }
            }
        }
        order(p ? grid.nearby(p.x, p.z, view.level, 0.85) : null);
    }
    bindControls({
        elements: [canvas, paper],
        keys,
        view,
        pan: survey.pan,
        orbit,
        zoom,
        click,
        select,
        togglePlan: () => plan(!view.map),
        toggleFollow: () => $("follow").click(),
    });
    function snapshot() {
        return {
            camera: { ...view, focus: aim.toArray() },
            localActivity: interests.active(),
            plan: { ...map.state },
            people: life.citizens,
            garden: {
                stage: life.errand.stage,
                deliveries: life.errand.deliveries,
                gardener: { x: life.errand.gardener.x, z: life.errand.gardener.z },
            },
            vehicles: life.roadCars,
            trains: cell.trains.map((t) => ({
                x: t.x,
                z: t.z,
                distance: t.distance,
                heading: t.heading,
                line: t.line.name,
                doors: t.door,
                station: t.stop?.name,
            })),
            agents: cell.agents.map((a) => ({
                name: a.name,
                x: a.x,
                y: a.y,
                z: a.z,
                level: a.level,
                walking: a.walking,
                remaining: a.path.length,
                lift: a.ride?.car.site.name,
                train: a.trainTrip?.phase,
                trainDestination: a.trainTrip?.to.name,
                trainLine: a.trainTrip && lineOf(a.trainTrip.from).name,
            })),
            lifts: cell.cars.map((c) => ({ name: c.site.name, y: c.y, door: c.door, state: c.state })),
            perf: window.__THREE_PERF,
        };
    }
    let mapLast = 0;
    function frame(now) {
        const dt = Math.min(0.1, Math.max(0, (now - last) * 0.001));
        last = now;
        // Waiting advances the same streets, lifts, commuters and rail services.
        // Normal time resumes as soon as the selected party begins to board.
        if (rail.fastWaiting())
            for (let rest = dt * 11; rest > 0 && rail.fastWaiting(); ) {
                const step = Math.min(0.075, rest);
                cell.tick(step, keys.has("shift"), life.mayEnter);
                life.step(step);
                rest -= step;
            }
        cell.tick(dt, keys.has("shift"), life.mayEnter);
        camera(dt);
        liftControls();
        rail.update();
        places();
        gardenControls();
        interests.step(dt);
        areaTitle($("area-title"), view.map ? map.state : aim);
        life.step(dt);
        if (!view.map) life.draw(cam);
        if (view.map) {
            if (now - mapLast > 32) {
                map.draw(view.level, view.atlas);
                mapLast = now;
            }
        } else {
            if (district.lightAt(aim.x, aim.z)) renderer.shadowMap.needsUpdate = true;
            renderer.render(scene, cam);
        }
        if (now > noticeUntil) {
            const a = cell.agents[Math.max(0, cell.selected)],
                who = cell.selected < 0 ? "Whole cell" : a.name;
            status(
                a.trainTrip
                    ? (a.trainTrip.phase === "waiting"
                          ? "Waiting for "
                          : a.trainTrip.phase === "leaving"
                            ? "Arriving at "
                            : "Skytrain to ") +
                          a.trainTrip.to.name +
                          " · " +
                          lineOf(a.trainTrip.from).name +
                          " · " +
                          who
                    : a.ride
                      ? a.ride.car.site.name + " lift · " + who
                      : a.path.length && destination
                        ? "Walking to " + destination
                        : (placeName() || floorNames[a.level]) + " · " + who,
            );
        }
        frames++;
        if (now - sampleAt >= 1000) {
            window.__THREE_PERF = {
                fps: Math.round((frames * 1000) / (now - sampleAt)),
                calls: renderer.info.render.calls,
                triangles: renderer.info.render.triangles,
                width: canvas.width,
                height: canvas.height,
            };
            frames = 0;
            sampleAt = now;
        }
        requestAnimationFrame(frame);
    }
    resize();
    window.addEventListener("resize", resize);
    window.__CIVIC_MASSING = { snapshot };
    $("load").hidden = true;
    requestAnimationFrame(frame);
}
try {
    launch();
} catch (e) {
    $("load").textContent = "The district could not open. " + e.message;
    console.error(e);
}
