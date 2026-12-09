import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { sql } from '../rag/database';

type Point = [number, number];
type MapPlan = {
  nodes: Record<string, Point>;
  roads: { path: string[]; w: number }[];
  areas: { label: Point; name: string }[];
  plots: ({ rect: [number, number, number, number] } | { poly: Point[] })[];
  water: Point[][];
};
export async function residentAtlas(dir: string, sample?: string) {
  const world = await Bun.file('prototypes/airmail/game/records/resident_lives.json').json();
  const plan: MapPlan = await Bun.file('contracts/world/harbour-district.plan.json').json();
  const [coords] = await sql<{ id: string; at: Point }[]>(
    'SELECT record::id(id) AS id,at FROM place WHERE at!=NONE ORDER BY id;',
    'p_' + world.graph.slice(0, 16),
  );
  const addresses = Object.fromEntries(
    coords!.filter((p) => Object.hasOwn(world.places, p.id)).map((p) => [p.id, p.at]),
  );
  const sheet = {
    roads: plan.roads.map((r) => [r.w, r.path.map((k) => plan.nodes[k])]),
    labels: plan.areas.map((a) => [a.name, a.label]),
    plots: plan.plots.map((p) => {
      if ('poly' in p) return p.poly;
      const [west, east, south, north] = p.rect;
      return [[west, south], [east, south], [east, north], [west, north]];
    }),
    water: plan.water,
  };
  const trace = sample ? (await Bun.file(sample).json()).residents : undefined;
  if (trace && trace.graph !== world.graph) throw Error('Sample and district editions differ');
  const people = world.people.map((p: { id: string; name: string; job: string; stops: unknown }) => [
    p.id,
    p.name,
    p.job,
    p.stops,
  ]);
  const publicTies = world.ties.filter((t: unknown[]) => !t[4]).map((t: unknown[]) => t.slice(0, 4));
  const data = {
    graph: world.graph,
    places: world.places,
    addresses,
    people,
    ties: publicTies,
    sheet,
    history: trace?.history ?? {},
  };
  const shell = await readFile(new URL('resident-atlas.html', import.meta.url), 'utf8');
  await mkdir(dir, { recursive: true });
  await writeFile(
    join(dir, 'index.html'),
    shell.replace('"__HARBOUR_EDITION__"', () => JSON.stringify(data).replaceAll('<', '\\u003c')),
  );
  console.log(join(dir, 'index.html'));
}
