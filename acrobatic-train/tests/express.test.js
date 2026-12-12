import test from 'node:test';
import assert from 'node:assert/strict';
import { ProgressStore } from '../src/core/progress-store.js';
import { EXCURSIONS, validateLevel } from '../src/levels/level-config.js';
import { TRAIN_CATALOG } from '../src/entities/train-factory.js';
import { traverse } from './helpers/traversal.js';
import { EXPRESS_ROUTES } from './helpers/routes.js';

test('Every express route has a traversable ground line for all locomotives', () => {
  for (const level of EXCURSIONS) {
    assert.deepEqual(validateLevel(level), []);
    for (const trainId of Object.keys(TRAIN_CATALOG)) for (const fps of [30,60,120]) {
      const result = traverse(level, EXPRESS_ROUTES[level.id], {trainId, fps});
      assert.equal(result.mode, 'levelComplete', level.id + ' ' + result.reason);
      assert.equal(result.metrics.stuntsLanded, 0);
    }
  }
});

test('Specials save independently and cannot give campaign unlocks or trophy', () => {
  let raw;
  const storage = { getItem: () => raw, setItem: (_,value) => { raw = value; } };
  const p = new ProgressStore(storage);
  for (const level of EXCURSIONS) {
    assert.ok(p.complete({levelId:level.id,score:100,timeS:42,eventId:level.id}));
  }
  const next = new ProgressStore(storage);
  assert.equal(next.snapshot().results['level-12'].bestScore,100);
  assert.equal(next.continueLevelId(),'level-01');
  assert.equal(next.canPlay('level-02'),false);
  assert.equal(next.warning,'');
  for (let n=1; n<=9; n++) {
    assert.equal(next.hasTrophy(),false);
    assert.ok(next.complete({levelId:'level-0'+n,score:0,timeS:42,eventId:'main'+n}));
  }
  assert.equal(new ProgressStore(storage).hasTrophy(),true);
});
