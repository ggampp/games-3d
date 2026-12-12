import assert from 'node:assert/strict';
import { createHarness } from './browser-harness.js';
import { EXPRESS_ROUTES } from '../tests/helpers/routes.js';
import { EXCURSIONS } from '../src/levels/level-config.js';
import { TRAIN_CATALOG } from '../src/entities/train-factory.js';
import { SHOP_KEYS } from '../src/core/shop-state.js';
const h = await createHarness({defaultRunId:'express',port:'3199'});
try {
  await h.start();
  h.browser.on('context',c=>c.on('page',p=>p.on('pageerror',console.error)));
  const ids = Object.keys(TRAIN_CATALOG);
  const { page,errors } = await h.context({viewport:{width:1120,height:700}},null,false,
    {[SHOP_KEYS.owned]: JSON.stringify(ids)});
  const assets = () => page.evaluate(()=>window.__TRAIN_TEST_HOOKS__.assets());
  page.setDefaultTimeout(15000);
  await page.click('#start-game-btn');
  await page.waitForFunction(()=>[...document.querySelectorAll('.campaign-level img')].every(img=>img.naturalWidth));
  await h.capture(page,'map');
  await page.setViewportSize({width:390,height:844});
  await page.click('[data-filter=extra]');
  assert.equal(await page.locator('.campaign-level:visible').count(),3);
  await h.capture(page,'mobile');
  await page.setViewportSize({width:960,height:540});
  const {samples}=await assets();
  for (const key of ['launch','bigLand','point','clack','crash','gateBell','wagonAlert','trophy']) assert.ok(samples.includes(key),key);
  await page.click('[data-level-id=level-10]');
  await page.click('#briefing-start-btn');
  const seen = new Set();
  for (const level of EXCURSIONS) {
    if (level.number>10) await page.click('#level-next-btn');
    if (level.number>10) await page.click('#briefing-start-btn');
    await page.evaluate(()=>window.__TRAIN_TEST_CONFIG__.renderIntervalMs=800);
    for (const id of (await assets()).models) seen.add(id);
    await h.until(page,38);
    await h.capture(page,level.id);
    const state = await h.replay(page,EXPRESS_ROUTES[level.id],level.lengthM);
    assert.equal(state.progress.highestUnlockedLevel,1);
    assert.equal(state.progress.results[level.id].completions,1);
  }
  for (const id of ['panel','boom','gem','ring','pole','wagon','barrier','ramp','pine','station','rock','signal','tower'])
    assert.ok(seen.has(id),id);
  await page.click('#level-menu-btn');
  await page.click('#map-menu-btn');
  for (const id of ids) {
    const state=await assets();
    assert.ok(state.models.includes(id),id);
    await page.click('#next-train');
  }
  assert.deepEqual(errors,[]);
  console.log('Passed: 3 routes, 7 train changes, 8 decoded effects, 13 track and scenery models');
} finally { await h.close(); }
