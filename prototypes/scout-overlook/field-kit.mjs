// Ground offsets are metres in the local plane of each photographed station.
// Both the field display and the listening test use this projection and heading.
export const stations = {
  cafe: {
    label: 'Café terrace', plate: 'cafe', area: 'terrace', subject: 'Two café workers',
    head: [.481, .491], feet: [.479, .615], metre: [.036, .023],
    partner: [.85, -.8], stops: ['Window side', 'Table side'],
    looks: ['Looking toward the tables', 'Looking toward the window'],
  },
  records: {
    label: 'District Office entrance', plate: 'records', subject: 'Door guard',
    head: [.497, .628], feet: [.498, .654], metre: [.029, .036],
    looks: ['Watching the east steps', 'Watching the west steps'],
  },
  bay: {
    label: 'Official pickup', plate: 'bay', area: 'pickup', subject: 'Driver and clerk',
    head: [.468, .51], feet: [.468, .645], metre: [.032, .022],
    partner: [-.65, -.85], stops: ['Crossing side', 'Car side'],
    looks: ['Looking toward the car', 'Looking toward the crossing'],
  },
};

const berths = [[-3.4, 1.1], [3.4, 1.1]];
const serviceLane = [0, 5.5];
export const flightTime = .8, echoTime = 1.1, returnTime = 9;
const driveTime = .95, sampleTime = 1.65;

export function newFlight() {
  return { site: null, elapsed: 0, clock: 0, phase: 'ready', watched: false, robot: null };
}

export function launch(flight, site) {
  if (!Object.hasOwn(stations, site)) return false;
  Object.assign(flight, { site, phase: 'flying', elapsed: 0, watched: false, robot: null });
  return true;
}

export function facing(flight) {
  // A glance turns gradually and holds long enough for a player to choose a stopping place.
  const cycle = (flight.clock + (flight.site === 'bay' ? 3 : 0)) % 12;
  const turn = cycle < 5 ? 0 : cycle < 6 ? cycle - 5 : cycle < 11 ? 1 : 12 - cycle;
  return .30 + turn * (Math.PI - .60);
}

export function project(site, [x, z]) {
  const s = stations[site];
  return [s.feet[0] + x * s.metre[0], s.feet[1] + z * s.metre[1]];
}

export function stopAt(site, index) { return project(site, berths[index]); }

export function watch(flight) {
  if (flight.phase !== 'contact') return false;
  flight.watched = true;
  return true;
}

export function sendRobot(flight, stop) {
  if (flight.phase !== 'contact' || !stations[flight.site].area || ![0, 1].includes(stop) || flight.robot) return false;
  flight.robot = { stop, elapsed: 0, seenFor: 0, phase: 'driving' };
  return true;
}

export function robotAt(flight) {
  const robot = flight.robot, dest = berths[robot.stop];
  const progress = Math.min(1, robot.elapsed / driveTime);
  return project(flight.site, serviceLane.map((v, i) => v + (dest[i] - v) * progress));
}

export function inView(point, angle, sight) {
  const [x, z] = point, dx = Math.cos(angle), dz = Math.sin(angle);
  const forward = x * dx + z * dz;
  return forward > 0 && forward <= sight.reach &&
    Math.abs(x * dz - z * dx) <= forward * sight.half / sight.reach;
}

export function withinEarshot(site, stop, reach) {
  const partner = stations[site].partner;
  if (!partner || !berths[stop]) return false;
  const [x, z] = berths[stop];
  return Math.hypot(x, z) <= reach && Math.hypot(x - partner[0], z - partner[1]) <= reach;
}

export function tick(flight, dt, data) {
  if (!flight.site || dt <= 0) return;
  flight.clock += dt;
  flight.elapsed += dt;
  if (flight.phase === 'flying' && flight.elapsed >= flightTime) flight.phase = 'pulse';
  if (flight.phase === 'pulse' && flight.elapsed >= flightTime + echoTime) flight.phase = 'contact';
  const robot = flight.robot;
  if (!robot) {
    if (flight.phase === 'contact' && !flight.watched && flight.elapsed >= flightTime + echoTime + returnTime)
      flight.phase = 'faded';
    return;
  }
  if (robot.phase !== 'driving' && robot.phase !== 'listening') return;
  robot.elapsed += dt;
  if (robot.elapsed < driveTime) return;
  robot.phase = 'listening';
  if (!withinEarshot(flight.site, robot.stop, data.earshot)) { robot.phase = 'quiet'; return; }
  robot.seenFor = inView(berths[robot.stop], facing(flight), data.sight) ? robot.seenFor + dt : 0;
  if (robot.seenFor >= .45) robot.phase = 'noticed';
  else if (robot.elapsed >= driveTime + sampleTime) robot.phase = 'heard';
}
