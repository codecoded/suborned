// Play the built study through its controls in an isolated, muted Chromium session.
// Arguments: site URL, screenshot directory, optional Chromium path and Playwright installation.
const assert = require('node:assert/strict');
const { mkdir } = require('node:fs/promises');
const { resolve } = require('node:path');
const [url, directory, executablePath, playwright = 'playwright-core'] = process.argv.slice(2);
const { chromium } = require(playwright);

const contextOptions = { deviceScaleFactor: 1, reducedMotion: 'reduce' };
const leakedPrivateIntel = /Nikolaou|Reilly|Milena|Aleksander|Lukac|three payments|Bureau loan|secret lovers/i;
const supersededIntel = /spare\s+cup|whose\s+cup|till short|blue (?:dispatch )?docket|evening paper/i;

async function loadStreet(page) {
  await page.goto(url);
  await page.locator('#plate').evaluate((img) => img.decode());
  await page.evaluate(() => document.fonts.ready);
}

async function journal(page) {
  await page.locator('#journal-toggle').click();
  await page.locator('#book[open]').waitFor();
}

async function closeJournal(page) {
  await page.getByRole('button', { name: 'Close journal' }).click();
  await page.locator('#book').waitFor({ state: 'hidden' });
}

async function expectEmptyJournal(page) {
  await journal(page);
  assert.equal(await page.locator('#entries .file-card').count(), 0);
  assert.match(await page.locator('#entries').innerText(), /No contacts yet/i);
  assert.equal(await page.locator('#new-count').isVisible(), false);
  await closeJournal(page);
}

async function checkpoint(page, viewportName, point) {
  await page.screenshot({ path: resolve(directory, `${viewportName}-${point}.jpg`), quality: 88 });
}

async function fits(page, selector) {
  return page.locator(selector).evaluate((element) => {
    const r = element.getBoundingClientRect();
    return r.width > 0 && r.left >= -1 && r.right <= innerWidth + 1 && r.top >= -1 &&
      r.bottom <= innerHeight + 1 && element.scrollWidth <= element.clientWidth + 2;
  });
}

async function goTo(page, station) {
  // The actual on-screen previous/next controls work with touch as well as a keyboard.
  for (let turn = 0; turn <= 4; turn++) {
    if ((await page.locator('#plate').getAttribute('src')).endsWith(`/${station}.webp`)) return;
    await page.locator('#next').click();
  }
  throw Error(`Could not reach ${station} using the lookout controls`);
}

async function selectSpot(page, id) {
  const spot = page.locator(`[data-spot="${id}"]`);
  await spot.click();
  await page.locator('#signal').waitFor();
  assert.ok(await fits(page, '#signal'), `The callout for ${id} must fit the viewport`);
  return spot;
}

async function learn(page, id) {
  const spot = await selectSpot(page, id);
  const subject = await spot.boundingBox();
  const signal = await page.locator('#signal').boundingBox();
  const cx = subject.x + subject.width / 2, cy = subject.y + subject.height / 2;
  assert.ok(cx < signal.x || cx > signal.x + signal.width || cy < signal.y || cy > signal.y + signal.height,
    `The ${id} callout covers the person it describes`);
  await page.locator('#actions button').first().click();
  await page.getByRole('button', { name: 'Finish now' }).click();
  assert.doesNotMatch(await page.locator('#signal').innerText(), supersededIntel);
}

async function order(page, approach) {
  const preview = page.locator(`[data-preview="${approach}"]`);
  const issue = page.locator(`[data-approach="${approach}"]`);
  const stateBefore = await page.evaluate(() => localStorage.getItem('suborned.scout.handover.v2'));
  await preview.click();
  assert.ok((await page.locator('#copy').innerText()).trim(), 'The choice shows its consequences before confirmation');
  await page.getByRole('button', { name: 'Back', exact: true }).click();
  assert.equal(await page.evaluate(() => localStorage.getItem('suborned.scout.handover.v2')), stateBefore,
    'Backing out of a preview must keep the player’s original options');
  await preview.click();
  await issue.click();
}

async function independentPickup(browser) {
  const context = await browser.newContext({ ...contextOptions, viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  page.setDefaultTimeout(7000);
  try {
    await loadStreet(page);
    // A player returning from the old study must earn this mission's evidence for themselves.
    await page.evaluate(() => {
      localStorage.setItem('suborned.scout.field-glass.v1', JSON.stringify({
        version: 1, notes: [{ id: 'table-close', area: 'table', kind: 'close', station: 'cafe', agent: 'scout' }],
        unread: ['table-close'], assignment: 'table', tutorial: 'done',
      }));
    });
    await page.reload();
    await expectEmptyJournal(page);
    await page.locator('#skip-lesson').click();
    await page.reload();
    assert.equal(await page.locator('#lesson').isVisible(), false, 'A dismissed lesson should stay dismissed');
    await page.clock.install();
    await page.clock.fastForward(12 * 60 * 1000);
    await goTo(page, 'bay');
    await learn(page, 'official-car');
    await learn(page, 'driver-voices');
    await journal(page);
    assert.equal(await page.locator('.file-card').count(), 1, 'Starting with the driver does not discover the café');
    await page.getByRole('button', { name: /Open file for Aleksander Lukac/i }).click();
    assert.match(await page.locator('#entries').innerText(), /lean month|garage|cash|payday|wage/i);
    await page.getByRole('button', { name: /Pass to Fixer/i }).click();
    assert.equal(await page.locator('#face-fixer').getAttribute('aria-pressed'), 'true');
    assert.equal(await page.locator('[data-preview]').count(), 0, 'The Fixer cannot work the bay from the café');
    await page.getByRole('button', { name: /Go to |Meet |Visit |Travel to /i }).click();
    await order(page, 'help');
    assert.match(await page.locator('#field').innerText(), /service bay|service yard|pickup/i);
    await checkpoint(page, 'desktop', 'pickup');
    await page.reload();
    await journal(page);
    await page.getByRole('button', { name: /Open file for Aleksander Lukac/i }).click();
    assert.match(await page.locator('#entries').innerText(), /east yard|service bay/i);
    console.log('SCOUT PICKUP PASS', 'Driver-first, no pulse, 12 minutes later, no café file');
  } catch (error) {
    await checkpoint(page, 'desktop', 'pickup-failed');
    throw error;
  } finally { await context.close(); }
}

async function exercise(browser, name, viewport) {
  const context = await browser.newContext({ ...contextOptions, viewport, hasTouch: name === 'phone' });
  const page = await context.newPage();
  page.setDefaultTimeout(7000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('response', response => {
    if (response.status() >= 400) errors.push(`${response.status()} ${response.url()}`);
  });
  try {
    await loadStreet(page);
    const street = page.locator('#field');
    assert.equal(await page.locator('#crew button').count(), 4);
    assert.equal(await page.locator('#signal').isVisible(), false);
    assert.equal(await page.getByRole('button', { name: /^(Watch|Listen)$/i }).count(), 0);
    assert.doesNotMatch(await street.innerText(), leakedPrivateIntel);
    await expectEmptyJournal(page);
    await checkpoint(page, name, 'street');

    await page.locator('#pulse').click();
    assert.ok(await page.locator('#marks .heard').count() > 0, 'The pulse should return a bearing');
    assert.doesNotMatch(await street.innerText(), leakedPrivateIntel);
    await expectEmptyJournal(page);
    await selectSpot(page, 'conversation');
    await page.locator('#actions button').first().click();
    await page.keyboard.press('Escape');
    await expectEmptyJournal(page);
    await page.getByRole('button', { name: 'Select Tech' }).click();
    assert.equal(await page.locator('#pulse').isVisible(), false);
    await page.keyboard.press('r');
    assert.equal(await page.locator('#marks .heard').count(), 0);
    assert.equal(await page.locator('[data-spot="conversation"], [data-spot="driver-voices"]').count(), 0);
    await page.keyboard.press('1');

    await learn(page, 'rounds');
    assert.equal(await page.getByRole('button', { name: 'Pass to Fixer' }).count(), 0);
    await journal(page);
    assert.equal(await page.locator('.file-card').count(), 1);
    assert.equal(await page.locator('#book img[src$="/waitress.webp"]').count(), 0);
    assert.doesNotMatch(await page.locator('#entries').innerText(), leakedPrivateIntel);
    await closeJournal(page);

    await learn(page, 'conversation');
    await journal(page);
    await page.getByRole('button', { name: 'Open file for Inez', exact: true }).click();
    assert.equal(await page.locator('#book img[src$="/waitress.webp"]').count(), 0);
    assert.doesNotMatch(await page.locator('#entries').innerText(), /three payments|Bureau loan|secret lovers|lose his post/i,
      'The public exchange must leave private stakes undisclosed');
    await closeJournal(page);

    await goTo(page, 'cafe');
    await learn(page, 'conversation');
    await journal(page);
    await page.getByRole('button', { name: /Open file for Inez Nikolaou/i }).click();
    const portrait = page.locator('#entries img[src$="/waitress.webp"]');
    assert.ok(await portrait.evaluate(async image => { await image.decode(); return image.naturalWidth >= 128; }));
    const entry = await page.locator('#entries').innerText();
    assert.match(entry, /Arthur|Reilly/i);
    assert.match(entry, /Bureau|debt/i);
    assert.match(entry, /Overheard/i);
    assert.doesNotMatch(entry, supersededIntel);
    assert.ok(await fits(page, '#book'));
    await checkpoint(page, name, 'contact');
    await page.getByRole('button', { name: /Pass to Fixer/i }).click();
    assert.equal(await page.locator('#face-fixer').getAttribute('aria-pressed'), 'true');
    assert.equal(await page.locator('#lesson').isVisible(), false);
    await checkpoint(page, name, 'fixer');

    const approach = name === 'phone' ? 'pressure' : 'help';
    await order(page, approach);
    await order(page, 'call');
    const result = await page.locator('#signal').innerText();
    assert.match(result, /Arthur|Reilly|guard/i);
    if (approach === 'pressure') assert.match(result, /warn|run|rush|hurr|threat/i);
    else assert.match(result, /stay|keep|coffee|longer|linger/i);
    await checkpoint(page, name, 'call');

    await page.reload();
    await page.locator('#plate').evaluate((img) => img.decode());
    await journal(page);
    await page.getByRole('button', { name: /Open file for Inez Nikolaou/i }).click();
    assert.match(await page.locator('#entries').innerText(), /Return to Fixer/i);
    assert.match(await page.locator('#entries').innerText(), approach === 'pressure' ? /warn|runs back/i : /stays|coffee/i);
    assert.deepEqual(errors, []);
    console.log('SCOUT CONTROLS PASS', name, `${viewport.width}x${viewport.height}`);
  } catch (error) {
    await checkpoint(page, name, 'failed');
    throw error;
  } finally { await context.close(); }
}

(async () => {
  if (!url || !directory) throw Error('Pass a built site URL and screenshot directory');
  await mkdir(directory, { recursive: true });
  const browser = await chromium.launch({
    executablePath, headless: true, args: ['--mute-audio', '--disable-gpu', '--allow-file-access-from-files'],
  });
  try {
    const cases = [
      ...[[1280,720],[390,844]].map(([w,h])=>['drone-'+w,()=>require('./drone.check.cjs')(browser,url,directory,w,h)]),
      ...[['desktop',1280,720], ['phone',390,844], ['landscape',680,360]]
        .map(([name, width, height]) => [name, () => exercise(browser, name, { width, height })]),
      ['pickup', () => independentPickup(browser)],
    ];
    const focused = process.env.SCOUT_CHECK_CASE;
    const selected = focused ? cases.filter(([name]) => name === focused) : cases;
    assert.ok(selected.length, `Unknown Scout check ${focused}`);
    const results = await Promise.allSettled(selected.map(([,check]) => check()));
    const failures = results.filter(result => result.status === 'rejected').map(result => result.reason);
    if (failures.length) throw new AggregateError(failures, 'Handover browser checks failed');
  } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
