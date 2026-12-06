import { stations, newFlight, launch, tick, watch, sendRobot, facing, project, stopAt, robotAt, flightTime, echoTime } from './field-kit.mjs';

export function fieldDisplay(data, commands) {
  const modal = document.getElementById('drone-trial');
  const at = id => modal.querySelector('#' + id);
  const stage = at('drone-scene'), picture = at('drone-plate'), canvas = at('drone-ink');
  const pen = canvas.getContext('2d'), actions = at('drone-actions'), contact = at('drone-contact');
  let flight = newFlight(), choosing = false, frame = 0, last = 0, signature = '';
  let box = { w: 0, h: 0, imageW: 0, imageH: 0, left: 0, top: 0 };

  function button(parent, caption, fn) {
    const b = document.createElement('button');
    b.type = 'button'; b.textContent = caption; b.onclick = fn; parent.append(b);
    return b;
  }
  const stops = [0, 1].map(index => {
    const b = button(stage, '', () => settle(index));
    b.className = 'drone-stop'; b.hidden = true;
    return b;
  });
  function settle(index) {
    if (!choosing || !sendRobot(flight, index)) return;
    choosing = false; render(true);
  }
  function dispatch(site) {
    launch(flight, site); choosing = false;
    render(true); resize();
  }
  function chooseSite() {
    const clock = flight.clock;
    flight = newFlight(); flight.clock = clock; choosing = false;
    render(true); resize();
  }
  function fixContact() {
    if (flight.site === 'records' && !commands.onPost()) return;
    if (!watch(flight)) return;
    if (flight.site === 'records') commands.seeGuard();
    render(true);
  }
  function resize() {
    const w = stage.clientWidth, h = stage.clientHeight;
    if (!w || !h) return;
    const site = stations[flight.site];
    const scale = Math.max(w / 1440, h / 810);
    const imageW = 1440 * scale, imageH = 810 * scale;
    const aim = site?.head ?? [.46, .54];
    const left = Math.max(w - imageW, Math.min(0, w / 2 - aim[0] * imageW));
    const top = Math.max(h - imageH, Math.min(0, h * .47 - aim[1] * imageH));
    box = { w, h, imageW, imageH, left, top };
    Object.assign(picture.style, { width: imageW + 'px', height: imageH + 'px', left: left + 'px', top: top + 'px' });
    const density = Math.min(devicePixelRatio, 2);
    canvas.width = Math.round(w * density); canvas.height = Math.round(h * density);
    pen.setTransform(density, 0, 0, density, 0, 0);
    if (site) {
      position(contact, site.head);
      if (site.stops) stops.forEach((b,i) => position(b,stopAt(flight.site,i)));
    }
  }
  function pixel([u, v]) { return [box.left + u * box.imageW, box.top + v * box.imageH]; }
  function position(el, uv) { const [x,y] = pixel(uv); el.style.left = x+'px'; el.style.top = y+'px'; }
  function draw() {
    pen.clearRect(0, 0, box.w, box.h);
    if (!flight.site) return;
    const site = stations[flight.site];
    const [cx, cy] = pixel(site.head);
    if (flight.phase === 'flying' || flight.phase === 'pulse') {
      const p = Math.min(1, flight.elapsed / flightTime);
      const x = cx + (1 - p) * (box.w * .32), y = cy - (1 - p) * box.h * .4;
      pen.lineWidth = 2; pen.strokeStyle = '#fff1c4'; pen.fillStyle = '#302b2b';
      pen.beginPath(); pen.ellipse(x,y-18,12,4,0,0,2*Math.PI); pen.fill(); pen.stroke();
      pen.beginPath(); pen.arc(x,y-20,3,Math.PI,2*Math.PI); pen.stroke();
      if (flight.phase === 'pulse') {
        const progress = Math.min(1, (flight.elapsed-flightTime)/echoTime);
        pen.strokeStyle = 'rgba(255,219,139,'+(1-progress)+')';
        pen.beginPath(); pen.ellipse(cx,cy+4,4+progress*95,3+progress*48,0,0,Math.PI*2); pen.stroke();
      }
    }
    if (flight.watched) {
      const angle = facing(flight), spread = Math.atan2(data.sight.half, data.sight.reach);
      // Draw the nearby part of the current look across the ground, using the detection angle.
      const reach = Math.min(4.5, data.sight.reach);
      const base = pixel(site.feet);
      pen.beginPath(); pen.moveTo(...base);
      for (let i=0; i<=14; i++) {
        const a = angle-spread+2*spread*i/14;
        pen.lineTo(...pixel(project(flight.site,[Math.cos(a)*reach,Math.sin(a)*reach])));
      }
      pen.closePath(); pen.fillStyle='#ffd38345'; pen.fill();
      pen.strokeStyle='#f6cf88cf'; pen.lineWidth=1.5; pen.stroke();
    }
    if (flight.robot) {
      const [x,y] = pixel(robotAt(flight));
      pen.save(); pen.translate(x,y); pen.lineWidth=1.8;
      pen.fillStyle='#29272b'; pen.strokeStyle='#f7cf87';
      pen.beginPath(); pen.roundRect(-7,-10,14,11,3); pen.fill(); pen.stroke();
      pen.beginPath(); pen.moveTo(-4,2); pen.lineTo(-4,4); pen.moveTo(4,2); pen.lineTo(4,4); pen.stroke();
      pen.fillStyle='#fff2bd'; pen.fillRect(-3,-6,2,2); pen.fillRect(1,-6,2,2); pen.restore();
    }
  }
  function render(force=false) {
    const site = stations[flight.site], phase = flight.phase, robot = flight.robot?.phase;
    const absent = flight.site === 'records' && !commands.onPost();
    const key = [flight.site, phase, flight.watched, choosing, robot, absent].join('|');
    if (!force && signature === key) return;
    signature = key;
    if (document.activeElement && actions.contains(document.activeElement)) at('drone-title').focus({preventScroll:true});
    const plate = 'plates/' + (site?.plate ?? 'gallery') + '.webp';
    if (picture.getAttribute('src') !== plate) picture.src = plate;
    picture.alt = site?.label ?? 'The café terrace seen from the Exchange balcony';
    at('drone-site').textContent = site?.label ?? 'Exchange balcony';
    at('drone-elsewhere').hidden = !site;
    contact.hidden = phase !== 'contact' || choosing || Boolean(robot) || absent;
    if (!contact.hidden) {
      contact.setAttribute('aria-label','Watch '+site.subject.toLowerCase());
      contact.classList.toggle('held',flight.watched);
    }
    stops.forEach((b,i) => { b.hidden = !choosing; if (choosing) b.textContent = site.stops[i]; });
    actions.replaceChildren();
    const title = at('drone-title'), copy = at('drone-copy');
    if (!site) {
      title.textContent = 'Send the Scout’s drone'; copy.textContent = 'Choose somewhere you’d like a closer look at.';
      for (const [id,s] of Object.entries(stations)) button(actions,s.label,()=>dispatch(id));
    } else if (phase === 'flying' || phase === 'pulse') {
      title.textContent = phase === 'flying' ? 'Drone on its way' : 'Listening for activity…';
      copy.textContent = site.label;
    } else if (absent) {
      title.textContent = 'No sighting at the door'; copy.textContent = 'This is his usual post. When the waitress rang, he went to the café.';
      button(actions,'Look at the café',()=>dispatch('cafe'));
    } else if (phase === 'faded') {
      title.textContent = 'The signal faded'; copy.textContent = 'Pulse again whenever you like.';
      button(actions,'Pulse again',()=>dispatch(flight.site));
    } else if (robot === 'heard') {
      const report = data.beats[site.area].tip;
      title.textContent = report.title; copy.textContent = report.lines[0];
      if (site.area === 'terrace') button(actions,'Find the guard',()=>dispatch('records'));
      button(actions,'Join them on foot',()=>{ close(); commands.onFoot(flight.site); });
    } else if (robot === 'noticed' || robot === 'quiet') {
      title.textContent = robot === 'noticed' ? 'They spotted the listener' : 'Only street noise';
      copy.textContent = robot === 'noticed' ? 'They stop talking when they see it linger. Bring it back and try a different approach.' : 'Both speakers need to be within earshot.';
      button(actions,'Recall robot',()=>{ flight.robot=null; flight.elapsed=flightTime+echoTime; choosing=false; render(true); });
      button(actions,'Join them on foot',()=>{ close(); commands.onFoot(flight.site); });
    } else if (robot) {
      title.textContent = robot === 'driving' ? 'Robot on its way' : 'Listening beside them…';
      copy.textContent = site.stops[flight.robot.stop];
      button(actions,'Recall robot',()=>{ flight.robot=null; flight.elapsed=flightTime+echoTime; render(true); });
    } else if (choosing) {
      title.textContent = 'Where should it stop?'; copy.textContent = 'Both spots are in earshot. If they see it linger, they fall quiet.';
      site.stops.forEach((s,i)=>button(actions,s,()=>settle(i)));
      button(actions,'Back',()=>{choosing=false;render(true);});
    } else {
      title.textContent = site.subject;
      copy.textContent = flight.watched ? '' : 'A pulse picked up activity here.';
      if (!flight.watched) button(actions,'Watch',fixContact);
      if (site.area) {
        button(actions,'Send listener',()=>{choosing=true;render(true);});
        button(actions,'Join them on foot',()=>{close();commands.onFoot(flight.site);});
      } else if (flight.watched) {
        button(actions,'Back to the café',()=>dispatch('cafe'));
        button(actions,'Return to cell',close);
      }
    }
  }
  function update(now) {
    if (!modal.open) return;
    const dt = document.hidden || !last ? 0 : Math.min((now-last)/1000, .1);
    last = now;
    const before = flight.robot?.phase;
    // Keep a selected stopping-place choice available while the player reads it.
    if (choosing && !flight.robot) flight.elapsed = flightTime+echoTime;
    tick(flight,dt,data);
    if (before !== 'heard' && flight.robot?.phase === 'heard') commands.report(stations[flight.site].area);
    render();
    if (flight.watched && !flight.robot && !choosing) {
      const site = stations[flight.site];
      const hint = site.looks[Math.cos(facing(flight)) >= 0 ? 0 : 1];
      const line = flight.site === 'records' ? hint+'. He’s on duty at the Civic Records front door.' : hint+'.';
      if (at('drone-copy').textContent !== line) at('drone-copy').textContent = line;
    }
    draw();
    frame = requestAnimationFrame(update);
  }
  function open(site) {
    if (modal.open) return;
    commands.enter(); modal.showModal(); chooseSite();
    if (site) dispatch(site);
    last=0; frame=requestAnimationFrame(update);
  }
  function close() { if (modal.open) modal.close(); }
  modal.addEventListener('close',()=>{cancelAnimationFrame(frame); commands.leave();});
  at('drone-close').onclick=close; at('drone-elsewhere').onclick=chooseSite; contact.onclick=fixContact;
  new ResizeObserver(resize).observe(stage);
  return { open, get active() { return modal.open; } };
}
