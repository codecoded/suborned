// node harbour_gpu.cjs URL output.json full|atlas|live orbit|still vsync|uncapped [site]
// Play back the same scene twice. Collect display pacing before installing GPU diagnostics.
const fs = require("node:fs/promises");
const path = require("node:path");
const { chromium } = require(process.env.PLAYWRIGHT_CORE || "playwright-core");
const [url, output, variant, motion, sync, site = "game"] = process.argv.slice(2);
const sites = ["game", "cafe", "records", "market", "gardens", "gallery", "radiogram", "circus", "lido", "zephyr"];
const size = /^(\d+)x(\d+)$/.exec(process.env.VIEWPORT || "1280x720");
const warmup = 90;
const diagnosticFrames = 360;
const sampleEvery = 11;

// Playwright installs this function in a fresh document before the Godot loader runs.
function observeFrames({ diagnostics, warmup, sampleEvery }) {
    const state = window.harbourFrames = { drawn: 0 };
    const api = WebGL2RenderingContext.prototype;
    const samples = [], gpu = [], pending = [];
    const intervals = [], draws = [];
    let context, timer, activeQuery, callbackActive = false, observing = false;
    let target = 0, warm = 0, last = 0, clears = 0, drawCount = 0;
    let mirrorViewport = false, inMirror = 0, mirrorDraws = 0, mirrorFrames = 0;
    let mirrorHeight = 0, complete;

    function collectQueries() {
        if (!pending.length) return;
        if (context.getParameter(timer.GPU_DISJOINT_EXT)) {
            for (const q of pending) context.deleteQuery(q);
            pending.length = 0;
            return;
        }
        while (pending.length && context.getQueryParameter(pending[0], context.QUERY_RESULT_AVAILABLE)) {
            const q = pending.shift();
            gpu.push(context.getQueryParameter(q, context.QUERY_RESULT) / 1e6);
            context.deleteQuery(q);
        }
    }
    // Begin at the first clear/draw of a sampled engine frame. A UI or test callback
    // that does no rendering never queries the driver.
    let sampleDue = false;
    function beginSample() {
        if (!sampleDue || !callbackActive) return;
        sampleDue = false;
        collectQueries();
        if (!timer || context.getQuery(timer.TIME_ELAPSED_EXT, context.CURRENT_QUERY)) return;
        activeQuery = context.createQuery();
        if (activeQuery) context.beginQuery(timer.TIME_ELAPSED_EXT, activeQuery);
    }
    const clear = api.clear;
    api.clear = function (mask) {
        clears++;
        if (sampleDue) beginSample();
        return clear.call(this, mask);
    };
    if (diagnostics) {
        const allocate = api.renderbufferStorageMultisample;
        api.renderbufferStorageMultisample = function (target, requested, format, width, height) {
            const result = allocate.call(this, target, requested, format, width, height);
            const actual = this.getRenderbufferParameter(target, this.RENDERBUFFER_SAMPLES);
            samples.push({ width, height, requested, actual });
            return result;
        };
        const viewport = api.viewport;
        api.viewport = function (x, y, width, height) {
            mirrorViewport = x === 0 && y === 0 && width === 384 && height === mirrorHeight;
            return viewport.call(this, x, y, width, height);
        };
        for (const name of ["drawArrays", "drawElements", "drawArraysInstanced", "drawElementsInstanced"]) {
            const draw = api[name];
            api[name] = function (...args) {
                if (sampleDue) beginSample();
                drawCount++;
                if (mirrorViewport) inMirror++;
                return draw.apply(this, args);
            };
        }
    }

    const request = window.requestAnimationFrame.bind(window);
    window.requestAnimationFrame = callback => request(timestamp => {
        const previous = clears, previousDraws = drawCount, previousMirror = inMirror;
        callbackActive = true;
        sampleDue = diagnostics && observing && warm === 0 && intervals.length % sampleEvery === 0;
        try {
            return callback(timestamp);
        } finally {
            callbackActive = false;
            sampleDue = false;
            if (activeQuery) {
                context.endQuery(timer.TIME_ELAPSED_EXT);
                pending.push(activeQuery);
                activeQuery = null;
            }
            if ((clears !== previous || drawCount !== previousDraws) && timestamp !== last) {
                state.drawn++;
                if (observing) {
                    if (warm > 0) {
                        warm--;
                    } else {
                        intervals.push(timestamp - last);
                        if (diagnostics) {
                            draws.push(drawCount - previousDraws);
                            mirrorDraws += inMirror - previousMirror;
                            if (inMirror > previousMirror) mirrorFrames++;
                        }
                        if (intervals.length === target) {
                            observing = false;
                            complete();
                        }
                    }
                }
                last = timestamp;
            }
        }
    });

    state.measure = async count => {
        let largestTarget;
        if (diagnostics) {
            context = document.querySelector("canvas").getContext("webgl2");
            timer = context.getExtension("EXT_disjoint_timer_query_webgl2");
            const targets = samples.filter(s => s.width <= context.drawingBufferWidth && s.height <= context.drawingBufferHeight);
            largestTarget = targets.sort((a, b) => b.width * b.height - a.width * a.height)[0];
            const width = largestTarget?.width || context.drawingBufferWidth;
            const height = largestTarget?.height || context.drawingBufferHeight;
            if (width !== 384) mirrorHeight = Math.max(128, Math.min(512, Math.round(384 * height / width)));
        }
        target = count;
        warm = warmup;
        observing = true;
        await new Promise((resolve, reject) => {
            const deadline = setTimeout(() => { observing = false; reject(Error("Rendered only " + intervals.length + " frames")); },
                Math.max(45000, 100 * (count + warmup)));
            complete = () => { clearTimeout(deadline); resolve(); };
        });
        const percentile = (values, p) => {
            const sorted = [...values].sort((a, b) => a - b);
            return sorted.length ? sorted[Math.floor((sorted.length - 1) * p)] : null;
        };
        if (!diagnostics) {
            return {
                frames: intervals.length, medianMs: percentile(intervals, .5), p95Ms: percentile(intervals, .95),
                p99Ms: percentile(intervals, .99), worstMs: intervals.reduce((worst, ms) => Math.max(worst, ms), 0),
                over25ms: intervals.filter(ms => ms > 25).length,
                meanFps: 1000 * intervals.length / intervals.reduce((a, b) => a + b),
            };
        }
        // Results can become available after the last frame. Never wait on the driver.
        const finish = performance.now() + 1000;
        while (pending.length && performance.now() < finish) {
            await new Promise(resolve => setTimeout(resolve, 20));
            collectQueries();
        }
        for (const q of pending) context.deleteQuery(q);
        const info = context.getExtension("WEBGL_debug_renderer_info");
        return {
            diagnosticFrames: intervals.length, gpuSampleEvery: sampleEvery, gpuSamples: gpu.length,
            gpuMedianMs: percentile(gpu, .5), gpuP95Ms: percentile(gpu, .95),
            draws: percentile(draws, .5), p95Draws: percentile(draws, .95), mirrorDraws, mirrorFrames,
            gpu: context.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : context.RENDERER),
            width: context.drawingBufferWidth, height: context.drawingBufferHeight, msaa: largestTarget ?? null,
        };
    };
}

async function measurePass(browser, diagnostics, frames, errors) {
    const page = await browser.newPage({ viewport: { width: Number(size[1]), height: Number(size[2]) }, deviceScaleFactor: 1 });
    try {
        page.on("pageerror", e => errors.add(e.message));
        page.on("console", m => { if (m.type() === "error") errors.add(m.text()); });
        const args = motion === "orbit" ? ["--fixed-fps", "60"] : [];
        args.push("--", "--office-review");
        if (variant === "atlas") args.push("--atlas-only");
        if (variant === "live") args.push("--live-water");
        if (site !== "game") args.push("--floor-view=" + site);
        const entry = new URL(url).href;
        await page.route(request => request.href === entry, async route => {
            const response = await route.fetch();
            const html = await response.text();
            const marker = "const engine = new Engine(GODOT_CONFIG);";
            if (!html.includes(marker)) throw Error("Expected the Godot Web loader");
            await route.fulfill({ response, body: html.replace(marker, "GODOT_CONFIG.args=" + JSON.stringify(args) + ";" + marker) });
        });
        await page.addInitScript(observeFrames, { diagnostics, warmup, sampleEvery });
        await page.goto(entry, { waitUntil: "domcontentloaded", timeout: 120000 });
        await page.waitForFunction(() => window.harbourFrames.drawn >= 3 && !document.getElementById("status"), null, { timeout: 120000 });
        await page.locator("canvas").focus();
        if (motion === "orbit") await page.keyboard.down("q");
        const result = await page.evaluate(n => window.harbourFrames.measure(n), frames);
        if (motion === "orbit") await page.keyboard.up("q");
        if (!diagnostics) await page.screenshot({ path: output.replace(/\.json$/i, "") + ".png" });
        return result;
    } finally {
        await page.close();
    }
}

async function run() {
    const frames = Number(process.env.HARBOUR_FRAMES || 360);
    if (!output || !size || !Number.isSafeInteger(frames) || frames < 1 || !["full", "atlas", "live"].includes(variant) ||
        !["orbit", "still"].includes(motion) || !["vsync", "uncapped"].includes(sync) || !sites.includes(site)) {
        throw Error("Expected URL output.json full|atlas|live orbit|still vsync|uncapped [site]. Sites: " + sites.join(", "));
    }
    const browser = await chromium.launch({
        executablePath: process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
        headless: true,
        args: ["--use-angle=metal", "--enable-gpu", "--enable-webgl", "--mute-audio", "--disable-background-timer-throttling",
            ...(sync === "uncapped" ? ["--disable-frame-rate-limit", "--disable-gpu-vsync"] : [])],
    });
    try {
        await fs.mkdir(path.dirname(output), { recursive: true });
        const errors = new Set();
        const pacing = await measurePass(browser, false, frames, errors);
        const diagnostics = await measurePass(browser, true, diagnosticFrames, errors);
        const record = { url, variant, motion, sync, site, frameTimingSource: "separate playback without GPU queries",
            ...pacing, ...diagnostics, errors: [...errors] };
        await fs.writeFile(output, JSON.stringify(record, null, 2) + "\n");
        console.log(JSON.stringify(record));
        if (errors.size) process.exitCode = 1;
    } finally {
        await browser.close();
    }
}
run().catch(error => { console.error(error); process.exitCode = 1; });
