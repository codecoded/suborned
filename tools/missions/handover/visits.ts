// Publish Harbour's authored visit rules for the offline Godot player.
import { resolve } from 'node:path';
import { rename, rm } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import { z } from 'zod';
import { root } from '../../rag/config';
import { sql } from '../../rag/database';
import { approaches, explainVisit, parseVisits, visit, type Visit } from './visit-rules';

const database = 'harbour_story';
const output = resolve(root, 'prototypes/airmail/game/records/handover_visits.json');
const source = resolve(root, 'contracts/missions/handover/arthur.rules');
const args = process.argv.slice(2);
if (args.length > 1 || (args.length && !['--explain', '--seed', '--apply', '--check'].includes(args[0]!))) {
  throw new Error('Choose --explain, --seed, --apply, --check or no option to export live rules.');
}
const [mode] = args;
const { values } = await Bun.file(resolve(root, 'contracts/rules/rulebook.json')).json();
const authored = parseVisits(await Bun.file(source).text(), values);

async function writeRules(rules: Visit[], replace: boolean) {
  await sql('DEFINE NAMESPACE IF NOT EXISTS suborned; USE NS suborned; DEFINE DATABASE IF NOT EXISTS harbour_story;', false);
  const changes = rules.map(({ method, ...terms }) => {
    const id = 'handover_visit:' + method;
    if (replace) return `UPSERT ${id} CONTENT ${JSON.stringify(terms)};`;
    return `INSERT IGNORE INTO handover_visit { id: ${id}, relationship: ${JSON.stringify(terms.relationship)}, stay_seconds: ${terms.stay_seconds}, on_return: ${JSON.stringify(terms.on_return)} };`;
  });
  await sql(`
    BEGIN TRANSACTION;
    DEFINE TABLE IF NOT EXISTS handover_visit SCHEMAFULL;
    DEFINE FIELD IF NOT EXISTS relationship ON handover_visit TYPE string;
    DEFINE FIELD IF NOT EXISTS stay_seconds ON handover_visit TYPE number ASSERT $value > 0;
    DEFINE FIELD IF NOT EXISTS on_return ON handover_visit TYPE "admit" | "withdraw";
    ${changes.join('\n')}
    COMMIT TRANSACTION;`, database);
}

if (mode === '--explain') {
  for (const rule of authored) console.log(explainVisit(rule));
  process.exit(0);
}
if (mode === '--apply' || mode === '--seed') await writeRules(authored, mode === '--apply');
const [rows] = await sql('SELECT record::id(id) AS method, relationship, stay_seconds, on_return FROM handover_visit ORDER BY method;', database);
const visits = z.array(visit).parse(rows);
if (visits.length !== approaches.length || new Set(visits.map(row => row.method)).size !== visits.length) {
  throw new Error('Harbour needs one published visit per approach. Use --seed to add missing defaults.');
}
const rules = Object.fromEntries(visits.map(({ method: name, ...terms }) => [name, terms]));
const contents = JSON.stringify(rules, null, 2) + '\n';
if ((mode === '--check' || mode === '--apply') && JSON.stringify(authored) !== JSON.stringify(visits)) {
  throw new Error('arthur.rules and harbour_story differ. Review the edited approach before publishing.');
}
const snapshot = Bun.file(output);
const current = await snapshot.exists() ? await snapshot.text() : '';
if (mode === '--check') {
  if (current !== contents) throw new Error('The Godot visit rules differ from harbour_story.');
} else if (current !== contents) {
  const temp = output + '.' + randomUUID() + '.tmp';
  try {
    await Bun.write(temp, contents);
    await rename(temp, output);
  } finally {
    await rm(temp, { force: true });
  }
}
console.log('Harbour visit rules match ' + database + ' (' + visits.length + ' approaches).');
