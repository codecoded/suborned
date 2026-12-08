// Render actual Godot frames through a headless browser. Route the export from
// disk so checking the local build needs neither a web server nor a foreground app.
const {chromium}=require(process.env.PLAYWRIGHT_CORE || 'playwright-core');
const fs=require('node:fs/promises');
const path=require('node:path');
const {spawn}=require('node:child_process');
const {once}=require('node:events');
const assert=require('node:assert/strict');
const site=path.resolve(process.argv[2]),output=path.resolve(process.argv[3]);
const hands=process.argv.includes('--hands');
const film=hands||process.argv.includes('--film');
const remote=process.env.SHOWCASE_URL;
const base=remote || 'http://localhost/';
async function run(){
    const browser=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM,
        args:['--mute-audio','--enable-webgl','--use-angle=metal','--disable-background-timer-throttling']});
    try{
        const page=await browser.newPage({viewport:{width:film?640:940,height:film?800:580},deviceScaleFactor:1});
        const errors=[];
        page.on('pageerror',e=>{errors.push(e.message);if(process.env.DOCKET_DEBUG)console.error(e.message);});
        if(process.env.DOCKET_DEBUG){
            page.on('console',m=>console.log(m.type(),m.text().slice(0,250)));
            page.on('requestfailed',r=>console.log('request failed',r.url(),r.failure()));
        }
        page.on('console',msg=>{if(msg.text().includes('SCRIPT ERROR'))errors.push(msg.text());});
        if(!remote){
            // AudioWorklet fetches bypass Playwright's virtual HTTP origin.
            await page.addInitScript(()=>{
                if(!globalThis.AudioWorklet)return;
                const add=AudioWorklet.prototype.addModule;
                AudioWorklet.prototype.addModule=async function(url,options){
                    const response=await fetch(url);
                    if(!response.ok)throw Error('Worklet '+response.status);
                    const blob=URL.createObjectURL(new Blob([await response.text()],{type:'text/javascript'}));
                    try{return await add.call(this,blob,options);}finally{URL.revokeObjectURL(blob);}
                };
            });
            await page.route('http://localhost/**',async route=>{
                const name=decodeURIComponent(new URL(route.request().url()).pathname).slice(1)||'index.html';
                const type={'.html':'text/html','.js':'text/javascript','.css':'text/css','.json':'application/json','.png':'image/png','.jpg':'image/jpeg','.ttf':'font/ttf','.mp4':'video/mp4'}[path.extname(name)]||'application/octet-stream';
                if(name==='stage.html'){
                    const shell=(await fs.readFile(path.join(site,name),'utf8')).replace('const missing=Engine.getMissingFeatures',"config.args.unshift('--audio-driver','Dummy');const missing=Engine.getMissingFeatures");
                    return route.fulfill({body:shell,contentType:type});
                }
                return route.fulfill({path:path.join(site,name),contentType:type});
            });
        }
        await page.addInitScript(()=>addEventListener('message',e=>{
            if(e.origin!==location.origin)return;
            if(e.data?.type==='pose')window.lastPose=e.data;
            if(e.data?.type==='stage-error'){window.stageFailed=e.data.message;console.error('Stage failed',e.data.message);}
        }));
        await fs.mkdir(output,{recursive:true});
        await page.goto(base+'stage.html?study=docket',{waitUntil:'domcontentloaded'});
        await page.waitForFunction(()=>typeof window.showcaseCommand==='function'||window.stageFailed,null,{timeout:90000});
        assert.equal(await page.evaluate(()=>window.stageFailed),undefined,'Godot startup');
        async function pose(time,close,camera){
            await page.evaluate(async command=>{
                window.showcaseCommand(JSON.stringify(command));
                await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
            },{time,close,camera,play:false});
        }
        if(film){
            const fps=24, duration=21.5;
            const encoder=spawn('ffmpeg',['-hide_banner','-loglevel','error','-y','-f','image2pipe','-framerate',String(fps),
                '-c:v','mjpeg','-i','pipe:0','-an','-c:v','libx264','-preset','fast','-crf','19','-pix_fmt','yuv420p','-movflags','+faststart',
                path.join(output,hands?'blue-docket-hands.mp4':'blue-docket.mp4')],{stdio:['pipe','ignore','inherit']});
            const done=once(encoder,'close');
            try{
                for(const close of hands?[true]:[false,true]){
                    for(let i=0;i<fps*duration;i++){
                        await pose(i/fps,close,hands?'hands':undefined);
                        const jpg=await page.screenshot({type:'jpeg',quality:91});
                        if(!encoder.stdin.write(jpg))await once(encoder.stdin,'drain');
                    }
                    console.log(hands?'Wrist close-up recorded':close?'Follow camera recorded':'Squad camera recorded');
                }
            }finally{encoder.stdin.end();}
            const [code]=await done;
            assert.equal(code,0,'MP4 encoder');
        }else{
            for(const [name,time,close] of [['squad',6.42,false],['ask',1.1,true],['sign',3.6,true],['clerk',6.42,true],['walk',10.2,true],['driver',13.88,true],['read',15.2,true],['step-left',15.65,true],['step-right',16.10,true],['settle',16.83,true],['phone',19.8,true]]){
                await pose(time,close);
                assert.equal(await page.evaluate(()=>window.lastPose?.move),'docket');
                await page.screenshot({path:path.join(output,name+'.jpg'),type:'jpeg',quality:91});
            }
            for(const [name,time] of [['signature',3.7],['offer',6.42],['carry',9.42],['delivery',13.88],['phone',18.22]]){
                await pose(time,true,'hands');
                await page.screenshot({path:path.join(output,'hands-'+name+'.jpg'),type:'jpeg',quality:94});
            }
            await page.setViewportSize({width:390,height:844});
            await page.goto(base+'docket.html#camera=hands&t=3.6',{waitUntil:'domcontentloaded'});
            await page.waitForFunction(()=>window.lastPose?.move==='docket'&&Math.abs(window.lastPose.time-3.6)<.01,null,{timeout:90000});
            assert.equal(await page.getByRole('button',{name:'Hands',exact:true}).getAttribute('aria-pressed'),'true');
            await page.getByRole('button',{name:'Squad camera'}).click();
            await page.locator('summary').click();
            await page.getByRole('button',{name:'Delivery',exact:true}).click();
            await page.waitForFunction(()=>Math.abs(window.lastPose.time-13.88)<.01&&!window.lastPose.playing);
            await page.getByRole('button',{name:'Previous frame'}).click();
            await page.waitForFunction(()=>window.lastPose.time<13.86);
            await page.getByRole('button',{name:'Play',exact:true}).click();
            await page.waitForFunction(()=>window.lastPose.playing && window.lastPose.time>14.0);
            await page.getByRole('button',{name:'Pause',exact:true}).click();
            assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'phone layout overflows');
            console.log('PASS shoulder, hand and squad views, both deliveries, shared time, mobile chapter seeking, frame step and playback');
            const handsLink=page.getByRole('link',{name:'Hands close-up · 22s'});
            const handsFilm=await handsLink.count()?await handsLink.getAttribute('href'):null;
            const phoneFilm=page.getByRole('link',{name:'Watch the phone film'});
            if(await phoneFilm.count()){
                await phoneFilm.click();
                const video=page.locator('video');
                await page.waitForFunction(()=>document.querySelector('video')?.readyState>=2,null,{timeout:45000});
                const info=await video.evaluate(v=>[v.videoWidth,v.videoHeight,v.playsInline,v.duration]);
                assert.deepEqual(info.slice(0,3),[640,800,true]);
                assert(Math.abs(info[3]-43)<.1,'full two-camera film');
                await video.evaluate(v=>{v.currentTime=24;});
                await page.waitForFunction(()=>{const v=document.querySelector('video');return !v.seeking&&Math.abs(v.currentTime-24)<.15;});
                await video.evaluate(v=>v.play());
                await page.waitForFunction(()=>document.querySelector('video').currentTime>24.15);
                await video.evaluate(v=>v.pause());
                console.log('PASS inline phone video, second-take seeking and playback');
                await video.evaluate(v=>{v.src='blue-docket-handoffs.mp4';v.load();});
                await page.waitForFunction(()=>{const v=document.querySelector('video');return v.readyState>=2&&Math.abs(v.duration-21.5)<.08;});
                await video.evaluate(v=>v.play());
                await page.waitForFunction(()=>document.querySelector('video').currentTime>.15);
                await video.evaluate(v=>v.pause());
                console.log('PASS continuous close take plays directly on the phone layout');
            }
            if(handsFilm){
                await page.goto(new URL(handsFilm,base).href,{waitUntil:'domcontentloaded'});
                await page.waitForFunction(()=>document.querySelector('video')?.readyState>=2,null,{timeout:45000});
                const video=page.locator('video');
                const info=await video.evaluate(v=>[v.videoWidth,v.videoHeight,v.playsInline,v.duration]);
                assert.deepEqual(info.slice(0,3),[640,800,true]);
                assert(Math.abs(info[3]-21.5)<.08,'hands take duration');
                await video.evaluate(v=>{v.currentTime=13.88;});
                await page.waitForFunction(()=>!document.querySelector('video').seeking);
                await video.evaluate(v=>v.play());
                await page.waitForFunction(()=>document.querySelector('video').currentTime>14.05);
                await video.evaluate(v=>v.pause());
                console.log('PASS wrist close-up plays and seeks to the second exchange on the phone layout');
            }
        }
        assert.deepEqual(errors,[]);
    }finally{await browser.close();}
}
run().then(()=>process.exit(0),error=>{console.error(error);process.exit(1)});
