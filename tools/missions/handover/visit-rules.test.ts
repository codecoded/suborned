import { expect, test } from 'bun:test';
import { resolve } from 'node:path';
import { root } from '../../rag/config';
import { parseVisits } from './visit-rules';

const source = await Bun.file(resolve(root, 'contracts/missions/handover/arthur.rules')).text();
const { values } = await Bun.file(resolve(root, 'contracts/rules/rulebook.json')).json();

test('the Handover the player receives matches the versioned rules without a database', async () => {
  const shipped = await Bun.file(resolve(root, 'prototypes/airmail/game/records/handover_visits.json')).json();
  const rules = parseVisits(source, values);
  expect(Object.fromEntries(rules.map(({ method, ...terms }) => [method, terms]))).toEqual(shipped);
});

test('a designer can change just the pressured visit and preview it in seconds', () => {
  const edited = source.replace('v:summon-pressed-stay-s', '8.5s').replace('close wicket', 'keep meeting').replaceAll('\n', '\r\n');
  const rules = parseVisits(edited, values);
  expect(rules.slice(0, 2)).toEqual(parseVisits(source, values).slice(0, 2));
  expect(rules[2]).toEqual({ method: 'pressure', relationship: 'lover', stay_seconds: 8.5, on_return: 'admit' });
});

test('mistyped rules identify the offending line before anything is published', () => {
  for (const change of ['unknown', '0s', '-5s', 'v:absent', 'v:millimetres']) {
    expect(() => parseVisits(source.replace('v:summon-pressed-stay-s', change),
      { ...values, millimetres: { v: 5, unit: 'mm' } })).toThrow(/arthur\.rules:5: expected positive seconds/);
  }
  expect(() => parseVisits(source.replace('via lover', 'via friend'), values)).toThrow(/:3: unknown relationship/);
  expect(() => parseVisits(source.replace('help ', 'lend '), values)).toThrow(/:3: unknown approach/);
  expect(() => parseVisits(source.replace('close wicket', 'leave early'), values)).toThrow(/:5: expected/);
  expect(() => parseVisits(source + '\npay via lover for 1s -> close wicket', values)).toThrow(/duplicate approach pay/);
  expect(() => parseVisits(source.split('\n').filter(line => !line.startsWith('pressure')).join('\n'), values)).toThrow(/missing approach pressure/);
});
