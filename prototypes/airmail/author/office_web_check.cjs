// Verify the compressed static export, including AudioWorklet requests, on loopback.
// Arguments: the publish folder, an output folder, Chromium, and optionally playwright-core.
const fs = require('node:fs/promises')
const assert = require('node:assert/strict')
const path = require('node:path')
const http = require('node:http')
const { checkArrival } = require('./office_loader/check.cjs')
const [site, output, executablePath, playwright = 'playwright-core'] = process.argv.slice(2)
const { chromium } = require(playwright)
const types = {'.html':'text/html', '.js':'text/javascript', '.png':'image/png', '.jpg':'image/jpeg', '.webp':'image/webp', '.ttf':'font/ttf', '.bin':'application/octet-stream'}

async function checkCamera(page) {
    const canvas = page.locator('#canvas')
    await canvas.focus()
    await page.mouse.move(620, 380)
    async function camera() {
        const count = await page.evaluate(() => window.officeSaveCount)
        // Closing the journal saves the live camera through the normal game UI.
        await page.keyboard.press('j')
        await page.keyboard.press('j')
        await page.waitForFunction(last => window.officeSaveCount > last, count, { timeout: 15000 })
        return page.evaluate(() => window.officeCamera)
    }
    const start = await camera()
    await page.keyboard.down('w')
    await page.waitForTimeout(350)
    await page.keyboard.up('w')
    const panned = await camera()
    const advance = -(panned[2]-start[2])*Math.sin(start[0]) - (panned[3]-start[3])*Math.cos(start[0])
    assert.ok(!panned[4] && advance > .3, 'W pans up the screen and releases follow')
    await page.mouse.wheel(0,60)
    const scrolled = await camera()
    assert.ok(Math.abs(scrolled[1]/panned[1] - Math.exp(.05)) < .002, '60 pixels of wheel travel')
    await canvas.evaluate(el => el.dispatchEvent(new WheelEvent('wheel', {
        ctrlKey:true, deltaY:-100*Math.log(1.21), bubbles:true, cancelable:true,
    })))
    const pinched = await camera()
    assert.ok(Math.abs(pinched[1]/scrolled[1] - 1/1.1) < .002, 'Chromium trackpad pinch')
    await canvas.evaluate(el => {
        function gesture(kind, scale) {
            const event = new Event(kind, {bubbles:true, cancelable:true})
            Object.defineProperty(event, 'scale', {value:scale})
            el.dispatchEvent(event)
        }
        gesture('gesturestart', 1)
        el.dispatchEvent(new WheelEvent('wheel', {ctrlKey:true, deltaY:12, bubbles:true, cancelable:true}))
        gesture('gesturechange', 1/1.21)
        gesture('gestureend', 1/1.21)
    })
    const reversed = await camera()
    assert.ok(Math.abs(reversed[1]/scrolled[1]-1) < .002, 'WebKit cumulative pinch consumes duplicate wheel input')
    await page.mouse.click(60,661,{delay:70})
    assert.equal((await camera())[4], true, 'The street scope recentres the camera')
    await page.keyboard.down('w')
    await page.waitForTimeout(180)
    await page.keyboard.up('w')
    await page.keyboard.press('f')
    assert.equal((await camera())[4], true, 'F resumes follow')
    console.log('OFFICE CAMERA INPUT PASS')
}

async function checkOrders(page) {
    // Play the release canvas from a fresh shift at the reference 1280 × 720 viewport.
    const shot = name => page.screenshot({path:path.join(output,name+'.png')})
    const click = (x,y) => page.mouse.click(x,y,{delay:70})
    await shot('arcade-hud')
    await click(136,673)
    await page.keyboard.press('j')
    await page.keyboard.press('j')
    await page.waitForFunction(()=>window.officeSelection?.all===true)
    await click(48,127)
    await page.keyboard.press('j')
    await page.keyboard.press('j')
    await page.waitForFunction(()=>window.officeSelection?.all===false && window.officeSelection.active===1)
    await page.keyboard.press('j')
    await shot('journal')
    await page.keyboard.press('Escape')
    await click(1134,678) // The field objective sends the active operative to Inez.
    await page.waitForFunction(()=>window.officeStory?.met.includes('waitress'),null,{timeout:120000})
    await shot('cafe-replies')
    await page.keyboard.press('2') // Keep the till money and take the tray.
    await page.waitForFunction(()=>window.officeStory?.tray===true,null,{timeout:15000})
    await click(1134,678) // Her new objective leads to the dispatch counter.
    await page.waitForFunction(()=>window.officeStory?.met.includes('clerk'),null,{timeout:120000})
    await shot('conversation')
    await page.keyboard.press('j')
    await shot('contacts')
    await click(610,390) // The clerk is the second of the two NEW portraits.
    await page.waitForFunction(()=>window.officeStory?.unread.length===1 && window.officeStory.unread[0]==='waitress',null,{timeout:15000})
    await shot('dossier')
    await click(586,451) // Ask a favour from the shorter tray conversation
    await click(463,405) // Dispatch siding
    await shot('request-preview')
    await click(425,452) // Ask for the hold
    await page.waitForFunction(()=>window.officeStory?.crossing.via==='clerk' &&
        window.officeStory.crossing.passage==='dispatch' && window.officeStory.crossing.remaining===0,null,{timeout:25000})
    const witnesses = await page.evaluate(()=>window.officeStory.crossing.witnesses)
    assert.deepEqual(witnesses,['clerk'])
    await shot('request-live')
    await page.reload()
    await page.waitForFunction(()=>window.officeStory?.crossing.passage==='dispatch' && !document.getElementById('status'),null,{timeout:60000})
    await page.locator('#canvas').focus()
    await page.keyboard.press('j')
    await click(697,293) // Requests tab in the compact portrait index
    await click(456,373) // Call it off
    await page.waitForFunction(()=>window.officeStory?.crossing.via==='',null,{timeout:15000})
    assert.deepEqual(await page.evaluate(()=>window.officeStory.crossing.witnesses),['clerk'])
    await page.keyboard.press('Escape')
    console.log('OFFICE BROWSER STREET ORDERS PASS')
}

async function run() {
    await fs.mkdir(output, { recursive: true })
    await fs.rm(path.join(output,'browser.json'), { force:true })
    const browser = await chromium.launch({ executablePath, headless: true, args: ['--use-angle=metal','--enable-gpu','--enable-webgl','--mute-audio','--disable-background-timer-throttling'] })
    const server = http.createServer(async (request,response) => {
            const url = new URL(request.url,'http://127.0.0.1')
            const filename = path.basename(url.pathname) || 'index.html'
            const name = url.pathname.startsWith('/arrival/') ? path.join('arrival',filename) : filename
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
        await checkArrival(browser,base,output)
        const context = await browser.newContext({ viewport: { width:1280, height:720 }, deviceScaleFactor:1 })
        const page = await context.newPage()
        const errors = []
        page.on('pageerror', e => errors.push(e.message))
        page.on('console', m => { if (m.type()==='error') errors.push(m.text()+' '+m.location().url); if (m.text().includes('OFFICE ')) console.log(m.text()) })
        page.on('requestfailed', req => {
            if (req.failure()?.errorText !== 'net::ERR_ABORTED') errors.push(req.failure()?.errorText+' '+req.url())
        })
        const proof = page.waitForEvent('console',{predicate:m=>m.text().includes('OFFICE TEST PASS'),timeout:260000})
        await page.goto(base+'?proof')
        await proof
        await page.addInitScript(() => {
            const counter = window.officeDrawCounter = { draws:0 }
            const meters = []
            const connect = AudioNode.prototype.connect
            AudioNode.prototype.connect = function(destination, ...args) {
                const result = connect.call(this, destination, ...args)
                if (destination instanceof AudioDestinationNode) {
                    const meter = this.context.createAnalyser()
                    meter.fftSize = 1024
                    connect.call(this, meter)
                    meters.push(meter)
                }
                return result
            }
            const samples = new Float32Array(1024)
            window.harbourAudioPeak = () => {
                let peak = 0
                for (const meter of meters) {
                    meter.getFloatTimeDomainData(samples)
                    for (const sample of samples) peak = Math.max(peak,Math.abs(sample))
                }
                return peak
            }
            window.officeSaveCount = 0
            const put = IDBObjectStore.prototype.put
            IDBObjectStore.prototype.put = function (entry, key) {
                if (typeof key === 'string' && key.endsWith('/civic-handover-v1.json')) {
                    const save = JSON.parse(new TextDecoder().decode(entry.contents))
                    window.officeCamera = save.camera
                    window.officeStory = save.story
                    window.officeSelection = {active:save.active,all:save.all}
                    window.officeSaveCount++
                }
                return put.apply(this, arguments)
            }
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
        await page.waitForFunction(()=>window.officeDrawCounter.draws > 30)
        await checkCamera(page)
        await page.locator('canvas').click({position:{x:620,y:530}})
        const peak = await page.waitForFunction(() => {
            const value = window.harbourAudioPeak()
            return value > .001 && value
        },null,{timeout:15000})
        const audioPeak = await peak.jsonValue()
        await checkOrders(page)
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
        await fs.writeFile(path.join(output,'browser.json'),JSON.stringify({ ...result,audioPeak,errors },null,2))
        console.log(JSON.stringify({ ...result,audioPeak,errors }))
        if (errors.length) throw new Error('Browser reported errors')
    } finally { await browser.close(); server.close() }
}
run().catch(e=>{console.error(e);process.exitCode=1})
