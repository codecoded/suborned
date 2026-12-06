import {
  operatives,
  lookouts,
  areas,
  newStudy,
  reading,
  fileNote,
  evidence,
  identified,
  named,
  markRead,
  giveLead,
  restore,
} from './study.mjs';
import data from './district.json' with { type: 'json' };

const byId = (id) => document.getElementById(id);
const key = 'suborned.scout.field-glass.v1';
let saved;
try {
  saved = localStorage.getItem(key);
} catch {}
let s = restore(saved);
let current = null,
  result = null,
  opened = null,
  speaking = false,
  timer = 0;
const book = byId('book'),
  art = byId('art'),
  pins = byId('marks'),
  crew = byId('crew'),
  choices = byId('actions'),
  stationEl = byId('station');
const opBy = (id) => operatives.find((op) => op.id === id);
const station = () => s.places[s.agent];
const first = (id) => data.cast[id].split(' ')[0];
function persist() {
  try {
    localStorage.setItem(
      key,
      JSON.stringify({ version: 1, notes: s.notes, unread: s.unread, assignment: s.assignment }),
    );
  } catch {}
}
function line(parent, tag, content, cls = '') {
  const el = document.createElement(tag);
  el.textContent = content;
  el.className = cls;
  parent.append(el);
  return el;
}
function button(parent, caption, cb, cls = '') {
  const el = line(parent, 'button', caption, cls);
  el.type = 'button';
  el.onclick = cb;
  return el;
}
function cancel() {
  clearTimeout(timer);
  timer = 0;
  if (current && speaking && window.speechSynthesis) window.speechSynthesis.cancel();
  current = null;
  result = null;
}
function chooseArea(id) {
  cancel();
  s.area = id;
  render();
}
function useMode(mode) {
  cancel();
  s.mode = mode;
  render();
}
function go(place) {
  cancel();
  s.places[s.agent] = place;
  render();
}
function agent(id) {
  cancel();
  s.agent = id;
  if (id !== 'scout') s.mode = 'watch';
  render();
}
function requestVoice(words) {
  if (!speaking || !window.speechSynthesis) return;
  const u = new SpeechSynthesisUtterance(words.replace(/[“”]/g, ''));
  u.lang = 'en';
  u.rate = 0.97;
  window.speechSynthesis.speak(u);
}
function finish() {
  if (!current) return;
  clearTimeout(timer);
  timer = 0;
  if (speaking && window.speechSynthesis) window.speechSynthesis.cancel();
  result = fileNote(s, data);
  current = null;
  persist();
  render();
}
function start() {
  const decision = reading(s, data);
  if (!decision.kind) return;
  cancel();
  const kind = decision.kind,
    passage = areas[s.area][kind];
  current = { kind, index: 0 };
  render();
  if (kind !== 'watch') requestVoice(passage.lines[0]);
  if (speaking && kind !== 'watch') timer = setTimeout(nextLine, 3500);
  else timer = setTimeout(nextLine, 2100);
}
function nextLine() {
  if (!current) return;
  const lines = areas[s.area][current.kind].lines;
  if (current.index + 1 >= lines.length) {
    finish();
    return;
  }
  current.index++;
  render();
  requestVoice(lines[current.index]);
  timer = setTimeout(finish, speaking ? 5000 : 3000);
}
function makeCrew() {
  for (const [index, op] of operatives.entries()) {
    const b = button(crew, '', () => agent(op.id), 'crew-btn');
    b.id = 'face-' + op.id;
    b.title = op.label + ' · ' + op.work + ' · Watch ' + data.watch[op.id] + ' m';
    b.setAttribute('aria-label', 'Select ' + op.label + ', ' + op.work);
    const face = line(b, 'span', '', 'face');
    face.style.backgroundImage = 'url(assets/' + op.id + '.webp)';
    line(face, 'span', String(index + 1), 'key');
    const wing = line(b, 'span', '', 'wing');
    line(wing, 'b', op.label);
    line(wing, 'small', op.work);
  }
  for (const [id, l] of Object.entries(lookouts)) {
    const option = line(stationEl, 'option', l.site);
    option.value = id;
  }
}
function nearestAction(id) {
  if (id === 'scout') {
    agent('scout');
    useMode('listen');
  } else if (id === 'listen') useMode('listen');
  else go(id);
}
function drawPaper() {
  const h = byId('subject'),
    text = byId('copy'),
    stamp = byId('stamp');
  text.replaceChildren();
  choices.replaceChildren();
  stamp.hidden = true;
  byId('verb').textContent = opBy(s.agent).label + '   /   ' + (s.mode === 'watch' ? 'Observation' : 'Listening');
  const area = areas[s.area];
  if (!area) {
    h.textContent = 'Choose an area';
    line(
      text,
      'p',
      s.mode === 'watch' ? 'Follow a small exchange in the street.' : 'Choose where the voices are coming from.',
    );
    for (const [id, a] of Object.entries(areas))
      button(choices, a.title, () => chooseArea(id), id === 'table' ? 'primary' : '');
    return;
  }
  const availability = reading(s, data);
  if (availability.kind) byId('verb').textContent += '   ·   ' + availability.distance + ' m';
  if (current) {
    byId('verb').textContent = area.title + '   /   ' + (current.kind === 'watch' ? 'Watching' : 'Listening');
    h.textContent = current.kind === 'watch' ? area.clue : 'Voices in the street';
    const clip = area[current.kind];
    clip.lines.slice(0, current.index + 1).forEach((words) => line(text, 'p', words));
    button(choices, 'Read now', finish, 'primary');
    button(
      choices,
      'Stop',
      () => {
        cancel();
        render();
      },
      'link',
    );
    return;
  }
  if (result) {
    const entry = area[result.kind];
    h.textContent = entry.title;
    stamp.textContent = result.kind === 'watch' ? 'Seen' : 'Overheard';
    stamp.hidden = false;
    line(text, 'p', entry.fact);
    button(choices, 'Open journal', () => openBook(s.area), 'primary');
    button(choices, 'Back to street', () => chooseArea(null), 'link');
    return;
  }
  h.textContent = area.title;
  if (s.agent === 'fixer' && s.assignment === s.area) {
    byId('verb').textContent = 'Fixer   /   Lead from Scout';
    line(text, 'p', 'Approach ' + first(area.primary) + ' at ' + area.title + '.');
    button(choices, 'Read the lead', () => openBook(s.area), 'primary');
    button(choices, 'Other area', () => chooseArea(null), 'link');
    return;
  }
  if (availability.kind) {
    const last = s.notes.some((n) => n.id === s.area + '-' + availability.kind);
    const action =
      s.mode === 'watch'
        ? 'Watch the exchange'
        : availability.kind === 'close'
          ? 'Listen up close'
          : 'Listen from here';
    const cue =
      s.mode === 'watch'
        ? s.area === 'table'
          ? 'A waitress keeps returning to one table.'
          : 'Someone folds a blue paper into the evening edition.'
        : availability.kind === 'close'
          ? 'Both voices are within earshot.'
          : s.area === 'press'
            ? 'Paper rustles below the balcony. Two voices carry up.'
            : 'Two people are talking under the café parasol.';
    line(text, 'p', cue);
    button(choices, last ? (s.mode === 'watch' ? 'Watch again' : 'Listen again') : action, start, 'primary');
  } else {
    line(text, 'p', availability.reason);
    if (availability.recovery) {
      const r = availability.recovery,
        label = r === 'scout' ? 'Select Scout' : r === 'listen' ? 'Listen here' : 'Move to ' + lookouts[r].site;
      button(choices, label, () => nearestAction(r), 'primary');
    }
  }
  button(choices, 'Other area', () => chooseArea(null), 'link');
}
function placePins() {
  const view = byId('street').getBoundingClientRect();
  const factor = Math.max(view.width / 1440, view.height / 810),
    w = 1440 * factor,
    h = 810 * factor;
  for (const el of pins.children) {
    const at = lookouts[station()].pins[el.dataset.area];
    const x = (view.width - w) / 2 + at[0] * w,
      y = (view.height - h) / 2 + at[1] * h;
    el.style.left = x + 'px';
    el.style.top = y + 'px';
    el.hidden = x < 22 || y < 22 || x > view.width - 22 || y > view.height - 22;
  }
}
function drawPins() {
  pins.replaceChildren();
  for (const id of Object.keys(lookouts[station()].pins)) {
    const label = areas[id].title;
    const b = button(pins, '', () => chooseArea(id), 'mark');
    b.dataset.area = id;
    b.setAttribute('aria-label', 'Focus on ' + label);
    b.setAttribute('aria-pressed', String(s.area === id));
    line(b, 'span', label);
  }
  placePins();
}
function paintBook() {
  const target = byId('entries');
  target.replaceChildren();
  const ids = Object.keys(areas).filter((id) => evidence(s, id).length);
  if (!ids.length) {
    line(
      target,
      'p',
      'Your field journal is empty. A routine you watch or a conversation you hear will leave a note here.',
      'book-empty',
    );
  }
  for (const id of ids) {
    const a = areas[id],
      notes = evidence(s, id),
      known = named(s, id),
      met = identified(s, id);
    const card = line(target, 'article', '', 'book-card'),
      head = line(card, 'div', '', 'notehead');
    if (met) {
      const face = document.createElement('img');
      face.src = 'assets/' + a.primary + '.webp';
      face.alt = 'Journal portrait of ' + data.cast[a.primary];
      face.className = 'photo';
      head.append(face);
    } else {
      const placeholder = line(head, 'span', known ? first(a.primary)[0] : '·', 'unknown');
      placeholder.setAttribute('aria-hidden', 'true');
    }
    const identity = line(head, 'div', '');
    line(identity, 'span', a.title, 'caps');
    line(
      identity,
      'h2',
      met
        ? data.cast[a.primary]
        : known
          ? first(a.primary)
          : a.title === 'Café terrace'
            ? 'The waitress'
            : 'The paper exchange',
    );
    const isNew = notes.some((n) => s.unread.includes(n.id));
    if (isNew) line(head, 'span', 'New', 'stamp');
    const toggle = button(
      head,
      opened === id ? 'Fold' : 'Read',
      () => {
        opened = opened === id ? null : id;
        if (opened) markRead(s, id);
        persist();
        paintBook();
        updateNew();
      },
      'disclosure',
    );
    toggle.setAttribute('aria-expanded', String(opened === id));
    if (opened !== id) continue;
    for (const n of notes) {
      const note = line(card, 'div', '', 'note');
      line(
        note,
        'span',
        (n.kind === 'watch' ? 'Seen' : 'Overheard') + ' · ' + lookouts[n.station].site + ' · ' + opBy(n.agent).label,
        'caps',
      );
      line(note, 'p', a[n.kind].fact);
      if (a[n.kind].identification) line(note, 'p', a[n.kind].identification);
    }
    if (known) {
      const tie = line(card, 'div', '', 'note');
      line(tie, 'span', 'Named in conversation', 'caps');
      line(tie, 'p', first(a.mentioned) + ' · ' + (id === 'table' ? 'Records door' : 'carries dockets to dispatch'));
      if (s.assignment === id) line(card, 'p', 'Passed to the Fixer.', 'stamp');
      else
        button(
          card,
          'Give the Fixer this lead',
          () => {
            if (!giveLead(s, id)) return;
            persist();
            book.close();
            cancel();
            s.area = id;
            s.agent = 'fixer';
            s.mode = 'watch';
            render();
          },
          'book-action',
        );
    }
  }
}
function openBook(id = null) {
  cancel();
  opened = id;
  if (id) markRead(s, id);
  persist();
  render();
  paintBook();
  book.showModal();
}
function updateNew() {
  const badge = byId('new-count');
  badge.hidden = !s.unread.length;
  badge.textContent = String(s.unread.length);
  byId('journal-toggle').setAttribute(
    'aria-label',
    s.unread.length ? 'Journal, ' + s.unread.length + ' new field notes' : 'Journal',
  );
}
function render() {
  const restoreAction = choices.contains(document.activeElement) || pins.contains(document.activeElement);
  const place = station(),
    active = opBy(s.agent);
  byId('plate').src = 'plates/' + place + '.webp';
  byId('plate').alt = 'Harbour seen from ' + lookouts[place].site + '.';
  stationEl.value = place;
  stationEl.setAttribute('aria-label', active.label + ' lookout');
  const height = data.stations[place].height;
  byId('height').textContent = height ? '+' + Number(height.toFixed(1)) + ' m' : 'Street level';
  for (const op of operatives) {
    const b = byId('face-' + op.id);
    b.classList.toggle('active', op.id === s.agent);
    b.setAttribute('aria-pressed', String(op.id === s.agent));
  }
  byId('watch').setAttribute('aria-pressed', String(s.mode === 'watch'));
  byId('listen').setAttribute('aria-pressed', String(s.mode === 'listen'));
  drawPins();
  drawPaper();
  updateNew();
  if (restoreAction && document.activeElement === document.body)
    choices.querySelector('button')?.focus({ preventScroll: true });
}
makeCrew();
for (const area of Object.values(areas)) {
  const portrait = new Image();
  portrait.src = 'assets/' + area.primary + '.webp';
}
stationEl.onchange = () => go(stationEl.value);
byId('watch').onclick = () => useMode('watch');
byId('listen').onclick = () => useMode('listen');
const voice = byId('voice');
if (!window.speechSynthesis) {
  voice.hidden = true;
} else
  voice.onclick = () => {
    speaking = !speaking;
    voice.setAttribute('aria-pressed', String(speaking));
    voice.textContent = speaking ? 'Voice on' : 'Voice off';
    if (!speaking) window.speechSynthesis.cancel();
  };
byId('journal-toggle').onclick = () => openBook();
byId('close-book').onclick = () => book.close();
byId('reset').onclick = () => {
  cancel();
  s = newStudy();
  persist();
  opened = null;
  book.close();
  render();
};
byId('review-plate').hidden = !data.paintover;
byId('review-plate').onclick = () => {
  art.querySelector('img').src = 'assets/concept.webp';
  art.showModal();
};
byId('close-art').onclick = () => art.close();
window.addEventListener('keydown', (e) => {
  if (e.repeat || e.metaKey || e.altKey || e.ctrlKey || e.target.tagName === 'SELECT' || art.open) return;
  const k = e.key.toLowerCase();
  if (k === 'j') {
    e.preventDefault();
    book.open ? book.close() : openBook();
    return;
  }
  if (book.open) return;
  if ('1234'.includes(k) && k.length === 1) {
    agent(operatives[Number(k) - 1].id);
    return;
  }
  if (k === 'w') useMode('watch');
  if (k === 'l') useMode('listen');
  if (k === 'escape' && s.area !== null) chooseArea(null);
});
new ResizeObserver(placePins).observe(byId('street'));
render();
