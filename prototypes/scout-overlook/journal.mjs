import { areas, evidence, identified, named, lookouts, operatives, beat, connection, outcome, canPlaceGuard } from './study.mjs';

function node(parent, tag, words, cls = '') {
  const n = document.createElement(tag);
  n.className = cls;
  n.textContent = words;
  parent.append(n);
  return n;
}
function action(parent, label, fn, cls = '') {
  const b = node(parent, 'button', label, cls);
  b.type = 'button';
  b.onclick = fn;
  return b;
}
function label(s, data, id) {
  const full = data.cast[areas[id].primary];
  return identified(s, id)
    ? full
    : named(s, id)
      ? full.split(' ')[0]
      : areas[id].unknown;
}
function photo(parent, s, id, caption) {
  const frame = node(parent, 'div', '', 'portrait');
  const face = identified(s, id);
  const picture = node(frame, 'img', '', 'photo');
  picture.alt = face ? caption : areas[id].title;
  picture.src = face ? 'assets/' + areas[id].primary + '.webp' : 'plates/' + areas[id].near + '.webp';
  if (!face) picture.classList.add('place');
}
export function drawBook(target, s, data, current, commands) {
  target.replaceChildren();
  const files = Object.keys(areas).filter((id) => evidence(s, id).length);
  const guard = canPlaceGuard(s);
  const count = files.length + Number(guard);
  const guardName = identified(s, 'terrace') ? data.cast.guard : 'District Office guard';
  const rail = node(target, 'nav', '', 'file-nav');
  rail.setAttribute('aria-label', 'Journal index');
  if (current) action(rail, '‹ All contacts', commands.back, 'index-tab');
  node(
    rail,
    'span',
    count + ' ' + (count === 1 ? 'file' : 'files') + '   /   ' + s.unread.length + ' new',
  );
  if (current === 'guard' && guard) {
    const spread = node(target, 'article', '', 'spread');
    const frame = node(spread, 'div', '', 'portrait');
    const img = node(frame, 'img', '', 'photo place');
    img.src='plates/records.webp'; img.alt='Civic Records front steps';
    const copy = node(spread, 'div', '', 'dossier');
    node(copy, 'small', s.guardSeen ? 'Seen at his post' : 'Mentioned at the café', 'eyebrow source');
    node(copy, 'h2', guardName);
    node(copy, 'p', 'The guard works the public entrance to the District Office, on the Civic Records steps.');
    if (identified(s, 'terrace')) node(copy, 'p', connection(s, 'terrace', data));
    action(copy, 'Look at the entrance', commands.guard, 'primary');
    return;
  }
  if (current && files.includes(current)) {
    const a = areas[current],
      title = label(s, data, current);
    const spread = node(target, 'article', '', 'spread');
    photo(spread, s, current, title);
    const copy = node(spread, 'div', '', 'dossier');
    node(copy, 'small', a.title, 'eyebrow');
    node(copy, 'h2', title);
    const notes = evidence(s, current);
    for (const n of [...notes].reverse()) {
      const source = (n.via === 'robot' ? 'Listening robot' : operatives.find((o) => o.id === n.agent).label) + ' · ' + lookouts[n.station].site;
      node(copy, 'small', (n.kind === 'watch' ? 'Seen' : 'Overheard') + ' / ' + source, 'eyebrow source');
      const learned = beat(data, current, n.kind);
      node(copy, 'p', learned.fact);
    }
    if (current === 'terrace' && canPlaceGuard(s)) {
      node(copy, 'small', s.guardSeen ? 'Seen on the Civic Records steps' : 'Mentioned at the café', 'eyebrow source');
      action(copy, 'Find the guard at the District Office', commands.guard);
    }
    if (named(s, current)) {
      const tie = connection(s,current,data);
      if (tie) {
        node(copy, 'small', 'Connection', 'eyebrow source');
        node(copy, 'p', tie);
      }
      const result = outcome(s,current,data);
      if (result) {
        node(copy,'small',result.title,'eyebrow source');
        node(copy,'p',result.text);
      }
      action(copy, s.assignment===current ? 'Return to Fixer' : 'Pass to Fixer', () => commands.relay(current), 'primary');
    }
    return;
  }
  if (!files.length) {
    const empty = node(target, 'div', '', 'empty');
    node(empty, 'h2', 'No contacts yet');
    node(empty, 'p', data.objective);
    action(empty, 'Return to street', commands.street, 'primary');
    return;
  }
  const shelf = node(target, 'div', '', 'file-shelf');
  for (const id of files) {
    const title = label(s, data, id),
      b = action(shelf, '', () => commands.read(id), 'file-card');
    b.setAttribute('aria-label', 'Open file for ' + title);
    photo(b, s, id, title);
    if (evidence(s, id).some((n) => s.unread.includes(n.id))) node(b, 'span', 'NEW', 'new-flag');
    node(b, 'strong', title);
    node(b, 'small', areas[id].title);
  }
  if (guard) {
    const b = action(shelf,'',()=>commands.read('guard'),'file-card');
    b.setAttribute('aria-label','Open file for '+guardName);
    const frame = node(b,'div','','portrait'), img = node(frame,'img','','photo place');
    img.src='plates/records.webp'; img.alt='Civic Records front steps';
    if (s.unread.includes('terrace-tip')) node(b,'span','NEW','new-flag');
    node(b,'strong',guardName); node(b,'small','District Office entrance');
  }
}
