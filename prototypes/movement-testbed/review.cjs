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
        return checks;
    });
    assert.ok(Math.max(...errors)<.005,"Exported joints match the Blender bake");
    for (const id of ["hy","mocap"]) {
        if (!await page.locator("#"+id).isVisible()) continue;
        await page.locator("#"+id).click();
        await page.locator("#contact").click();
        assert.equal(await page.locator("#"+id).getAttribute("aria-pressed"),"true");
        assert.equal(await page.locator("#play").textContent(),"Play");
        await page.screenshot({path:path.join(directory,id+"-at-rail.jpg"),type:"jpeg",quality:90});
    }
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

async function record(page) {
    const fps=30;
    await page.evaluate(()=>{document.documentElement.dataset.recording="1";document.activeElement.blur();});
    const takeIds=await page.evaluate(()=>Object.keys(window.movementLab.study.takes));
    const target=path.join(directory,"Scout vault comparison.mp4");
    const encoder=spawn("ffmpeg",["-nostdin","-hide_banner","-loglevel","error","-y",
        "-f","image2pipe","-framerate",String(fps),"-vcodec","mjpeg","-i","pipe:0",
        "-an","-c:v","libx264","-preset","fast","-crf","18","-pix_fmt","yuv420p",
        "-movflags","+faststart",target],{stdio:["pipe","ignore","inherit"]});
    const closed=once(encoder,"close");
    try {
        for(const id of takeIds) {
            const take=await page.evaluate(key=>{
                const l=window.movementLab;l.play(false);l.selectSource(key);return l.study.takes[key];
            },id);
            for(const [view,a,b,speed] of [["side",0,take.duration,1],
                ["squad",Math.max(0,take.atRailS-.45),Math.min(take.duration,take.atRailS+.65),.5]]) {
                await page.evaluate(([view,speed])=>{
                    window.movementLab.selectCamera(view);
                    document.getElementById("speed").value=speed===1?"1":".5";
                },[view,speed]);
                const n=Math.ceil((b-a)*fps/speed);
                for(let i=0;i<=n;i++) {
                    await page.evaluate(time=>window.movementLab.seek(time),a+(b-a)*i/n);
                    const jpg=await page.screenshot({type:"jpeg",quality:88});
                    if(!encoder.stdin.write(jpg)) await once(encoder.stdin,"drain");
                    if(view==="squad" && i===Math.round((take.atRailS-a)/(b-a)*n)) {
                        await page.evaluate(()=>window.movementLab.inspectRail());
                        const detail=await page.screenshot({type:"jpeg",quality:88});
                        for(let j=0;j<15;j++) if(!encoder.stdin.write(detail)) await once(encoder.stdin,"drain");
                    }
                }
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
        await page.getByRole("button",{name:"HY-Motion"}).click();
        await page.getByRole("button",{name:"At rail"}).click();
        assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),"Mobile width");
        await page.screenshot({path:path.join(directory,"phone-at-rail.jpg"),type:"jpeg",quality:88});
        if(film) {await page.setViewportSize({width:864,height:820});await record(page);}
        assert.deepEqual(errors,[]);
    } finally {await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
