// Read the published district graph. The player ships this compact edition so a laptop
// can run the whole day offline. Campaign observations live in their own database.
import { readFile, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { sql, literal } from '../rag/database';
import { residentAtlas } from './resident-atlas';
import { recordVisits, traceResident, watchSave } from './resident-visits';

const dir = 'prototypes/airmail/game/records';
const edition = `${dir}/resident_lives.json`;
type RawPerson = { id: string; name: string; job: string; temper: string; need: string };
type Resident = RawPerson & { home: string; work: string; stops: [number, number, string, string][] };
type Address = { id: string; name: string; kind: string };
type Tie = { a: string; b: string; kind: string; mutual: boolean; secret: boolean };
async function bake(check: boolean) {
  const { graph } = await Bun.file('sim/Suborned.Sim/District/harbour.json').json();
  const db = 'p_' + graph.slice(0, 16);
  const [header, people, homes, jobs, places, stops, ties] = (await sql(
    `
    SELECT VALUE people_hash FROM graph;
    SELECT record::id(id) AS id,name,position AS job,record::id(temperament) AS temper,record::id(need) AS need FROM person ORDER BY id;
    SELECT record::id(in) AS who,record::id(out) AS place FROM lives_at;
    SELECT record::id(in) AS who,record::id(place) AS place FROM works_at;
    SELECT record::id(id) AS id,name,kind FROM place ORDER BY id;
    SELECT record::id(in) AS who,record::id(out) AS place,seq,from_min,to_min,doing FROM stops_at ORDER BY who,seq;
    SELECT record::id(in) AS a,record::id(out) AS b,record::id(kind) AS kind,mutual,secret ?? false AS secret FROM tie ORDER BY a,b,kind;`,
    db,
  )) as [
    string[],
    RawPerson[],
    { who: string; place: string }[],
    { who: string; place: string }[],
    Address[],
    { who: string; place: string; seq: number; from_min: number; to_min: number; doing: string }[],
    Tie[],
  ];
  if (header[0] !== graph || !people.length)
    throw Error('District graph missing. Run bun run district:bake first.');
  const roster: Record<string, Resident> = Object.fromEntries(
    people.map((p) => [p.id, { ...p, home: '', work: '', stops: [] }]),
  );
  for (const edge of homes) roster[edge.who]!.home = edge.place;
  for (const edge of jobs) roster[edge.who]!.work = edge.place;
  for (const s of stops) roster[s.who]!.stops.push([s.from_min, s.to_min, s.doing, s.place]);
  const used = new Set<string>();
  for (const p of Object.values(roster)) {
    if (!p.home || !p.stops.length) throw Error('Missing home or day for ' + p.id);
    used.add(p.home);
    if (p.work) used.add(p.work);
    for (const s of p.stops) used.add(s[3]);
  }
  const addresses = Object.fromEntries(places.filter((p) => used.has(p.id)).map((p) => [p.id, p.name]));
  if (Object.keys(addresses).length !== used.size) throw Error('A resident stops at an unknown address');
  const bytes =
    JSON.stringify({
      graph,
      places: addresses,
      people: Object.values(roster),
      ties: ties.map((t) => [t.a, t.b, t.kind, t.mutual, t.secret]),
    }) + '\n';
  if (check) {
    if ((await readFile(edition, 'utf8')) !== bytes)
      throw Error('Resident edition differs from the published graph');
  } else await writeFile(edition, bytes);
  console.log(
    `${people.length} residents · ${stops.length} timed stops · ${ties.length} relationships · ${used.size} addresses · ${db}`,
  );
}
const [cmd = 'bake', a, b] = process.argv.slice(2);
if (cmd === 'bake' || cmd === '--check') await bake(cmd === '--check');
else if (cmd === 'map' && a) await residentAtlas(a, b);
else if (cmd === 'track' && a) console.log(await recordVisits(resolve(a)));
else if (cmd === 'watch' && a) await watchSave(resolve(a));
else if (cmd === 'trace' && a && b) console.table(await traceResident(a, b));
else if (cmd === 'day' && a) {
  const data = await Bun.file(edition).json(),
    id = a.toLowerCase();
  const p = data.people.find((p: RawPerson) => p.id === a || p.name.toLowerCase() === id);
  if (!p) throw Error('Unknown resident ' + a);
  const db = 'p_' + data.graph.slice(0, 16);
  const [day, neighbours] = await sql(
    `LET $person=type::record("person",${literal(p.id)});
    SELECT from_min,to_min,doing,out.name AS place FROM stops_at WHERE in=$person ORDER BY from_min;
    SELECT in.name AS source,record::id(kind) AS kind,out.name AS recipient,mutual,secret FROM tie WHERE in=$person OR out=$person;`,
    db,
  ).then((r) => r.slice(1));
  console.log(p.name, p.job, p.temper, p.need);
  console.table(day);
  console.table(neighbours);
} else
  throw Error(
    'district:lives [bake | --check | day NAME | map DIRECTORY [SAVE] | track SAVE | watch SAVE | trace RUN PERSON]',
  );
