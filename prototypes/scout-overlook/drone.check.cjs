const assert = require('node:assert/strict');
const { resolve } = require('node:path');

module.exports = async function droneTrial(browser, url, directory, width, height) {
  const context = await browser.newContext({viewport:{width,height},hasTouch:width<600,reducedMotion:'reduce'});
  const page = await context.newPage();
  const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  page.setDefaultTimeout(7000);
  const button = (name) => page.getByRole('button',{name,exact:true});
  const modal=page.locator('#drone-trial'), actions=modal.locator('#drone-actions');
  const press = (name) => actions.getByRole('button',{name,exact:true}).click();
  const saved = () => page.evaluate(()=>JSON.parse(localStorage.getItem('suborned.scout.handover.v2') || '{"notes":[]}'));
  async function sendAtStart(site) {
    await press(site);
    await page.clock.runFor(700);
    assert.equal(await modal.locator('#drone-contact').isVisible(),false);
    await page.clock.runFor(1400);
    await modal.locator('#drone-contact').waitFor();
  }
  async function openFresh() {
    await page.goto(url.replace(/#.*$/,'')+'#drone');
    await modal.waitFor();
    await page.locator('#drone-plate').evaluate(img=>img.decode());
  }
  try {
    await page.clock.install({time:new Date('2026-01-01T12:00:00Z')});
    await page.clock.pauseAt(new Date('2026-01-01T12:00:01Z'));
    await openFresh();
    await sendAtStart('Café terrace');
    await press('Watch');
    await press('Send listener');
    await press('Table side');
    await page.clock.runFor(2600);
    assert.match(await modal.innerText(),/spotted the listener/);
    assert.deepEqual((await saved()).notes,[]);
    await press('Recall robot');
    await modal.locator('#drone-elsewhere').click();
    await sendAtStart('Café terrace');
    await press('Send listener');
    await press('Table side'); // The server now faces the window.
    await page.clock.runFor(2750);
    assert.match(await modal.innerText(),/Has the guard at the District Office said something to you/);
    assert.doesNotMatch(await modal.innerText(),/Arthur|Reilly|lover|loan|Bureau/);
    assert.deepEqual((await saved()).notes.map(n=>n.id),['terrace-tip']);
    await page.screenshot({path:resolve(directory,'drone-'+width+'-tip.jpg'),quality:87});
    await press('Find the guard');
    await page.clock.runFor(2100);
    await modal.locator('#drone-contact').click();
    await page.clock.runFor(50);
    assert.equal((await saved()).guardSeen,true);
    assert.match(await modal.innerText(),/Civic Records front door/);
    const marker=await modal.locator('#drone-contact').boundingBox();
    assert.ok(marker && marker.x>=0 && marker.y>=0 && marker.x+marker.width<=width && marker.y+marker.height<=height);
    await page.screenshot({path:resolve(directory,'drone-'+width+'-guard.jpg'),quality:87});
    await button('Close drone view').click();
    await page.locator('#journal-toggle').click();
    await button('Open file for District Office guard').click();
    assert.match(await page.locator('#entries').innerText(),/Seen at his post/);
    assert.doesNotMatch(await page.locator('#entries').innerText(),/Arthur|Reilly/);
    await button('Look at the entrance').click();
    await page.clock.runFor(2100);await press('Watch');await press('Back to the café');
    await page.clock.runFor(2100);await press('Join them on foot');
    assert.equal(await page.locator('#plate').getAttribute('src'),'plates/cafe.webp');
    assert.deepEqual(errors,[]);
    console.log('SCOUT DRONE PASS',width+'x'+height,'interruption, quote, guard at his door, journal, on-foot return');
  } finally { await context.close(); }
};
