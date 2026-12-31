// Mata: árvores de verdade em volta da câmera e, dali em diante, fotos delas tiradas na abertura
// do jogo (três alturas de vista), sempre viradas para a câmera.

import * as THREE from 'three';
import { valueNoise } from '../../core/math';
import { City, HALF, World } from '../gera';
import type { Rails } from '../malha';
import { Model, Pool } from './modelos';

const CELL = 256;
const GAP = 11.5;
export const KINDS = ['mata', 'araucaria', 'ipe', 'palmeira', 'arbusto'] as const;
const ROWS = KINDS.length;

export interface Tree {
  x: number;
  y: number;
  z: number;
  s: number;
  rot: number;
  kind: number;
  tint: number;
}

const VIEWS = [0.12, 0.62, 1.2];
const SHOT = 256;

function photograph(renderer: THREE.WebGLRenderer, models: Model[]): { tex: THREE.Texture; dims: { w: number; h: number }[] } {
  const rt = new THREE.WebGLRenderTarget(SHOT * VIEWS.length, SHOT * ROWS, { generateMipmaps: true, minFilter: THREE.LinearMipmapLinearFilter, colorSpace: THREE.SRGBColorSpace });
  const scene = new THREE.Scene();
  scene.add(new THREE.HemisphereLight(0xffffff, 0x9a9a88, 2.0));
  const sun = new THREE.DirectionalLight(0xffffff, 1.7);
  sun.position.set(0.4, 1, 0.5);
  scene.add(sun);
  const cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0.1, 200);
  const old = { rt: renderer.getRenderTarget(), clear: renderer.getClearColor(new THREE.Color()), alpha: renderer.getClearAlpha(), tone: renderer.toneMapping, auto: renderer.autoClear };
  renderer.toneMapping = THREE.NoToneMapping;
  renderer.setClearColor(0x4f6d35, 0);
  renderer.setRenderTarget(rt);
  renderer.clear();
  renderer.autoClear = false;
  const dims: { w: number; h: number }[] = [];
  models.forEach((m, k) => {
    const g = new THREE.Group();
    for (const p of m.parts) g.add(new THREE.Mesh(p.geo, p.mat));
    scene.add(g);
    const r = Math.max(m.size.x, m.size.z) / 2;
    const half = Math.max(m.size.y / 2, r) * 1.03;
    dims.push({ w: half * 2, h: half * 2 });
    VIEWS.forEach((v, i) => {
      cam.left = -half;
      cam.right = half;
      cam.top = half;
      cam.bottom = -half;
      cam.position.set(0, m.size.y / 2 + Math.sin(v) * 60, Math.cos(v) * 60);
      cam.up.set(0, 1, 0);
      cam.lookAt(0, m.size.y / 2, 0);
      cam.updateProjectionMatrix();
      renderer.setViewport(i * SHOT, k * SHOT, SHOT, SHOT);
      renderer.setScissor(i * SHOT, k * SHOT, SHOT, SHOT);
      renderer.setScissorTest(true);
      rt.viewport.set(i * SHOT, k * SHOT, SHOT, SHOT);
      rt.scissor.set(i * SHOT, k * SHOT, SHOT, SHOT);
      rt.scissorTest = true;
      renderer.setRenderTarget(rt);
      renderer.render(scene, cam);
    });
    scene.remove(g);
  });
  renderer.setScissorTest(false);
  renderer.setRenderTarget(old.rt);
  renderer.setClearColor(old.clear, old.alpha);
  renderer.toneMapping = old.tone;
  renderer.autoClear = old.auto;
  return { tex: rt.texture, dims };
}

export class Forest {
  readonly group = new THREE.Group();
  private cells = new Map<string, { trees: Tree[]; mesh: THREE.Mesh | null; dirty: boolean }>();
  private pools: Pool[];
  private mat: THREE.ShaderMaterial;
  private quad: THREE.BufferGeometry;
  private n = valueNoise(77);
  private last = new THREE.Vector3(1e9, 0, 0);
  private cityTrees = new Map<number, { x: number; z: number; s: number }[]>();
  near = 130;
  far = 2300;
  /** Rua, quadra ou largo: ali só crescem as árvores da cidade. */
  paved: (x: number, z: number) => boolean = () => false;

  constructor(renderer: THREE.WebGLRenderer, private world: World, private rails: Rails, models: Model[]) {
    this.pools = models.map((m) => new Pool(m, 900));
    for (const p of this.pools) this.group.add(p.group);
    const { tex, dims } = photograph(renderer, models);
    const q = new THREE.BufferGeometry();
    q.setAttribute('position', new THREE.Float32BufferAttribute([-0.5, 0, 0, 0.5, 0, 0, 0.5, 1, 0, -0.5, 1, 0], 3));
    q.setIndex([0, 1, 2, 0, 2, 3]);
    this.quad = q;
    this.mat = new THREE.ShaderMaterial({
      fog: true,
      uniforms: THREE.UniformsUtils.merge([
        THREE.UniformsLib.fog,
        { uAtlas: { value: null }, uCam: { value: new THREE.Vector3() }, uNear: { value: 130 }, uLight: { value: new THREE.Color() }, uDims: { value: dims.map((d) => new THREE.Vector2(d.w, d.h)) }, uH: { value: models.map((m) => m.size.y) } },
      ]),
      vertexShader: `
        attribute vec4 aPos; attribute vec3 aVar;
        uniform vec3 uCam; uniform float uNear; uniform vec2 uDims[${ROWS}]; uniform float uH[${ROWS}];
        varying vec2 vUv; varying vec3 vTint; varying float vShade; varying float vCut;
        #include <fog_pars_vertex>
        void main(){
          int k = int(aVar.x + 0.5);
          vec2 dim = uDims[k];
          float hh = uH[k];
          vec3 base = aPos.xyz + vec3(0.0, hh * 0.5 * aPos.w, 0.0);
          vec3 to = uCam - base;
          float dist = length(to); to /= dist;
          float el = asin(clamp(to.y, -1.0, 1.0));
          float view = el < 0.37 ? 0.0 : el < 0.9 ? 1.0 : 2.0;
          vec3 right = normalize(vec3(to.z, 0.0, -to.x) + vec3(0.0001, 0.0, 0.0));
          vec3 up = normalize(cross(to, right));
          float s = aPos.w * step(uNear, distance(uCam, aPos.xyz));
          vec3 p = base + (right * position.x * dim.x + up * (position.y - 0.5) * dim.y) * s;
          vec2 uv = vec2(position.x + 0.5, position.y);
          uv = mix(vec2(0.01), vec2(0.99), uv);
          if (aVar.z > 0.5) uv.x = 1.0 - uv.x;
          vUv = (uv + vec2(view, float(k))) * vec2(1.0 / ${VIEWS.length}.0, 1.0 / ${ROWS}.0);
          float t = aVar.y;
          vTint = mix(vec3(0.8, 0.88, 0.8), vec3(1.16, 1.08, 0.92), t);
          vCut = mix(0.42, 0.1, smoothstep(180.0, 1300.0, dist));
          vShade = 0.8 + 0.26 * position.y;
          vec4 mvPosition = viewMatrix * vec4(p, 1.0);
          gl_Position = projectionMatrix * mvPosition;
          #include <fog_vertex>
        }`,
      fragmentShader: `
        uniform sampler2D uAtlas; uniform vec3 uLight; varying vec2 vUv; varying vec3 vTint; varying float vShade; varying float vCut;
        #include <fog_pars_fragment>
        void main(){
          vec4 c = texture2D(uAtlas, vUv);
          if (c.a < vCut) discard;
          gl_FragColor = vec4(c.rgb / max(c.a, 0.25) * vTint * vShade * uLight, 1.0);
          #include <tonemapping_fragment>
          #include <colorspace_fragment>
          #include <fog_fragment>
        }`,
    });
    this.mat.uniforms.uAtlas.value = tex;
  }

  setCityTrees(city: City, list: { x: number; z: number; s: number }[]): void {
    this.cityTrees.set(city.id, list);
    const r = Math.max(city.radius * 1.3, ...list.map((t) => Math.hypot(t.x - city.x, t.z - city.z) + 40));
    this.invalidate(city.x - r, city.z - r, city.x + r, city.z + r);
  }

  invalidate(x0: number, z0: number, x1: number, z1: number): void {
    for (const [k, c] of this.cells) {
      const [ix, iz] = k.split(',').map(Number);
      if (ix * CELL < x1 + 30 && (ix + 1) * CELL > x0 - 30 && iz * CELL < z1 + 30 && (iz + 1) * CELL > z0 - 30) c.dirty = true;
    }
    this.last.set(1e9, 0, 0);
  }

  private grow(ix: number, iz: number): Tree[] {
    const out: Tree[] = [];
    const x0 = ix * CELL;
    const z0 = iz * CELL;
    if (Math.abs(x0 + CELL / 2) > HALF || Math.abs(z0 + CELL / 2) > HALF) return out;
    const segs = this.rails.segsNear(x0, z0, x0 + CELL, z0 + CELL, 40);
    const clear = (x: number, z: number, s: number): boolean => {
      for (const g of segs) {
        const dx = g.bx - g.ax;
        const dz = g.bz - g.az;
        const t = Math.max(0, Math.min(1, ((x - g.ax) * dx + (z - g.az) * dz) / (dx * dx + dz * dz)));
        const w = g.wl < 0 ? (g.ay > this.world.height(x, z) ? 9 : 0) : g.wl + 9;
        if (Math.hypot(g.ax + dx * t - x, g.az + dz * t - z) < w + s * 2) return false;
      }
      return true;
    };
    for (let i = 0; i < CELL / GAP; i += 1) for (let j = 0; j < CELL / GAP; j += 1) {
      const a = this.n(ix * 91.7 + i * 3.31 + 0.5, iz * 57.3 + j * 7.17 + 0.5);
      const b = this.n(ix * 33.1 + i * 9.13 + 0.5, iz * 71.9 + j * 2.77 + 0.5);
      const c = this.n(ix * 17.9 + i * 5.77 + 0.5, iz * 13.3 + j * 11.9 + 0.5);
      const x = x0 + (i + a) * GAP;
      const z = z0 + (j + b) * GAP;
      const f = this.world.forest(x, z);
      // Árvores soltas no pasto, além da mata fechada.
      if (c > f * 0.72 + 0.012) continue;
      const y = this.world.height(x, z);
      if (y < 1.5) continue;
      const s = 0.62 + b * 0.55;
      if (f < 0.05 && this.world.cityAt(x, z, 30)) continue;
      if (this.world.cityAt(x, z, 700) && this.paved(x, z)) continue;
      if (segs.length && !clear(x, z, s)) continue;
      // Araucária na serra, palmeira perto do mar, ipê salpicado, arbusto nas bordas.
      const pick = this.n(x * 2.9 + 7, z * 3.7 + 3);
      const patch = this.n(x / 190, z / 190);
      const kind = f < 0.3 && b > 0.5 ? 4 : pick > 0.955 ? 2 : patch * 0.6 + a * 0.4 < (y > 70 ? 0.52 : y > 42 ? 0.24 : 0.05) ? 1 : y < 17 && patch > 0.56 ? 3 : 0;
      out.push({ x, y: y - 0.15, z, s: kind === 4 ? s * 1.3 : s, rot: a * 6.28, kind, tint: this.n(x * 1.7, z * 2.3) });
    }
    for (const [id, list] of this.cityTrees) {
      const city = this.world.cities[id];
      for (const t of list) if (t.x >= x0 && t.x < x0 + CELL && t.z >= z0 && t.z < z0 + CELL && clear(t.x, t.z, 0.4)) {
        const q = this.n(t.x * 5.3, t.z * 4.1);
        out.push({ x: t.x, y: city.y + 0.1, z: t.z, s: t.s, rot: (t.x * 7.7) % 6.28, kind: q > 0.74 ? 2 : q < 0.24 ? 3 : 0, tint: this.n(t.x * 3.1, t.z * 1.9) });
      }
    }
    return out;
  }

  private meshOf(trees: Tree[]): THREE.Mesh | null {
    if (!trees.length) return null;
    const geo = new THREE.InstancedBufferGeometry();
    geo.index = this.quad.index;
    geo.setAttribute('position', this.quad.getAttribute('position'));
    const p = new Float32Array(trees.length * 4);
    const v = new Float32Array(trees.length * 3);
    const box = new THREE.Box3();
    const q = new THREE.Vector3();
    trees.forEach((t, i) => {
      p.set([t.x, t.y, t.z, t.s], i * 4);
      v.set([t.kind, t.tint, t.rot > 3 ? 1 : 0], i * 3);
      box.expandByPoint(q.set(t.x, t.y, t.z));
    });
    geo.setAttribute('aPos', new THREE.InstancedBufferAttribute(p, 4));
    geo.setAttribute('aVar', new THREE.InstancedBufferAttribute(v, 3));
    geo.instanceCount = trees.length;
    geo.boundingSphere = box.getBoundingSphere(new THREE.Sphere());
    geo.boundingSphere.radius += 18;
    const m = new THREE.Mesh(geo, this.mat);
    m.matrixAutoUpdate = false;
    return m;
  }

  update(cam: THREE.Vector3, light: THREE.Color, budget = 3): void {
    this.mat.uniforms.uCam.value.copy(cam);
    this.mat.uniforms.uNear.value = this.near;
    this.mat.uniforms.uLight.value.copy(light);
    const cx = Math.floor(cam.x / CELL);
    const cz = Math.floor(cam.z / CELL);
    const R = Math.ceil(this.far / CELL);
    const t0 = performance.now();
    const todo: { ix: number; iz: number; d: number }[] = [];
    for (let i = -R; i <= R; i += 1) for (let j = -R; j <= R; j += 1) {
      const d = Math.hypot(i, j);
      if (d > R) continue;
      const c = this.cells.get(`${cx + i},${cz + j}`);
      if (!c || c.dirty) todo.push({ ix: cx + i, iz: cz + j, d });
    }
    todo.sort((a, b) => a.d - b.d);
    let grown = false;
    for (const q of todo) {
      const key = `${q.ix},${q.iz}`;
      const old = this.cells.get(key);
      if (old?.mesh) {
        this.group.remove(old.mesh);
        old.mesh.geometry.dispose();
      }
      const trees = this.grow(q.ix, q.iz);
      const mesh = this.meshOf(trees);
      if (mesh) this.group.add(mesh);
      this.cells.set(key, { trees, mesh, dirty: false });
      if (q.d < 2) grown = true;
      if (performance.now() - t0 > budget) break;
    }
    for (const [k, c] of this.cells) {
      const [ix, iz] = k.split(',').map(Number);
      const d = Math.hypot(ix - cx, iz - cz);
      if (c.mesh) c.mesh.visible = d <= R;
      if (d > R + 5) {
        if (c.mesh) {
          this.group.remove(c.mesh);
          c.mesh.geometry.dispose();
        }
        this.cells.delete(k);
      }
    }
    if (grown || cam.distanceToSquared(this.last) > 14 * 14) {
      this.last.copy(cam);
      this.fillNear(cam);
      // O anel de troca acompanha a última lista de árvores próximas.
    }
    this.mat.uniforms.uCam.value.copy(cam);
  }

  private fillNear(cam: THREE.Vector3): void {
    for (const p of this.pools) p.begin();
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const pos = new THREE.Vector3();
    const sc = new THREE.Vector3();
    const reach = this.near + 15;
    const R = Math.ceil(reach / CELL);
    const cx = Math.floor(cam.x / CELL);
    const cz = Math.floor(cam.z / CELL);
    if (cam.y - this.world.heightFast(cam.x, cam.z) < reach) for (let i = -R; i <= R; i += 1) for (let j = -R; j <= R; j += 1) {
      const c = this.cells.get(`${cx + i},${cz + j}`);
      if (!c) continue;
      for (const t of c.trees) {
        const d = Math.hypot(t.x - cam.x, t.y - cam.y, t.z - cam.z);
        // Árvore colada na câmera taparia o trem.
        if (d > reach || d < 15) continue;
        m.compose(pos.set(t.x, t.y, t.z), q.setFromAxisAngle(up, t.rot), sc.setScalar(t.s));
        this.pools[t.kind].add(m);
      }
    }
    for (const p of this.pools) p.end();
  }

  count(): number {
    let n = 0;
    for (const c of this.cells.values()) n += c.trees.length;
    return n;
  }
}
