export const SAVE_VERSION = 2;
export const operatives = [
  { id: 'scout', label: 'Scout', start: 'gallery' },
  { id: 'fixer', label: 'Fixer', start: 'cafe' },
  { id: 'tech', label: 'Tech', start: 'bay' },
  { id: 'enforcer', label: 'Enforcer', start: 'cafe' },
];

export const lookouts = {
  gallery: { site: 'Exchange balcony', level: 'Gallery', pins: { terrace: [0.411, 0.585] } },
  cafe: { site: 'Café pavement tables', level: 'Street', pins: { terrace: [0.486, 0.554] } },
  bay: { site: 'Motor Pool', level: 'Street', pins: { pickup: [0.468, 0.522] } },
};

export const areas = {
  terrace: { title: 'Café terrace', unknown: 'The waitress', near: 'cafe', primary: 'waitress' },
  pickup: { title: 'Official pickup', unknown: 'The official driver', near: 'bay', primary: 'driver' },
};

export function newStudy() {
  return {
    agent: 'scout',
    places: Object.fromEntries(operatives.map(op => [op.id, op.start])),
    area: null,
    mode: 'watch',
    notes: [],
    unread: [],
    assignment: null,
    outcomes: {},
    guardSeen: false,
    tutorial: 'new',
  };
}

export function beat(data, area, grade) {
  return data.beats[area][grade];
}

// The three photographs stage clear sightlines to specific places on the Harbour plan.
export function reading(state, data) {
  const area = areas[state.area];
  const station = state.places[state.agent];
  if (!area || !lookouts[station]) return { reason: 'Choose a place on the street.' };
  if (!Object.hasOwn(lookouts[station].pins, state.area))
    return { reason: 'The buildings hide this spot from here.', recovery: area.near };
  const from = data.stations[station], to = data.sources[state.area];
  const planar = Math.hypot(from.x - to.x, from.z - to.z);
  if (state.mode === 'watch') {
    return planar <= data.watch[state.agent]
      ? { kind: 'watch', distance: Math.round(planar) }
      : { reason: 'Move closer for a clear look.', recovery: area.near };
  }
  if (state.mode !== 'listen' || state.agent !== 'scout')
    return { reason: 'The Scout can listen here.', recovery: 'scout' };
  const distance = Math.hypot(planar, from.height + 1.55 - to.y);
  if (distance <= data.earshot) return { kind: 'close', distance: Math.round(distance) };
  if (from.height > 0 && distance <= data.areaEarshot)
    return { kind: 'distant', distance: Math.round(distance) };
  return { reason: 'The street noise covers their words.', recovery: area.near };
}

export function evidence(state, area) {
  return state.notes.filter(note => note.area === area);
}

export function identified(state, area) {
  return evidence(state, area).some(note => note.kind === 'close');
}

export function named(state, area) {
  return evidence(state, area).some(note => note.kind === 'distant' || note.kind === 'close');
}

export function canPlaceGuard(state) {
  return evidence(state, 'terrace').some(note => note.kind === 'tip' || note.kind === 'close');
}

export function guardOnDuty(state, data, now = Date.now()) {
  const visit = state.outcomes.terrace;
  if (!visit?.called) return true;
  if (!Number.isFinite(visit.calledAt)) return false;
  return now - visit.calledAt >= data.guardVisit[visit.approach] * 1000;
}

export function fileTip(state, area, via) {
  if (state.agent !== 'scout' || !Object.hasOwn(areas, area)) return null;
  if (via !== 'robot' && !(via === 'street' && area === 'terrace' && state.places.scout === 'gallery')) return null;
  const id = area + '-tip';
  const previous = state.notes.find(n => n.id === id);
  if (previous) return previous;
  const station = via === 'robot' ? areas[area].near : state.places.scout;
  const note = { id, area, kind: 'tip', station, agent: 'scout', via };
  state.notes.push(note);
  state.unread.push(id);
  return note;
}

export function connection(state, area, data) {
  return identified(state, area) ? data.connections[area] : '';
}

export function fileNote(state, data) {
  const { kind } = reading(state, data);
  if (!kind) return null;
  const id = state.area + '-' + kind;
  let note = state.notes.find(entry => entry.id === id);
  if (!note) {
    note = { id, area: state.area, kind, station: state.places[state.agent], agent: state.agent };
    state.notes.push(note);
    state.unread.push(id);
  }
  if (state.area === 'terrace' && kind === 'distant') fileTip(state, state.area, 'street');
  if (state.tutorial !== 'skipped') {
    if (identified(state, state.area) && evidence(state, state.area).some(n => n.kind === 'watch'))
      state.tutorial = 'done';
    else if (state.tutorial === 'new') state.tutorial = 'surveyed';
  }
  return note;
}

export function markRead(state, area) {
  const ids = new Set(evidence(state, area).map(note => note.id));
  state.unread = state.unread.filter(id => !ids.has(id));
}

export function giveLead(state, area) {
  if (!named(state, area)) return false;
  state.assignment = area;
  return true;
}

export function approaches(state, area, data) {
  if (!identified(state, area) || state.agent !== 'fixer' || state.assignment !== area) return [];
  const taken = state.outcomes[area];
  // Inez can be rung from elsewhere once she has agreed. A first approach is face to face.
  if (taken) return area === 'terrace' && !taken.called ? [data.orders[area].call[taken.approach]] : [];
  if (state.places.fixer !== areas[area].near) return [];
  return data.orders[area].first;
}

export function actOnLead(state, area, choice, data) {
  if (!approaches(state, area, data).some(order => order.id === choice)) return null;
  if (choice === 'call') {
    state.outcomes[area].called = true;
    state.outcomes[area].calledAt = Date.now();
  }
  else state.outcomes[area] = { approach: choice, called: false };
  if (state.tutorial !== 'skipped') state.tutorial = 'done';
  return outcome(state, area, data);
}

export function outcome(state, area, data) {
  const done = state.outcomes[area];
  if (!done) return null;
  const order = done.called
    ? data.orders[area].call[done.approach]
    : data.orders[area].first.find(entry => entry.id === done.approach);
  return order?.result ?? null;
}

function validNote(note, data) {
  if (!note || !Object.hasOwn(areas, note.area) || !Object.hasOwn(lookouts, note.station)) return false;
  if (!Object.hasOwn(lookouts[note.station].pins, note.area) || note.id !== note.area + '-' + note.kind)
    return false;
  if (note.kind === 'tip') return note.agent === 'scout' &&
    ((note.via === 'robot' && note.station === areas[note.area].near) ||
     (note.via === 'street' && note.area === 'terrace' && note.station === 'gallery'));
  if (!operatives.some(op => op.id === note.agent) || !['watch', 'distant', 'close'].includes(note.kind)) return false;
  const agent = note.agent;
  return reading({ agent, mode: note.kind === 'watch' ? 'watch' : 'listen',
    area: note.area, places: { [agent]: note.station } }, data).kind === note.kind;
}

// The old camera exercise used unrelated clues. Only an explicit tutorial dismissal transfers.
export function restore(raw, data) {
  const state = newStudy();
  if (!raw) return state;
  try {
    const saved = JSON.parse(raw);
    if (saved?.tutorial === 'skipped') state.tutorial = 'skipped';
    if (saved?.version !== SAVE_VERSION || !Array.isArray(saved.notes)) return state;
    for (const n of saved.notes) {
      if (validNote(n, data) && !state.notes.some(note => note.id === n.id)) {
        const entry = { id: n.id, area: n.area, kind: n.kind, station: n.station, agent: n.agent };
        if (n.kind === 'tip') entry.via = n.via;
        state.notes.push(entry);
      }
    }
    state.guardSeen = saved.guardSeen === true && canPlaceGuard(state);
    state.unread = state.notes.filter(n => Array.isArray(saved.unread) && saved.unread.includes(n.id)).map(n => n.id);
    if (Object.hasOwn(areas, saved.assignment) && named(state, saved.assignment)) state.assignment = saved.assignment;
    for (const area of Object.keys(areas)) {
      const entry = saved.outcomes?.[area];
      if (!identified(state, area) || !entry) continue;
      if (entry.approach === 'help' || (area === 'terrace' && entry.approach === 'pressure')) {
        state.outcomes[area] = { approach: entry.approach, called: area === 'terrace' && entry.called === true };
        if (state.outcomes[area].called && Number.isFinite(entry.calledAt)) state.outcomes[area].calledAt = entry.calledAt;
      }
    }
    if (state.tutorial !== 'skipped') {
      const learned = Object.keys(areas).some(a => identified(state, a) && evidence(state, a).some(n => n.kind === 'watch'));
      if (learned || Object.keys(state.outcomes).length) state.tutorial = 'done';
      else if (state.notes.length || saved.tutorial === 'surveyed') state.tutorial = 'surveyed';
    }
  } catch {
    /* A truncated local file cannot seed contact or mission knowledge. */
  }
  return state;
}
