// Time real drawn frames in the public single-threaded Godot Web export.
// node harbour_gpu.cjs URL output.json full|atlas orbit|still vsync|uncapped [site]
const fs = require("node:fs/promises");
const path = require("node:path");
const { chromium } = require(process.env.PLAYWRIGHT_CORE || "playwright-core");
const [url, output, variant, motion, sync, site = "game"] = process.argv.slice(2);
const sites = ["game", "cafe", "records", "market", "gardens", "gallery", "radiogram", "circus", "lido", "zephyr"];
const size = /^(\d+)x(\d+)$/.exec(process.env.VIEWPORT || "1280x720");

function instrumentWebGL() {
    const state = window.harbourFrames = { draws: 0, mirrorDraws: 0, measuring: false, gpu: [], samples: [] };
    const allocate = WebGL2RenderingContext.prototype.renderbufferStorageMultisample;
    WebGL2RenderingContext.prototype.renderbufferStorageMultisample = function (target, requested, format, width, height) {
        const result = allocate.call(this, target, requested, format, width, height);
        const actual = this.getRenderbufferParameter(target, this.RENDERBUFFER_SAMPLES);
        state.samples.push({ width, height, requested, actual });
        return result;
    };
    let context, timer;
    const pending = [];
    // The street reflection has a dedicated 384-pixel-wide viewport. Its size is
    // distinctive at the benchmark resolutions. The atlas-only control should record zero.
    let mirrorViewport = false;
    const viewport = WebGL2RenderingContext.prototype.viewport;
    WebGL2RenderingContext.prototype.viewport = function (x, y, width, height) {
        mirrorViewport = x === 0 && y === 0 && width === 384 && this.drawingBufferWidth !== 384 &&
            height === Math.max(128, Math.min(512, Math.round(384 * this.drawingBufferHeight / this.drawingBufferWidth)));
        return viewport.call(this, x, y, width, height);
    };
    for (const name of ["drawArrays", "drawElements", "drawArraysInstanced", "drawElementsInstanced"]) {
        const draw = WebGL2RenderingContext.prototype[name];
        WebGL2RenderingContext.prototype[name] = function (...args) {
            if (!context) {
                context = this;
                timer = context.getExtension("EXT_disjoint_timer_query_webgl2");
            }
            state.draws++;
            if (mirrorViewport) state.mirrorDraws++;
            return draw.apply(this, args);
        };
    }
    const request = window.requestAnimationFrame.bind(window);
    window.requestAnimationFrame = callback => request(timestamp => {
        if (!timer || !state.measuring) return callback(timestamp);
        if (context.getParameter(timer.GPU_DISJOINT_EXT)) {
            for (const query of pending) context.deleteQuery(query);
            pending.length = 0;
            state.gpu.length = 0;
            return callback(timestamp);
        }
        while (pending.length && context.getQueryParameter(pending[0], context.QUERY_RESULT_AVAILABLE)) {
            const query = pending.shift();
            state.gpu.push(context.getQueryParameter(query, context.QUERY_RESULT) / 1e6);
            context.deleteQuery(query);
        }
        if (context.getQuery(timer.TIME_ELAPSED_EXT, context.CURRENT_QUERY)) return callback(timestamp);
        const query = context.createQuery();
        const drawsBefore = state.draws;
        context.beginQuery(timer.TIME_ELAPSED_EXT, query);
        try {
            return callback(timestamp);
        } finally {
            context.endQuery(timer.TIME_ELAPSED_EXT);
            if (state.draws > drawsBefore) pending.push(query);
            else context.deleteQuery(query);
        }
    });
}

async function measure() {
    const gl = document.querySelector("canvas").getContext("webgl2");
    const info = gl.getExtension("WEBGL_debug_renderer_info");
    const state = window.harbourFrames;
    const times = [], counts = [];
    let last = 0, previous = state.draws, warm = 0;
    let previousMirror = state.mirrorDraws, mirrorDraws = 0, mirrorFrames = 0;
    const deadline = performance.now() + 45000;
    while (times.length < 360 && performance.now() < deadline) {
        const now = await new Promise(requestAnimationFrame);
        if (state.draws === previous) continue;
        if (warm++ >= 90) {
            state.measuring = true;
            times.push(now - last);
            counts.push(state.draws - previous);
            mirrorDraws += state.mirrorDraws - previousMirror;
            if (state.mirrorDraws > previousMirror) mirrorFrames++;
        }
        last = now;
        previous = state.draws;
        previousMirror = state.mirrorDraws;
    }
    state.measuring = false;
    if (times.length !== 360) throw Error("Rendered only " + times.length + " frames");
    const sorted = values => values.sort((a, b) => a - b);
    const percentile = (values, p) => values.length ? values[Math.floor((values.length - 1) * p)] : null;
    sorted(times); sorted(counts); sorted(state.gpu);
    // A letterboxed game can render fewer rows than the browser's drawing buffer.
    const targets = state.samples.filter(s => s.width <= gl.drawingBufferWidth && s.height <= gl.drawingBufferHeight);
    const largestTarget = targets.sort((a, b) => b.width * b.height - a.width * a.height)[0];
    return {
        frames: times.length, gpuSamples: state.gpu.length, gpuMedianMs: percentile(state.gpu, .5),
        gpuP95Ms: percentile(state.gpu, .95), medianMs: percentile(times, .5), p95Ms: percentile(times, .95),
        over25ms: times.filter(ms => ms > 25).length, meanFps: 1000 * times.length / times.reduce((a, b) => a + b),
        draws: percentile(counts, .5), p95Draws: percentile(counts, .95), mirrorDraws, mirrorFrames,
        gpu: gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER),
        width: gl.drawingBufferWidth, height: gl.drawingBufferHeight,
        msaa: largestTarget ?? null,
    };
}

async function run() {
    if (!output || !size || !["full", "atlas"].includes(variant) || !["orbit", "still"].includes(motion) ||
        !["vsync", "uncapped"].includes(sync) || !sites.includes(site)) {
        throw Error("Expected URL output.json full|atlas orbit|still vsync|uncapped [site]. Sites: " + sites.join(", "));
    }
    const browser = await chromium.launch({
        executablePath: process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
        headless: true,
        args: ["--use-angle=metal", "--enable-gpu", "--enable-webgl", "--mute-audio", "--disable-background-timer-throttling",
            ...(sync === "uncapped" ? ["--disable-frame-rate-limit", "--disable-gpu-vsync"] : [])],
    });
    try {
        const page = await browser.newPage({ viewport: { width: Number(size[1]), height: Number(size[2]) }, deviceScaleFactor: 1 });
        const errors = [];
        page.on("pageerror", e => errors.push(e.message));
        page.on("console", m => { if (m.type() === "error") errors.push(m.text()); });
        const args = motion === "orbit" ? ["--fixed-fps", "60"] : [];
        args.push("--", "--office-review");
        if (variant === "atlas") args.push("--atlas-only");
        if (site !== "game") args.push("--floor-view=" + site);
        const entry = new URL(url).href;
        await page.route(request => request.href === entry, async route => {
            const response = await route.fetch();
            const html = await response.text();
            const marker = "const engine = new Engine(GODOT_CONFIG);";
            if (!html.includes(marker)) throw Error("Expected the Godot Web loader");
            await route.fulfill({ response, body: html.replace(marker, "GODOT_CONFIG.args=" + JSON.stringify(args) + ";" + marker) });
        });
        await page.addInitScript(instrumentWebGL);
        await page.goto(entry, { waitUntil: "domcontentloaded", timeout: 120000 });
        await page.waitForFunction(() => window.harbourFrames.draws > 300 && !document.getElementById("status"), null, { timeout: 120000 });
        await page.locator("canvas").focus();
        if (motion === "orbit") await page.keyboard.down("q");
        const metrics = await page.evaluate(measure);
        if (motion === "orbit") await page.keyboard.up("q");
        const record = { url, variant, motion, sync, site, ...metrics, errors };
        await fs.mkdir(path.dirname(output), { recursive: true });
        await fs.writeFile(output, JSON.stringify(record, null, 2) + "\n");
        await page.screenshot({ path: output.replace(/\.json$/i, "") + ".png" });
        console.log(JSON.stringify(record));
        if (errors.length) process.exitCode = 1;
    } finally {
        await browser.close();
    }
}
run().catch(error => { console.error(error); process.exitCode = 1; });
