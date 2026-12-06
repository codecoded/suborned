export const operatives = [
  { id: 'scout', label: 'Scout', work: 'Watch & listen', start: 'gallery' },
  { id: 'fixer', label: 'Fixer', work: 'Approach contacts', start: 'cafe' },
  { id: 'tech', label: 'Tech', work: 'Work on circuits', start: 'kiosk' },
  { id: 'enforcer', label: 'Enforcer', work: 'Escort the cell', start: 'cafe' },
];

export const lookouts = {
  gallery: { site: 'Exchange balcony', level: 'Gallery', pins: { table: [0.41, 0.585] } },
  concourse: { site: 'Café overlook', level: 'Concourse', pins: { press: [0.455, 0.32] } },
  cafe: { site: 'Café pavement tables', level: 'Street', pins: { table: [0.491, 0.541] } },
  kiosk: { site: 'Atlas counter', level: 'Street', pins: { press: [0.463, 0.5] } },
};

export const areas = {
  table: {
    title: 'Café terrace',
    clue: 'The cup on the counter',
    at: [-70.45, 1.63, -13.65],
    near: 'cafe',
    primary: 'waitress',
    mentioned: 'guard',
    watch: {
      title: 'The spare cup',
      lines: ['The waitress lays one more cup than there are customers.'],
      fact: 'A cup is set aside on every round.',
    },
    distant: {
      title: 'A cup for Arthur',
      lines: ['“Inez, whose cup is that?”', '“Arthur’s. He’s on the Records door.”'],
      fact: 'Inez keeps a cup for Arthur from Records.',
    },
    close: {
      title: 'One dollar short',
      identification: 'Her apron badge reads I. Nikolaou.',
      lines: ['“Inez, is your till short again?”', '“One dollar. Cover it and I’ll ring Arthur at Records.”'],
      fact: 'Inez is a dollar short. She says she can ring Arthur.',
    },
  },
  press: {
    title: 'Atlas Daily',
    clue: 'The folded docket',
    at: [-58.8, 1.66, -22.35],
    near: 'kiosk',
    primary: 'clerk',
    mentioned: 'porter',
    watch: {
      title: 'The blue copy',
      lines: ['A clerk slips a blue docket inside the evening paper. A porter collects it.'],
      fact: 'The clerk leaves a blue docket with the evening paper.',
    },
    distant: {
      title: 'A name at dispatch',
      lines: ['“Cyril, take the blue copy to dispatch.”', '“I’ll put it on the driver’s docket, Kjersti.”'],
      fact: 'Kjersti sends her blue docket through Cyril.',
    },
    close: {
      title: 'A way to the driver',
      identification: 'The docket is signed K. Møller.',
      lines: [
        '“Kjersti, does the driver take instructions from you?”',
        '“From Cyril. Give me the blue copy and he’ll pass it on.”',
      ],
      fact: 'Kjersti can pass a pickup request through Cyril to the driver.',
    },
  },
};

export function newStudy() {
  return {
    agent: 'scout',
    places: Object.fromEntries(operatives.map((op) => [op.id, op.start])),
    area: null,
    mode: 'watch',
    notes: [],
    unread: [],
    assignment: null,
  };
}

// Only two open pockets are staged. The sight masks describe the actual overhang and deck lip in the plates.
export function reading(state, data) {
  const area = areas[state.area];
  if (!area) return { reason: 'Pick a place in the street.' };
  const station = state.places[state.agent],
    origin = data.stations[station];
  const planar = Math.hypot(origin.x - area.at[0], origin.z - area.at[2]);
  const distance = Math.hypot(planar, origin.height + 1.55 - area.at[1]);
  const street = origin.height === 0;
  if (state.mode === 'listen' && state.agent !== 'scout')
    return { reason: 'Only the Scout can listen.', recovery: 'scout' };
  if (station === 'concourse' && state.area === 'table')
    return { reason: 'The café roof covers the tables from here.', recovery: 'gallery' };
  if (state.mode === 'watch') {
    if (street && !Object.hasOwn(lookouts[station].pins, state.area))
      return { reason: 'The corner takes this exchange out of view.', recovery: area.near };
    if (planar > data.watch[state.agent])
      return {
        reason:
          'Beyond the ' +
          operatives.find((op) => op.id === state.agent).label +
          '’s ' +
          data.watch[state.agent] +
          ' m Watch range.',
        recovery: area.near,
      };
    if (station === 'gallery' && state.area === 'press')
      return {
        reason: 'The balcony lip hides the counter. You can hear the voices below.',
        recovery: state.agent === 'scout' ? 'listen' : area.near,
      };
    return { kind: 'watch', distance: Math.round(planar) };
  }
  if (street && distance > data.earshot)
    return { reason: 'Street noise covers the words from here.', recovery: area.near };
  if (!street && distance > data.areaEarshot)
    return { reason: 'You can see the exchange. The words do not carry this far.', recovery: 'gallery' };
  return { kind: street ? 'close' : 'distant', distance: Math.round(distance) };
}

export function fileNote(state, data) {
  const result = reading(state, data);
  if (!result.kind) return null;
  const id = state.area + '-' + result.kind;
  let note = state.notes.find((entry) => entry.id === id);
  if (!note) {
    note = { id, area: state.area, kind: result.kind, station: state.places[state.agent], agent: state.agent };
    state.notes.push(note);
    state.unread.push(note.id);
  }
  return note;
}

export function evidence(state, area) {
  return state.notes.filter((note) => note.area === area);
}
export function identified(state, area) {
  return evidence(state, area).some((note) => note.kind === 'close');
}
export function named(state, area) {
  return evidence(state, area).some((note) => note.kind !== 'watch');
}
export function markRead(state, area) {
  state.unread = state.unread.filter((id) => !evidence(state, area).some((note) => note.id === id));
}
export function giveLead(state, area) {
  if (!named(state, area)) return false;
  state.assignment = area;
  return true;
}

// Reading a local study file never writes the player's Handover save.
export function restore(raw) {
  const state = newStudy();
  if (!raw) return state;
  try {
    const saved = JSON.parse(raw);
    if (saved.version !== 1 || !Array.isArray(saved.notes)) return state;
    for (const n of saved.notes) {
      if (
        !n ||
        !Object.hasOwn(areas, n.area) ||
        !['watch', 'close', 'distant'].includes(n.kind) ||
        !Object.hasOwn(lookouts, n.station) ||
        !operatives.some((op) => op.id === n.agent) ||
        n.id !== n.area + '-' + n.kind ||
        state.notes.some((note) => note.id === n.id)
      )
        continue;
      state.notes.push({ id: n.id, area: n.area, kind: n.kind, station: n.station, agent: n.agent });
    }
    state.unread = state.notes
      .filter((n) => Array.isArray(saved.unread) && saved.unread.includes(n.id))
      .map((n) => n.id);
    if (Object.hasOwn(areas, saved.assignment) && named(state, saved.assignment)) state.assignment = saved.assignment;
  } catch {
    /* An incomplete local file starts a fresh study. */
  }
  return state;
}
