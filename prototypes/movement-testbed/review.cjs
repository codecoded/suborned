// Check the offline controls and exported skeletal transforms. Optional --film records both takes.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {pathToFileURL} = require("node:url");
const {spawn} = require("node:child_process");
const {once} = require("node:events");
const {chromium} = require(process.env.PLAYWRIGHT_CORE || "playwright-core");
const directory = path.resolve(process.argv[2]);
const film = process.argv.includes("--film");

async function inspect(page) {
    const entry=await page.evaluate(()=>{
        const l=window.movementLab,t=l.study.takes[l.state.source];
        return [t.finish,Object.values(l.study.takes).some(t=>t.finish==="running")];
    });
    if(entry[1]) assert.equal(entry[0],"running","Open directly on the running vault");
    await page.evaluate(()=>window.movementLab.play(false));
    const errors = await page.evaluate(()=>{
        const lab = window.movementLab, checks = [];
        for (const [key,take] of Object.entries(lab.study.takes)) {
            lab.selectSource(key);
            for (const sample of take.jointChecks) {
                lab.seek(sample.time);
                for (const [name,expected] of Object.entries(sample.joints)) {
                    const xyz=lab.jointWorld(name);
                    checks.push(Math.hypot(...xyz.map((v,i)=>v-take.stageOffset[i]-expected[i])));
                }
            }
        }
        for(const [key,take] of Object.entries(lab.study.takes).filter(([,t])=>t.finish==="settled")) {
            const rawKey=take.source;
            const frames=[0,Math.floor(take.exitFrame/2),take.exitFrame];
            const sample=id=>{
                lab.selectSource(id);
                return frames.flatMap(f=>{
                    lab.seek(f/take.fps);
                    return ["Hips","RightHand","LeftFoot","RightFoot"].map(j=>lab.jointWorld(j));
                });
            };
            const original=sample(rawKey),landed=sample(key);
            original.forEach((point,i)=>checks.push(Math.hypot(...point.map((v,j)=>v-landed[i][j]))));
            if(take.bonnet.centerZ!==lab.study.takes[rawKey].bonnet.centerZ)
                throw new Error("The raw and edited vaults must use the same bonnet placement.");
        }
        return checks;
    });
    assert.ok(Math.max(...errors)<.005,"Exported joints match the Blender bake");
    const fits=await page.evaluate(()=>{
        const {mocap_bonnet:vault,ascent,traverse}=window.movementLab.study.takes;
        return {
            bonnet:!vault || (Math.min(...Object.values(vault.bonnet.bootClearanceM))>0 &&
                              vault.bonnet.rightPalmContactS>=.2),
            roof:!ascent || (ascent.bootPenetrationM<.005 &&
                             Object.values(ascent.finalSoleToRoofM).every(z=>Math.abs(z)<.04)),
            ledge:!traverse || (traverse.bootPenetrationM<.005 && Math.abs(traverse.lateralM)>.35 &&
                                traverse.lipContactS>=traverse.duration-.04),
        };
    });
    for(const [move,valid] of Object.entries(fits)) assert.ok(valid,"Contact on the fitted "+move);
    if(entry[1]) await checkRunning(page);
    await page.locator("#exercise").selectOption("rail");
    for (const id of ["hy","mocap"]) {
        if (!await page.locator("#"+id).isVisible()) continue;
        await page.locator("#"+id).click();
        await page.locator("#contact").click();
        assert.equal(await page.locator("#"+id).getAttribute("aria-pressed"),"true");
        assert.equal(await page.locator("#play").textContent(),"Play");
        await page.screenshot({path:path.join(directory,id+"-at-rail.jpg"),type:"jpeg",quality:90});
    }
    const exercises=await page.locator("#exercise option").evaluateAll(options=>
        options.filter(o=>!o.hidden).map(o=>o.value));
    for(const exercise of exercises){
        await page.locator("#exercise").selectOption(exercise);
        await page.locator("#contact").click();
        assert.equal(await page.evaluate(()=>window.movementLab.state.exercise),exercise);
        assert.ok(await page.locator("#result").textContent());
    }
    await page.locator("#exercise").selectOption("bonnet");
    await page.getByRole("button",{name:"Near edge"}).click();
    const near=await page.evaluate(()=>window.movementLab.state.time);
    await page.getByRole("button",{name:"Far edge"}).click();
    assert.ok(await page.evaluate(t=>window.movementLab.state.time>t,near),"Inspect both bonnet edges");
    if(await page.locator("#finish").isVisible()){
        await page.locator("#finish").selectOption("raw");
        assert.equal(await page.evaluate(()=>window.movementLab.study.takes[window.movementLab.state.source].finish),"raw");
    }
    await page.evaluate(()=>{const l=window.movementLab;l.seek(l.study.takes[l.state.source].duration-.04);});
    await page.locator("#play").click();
    await page.waitForFunction(()=>document.getElementById("play").textContent==="Replay");
    const end=await page.evaluate(()=>{const l=window.movementLab;return [l.state.time,l.jointWorld("Hips")];});
    await page.waitForTimeout(180);
    assert.deepEqual(await page.evaluate(()=>{const l=window.movementLab;return [l.state.time,l.jointWorld("Hips")];}),end);
    await page.locator("#play").click();
    await page.waitForFunction(()=>window.movementLab.state.playing && window.movementLab.state.time<.6);
    await page.locator("#play").click();
    await page.locator("#squad").click();
    assert.equal(await page.locator("#squad").getAttribute("aria-pressed"),"true");
    await page.locator("#speed").selectOption(".5");
    await page.locator("#play").click();
    await page.waitForFunction(()=>window.movementLab.state.playing);
    const start=await page.evaluate(()=>window.movementLab.state.time);
    await page.waitForFunction(t=>Math.abs(window.movementLab.state.time-t)>.03,start);
    await page.locator("#play").click();
    await page.locator("#timeline").focus();
    await page.keyboard.press("Home");
    assert.ok((await page.evaluate(()=>window.movementLab.state.time))<.01);
    console.log("Offline controls and joint samples OK, max error",Math.max(...errors),"m");
}

async function checkRunning(page) {
    const observed=await page.evaluate(()=>{
        const lab=window.movementLab;
        const delta=(a,b)=>a.map((v,i)=>v-b[i]);
        const measures=[];
        for(const [id,t] of Object.entries(lab.study.takes).filter(([,t])=>t.runLoop)) {
            lab.selectSource(id);
            const {startS,advanceM}=t.runLoop;
            const joints=["Hips","Head","Chest","LeftHand","RightHand","LeftFoot","RightFoot"];
            lab.seek(startS);
            const first=joints.map(n=>lab.jointWorld(n));
            lab.seek(t.duration);
            const seam=Math.max(...joints.map((n,i)=>{
                const shift=delta(lab.jointWorld(n),first[i]);
                return Math.hypot(shift[0],shift[1],shift[2]-advanceM);
            }));
            let lastZ, minSpeed=Infinity, maxTurn=0;
            const wrists=[];
            for(let f=0;f<t.frames;f++) {
                lab.seek(f/t.fps);
                const root=lab.jointWorld("Hips");
                if(lastZ!==undefined) minSpeed=Math.min(minSpeed,(root[2]-lastZ)*t.fps);
                lastZ=root[2];
                for(const part of ["UpperLeg","UpperArm"]){
                    const axis=delta(lab.jointWorld("Left"+part),lab.jointWorld("Right"+part));
                    maxTurn=Math.max(maxTurn,Math.abs(Math.atan2(axis[2],axis[0])*180/Math.PI));
                }
                if(f/t.fps>=startS) wrists.push(lab.jointWorld("RightHand")[2]-root[2]);
            }
            const contacts=t.surfaces.map(name=>{const s=t[name]??t;return [s.rightPalmContactS,
                Math.min(...Object.values(s.bootClearanceM))];});
            measures.push({id,seam,minSpeed,maxTurn,armSwing:Math.max(...wrists)-Math.min(...wrists),
                floor:t.floorClearanceM,contacts});
        }
        return measures;
    });
    for(const row of observed) {
        assert.ok(row.seam<.003 && row.minSpeed>1.8 && row.maxTurn<32 &&
            row.floor>-.004 && row.armSwing>.25 && row.contacts.every(([hand,boot])=>hand>=4/30 && boot>0),
            "Straight travelling vault, running arms and two clear soles: "+JSON.stringify(row));
    }
    await page.locator("#exercise").selectOption("bonnet");
    for(const id of ["mocap","hy"]) {
        if(!await page.locator("#"+id).isVisible()) continue;
        await page.locator("#"+id).click();
        assert.equal(await page.locator("#finish").inputValue(),"running");
        const z=await page.evaluate(()=>{
            const l=window.movementLab;
            l.seek(l.study.takes[l.state.source].duration-.05);
            const z=l.jointWorld("Hips")[2];l.play(true);return z;
        });
        await page.waitForFunction(()=>window.movementLab.state.laps>=2);
        const advanced=await page.evaluate(()=>{const l=window.movementLab;l.play(false);return l.jointWorld("Hips")[2];});
        assert.ok(advanced>z+1.5,"Scout keeps moving through consecutive strides");
        await page.getByRole("button",{name:"Replay vault"}).click();
        await page.waitForFunction(()=>window.movementLab.state.playing && window.movementLab.state.laps===0 && window.movementLab.state.time<.4);
        await page.locator("#play").click();
    }
}

async function record(page) {
    const fps=30;
    await page.evaluate(()=>{document.documentElement.dataset.recording="1";document.activeElement.blur();});
    const running=await page.evaluate(()=>Object.values(window.movementLab.study.takes).some(t=>t.runLoop));
    const target=path.join(directory,running ? "Scout running vaults.mp4" : "Scout movement study.mp4");
    const shots=running ? [
        ["bonnet","hy_run","side","HY-Motion · side view · 1×"],
        ["bonnet","mocap_run","side","Mixamo · side view · 1×"],
        ["bonnet","hy_run","squad","HY-Motion · squad view · 1×"],
        ["bonnet","mocap_run","squad","Mixamo · squad view · 1×"],
    ] : [
        ["bonnet","hy","side","HY-Motion · original vault"],
        ["bonnet","mocap","side","Mixamo · original vault"],
        ["ascent","ascent","side","Wall ascent"],
        ["traverse","traverse","squad","Ledge traverse"],
    ];
    const encoder=spawn("ffmpeg",["-nostdin","-hide_banner","-loglevel","error","-y",
        "-f","image2pipe","-framerate",String(fps),"-vcodec","mjpeg","-i","pipe:0",
        "-an","-c:v","libx264","-preset","fast","-crf","18","-pix_fmt","yuv420p",
        "-movflags","+faststart",target],{stdio:["pipe","ignore","inherit"]});
    const closed=once(encoder,"close");
    try {
        for(const [course,id,view,label] of shots) {
            const duration=await page.evaluate(([course,id,view,label])=>{
                const l=window.movementLab;
                if(!l.study.takes[id]) return 0;
                l.play(false);l.selectExercise(course);l.selectSource(id);l.selectCamera(view);
                document.getElementById("speed").value="1";
                document.getElementById("result").textContent=label;
                return l.study.takes[id].duration;
            },[course,id,view,label]);
            if(!duration) continue;
            const n=Math.ceil(duration*fps);
            for(let i=0;i<=n;i++) {
                await page.evaluate(time=>window.movementLab.seek(time),i*duration/n);
                const jpg=await page.screenshot({type:"jpeg",quality:88});
                if(!encoder.stdin.write(jpg)) await once(encoder.stdin,"drain");
                if(i===Math.round(n*.57)) fs.writeFileSync(path.join(directory,id+"-motion.jpg"),jpg);
                if(i===n) fs.writeFileSync(path.join(directory,id+"-finish.jpg"),jpg);
            }
        }
    } finally {
        encoder.stdin.end();
    }
    const [code]=await closed;
    assert.equal(code,0,"Video encoding");
    assert.ok(fs.statSync(target).size>10000);
}

(async()=>{
    const browser=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM,
        args:["--mute-audio","--use-angle=metal","--enable-gpu","--enable-webgl"]});
    try {
        const page=await browser.newPage({viewport:{width:864,height:820},deviceScaleFactor:1});
        const errors=[];
        page.on("pageerror",e=>errors.push(e.message));
        page.on("console",m=>{if(m.type()==="error") errors.push(m.text());});
        page.on("request",req=>{if(/^https?:/.test(req.url())) errors.push("External fetch: "+req.url());});
        await page.goto(pathToFileURL(path.join(directory,"Scout movement lab.html")).href);
        await page.waitForFunction(()=>window.movementLab || !document.getElementById("status").textContent.includes("Loading"));
        assert.ok(await page.evaluate(()=>!!window.movementLab),errors.join("\n")||await page.locator("#status").innerText());
        await inspect(page);
        await page.setViewportSize({width:390,height:740});
        await page.locator("#exercise").selectOption("rail");
        await page.getByRole("button",{name:"HY-Motion"}).click();
        await page.getByRole("button",{name:"At rail"}).click();
        assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),"Mobile width");
        await page.screenshot({path:path.join(directory,"phone-at-rail.jpg"),type:"jpeg",quality:88});
        if(film) {await page.setViewportSize({width:864,height:820});await record(page);}
        assert.deepEqual(errors,[]);
    } finally {await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
