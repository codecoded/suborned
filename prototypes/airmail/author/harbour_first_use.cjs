// node harbour_first_use.cjs <game URL> <result.json> [--soak]
// Fresh hardware Chrome profile. Keep the first visible frames of each turn and crossing.
const fs = require("node:fs/promises");
const { chromium } = require(process.env.PLAYWRIGHT_CORE || "playwright-core");

function observe() {
    const gl = WebGL2RenderingContext.prototype;
    let clears = 0, links = 0, uploads = 0, draws = 0, previousTime = 0;
    let previousStart = 0, previousEnd = 0, lastSaveTime = null;
    let run, complete;
    const clear = gl.clear;
    gl.clear = function(mask) { clears++; return clear.call(this, mask); };
    const link = gl.linkProgram;
    gl.linkProgram = function(program) { links++; return link.call(this, program); };
    for (const name of ["compressedTexImage2D","compressedTexSubImage2D"]) {
        const upload = gl[name];
        gl[name] = function(...args) { uploads++; return upload.apply(this, args); };
    }
    const raf = window.requestAnimationFrame.bind(window);
    window.requestAnimationFrame = callback => raf(time => {
        const start = clears;
        const entered = performance.now();
        try { return callback(time); }
        finally {
            if (start !== clears && time !== previousTime) {
                const ended = performance.now();
                if (run && previousTime) {
                    const interval = time - previousTime;
                    run.gaps.push(interval);
                    if (interval > 50) {
                        run.slowFrames.push({
                            frame: run.gaps.length,
                            intervalMs: +interval.toFixed(1),
                            previousDrawCallbackMs: +(previousEnd - previousStart).toFixed(1),
                            betweenDrawCallbacksMs: +(entered - previousEnd).toFixed(1),
                            currentDrawCallbackMs: +(ended - entered).toFixed(1),
                            saveWithinInterval: lastSaveTime !== null && lastSaveTime >= previousStart && lastSaveTime < entered
                        });
                    }
                    if (run.gaps.length === run.frames) {
                        const taken = run;
                        run = null;
                        complete(taken);
                    }
                }
                previousTime = time;
                previousStart = entered;
                previousEnd = ended;
                draws++;
            }
        }
    });
    let lastSave = null;
    const put = IDBObjectStore.prototype.put;
    IDBObjectStore.prototype.put = function(entry, key) {
        if (typeof key === "string" && key.endsWith("/civic-handover-v1.json")) {
            lastSaveTime = performance.now();
            lastSave = JSON.parse(new TextDecoder().decode(entry.contents)).camera;
        }
        return put.apply(this, arguments);
    };
    window.harbourFirstUse = {
        get drawn() { return draws; },
        begin(frames) {
            run = {frames, gaps: [], slowFrames: [], start: performance.now(), links, uploads};
            this.measured = new Promise(resolve => { complete = resolve; });
        },
        async result() {
            const sample = await this.measured;
            const sorted = sample.gaps.sort((a,b) => a - b);
            const percentile = p => +sorted[Math.floor(p * (sorted.length - 1))].toFixed(1);
            const files = performance.getEntriesByType("resource").filter(r => r.startTime >= sample.start &&
                /\.(gz\.bin|pck|ctex|ktx2?)(\?|$)/i.test(r.name)).map(r => new URL(r.name).pathname);
            return {frames: sorted.length, p50ms: percentile(.5), p95ms: percentile(.95), p99ms: percentile(.99),
                worstMs: percentile(1), over50ms: sorted.filter(x => x > 50).length,
                shaderLinks: links - sample.links, compressedUploads: uploads - sample.uploads,
                assetRequests: files, lastSavedCamera: lastSave, slowFrames: sample.slowFrames};
        },
        ready() {
            const preparation = performance.getEntriesByName("harbour-prepare-graphics")[0];
            const opening = performance.getEntriesByName("harbour-opening-drawn")[0];
            return {links, uploads, elapsedMs: Math.round(performance.now()),
                graphicsMs: preparation ? Math.round(preparation.duration) : null,
                afterOpeningMs: preparation && opening ?
                    Math.round(preparation.startTime + preparation.duration - opening.startTime) : null};
        }
    };
}

async function main() {
    const [url, output] = process.argv.slice(2);
    if (!url || !output) throw new Error("Specify a game URL and an output JSON file.");
    const browser = await chromium.launch({
        executablePath: process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
        headless: true,
        args: ["--use-angle=metal","--enable-gpu","--enable-webgl","--mute-audio",
            "--disable-background-timer-throttling","--disable-gpu-shader-disk-cache"]
    });
    try {
        const page = await browser.newPage({viewport: {width:1280, height:720}, deviceScaleFactor:1});
        page.setDefaultTimeout(120000);
        const errors = [];
        page.on("pageerror", e => errors.push(String(e)));
        page.on("console", m => { if (m.type() === "error") errors.push(m.text()); });
        await page.addInitScript(observe);
        await page.goto(url, {waitUntil:"domcontentloaded"});
        await page.waitForFunction(() => window.harbourFirstUse.drawn >= 2 && !document.getElementById("status"));
        const ready = await page.evaluate(() => window.harbourFirstUse.ready());
        console.log("Ready", JSON.stringify(ready));
        await page.locator("canvas").focus();
        const travel = [];
        async function play(name, keys, frames) {
            await page.evaluate(n => window.harbourFirstUse.begin(n), frames);
            for (const key of keys) await page.keyboard.down(key);
            try {
                const measured = await page.evaluate(() => window.harbourFirstUse.result());
                travel.push({name, ...measured});
                console.log(name, measured.worstMs, "ms maximum,", measured.shaderLinks, "new shader links");
            } finally {
                for (const key of keys) await page.keyboard.up(key);
            }
        }
        await play("first turn", ["q"], 310);
        await play("repeat turn", ["q"], 310);
        await page.mouse.move(790, 455);
        await page.mouse.wheel(0, 1800);
        await play("cross blocks", ["d"], 420);
        await play("turn across the district", ["e"], 310);
        await play("return through blocks", ["a","w"], 420);
        await play("last turn", ["q"], 310);
        if (process.argv.includes("--soak")) {
            for (let lap = 1; lap <= 3; lap++) {
                await play(`lap ${lap} turn`, ["q"], 600);
                await play(`lap ${lap} outbound`, ["d"], 600);
                await play(`lap ${lap} return`, ["a"], 600);
                await play(`lap ${lap} reverse turn`, ["e"], 600);
            }
        }
        await fs.writeFile(output, JSON.stringify({url, ready, travel, errors}, null, 2));
        if (errors.length) throw new Error(errors.join("\n"));
    } finally { await browser.close(); }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
