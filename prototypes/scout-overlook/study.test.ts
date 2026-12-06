import { expect, test } from 'bun:test';
import { evidence, fileNote, giveLead, identified, markRead, named, newStudy, reading, restore } from './study.mjs';
import rules from '../../contracts/rules/rulebook.json';
import plan from '../airmail/game/records/harbour_plan.json';

function run() {
  const reach = Object.fromEntries(
    Object.entries(rules.sight.watch.reach).map(([role, ref]) => [
      role,
      rules.values[ref.slice(2) as keyof typeof rules.values].v,
    ]),
  );
  const sites = Object.fromEntries(plan.sites.map((s) => [s.name, s.at]));
  const picks = {
    gallery: sites['Exchange balcony'],
    concourse: sites['Café overlook'],
    cafe: sites['Café pavement tables'],
    kiosk: { x: -57.5, z: -22, level: 0 },
  };
  const stations = Object.fromEntries(
    Object.entries(picks).map(([id, p]) => [id, { ...p, height: plan.heights[p.level] }]),
  );
  return { s: newStudy(), d: { watch: reach, stations, earshot: rules.values['listen-reach-m'].v, areaEarshot: 27 } };
}

test('the Scout can hear a public lead before watching; the private detail and portrait require street earshot', () => {
  const { s, d } = run();
  s.area = 'table';
  s.mode = 'listen';
  expect(reading(s, d)).toMatchObject({ kind: 'distant', distance: 17 });
  fileNote(s, d);
  fileNote(s, d);
  expect(s.notes).toHaveLength(1);
  expect(s.unread).toHaveLength(1);
  expect(named(s, 'table')).toBe(true);
  expect(identified(s, 'table')).toBe(false);
  expect(giveLead(s, 'table')).toBe(true);
  expect(s.places.scout).toBe('gallery');
  s.places.scout = 'cafe';
  expect(reading(s, d).kind).toBe('close');
  fileNote(s, d);
  expect(identified(s, 'table')).toBe(true);
  expect(evidence(s, 'table').map((n) => n.station)).toEqual(['gallery', 'cafe']);
});

test('roof, height and the balcony edge change what can be established', () => {
  const { s, d } = run();
  s.places.scout = 'concourse';
  s.area = 'press';
  expect(reading(s, d).kind).toBe('watch');
  s.mode = 'listen';
  expect(fileNote(s, d)).toBeNull();
  s.area = 'table';
  expect(reading(s, d).recovery).toBe('gallery');
  s.places.scout = 'gallery';
  s.area = 'press';
  s.mode = 'watch';
  expect(reading(s, d).recovery).toBe('listen');
  s.mode = 'listen';
  expect(fileNote(s, d)?.kind).toBe('distant');
});

test('all four retain their Watch reaches and only the Scout hears words', () => {
  const { s, d } = run();
  s.area = 'table';
  for (const agent of ['scout', 'tech', 'fixer', 'enforcer']) {
    s.agent = agent;
    s.places[agent] = 'gallery';
    s.mode = 'watch';
    expect(Boolean(reading(s, d).kind)).toBe(agent === 'scout' || agent === 'tech');
    s.mode = 'listen';
    expect(Boolean(reading(s, d).kind)).toBe(agent === 'scout');
  }
});

test('a routine alone cannot introduce a named contact; notes and unread status survive re-entry', () => {
  const { s, d } = run();
  s.area = 'table';
  fileNote(s, d);
  expect(giveLead(s, 'table')).toBe(false);
  s.mode = 'listen';
  s.area = 'press';
  fileNote(s, d);
  markRead(s, 'table');
  giveLead(s, 'press');
  const back = restore(JSON.stringify({ ...s, version: 1 }));
  expect(back.notes).toEqual(s.notes);
  expect(back.unread).toEqual(['press-distant']);
  expect(back.assignment).toBe('press');
  expect(restore('damaged').notes).toEqual([]);
});
