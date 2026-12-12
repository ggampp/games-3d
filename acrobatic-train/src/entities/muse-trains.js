import * as THREE from '../../node_modules/three/build/three.module.js';
import { GLTFLoader } from '../../node_modules/three/examples/jsm/loaders/GLTFLoader.js';
import { disposeObject } from '../scene/resources.js';

// Each optimized GLB has one textured mesh. Normalize once so gameplay dimensions,
// moving pivots and rail alignment are independent of the generator's coordinate system.
export class MuseAssets {
  #models = new Map();
  #loader = new GLTFLoader();
  #closed = false;

  async #decode(id) {
    const url = new URL('../../assets/models/' + id + '.glb', import.meta.url);
    const { scene } = await this.#loader.loadAsync(url.href);
    const source = scene.getObjectByProperty('isMesh', true);
    scene.updateMatrixWorld();
    const { geometry, material } = source;
    geometry.applyMatrix4(source.matrixWorld);
    geometry.center();
    geometry.computeBoundingBox();
    const size = geometry.boundingBox.getSize(new THREE.Vector3());
    geometry.scale(1 / size.x, 1 / size.y, 1 / size.z);
    material.side = THREE.FrontSide;
    if (id === 'pine' || id === 'rock') material.side = THREE.DoubleSide;
    if (id === 'gem' || id === 'ring' || id === 'pole') {
      material.emissiveMap = material.map;
      material.emissive.setScalar(id === 'pole' ? 0.32 : 0.95);
    }
    const template = new THREE.Mesh(geometry, material);
    template.name = 'muse-' + id;
    template.castShadow = template.receiveShadow = true;
    return { template, size };
  }

  async use(id, root, install) {
    if (!this.#models.has(id)) this.#models.set(id, this.#decode(id));
    try {
      const {template, size} = await this.#models.get(id);
      if (this.#closed || !root.parent) return;
      install(template, size);
    } catch (error) {
      console.warn('Modelo procedural mantido', id, error);
    }
  }

  fit(id, root, parent, dimensions, center, { hide = [], axis = 'z', reverse = false, ready } = {}) {
    return this.use(id, root, (template, size) => {
      const mesh = template.clone();
      mesh.userData.sharedModel = true;
      const [x,y,z] = dimensions;
      const turn = axis === 'x' ? size.z > size.x : size.x > size.z;
      mesh.rotation.y = (turn ? Math.PI / 2 : 0) + (reverse ? Math.PI : 0);
      mesh.scale.set(turn ? z : x, y, turn ? x : z);
      mesh.position.set(...center);
      for (const old of hide) old.visible = false;
      parent.add(mesh);
      ready?.(mesh);
    });
  }

  attach(id, fallback, bogies, { CAR_LEN, CAR_W, RAIL_TOP }) {
    const height = id === 'steam' ? 2.85 : id === 'aurora' ? 2 : 2.4;
    return this.fit(id, fallback, fallback, [CAR_LEN, height, CAR_W], [0, RAIL_TOP + height/2, 0], {
      hide: [...fallback.children, ...bogies], axis: 'x', reverse: id === 'steam'
    });
  }

  async ready() {
    await Promise.all(this.#models.values());
  }

  dispose() {
    this.#closed = true;
    for (const pending of this.#models.values()) {
      pending.then(({template}) => {
        const { textures } = disposeObject(template);
        for (const image of new Set([...textures].map(t => t.image))) image?.close?.();
      }, () => {});
    }
    this.#models.clear();
  }
}
