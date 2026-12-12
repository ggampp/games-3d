import * as THREE from '../../node_modules/three/build/three.module.js';
import { createRng } from '../core/rng.js';
import { segAt } from '../entities/track.js';

// Only batches near the player are submitted, even on a single 1650 m straight.
export function alpineGrove(segment, models, level) {
  const random = createRng((level?.seed || 'forest') + ':' + segment.s0);
  const root = new THREE.Group();
  const dummy = new THREE.Object3D();
  const batches = [];
  const snowy = [5,8,12].includes(level?.number);
  const yard = [4,6,9,11].includes(level?.number);
  for (let start = 0; start < segment.len; start += 100) {
    const end = Math.min(start + 100, segment.len);
    const group = new THREE.Group();
    root.add(group);
    batches.push({ group, from: segment.s0 + start, to: segment.s0 + end });
    const rows = new Map();
    function place(id, u, lateral, width, height, depth, heading, tint = 0xffffff) {
      const p = segAt(segment, u);
      dummy.position.set(p.x - Math.sin(p.h)*lateral, height/2 - (id === 'pine' ? height*0.14 : id === 'rock' ? height*0.2 : 0.04), p.z + Math.cos(p.h)*lateral);
      dummy.scale.set(width,height,depth);
      dummy.rotation.y = heading - p.h;
      dummy.updateMatrix();
      if (!rows.has(id)) rows.set(id, []);
      rows.get(id).push({matrix:dummy.matrix.clone(), tint});
    }
    const count = Math.ceil((end-start)/(yard ? 8 : 4.4));
    for (let i=0; i<count; i++) {
      const u = start + random()*(end-start);
      const side = i%2 ? 1 : -1;
      const offset = 13 + random()**2 * 32;
      const h = 5 + random()*9 + offset*0.1;
      const tint = snowy ? 0xbde9ff : random() < 0.25 ? 0xffb462 : 0xffffff;
      place('pine', u, side*offset, h*0.49, h, h*0.46, random()*6, tint);
      const r = 0.6 + random()**2*3;
      place('rock', u, side*(7.3+r+random()*9), r*1.6, r, r, random()*6, snowy ? 0xbbe1ff : 0xffffff);
    }
    if (end-start > 40) {
      const side = batches.length%2 ? 1 : -1;
      place('signal',start+26,side*5.9,0.85,4.7,0.8,-Math.PI/2);
      if (yard || batches.length%3 === 0) place('tower',start+36,side*11,5,12,5,0);
    }
    for (const [id, entries] of rows) {
      models.use(id, root, template => {
        const mesh = new THREE.InstancedMesh(template.geometry, template.material, entries.length);
        mesh.userData.sharedModel = true;
        mesh.name = template.name;
        mesh.castShadow = mesh.receiveShadow = true;
        entries.forEach(({matrix,tint},i) => {
          mesh.setMatrixAt(i,matrix);
          mesh.setColorAt(i,new THREE.Color(tint));
        });
        group.add(mesh);
      });
    }
  }
  if (segment.s0 < 0) {
    const x = -segment.s0;
    models.fit('station', root, root, [12,15,9], [x+18,7.5,-11], {axis:'x'});
    if (level) models.fit('station', root, root, [14,16,9], [x+level.lengthM,8,12], {axis:'x',reverse:true});
  }
  return {
    root,
    update(distance) {
      for (const {group,from,to} of batches) group.visible = distance > from-290 && distance < to+40;
    },
    dispose() {
      root.removeFromParent();
      root.traverse(o => { if (o.isInstancedMesh) o.dispose(); });
    }
  };
}

export function ballastTexture() {
  const rng = createRng('ballast');
  const pixels = new Uint8Array(256*256*4);
  for (let i=0; i<pixels.length; i+=4) {
    const v = 70 + rng()*155;
    pixels.set([v,v*0.96,v*0.9,255],i);
  }
  const map = new THREE.DataTexture(pixels,256,256);
  map.wrapS = map.wrapT = THREE.RepeatWrapping;
  map.repeat.y = 3;
  map.generateMipmaps = true;
  map.minFilter = THREE.LinearMipmapLinearFilter;
  map.magFilter = THREE.LinearFilter;
  map.needsUpdate = true;
  return map;
}
