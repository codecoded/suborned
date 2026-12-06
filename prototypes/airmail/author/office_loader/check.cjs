// Hold one real district chunk so both layouts can be inspected during transfer.
const assert = require('node:assert/strict')
const path = require('node:path')

async function checkArrival(browser, base, output) {
    const context = await browser.newContext({ viewport:{width:1920,height:1080}, deviceScaleFactor:1, reducedMotion:'reduce' })
    await context.addInitScript(() => {
        const state = window.harbourLoadCheck = {last:-1, ordered:true, turns:0};
        let pending = false;
        window.addEventListener('harbour-graphics-progress', ({detail}) => {
            state.ordered &&= detail > state.last && detail <= 100;
            state.last = detail;
            if (pending) return;
            pending = true;
            setTimeout(() => { state.turns++; pending = false; }, 0);
        });
    })
    const page = await context.newPage()
    let releaseChunk
    const gate = new Promise(resolve => { releaseChunk = resolve })
    try {
        const manifest = await (await context.request.get(base+'asset-map.json')).json()
        const parts = manifest['index.pck'].files
        await page.route('**/'+(parts[1] || parts[0]), async route => {
            await gate
            await route.continue()
        })
        const url = base+'?look=hanging-gardens'
        await page.goto(url,{waitUntil:'domcontentloaded'})
        const bar = page.getByRole('progressbar')
        await page.waitForFunction(() => {
            const value = Number(document.getElementById('status-progress')?.getAttribute('aria-valuenow'))
            return value > 0 && value < 100
        },null,{timeout:45000})
        const percent = Number(await bar.getAttribute('aria-valuenow'))
        for (const [name,width,height,art] of [
            ['desktop',1920,1080,'harbour-wide.webp'], ['phone',390,844,'cell-portrait.webp']
        ]) {
            await page.setViewportSize({width,height})
            await page.waitForFunction(asset => document.querySelector('.art img').currentSrc.endsWith(asset),art)
            await page.evaluate(async () => {
                await Promise.all([document.fonts.ready,...Array.from(document.images,img=>img.decode())])
            })
            const positions = await page.evaluate(() => {
                const rect = el => el.getBoundingClientRect().toJSON()
                return {title:rect(document.querySelector('h1')),foot:rect(document.querySelector('.load-foot')),inert:document.querySelector('canvas').inert}
            })
            assert.ok(positions.inert && positions.title.x >= 0 && positions.title.right <= width)
            assert.ok(positions.foot.bottom <= height && positions.foot.top > positions.title.bottom)
            await page.screenshot({path:path.join(output,'loading-'+name+'.png')})
        }
        await page.setViewportSize({width:1280,height:720})
        releaseChunk()
        await page.locator('#status').waitFor({state:'detached',timeout:75000})
        assert.ok(await page.evaluate(() => performance.getEntriesByName('harbour-prepare-graphics').length > 0 &&
            !document.querySelector('canvas').inert && document.activeElement.id === 'canvas'))
        const loading = await page.evaluate(() => window.harbourLoadCheck)
        assert.ok(loading.ordered && loading.last === 100 && loading.turns > 1, 'Chrome must be able to run other tasks while the street is prepared')

        // A real engine-script network failure must keep the route and offer a working retry.
        await page.route('**/index.js',route=>route.abort(),{times:1})
        await page.goto(url,{waitUntil:'domcontentloaded'})
        const retry = page.getByRole('button',{name:'Try again'})
        await retry.waitFor()
        assert.ok(await retry.evaluate(el=>el === document.activeElement))
        await retry.click()
        await page.locator('#status').waitFor({state:'detached',timeout:75000})
        assert.equal(page.url(),url)
        console.log('HARBOUR LOADER PASS · live transfer '+percent+'%, both layouts, first frame, focus, retry and deep link')
    } finally {
        releaseChunk()
        await context.close()
    }
}

module.exports = {checkArrival}
