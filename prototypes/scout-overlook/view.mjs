import {operatives,lookouts,areas,newStudy,reading,fileNote,fileTip,canPlaceGuard,guardOnDuty,named,markRead,giveLead,restore,beat,approaches,actOnLead,outcome} from './study.mjs';
import {available,routeLabel,pulseReturns,guideStep} from './opportunities.mjs';
import {drawBook} from './journal.mjs';
import {fieldDisplay} from './field-display.mjs';
import data from './district.json' with {type:'json'};

const by=id=>document.getElementById(id);
const key='suborned.scout.handover.v2';
let raw;
try {raw=localStorage.getItem(key) ?? localStorage.getItem('suborned.scout.field-glass.v1');} catch {}
let state=restore(raw,data),selected=null,run=null,note=null,timer=0,speaking=false,opened=null,pan=null,drag=null;
const book=by('book'),art=by('art'),pins=by('marks'),signal=by('signal');
const here=()=>state.places[state.agent];
const places=Object.keys(lookouts);
let returns=[];
function button(parent,caption,fn,cls=''){
  const b=document.createElement('button'); b.type='button';b.textContent=caption;b.className=cls;b.onclick=fn;parent.append(b);return b;
}
function persist(){
  const {notes, unread, assignment, tutorial, outcomes, guardSeen}=state;
  try {localStorage.setItem(key,JSON.stringify({version:2,notes,unread,assignment,tutorial,outcomes,guardSeen}));}catch{}
}
function clearSignal(){
  clearTimeout(timer);if(run&&speaking) window.speechSynthesis?.cancel();
  selected=null;run=null;note=null;
}
function choose(spot){
  clearSignal();
  if (state.agent==='fixer' && spot.area && state.assignment===spot.area) return openLead(spot.area);
  selected=spot;state.area=spot.area??null;render();
}
function go(place){
  clearSignal();returns=[];pan=null;state.places[state.agent]=place;state.area=null;
  if(state.agent==='fixer' && state.assignment && place===areas[state.assignment].near) return openLead(state.assignment);
  render();
}
function selectAgent(id){
  clearSignal();returns=[];pan=null;state.agent=id;state.area=null;render();
}
function nextPlace(dir){go(places[(places.indexOf(here())+dir+places.length)%places.length]);}
function begin(){
  if(!selected?.mode)return;
  state.mode=selected.mode;state.area=selected.area;
  const decision=reading(state,data);
  if(!decision.kind)return;
  run={kind:decision.kind,index:0};playLine();
}
function finish(){
  if(!run)return;
  clearTimeout(timer);if(speaking)window.speechSynthesis?.cancel();run=null;
  note=fileNote(state,data);persist();render();
}
function playLine(){
  if(!run)return;
  const lines=beat(data,selected.area,run.kind).lines;
  if(run.index===lines.length){finish();return;}
  render();
  if(speaking && selected.mode==='listen' && window.speechSynthesis){
    const utterance=new SpeechSynthesisUtterance(lines[run.index].replace(/[“”]/g,''));utterance.lang='en';window.speechSynthesis.speak(utterance);
  }
  timer=setTimeout(()=>{if(run){run.index++;playLine();}},speaking?4100:2550);
}
function relay(id){
  if(!giveLead(state,id))return;
  persist();if(book.open)book.close();selectAgent('fixer');
  openLead(id);
}
function openLead(id){
  selected={id:'handoff',area:id,label:'Lead from Scout',at:lookouts[here()].pins[id]??[.5,.63],remote:!lookouts[here()].pins[id]};
  state.area=id;render();
}
function openBook(id=null){
  clearSignal();opened=id;
  if(id){
    if(id==='guard')state.unread=state.unread.filter(n=>n!=='terrace-tip');
    else markRead(state,id);
    persist();
  }
  render();
  drawBook(by('entries'),state,data,id,{back:()=>openBook(),read:openBook,relay,street:()=>book.close(),guard:()=>drone.open('records')});
  if(!book.open)book.showModal();
}
function makeCrew(){
  operatives.forEach((op,index)=>{
    const b=button(by('crew'),'',()=>selectAgent(op.id),'crew-btn');b.id='face-'+op.id;
    b.setAttribute('aria-label','Select '+op.label);b.title=op.label+' ['+(index+1)+']';
    const face=document.createElement('span');face.className='face';face.style.backgroundImage='url(assets/'+op.id+'.webp)';b.append(face);
    const digit=document.createElement('span');digit.className='key';digit.textContent=index+1;b.append(digit);
  });
}
function drawSignal(){
  const a=by('actions');a.replaceChildren();signal.hidden=!selected;
  if(!selected)return;
  by('subject').textContent=selected.label;const copy=by('copy');
  if(selected.to){
    copy.textContent=lookouts[selected.to].site;button(a,selected.action || routeLabel(selected),()=>go(selected.to));return;
  }
  if(selected.id==='handoff'){
    const id=selected.area, area=areas[id], result=outcome(state,id,data);
    const choices=approaches(state,id,data);
    const option=choices.find(o=>o.id===selected.preview);
    if(option){
      by('subject').textContent=option.label;copy.textContent=option.preview;
      const commit=button(a,'Confirm',()=>{
        actOnLead(state,id,option.id,data);selected.preview=null;persist();render();
      });
      commit.dataset.approach=option.id;
      button(a,'Back',()=>{selected.preview=null;render();});return;
    }
    if(result){by('subject').textContent=result.title;copy.textContent=result.text;}
    else if(here()!==area.near)copy.textContent='The Fixer can meet this contact at '+area.title+'.';
    else if(!choices.length)copy.textContent='The Scout can hear the rest at street level.';
    else {by('subject').textContent=data.cast[area.primary];copy.textContent='Choose how the Fixer approaches.';}
    if(here()!==area.near)button(a,'Go to '+area.title,()=>go(area.near));
    for(const choice of choices){
      const preview=button(a,choice.label,()=>{selected.preview=choice.id;render();});
      preview.dataset.preview=choice.id;
    }
    if(here()===area.near && !choices.length && !result)button(a,'Go with Scout',()=>{selectAgent('scout');go(area.near);});
    button(a,'Contact details',()=>openBook(selected.area));return;
  }
  if(run){
    copy.textContent=beat(data,selected.area,run.kind).lines[run.index];
    button(a,'Finish now',finish);return;
  }
  if(note){
    const learned=beat(data,selected.area,note.kind);
    by('subject').textContent=learned.title;copy.textContent=learned.fact;
    if(selected.area==='terrace' && canPlaceGuard(state))button(a,'Find the guard',()=>drone.open('records'));
    if(named(state,selected.area)&&state.assignment!==selected.area)button(a,'Pass to Fixer',()=>relay(selected.area));
    else if(state.assignment===selected.area)button(a,'Return to Fixer',()=>relay(selected.area));
    button(a,'Journal',()=>openBook(selected.area));return;
  }
  copy.textContent=selected.prompt;
  button(a,selected.action,begin);
}
function drawPins(){
  const spots=available(state,data);
  // Keep mounted buttons while the player hovers, tabs or reads. A rebuild would lose focus.
  const signature=here()+'|'+spots.map(v=>v.id).join(',');
  if(pins.dataset.signature!==signature){
    pins.replaceChildren();pins.dataset.signature=signature;
    for(const spot of spots){
      const b=button(pins,'',()=>choose(spot),'mark'+(spot.to?' travel':''));
      b.dataset.spot=spot.id;b.dataset.x=spot.at[0];b.dataset.y=spot.at[1];
      b.setAttribute('aria-label',spot.label);b.setAttribute('aria-controls','signal');
      const dot=document.createElement('span');dot.className='dot';b.append(dot);
      const title=document.createElement('strong');title.textContent=spot.label;b.append(title);
      b.addEventListener('focus',()=>{if(b.matches(':focus-visible')){panTo(spot.at[0]);placePins();}});
    }
  }
  for(const b of pins.children){
    b.setAttribute('aria-expanded',String(selected?.id===b.dataset.spot));
    b.classList.toggle('heard',returns.includes(b.dataset.spot));
  }
}
function bounds(){
  const w=by('street').clientWidth,h=by('street').clientHeight,scale=Math.max(w/1440,h/810);
  return {w,h,imageWidth:1440*scale,imageHeight:810*scale};
}
function panTo(u){
  const {w,imageWidth}=bounds();if(imageWidth<=w+.1)return;
  pan=Math.max(0,Math.min(1,(u*imageWidth-w*.5)/(imageWidth-w)));
}
function placePins(){
  const {w,h,imageWidth,imageHeight}=bounds();
  const home=lookouts[here()].pins[Object.keys(lookouts[here()].pins)[0]];
  if(pan===null&&w/h<1)panTo(home[0]);
  const left=(w-imageWidth)*(pan??.5),top=(h-imageHeight)*.5;
  by('plate').style.objectPosition=((pan??.5)*100)+'% 50%';
  for(const b of pins.children){
    const x=left+Number(b.dataset.x)*imageWidth,y=top+Number(b.dataset.y)*imageHeight;
    b.style.left=x+'px';b.style.top=y+'px';
    // Leave offscreen points keyboard reachable. Focus pans the photograph to them.
    b.style.visibility=y<23||y>h-23?'hidden':'';
    b.style.pointerEvents=x<14||x>w-14?'none':'';
  }
  if(!selected||signal.hidden)return;
  const x=left+selected.at[0]*imageWidth,y=top+selected.at[1]*imageHeight,sw=signal.offsetWidth,sh=signal.offsetHeight;
  const clamp=(n,lo,hi)=>Math.max(lo,Math.min(n,hi));
  let sx=clamp(x-sw/2,10,w-sw-10), sy;
  if(x+27+sw<w-10){sx=x+27;sy=clamp(y-8,57,h-sh-70);}
  else if(x-27-sw>=10){sx=x-27-sw;sy=clamp(y-8,57,h-sh-70);}
  else if(y+27+sh<h-70)sy=y+27;
  else sy=clamp(y-27-sh,56,h-sh-65);
  signal.style.left=sx+'px';signal.style.top=sy+'px';
}
function render(){
  const site=lookouts[here()];by('plate').src='plates/'+here()+'.webp';by('plate').alt='Harbour from '+site.site;
  by('station').textContent=site.site;
  operatives.forEach(op=>{const b=by('face-'+op.id);b.classList.toggle('active',op.id===state.agent);b.setAttribute('aria-pressed',String(op.id===state.agent));});
  const count=by('new-count');count.hidden=!state.unread.length;count.textContent='NEW '+state.unread.length;
  by('journal-toggle').setAttribute('aria-label',state.unread.length?'Journal, '+state.unread.length+' new notes':'Journal');
  const area=Object.keys(site.pins)[0], hint=guideStep(state,area);
  by('premise').textContent=data.objective;
  by('premise').hidden=state.notes.length>0 || state.tutorial==='skipped' || Boolean(selected);
  by('pulse').hidden=state.agent!=='scout';by('send-drone').hidden=state.agent!=='scout';by('lesson').hidden=!hint;
  document.querySelector('.survey-tools').hidden=Boolean(selected);
  by('lesson-line').textContent=hint;
  drawPins();drawSignal();placePins();
}
const street=by('street');
street.addEventListener('pointerdown',e=>{
  if(e.target.closest('button')||e.button!==0)return;
  drag={x:e.clientX,offset:pan??.5};street.setPointerCapture(e.pointerId);clearSignal();render();
});
street.addEventListener('pointermove',e=>{
  if(!drag)return;
  const {w,imageWidth}=bounds();if(imageWidth-w<2)return;
  pan=Math.max(0,Math.min(1,drag.offset-(e.clientX-drag.x)/(imageWidth-w)));placePins();
});
street.addEventListener('lostpointercapture',()=>{drag=null;});
function pulse(){
  if(state.agent!=='scout')return;
  clearSignal();returns=pulseReturns(state,data);
  if(state.tutorial==='new')state.tutorial='surveyed';
  persist();render();
  const wave=by('wave');wave.classList.remove('sweep');void wave.offsetWidth;wave.classList.add('sweep');
}
by('pulse').onclick=pulse;
by('skip-lesson').onclick=()=>{state.tutorial='skipped';persist();render();};
makeCrew();by('prev').onclick=()=>nextPlace(-1);by('next').onclick=()=>nextPlace(1);
by('dismiss').onclick=()=>{const id=selected?.id;clearSignal();render();if(id)pins.querySelector('[data-spot="'+id+'"]')?.focus({preventScroll:true});};
by('journal-toggle').onclick=()=>openBook();by('close-book').onclick=()=>book.close();
book.addEventListener('cancel',e=>{if(opened){e.preventDefault();openBook();}});
by('reset').onclick=()=>{clearSignal();state=newStudy();returns=[];pan=null;opened=null;persist();book.close();render();};
by('voice').hidden=!window.speechSynthesis;
by('voice').onclick=()=>{speaking=!speaking;by('voice').textContent=speaking?'Voice on':'Voice off';by('voice').setAttribute('aria-pressed',String(speaking));if(!speaking)window.speechSynthesis?.cancel();};
by('review-plate').hidden=!data.paintover;
by('review-plate').onclick=()=>{art.querySelector('img').src='assets/concept.webp';art.showModal();};
by('close-art').onclick=()=>art.close();
const drone=fieldDisplay(data,{
  enter:()=>{if(book.open)book.close();selectAgent('scout');},
  leave:render,
  onFoot:go,
  report:area=>{fileTip(state,area,'robot');persist();},
  onPost:()=>guardOnDuty(state,data),
  seeGuard:()=>{if(canPlaceGuard(state)){state.guardSeen=true;persist();}},
});
by('send-drone').onclick=()=>drone.open();
window.addEventListener('keydown',e=>{
 if(e.repeat||e.altKey||e.ctrlKey||e.metaKey||art.open||drone.active)return;
 const k=e.key.toLowerCase();
 if(k==='j'){e.preventDefault();book.open?book.close():openBook();return;}
 if(book.open)return;
 if(/^[1-4]$/.test(k))selectAgent(operatives[Number(k)-1].id);
 else if(k==='q'||k==='e')nextPlace(k==='q'?-1:1);
 else if(k==='r')pulse();
 else if(k==='escape'){clearSignal();render();}
});
new ResizeObserver(placePins).observe(street);document.fonts.ready.then(placePins);
render();if(location.hash==='#journal')openBook();else if(location.hash==='#drone')drone.open();
