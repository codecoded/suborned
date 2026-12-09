import { readFile } from 'node:fs/promises';
import { setTimeout as delay } from 'node:timers/promises';
import { createHash } from 'node:crypto';
import { sql, literal } from '../rag/database';

const db = 'harbour_play';
const packed = 'prototypes/airmail/game/records/resident_lives.json';
const sha = (s: string) => createHash('sha256').update(s).digest('hex');
const schema = `
 DEFINE TABLE IF NOT EXISTS campaign SCHEMALESS;
 DEFINE TABLE IF NOT EXISTS resident SCHEMALESS;
 DEFINE TABLE IF NOT EXISTS address SCHEMALESS;
 DEFINE TABLE IF NOT EXISTS visited TYPE RELATION IN resident OUT address ENFORCED SCHEMALESS;
 DEFINE INDEX IF NOT EXISTS by_campaign ON visited FIELDS campaign,serial;
`;
type Event = [number, number, string, string, string, string?];
let ready = false;
export async function recordVisits(path: string, known?: Set<string>) {
  const inSave = new Set<string>();
  const save = JSON.parse(await readFile(path, 'utf8')),
    lives = save.residents;
  const atlas = await Bun.file(packed).json();
  if (!lives || lives.graph !== atlas.graph || !/^[0-9a-f]{24,40}$/.test(lives.run))
    throw Error('Save has no matching Harbour resident history');
  const people = new Map<string, string>(atlas.people.map((p: { id: string; name: string }) => [p.id, p.name]));
  const counts = { events: 0, residents: 0, run: lives.run };
  const writes: string[] = [];
  const person = (id: string) => `type::record("resident",${literal([atlas.graph, id])})`;
  const address = (id: string) => `type::record("address",${literal([atlas.graph, id])})`;
  const campaign = `type::record("campaign",${literal(lives.run)})`;
  const places = new Set<string>(),
    seen = new Set<string>();
  const observations: string[] = [];
  for (const [id, events] of Object.entries(lives.history ?? {}) as [string, Event[]][]) {
    if (!people.has(id) || !Array.isArray(events)) throw Error('Invalid resident history');
    for (const [serial, minute, what, place, site, other = ''] of events) {
      if (
        !Number.isSafeInteger(serial) ||
        serial < 1 ||
        !Number.isSafeInteger(minute) ||
        minute < 0 ||
        !Object.hasOwn(atlas.places, place) ||
        !['arrived', 'met', 'interrupted', 'resumed'].includes(what) ||
        typeof site !== 'string' ||
        site.length > 100 ||
        (other && !people.has(other))
      )
        throw Error('Invalid event for ' + id);
      const key = sha(JSON.stringify([lives.run, id, serial, minute, what, place, site, other]));
      inSave.add(key);
      if (known?.has(key)) continue;
      seen.add(id);
      places.add(place);
      if (other) seen.add(other);
      // Bind every endpoint first. Deterministic record IDs make re-import and concurrent watches idempotent.
      observations.push(`LET $edge=type::record("visited",${literal(key)});
        IF !record::exists($edge) { RELATE (${person(id)})->$edge->(${address(place)}) SET
        campaign=${campaign},serial=${serial},minute=${minute},action=${literal(what)},site=${literal(site)}, companion=${other ? person(other) : 'NONE'}; };`);
      counts.events++;
    }
  }
  for (const p of seen)
    writes.push(`UPSERT ${person(p)} SET name=${literal(people.get(p))}, source=${literal(p)};`);
  for (const a of places)
    writes.push(`UPSERT ${address(a)} SET name=${literal(atlas.places[a])}, source=${literal(a)};`);
  counts.residents = seen.size;
  if (!ready) {
    await sql('USE NS suborned; DEFINE DATABASE IF NOT EXISTS harbour_play;', false);
    await sql(schema, db);
    ready = true;
  }
  // Commit a whole snapshot or none. The source people database remains immutable.
  await sql(
    `BEGIN TRANSACTION; UPSERT ${campaign} SET graph=${literal(atlas.graph)};\n${writes.join('\n')}\n${observations.join('\n')}\nCOMMIT TRANSACTION;`,
    db,
  );
  if (known) {
    known.clear();
    for (const key of inSave) known.add(key);
  }
  return counts;
}
export async function traceResident(run: string, id: string) {
  const [events] = await sql(
    `SELECT minute,action,site,out.name AS address,companion.name AS companion,serial
    FROM visited WHERE campaign=type::record("campaign",${literal(run)}) AND in.source=${literal(id)} ORDER BY serial;`,
    db,
  );
  return events;
}
export async function watchSave(path: string) {
  let prev = '';
  const known = new Set<string>();
  for (;;) {
    try {
      const digest = sha(await readFile(path, 'utf8'));
      if (digest !== prev) {
        console.log(await recordVisits(path, known));
        prev = digest;
      }
    } catch (e) {
      console.error(e instanceof Error ? e.message : e);
    }
    await delay(3500);
  }
}
