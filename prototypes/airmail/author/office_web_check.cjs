// Verify the compressed static export, including AudioWorklet requests, on loopback.
// Arguments: the publish folder, an output folder, Chromium, and optionally playwright-core.
const fs = require('node:fs/promises')
const path = require('node:path')
const http = require('node:http')
const [site, output, executablePath, playwright = 'playwright-core'] = process.argv.slice(2)
const { chromium } = require(playwright)
const types = {'.html':'text/html', '.js':'text/javascript', '.png':'image/png', '.jpg':'image/jpeg', '.bin':'application/octet-stream'}
async function run() {
    await fs.mkdir(output, { recursive: true })
    const browser = await chromium.launch({ executablePath, headless: true, args: ['--use-angle=metal','--enable-gpu','--enable-webgl','--disable-background-timer-throttling'] })
    const server = http.createServer(async (request,response) => {
            const url = new URL(request.url,'http://127.0.0.1')
            const name = path.basename(url.pathname) || 'index.html'
            let body
            try { body = await fs.readFile(path.join(site,name)) }
            catch { response.writeHead(404); return response.end() }
            if (name === 'index.html' && url.searchParams.has('proof')) {
                body = body.toString().replace('const engine = new Engine(GODOT_CONFIG);',
                    "GODOT_CONFIG.args=['--audio-driver','Dummy','--','--office-test']; const engine = new Engine(GODOT_CONFIG);")
            }
            response.writeHead(200,{'Content-Type':types[path.extname(name)] || 'application/octet-stream'})
            response.end(body)
    })
    try {
        await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
        const base = 'http://127.0.0.1:'+server.address().port+'/'
        const context = await browser.newContext({ viewport: { width:1280, height:720 }, deviceScaleFactor:1 })
        const page = await context.newPage()
        const errors = []
        page.on('pageerror', e => errors.push(e.message))
        page.on('console', m => { if (m.type()==='error') errors.push(m.text()+' '+m.location().url); if (m.text().includes('OFFICE ')) console.log(m.text()) })
        page.on('requestfailed', req => {
            if (req.failure()?.errorText !== 'net::ERR_ABORTED') errors.push(req.failure()?.errorText+' '+req.url())
        })
        const proof = page.waitForEvent('console',{predicate:m=>m.text().includes('OFFICE TEST PASS'),timeout:95000})
        await page.goto(base+'?proof')
        await proof
        await page.addInitScript(() => {
            const counter = window.officeDrawCounter = { draws:0 }
            for (const key of ['drawArrays','drawElements','drawArraysInstanced','drawElementsInstanced']) {
                const original = WebGL2RenderingContext.prototype[key]
                WebGL2RenderingContext.prototype[key] = function (...args) {
                    counter.draws++
                    return original.apply(this,args)
                }
            }
        })
        await page.goto(base)
        await page.waitForFunction(()=>!document.getElementById('status'),null,{timeout:60000})
        await page.locator('canvas').click({position:{x:620,y:530}})
        await page.keyboard.press('j')
        await page.screenshot({path:path.join(output,'journal.png')})
        // Select Dispatch in the notebook and let the real approach run during the sample.
        await page.mouse.click(1110,209)
        await page.keyboard.press('Escape')
        const result = await page.evaluate(async () => {
            const gl = document.querySelector('canvas').getContext('webgl2')
            const info = gl.getExtension('WEBGL_debug_renderer_info')
            const times = [], calls = []
            let last = 0, rendered = 0, previous = window.officeDrawCounter.draws
            const deadline = performance.now()+45000
            while (times.length < 360 && performance.now()<deadline) {
                const now = await new Promise(requestAnimationFrame)
                const count = window.officeDrawCounter.draws
                if (previous === count) continue
                if (rendered++ >= 60) {
                    times.push(now-last)
                    calls.push(count-previous)
                }
                last = now
                previous = count
            }
            if (times.length !== 360) throw new Error('The game did not draw 360 measured frames')
            times.sort((a,b)=>a-b)
            calls.sort((a,b)=>a-b)
            return {renderer:info?gl.getParameter(info.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER),
                frames:times.length,meanFps:1000*times.length/times.reduce((a,b)=>a+b,0),p95Ms:times[341],medianWebGLDraws:calls[179],
                drawingBuffer:[gl.drawingBufferWidth,gl.drawingBufferHeight]}
        })
        await page.screenshot({path:path.join(output,'street.png')})
        await fs.writeFile(path.join(output,'browser.json'),JSON.stringify({ ...result,errors },null,2))
        console.log(JSON.stringify({ ...result,errors }))
        if (errors.length) throw new Error('Browser reported errors')
    } finally { await browser.close(); server.close() }
}
run().catch(e=>{console.error(e);process.exitCode=1})
