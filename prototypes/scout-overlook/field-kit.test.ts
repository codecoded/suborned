import { expect, test } from 'bun:test';
import { execFileSync } from 'node:child_process';
import { newFlight, launch, tick, watch, sendRobot, withinEarshot } from './field-kit.mjs';
import { newStudy, fileTip, canPlaceGuard, guardOnDuty, identified, named, giveLead, restore, SAVE_VERSION } from './study.mjs';

const data=JSON.parse(execFileSync('python3',['-B','-c','import json; from handover import district; print(json.dumps(district()))'],
  {cwd:import.meta.dir,encoding:'utf8'}));
const advance=(s:ReturnType<typeof newFlight>,t:number)=>{for(let i=0;i<Math.round(t*50);i++)tick(s,.02,data);};

test('a delayed return expires locally and reveals public attention only when watched',()=>{
  const f=newFlight();launch(f,'records');
  expect(watch(f)).toBe(false);
  advance(f,1);expect(f.phase).toBe('pulse');expect(sendRobot(f,0)).toBe(false);
  advance(f,1);expect(f.phase).toBe('contact');expect(sendRobot(f,0)).toBe(false);
  advance(f,10);expect(f.phase).toBe('faded');expect(watch(f)).toBe(false);
  launch(f,'records');advance(f,2);expect(watch(f)).toBe(true);advance(f,12);
  expect(f.phase).toBe('contact');
  launch(f,'cafe');expect(f.watched).toBe(false);
});

test('one short robot pass depends on where it stops, and can be interrupted or retried',()=>{
  for(const id of ['cafe','bay']){
    const outcomes=new Set<string>();
    for(const stop of [0,1]){
      const f=newFlight();launch(f,id);advance(f,2);
      expect(withinEarshot(id,stop,data.earshot)).toBe(true);
      expect(withinEarshot(id,stop,2)).toBe(false);
      expect(sendRobot(f,stop)).toBe(true);
      expect(sendRobot(f,1-stop)).toBe(false);
      advance(f,2.8);outcomes.add(f.robot!.phase);
      launch(f,'records');advance(f,3);expect(f.robot).toBeNull();
    }
    expect(outcomes).toEqual(new Set(['heard','noticed']));
  }
});

test('a fragment gives a place to investigate before an identity or a private relationship',()=>{
  const s=newStudy();
  expect(canPlaceGuard(s)).toBe(false);
  expect(data.beats.terrace.tip.lines[0]).toContain('guard at the District Office');
  expect(data.beats.terrace.tip.fact).not.toMatch(/Arthur|Inez|Reilly|Milena|lover|loan/i);
  expect(fileTip(s,'terrace','robot')?.station).toBe('cafe');
  expect(s.places.scout).toBe('gallery');expect(canPlaceGuard(s)).toBe(true);
  expect(named(s,'terrace')).toBe(false);expect(identified(s,'terrace')).toBe(false);expect(giveLead(s,'terrace')).toBe(false);
  fileTip(s,'terrace','robot');expect(s.notes.length).toBe(1);
  s.guardSeen=true;
  const stored=restore(JSON.stringify({...s,version:SAVE_VERSION}),data);
  expect(stored.notes).toEqual(s.notes);expect(stored.guardSeen).toBe(true);
  s.agent='fixer';expect(fileTip(s,'pickup','robot')).toBeNull();
  const legacy=restore(JSON.stringify({version:SAVE_VERSION,notes:[{id:'terrace-distant',area:'terrace',kind:'distant',agent:'scout',station:'gallery'}],guardSeen:true}),data);
  expect(canPlaceGuard(legacy)).toBe(false);expect(legacy.guardSeen).toBe(false);
});

test('knowing the doorway does not put the guard there during his visit',()=>{
  for(const approach of ['help','pressure']){
    const s=newStudy(), start=100_000;
    fileTip(s,'terrace','robot');
    s.outcomes.terrace={approach,called:true,calledAt:start};
    expect(canPlaceGuard(s)).toBe(true);
    expect(guardOnDuty(s,data,start+1000)).toBe(false);
    expect(guardOnDuty(s,data,start+1000*data.guardVisit[approach])).toBe(true);
  }
});
