import { beforeAll, expect, test } from 'bun:test';
import { execFileSync } from 'node:child_process';
import {
  SAVE_VERSION, actOnLead, approaches, beat, connection, evidence, fileNote, giveLead, identified,
  markRead, named, newStudy, outcome, reading, restore,
} from './study.mjs';
import { available, guideStep, pulseReturns } from './opportunities.mjs';
import book from '../../contracts/rules/rulebook.json';
import brief from '../../contracts/missions/handover/brief.json';
import dialogue from '../../contracts/missions/handover/text.json';
import people from '../../sim/data/handover.people.json';
import site from '../../sim/data/handover.site.json';

let data: ReturnType<typeof JSON.parse>;

beforeAll(() => {
  // Exercise the same small adapter as a publish. It requires only Python's standard library.
  data = JSON.parse(execFileSync('python3', ['-B', '-c', 'import json; from handover import district; print(json.dumps(district()))'],
    { cwd: import.meta.dir, encoding: 'utf8' }));
});

function learn(s: ReturnType<typeof newStudy>, area: string, station: string, mode: string) {
  s.agent = 'scout';
  s.places.scout = station;
  s.area = area;
  s.mode = mode;
  return fileNote(s, data);
}

function fixerAt(s: ReturnType<typeof newStudy>, area: string, station: string) {
  expect(giveLead(s, area)).toBe(true);
  s.agent = 'fixer';
  s.places.fixer = station;
}

test('the brief, people, their ties and heard dialogue come from the Unity Handover', () => {
  expect(data.objective).toBe(brief.variants[brief.pick as keyof typeof brief.variants].short);
  expect(data.cast.councillor).toBe('Uros Popovic');
  const castByRole = site.cast;
  const record = (role: 'waitress' | 'guard' | 'driver' | 'councillor') =>
    people.people.find(p => p.id === castByRole[role].id)!;
  expect(record('waitress').ties).toContainEqual(['lover', record('guard').id]);
  expect(record('guard').ties).toContainEqual(['regular', record('waitress').id]);
  expect(record('driver').ties).toContainEqual(['workmate', record('councillor').id]);
  expect(data.cast.milena).toBe('Milena Rask');
  const canon = dialogue.scenes.conversations.items.find(scene => scene.id === 'listen-inez')!.beats;
  for (const quote of data.beats.terrace.close.lines)
    expect(canon.some(b => quote.endsWith('“' + b.line + '”'))).toBe(true);
  expect(data.beats.terrace.close.lines.join(' ')).toContain('told me his name yourself');
  expect(data.beats.terrace.close.fact).toContain('he loses his post');
});

test('an acoustic return buys no identity, approach, or private file; optional travel preserves position', () => {
  const s = newStudy();
  expect(available(s, data).map(c => c.id)).toEqual(['rounds', 'conversation', 'lift']);
  const before = JSON.stringify(s);
  expect(pulseReturns(s, data)).toEqual(['conversation']);
  expect(JSON.stringify(s)).toBe(before);
  expect(learn(s, 'terrace', 'gallery', 'listen')?.kind).toBe('distant');
  expect(named(s, 'terrace')).toBe(true);
  expect(identified(s, 'terrace')).toBe(false);
  expect(connection(s, 'terrace', data)).toBe('');
  expect(beat(data, 'terrace', 'distant').lines.join(' ')).not.toMatch(/Arthur|loan|lover/);
  fixerAt(s, 'terrace', 'cafe');
  expect(approaches(s, 'terrace', data)).toEqual([]);
  expect(s.places.scout).toBe('gallery');
  expect(s.unread).toEqual(['terrace-distant','terrace-tip']);
});

test('the street offers both capstone leads without a pulse or a compulsory first Watch', () => {
  const s = newStudy();
  expect(learn(s, 'pickup', 'bay', 'listen')?.kind).toBe('close');
  expect(evidence(s, 'terrace')).toHaveLength(0);
  expect(connection(s, 'pickup', data)).toContain('Uros Popovic');
  fixerAt(s, 'pickup', 'cafe');
  expect(approaches(s, 'pickup', data)).toEqual([]);
  expect(actOnLead(s, 'pickup', 'help', data)).toBeNull();
  s.places.fixer = 'bay';
  expect(approaches(s, 'pickup', data).map(a => a.id)).toEqual(['help']);
  const result = actOnLead(s, 'pickup', 'help', data);
  expect(s.tutorial).toBe('done');
  expect(result?.text).toContain('service bay');
  expect(result?.text).toContain("Don't tell me who 'we' are");
  expect(actOnLead(s, 'pickup', 'help', data)).toBeNull();
  expect(learn(s, 'terrace', 'cafe', 'listen')?.kind).toBe('close');
  expect(outcome(s, 'pickup', data)).toEqual(result);
});

test('the person the player protects or betrays changes the actual call', () => {
  for (const choice of ['help', 'pressure']) {
    const s = newStudy();
    learn(s, 'terrace', 'cafe', 'listen');
    expect(connection(s, 'terrace', data)).toContain('Arthur Reilly');
    fixerAt(s, 'terrace', 'cafe');
    expect(approaches(s, 'terrace', data).map(a => a.id)).toEqual(['help', 'pressure']);
    expect(actOnLead(s, 'terrace', 'call', data)).toBeNull();
    expect(actOnLead(s, 'terrace', choice, data)).toBeTruthy();
    s.places.fixer = 'bay'; // A phone call can be made later from another station.
    expect(approaches(s, 'terrace', data).map(a => a.id)).toEqual(['call']);
    const call = actOnLead(s, 'terrace', 'call', data);
    const stay = choice === 'help' ? book.values['lover-stay-s'].v : book.values['summon-pressed-stay-s'].v;
    expect(call?.text).toContain(stay + ' seconds');
    expect(call?.text).toContain(choice === 'help' ? 'warn the cell' : 'runs back');
    expect(approaches(s, 'terrace', data)).toEqual([]);
    expect(actOnLead(s, 'terrace', choice, data)).toBeNull();
    const back = restore(JSON.stringify({ ...s, version: SAVE_VERSION }), data);
    expect(outcome(back, 'terrace', data)).toEqual(call);
  }
});

test('height and the four Watch reaches matter; only the Scout overhears private information', () => {
  const s = newStudy();
  s.area = 'terrace';
  for (const op of ['scout', 'fixer', 'tech', 'enforcer']) {
    s.agent = op;
    s.places[op] = 'gallery';
    s.mode = 'watch';
    expect(Boolean(reading(s, data).kind)).toBe(op === 'scout' || op === 'tech');
    s.mode = 'listen';
    expect(Boolean(reading(s, data).kind)).toBe(op === 'scout');
  }
  s.agent = 'scout';
  s.area = 'pickup';
  expect(reading(s, data).kind).toBeUndefined();
  expect(reading(s, data).recovery).toBe('bay');
  expect(learn(s, 'terrace', 'bay', 'watch')).toBeNull();
});

test('optional onboarding points from a public lead down to the quiet exchange and retires', () => {
  const s = newStudy();
  learn(s, 'terrace', 'gallery', 'watch');
  expect(guideStep(s, 'terrace')).toContain('voices');
  learn(s, 'terrace', 'gallery', 'listen');
  expect(guideStep(s, 'terrace')).toContain('lift');
  learn(s, 'terrace', 'cafe', 'listen');
  learn(s, 'terrace', 'cafe', 'listen');
  expect(s.notes).toHaveLength(4);
  expect(s.tutorial).toBe('done');
  expect(guideStep(s, 'terrace')).toBe('');
  const skipped = newStudy();
  skipped.tutorial = 'skipped';
  learn(skipped, 'pickup', 'bay', 'watch');
  learn(skipped, 'pickup', 'bay', 'listen');
  expect(skipped.tutorial).toBe('skipped');
  expect(giveLead(skipped, 'pickup')).toBe(true);
});

test('reopening restores only current, physically possible observations and earned outcomes', () => {
  const s = newStudy();
  learn(s, 'terrace', 'gallery', 'watch');
  learn(s, 'pickup', 'bay', 'listen');
  markRead(s, 'terrace');
  fixerAt(s, 'pickup', 'bay');
  actOnLead(s, 'pickup', 'help', data);
  const stored = { ...s, version: SAVE_VERSION };
  const back = restore(JSON.stringify(stored), data);
  expect(back.notes).toEqual(s.notes);
  expect(back.unread).toEqual(['pickup-close']);
  expect(back.assignment).toBe('pickup');
  expect(outcome(back, 'pickup', data)?.title).toContain('east yard');
  const old = restore(JSON.stringify({ ...stored, version: 1, tutorial: 'skipped' }), data);
  expect(old.tutorial).toBe('skipped');
  expect(old.notes).toEqual([]);
  expect(old.outcomes).toEqual({});
  const invalid = restore(JSON.stringify({ ...stored, notes: [{ area: 'pickup', kind: 'close', station: 'gallery', agent: 'tech', id: 'pickup-close' }, { area: 'terrace', kind: 'watch', station: 'gallery', agent: 'enforcer', id: 'terrace-watch' }] }), data);
  expect(invalid.notes).toEqual([]);
  expect(invalid.assignment).toBeNull();
  expect(invalid.outcomes).toEqual({});
  expect(restore('damaged', data).notes).toEqual([]);
});
