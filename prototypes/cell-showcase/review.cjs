// Run against a static export or its public URL. Both modes use a muted headless browser.
const { chromium } = require(process.env.PLAYWRIGHT_CORE || 'playwright-core');
const fs = require('node:fs/promises');
const path = require('node:path');
const assert = require('node:assert/strict');

async function review() {
    const where=process.argv[2], output=process.argv[3];
    if(!where||!output)throw Error('Usage: review.cjs <site-directory or URL> <proof-directory>');
    const hosted=/^https?:\/\//.test(where);
    const base=hosted?new URL(where).href:'http://localhost/';
    const browser=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM||undefined,
        args:['--mute-audio','--enable-webgl','--use-angle=metal','--disable-background-timer-throttling']});
    try {
        await fs.mkdir(output,{recursive:true});
        const page=await browser.newPage({viewport:{width:1280,height:850},deviceScaleFactor:1});
        const errors=[];
        page.on('pageerror',e=>errors.push(e.message));
        page.on('console',m=>{if(m.type()==='error'&&!m.text().includes('Autoplay'))errors.push(m.text());});
        if(!hosted)await page.route('http://localhost/**',async route=>{
            const pathname=decodeURIComponent(new URL(route.request().url()).pathname);
            const filename=path.join(where,pathname==='/'?'index.html':pathname);
            const types={'.js':'application/javascript','.html':'text/html','.css':'text/css','.jpg':'image/jpeg','.png':'image/png','.ttf':'font/ttf','.json':'application/json'};
            try{await route.fulfill({path:filename,contentType:types[path.extname(filename)]||'application/octet-stream'});}
            catch{await route.fulfill({status:404,body:'Missing file'});}
        });
        await page.addInitScript(()=>{
            addEventListener('message',e=>{if(e.data?.type==='pose')window.reviewSample=e.data;});
        });
        await page.goto(base+'#role=fixer&move=stride_walk&t=0.28&play=0');
        await page.waitForFunction(()=>window.reviewSample?.move==='stride_walk' && !document.getElementById('loading').offsetHeight,{},{timeout:120000});
        const sample=()=>page.evaluate(()=>window.reviewSample);
        await page.screenshot({path:path.join(output,'solo.jpg'),type:'jpeg',quality:88});
        assert(Math.abs((await sample()).time-.28)<.002);
        await page.getByRole('button',{name:'Next frame',exact:true}).click();
        await page.waitForFunction(()=>Math.abs(window.reviewSample.time-(.28+1/30))<.003);
        await page.getByRole('button',{name:'Compare all',exact:true}).click();
        await page.getByRole('button',{name:'Run',exact:true}).click();
        await page.getByRole('button',{name:'Side',exact:true}).click();
        await page.locator('#speed').selectOption('.5');
        await page.locator('#play').click();
        await page.waitForFunction(()=>window.reviewSample?.move==='run'&&window.reviewSample.playing&&window.reviewSample.total>.55);
        await page.locator('#play').click();
        await page.locator('#matched').check();
        await page.screenshot({path:path.join(output,'compare.jpg'),type:'jpeg',quality:88});
        await page.getByRole('button',{name:'Tech',exact:true}).click();
        await page.getByRole('button',{name:'Work the control panel',exact:true}).click();
        await page.waitForFunction(()=>window.reviewSample.move==='special'&&window.reviewSample.role===2);
        assert.equal(await page.locator('#captions small').count(),4);
        await page.locator('#new-note').click();
        await page.locator('#note-text').fill('Check contact on the left hand.');
        await page.getByRole('button',{name:'Save note',exact:true}).click();
        assert.equal(await page.locator('#note-count').textContent(),'1');
        const download=page.waitForEvent('download');await page.locator('#export-notes').click();
        const note=JSON.parse(await fs.readFile(await (await download).path(),'utf8'))[0];
        assert.equal(note.role,'Tech');assert(new URL(note.link).hash.includes('move=special'));
        await page.getByRole('button',{name:'Close notes'}).click();
        await page.locator('#speed').selectOption('2');
        await page.locator('#tour').click();
        await page.waitForFunction(()=>window.reviewSample.move==='run'&&window.reviewSample.playing);
        await page.locator('#tour').click();
        assert.equal(await page.locator('#tour').getAttribute('aria-pressed'),'false');
        await page.setViewportSize({width:390,height:844});
        await page.goto(note.link);
        await page.waitForFunction(()=>window.reviewSample?.move==='special' && !document.getElementById('loading').offsetHeight,{},{timeout:120000});
        await page.locator('#solo').click();
        await page.getByRole('button',{name:'Three-quarter',exact:true}).click();
        await page.locator('#scrub').fill('0.4');
        await page.screenshot({path:path.join(output,'cabinet.jpg'),type:'jpeg',quality:88});
        await page.locator('#move-select').selectOption('step_down');
        await page.locator('#scrub').fill('0.3');
        await page.waitForFunction(()=>window.reviewSample.move==='step_down'&&Math.abs(window.reviewSample.time-.3)<.005);
        await page.screenshot({path:path.join(output,'phone.jpg'),type:'jpeg',quality:88});
        await page.locator('#move-select').selectOption('enter_car');
        await page.locator('#speed').selectOption('2');
        await page.locator('#sequence').click();
        await page.waitForFunction(()=>window.reviewSample?.move==='drive'&&window.reviewSample.playing);
        await page.screenshot({path:path.join(output,'driver.jpg'),type:'jpeg',quality:90});
        await page.waitForFunction(()=>window.reviewSample?.move==='exit_car'&&!window.reviewSample.playing&&Math.abs(window.reviewSample.time-window.reviewSample.duration)<.01);
        assert.equal(await page.locator('#sequence').textContent(),'Play sequence');
        await page.locator('#move-select').selectOption('walk_fire');
        await page.locator('#scrub').fill('0.2');
        await page.waitForFunction(()=>window.reviewSample?.move==='walk_fire'&&Math.abs(window.reviewSample.time-.2)<.005);
        for(const width of [320,390,768]){
            await page.setViewportSize({width,height:800});
            assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'Horizontal overflow at '+width);
        }
        if(process.env.SCOUT_STUDY_HTML){
            await page.locator('#studies').click();
            await page.locator('#study-file').setInputFiles(process.env.SCOUT_STUDY_HTML);
            const lab=page.frameLocator('#study-player iframe');
            await lab.locator('#finish').waitFor({state:'visible',timeout:20000});
            const child=await (await page.locator('#study-player iframe').elementHandle()).contentFrame();
            await child.waitForFunction(()=>!!window.movementLab,null,{timeout:45000});
            await lab.locator('#status').waitFor({state:'hidden'});
            await page.getByRole('button',{name:'Close Scout study'}).click();
            console.log('Private Scout study opened locally.');
        }
        await page.goto(base+'#role=fixer&move=run&mode=cell&t=.2&at=4.76&play=0');
        await page.waitForFunction(()=>window.reviewSample?.move==='run' && Math.abs(window.reviewSample.total-4.76)<.002,{},{timeout:120000});
        await page.locator('#loop').click();
        await page.locator('#play').click();
        await page.waitForFunction(()=>window.reviewSample.ended && !window.reviewSample.playing);
        assert(Math.abs((await sample()).time-(await sample()).duration)<.002);
        const bad=errors.filter(e=>!e.includes('Failed to load worklet module') && !e.includes('favicon.ico'));
        assert.deepEqual(bad,[]);
        console.log('PASS · Imported pose, frame step, role and camera changes, compare, notes, download, shared pose, mobile scrubbing and layout.');
    } finally {await browser.close();}
}
review().catch(e=>{console.error(e);process.exitCode=1;});
