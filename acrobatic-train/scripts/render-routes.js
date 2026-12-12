import { createHarness } from './browser-harness.js';
import { ProgressStore } from '../src/core/progress-store.js';
import { ALL_LEVELS } from '../src/levels/level-config.js';
import { TRAIN_CATALOG } from '../src/entities/train-factory.js';
import { SHOP_KEYS } from '../src/core/shop-state.js';
import { writeFile, mkdir } from 'node:fs/promises';

const h = await createHarness({defaultRunId:'express',port:'3196'});
const progress = new ProgressStore();
for(const {id} of ALL_LEVELS.slice(0,9)) progress.complete({levelId:id,score:1,timeS:40,eventId:id});
const shots = [
  [[-3,4,5],[17,4,-10]], [[-9,4,4],[3,0.5,0]], [[-11,3,4],[2,2,0]],
  [[-12,3,-6],[0,1,0]], [[-15,4,4],[0,2,0]], [[-16,4,-6],[0,2,0]],
  [[-9,3,-3],[2,2,0]], [[-15,4,-7],[0,1,0]], [[-12,3,4],[0,2,0]],
  [[-8,3,2],[2,1,0]], [[-15,3,7],[0,1,0]], [[-12,3,-4],[0,2,0]]
];
try {
  await h.start();
  h.browser.on('context',c=>c.on('page',p=>p.on('pageerror',console.error)));
  const ids=Object.keys(TRAIN_CATALOG);
  const {page,errors}=await h.context({viewport:{width:640,height:360}},JSON.stringify(progress.data),false,{[SHOP_KEYS.owned]:JSON.stringify(ids)});
  page.on('console',msg=>{if(msg.type()==='error') console.error(msg.text())});
  await page.evaluate(()=>window.__TRAIN_TEST_CONFIG__.renderIntervalMs=1000000);
  await mkdir('assets/images/routes',{recursive:true});
  async function photo(file,position,target,fov) {
    const data=await page.evaluate(async args=>{
      const hooks=window.__TRAIN_TEST_HOOKS__;
      await hooks.assets();
      return hooks.photo(...args);
    },[position,target,fov]);
    await writeFile(file,Buffer.from(data.split(',')[1],'base64'));
  }
  for(const level of ALL_LEVELS){
    await page.evaluate(id=>{ const hooks=window.__TRAIN_TEST_HOOKS__; hooks.menu(); hooks.startLevel(id); hooks.step(1); },level.id);
    const [position,target]=shots[level.number-1];
    const x=level.number===1 ? 0 : level.encounters[0].s;
    await photo('assets/images/routes/'+level.id+'.jpg',[position[0]+x,...position.slice(1)],[target[0]+x,...target.slice(1)],54);
    console.log(level.id);
  }
  await page.evaluate(()=>{ const hooks=window.__TRAIN_TEST_HOOKS__; hooks.menu(); hooks.chooseLevel('level-01'); hooks.menu(); });
  for (const id of ids) {
    const chosen=(await h.snapshot(page)).shop.selected;
    if (chosen!==id) throw Error(chosen+' expected '+id);
    await photo('assets/images/trains/'+id+'-muse.jpg',[8,4.6,9],[0,1.5,0],32);
    await page.click('#next-train');
  }
  if(errors.length)throw Error(errors.join(','));
} finally {await h.close()}
