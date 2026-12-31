// Estações: plataformas, prédio, abrigos, gare das grandes, gente esperando e placas.

import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { makeLabel } from '../../render/trackMesh';
import { STATION_SIZES } from '../catalogo';
import type { Sim, Station, StationPlan } from '../sim';
import { Model, Pool } from './modelos';

export interface StationModels {
  small: Model;
  mid: Model;
  big: Model;
  shelter: Model;
  shed: Model;
  shedEnd: Model;
  lamp: Model;
  bench: Model;
  warehouse: Model;
  car: Model;
  tree: Model;
}

const PEOPLE = 700;
const CLOTHES = [0x7a1f2b, 0x1f5c5a, 0xd9b45a, 0x3b5b7a, 0xeadfc6, 0x8a6a48, 0xb5553a, 0x4f6b3a, 0x2f3b4a, 0xc98a9a];
const SKIN = [0xe8c39e, 0xc68c5a, 0x8d5a3b, 0xf0d2b6, 0x5f3d28];

const stone = new THREE.MeshLambertMaterial({ color: 0xb9ae9a });
const top = new THREE.MeshLambertMaterial({ color: 0xcfc2aa });
const edge = new THREE.MeshLambertMaterial({ color: 0xe9c863 });
const hedge = new THREE.MeshLambertMaterial({ color: 0x4f7a34 });
const asphalt = new THREE.MeshLambertMaterial({ color: 0x5f5d59 });
const yard = new THREE.MeshLambertMaterial({ color: 0xb9ac95, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -8 });

function put(g: THREE.Group, m: Model, x: number, y: number, z: number, rot = 0, s = 1): void {
  for (const p of m.parts) {
    const q = new THREE.Mesh(p.geo, p.mat);
    q.position.set(x, y, z);
    q.rotation.y = rot;
    q.scale.setScalar(s);
    q.castShadow = !(p.mat as THREE.Material).transparent;
    q.receiveShadow = true;
    if ((p.mat as THREE.Material).transparent) q.renderOrder = 3;
    g.add(q);
  }
}
function slab(g: THREE.Group, w: number, h: number, d: number, x: number, y: number, z: number, m: THREE.Material): void {
  const q = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m);
  q.userData.own = true;
  q.position.set(x, y, z);
  q.receiveShadow = true;
  g.add(q);
}

/** Junta as peças por material: uma estação inteira em poucas chamadas de desenho. */
function bake(g: THREE.Group): THREE.Group {
  const by = new Map<THREE.Material, THREE.BufferGeometry[]>();
  const out = new THREE.Group();
  for (const c of [...g.children]) {
    const m = c as THREE.Mesh;
    if (!m.isMesh) {
      out.add(c);
      continue;
    }
    m.updateMatrix();
    const geo = m.geometry.clone().applyMatrix4(m.matrix);
    if (!geo.getAttribute('color')) geo.setAttribute('color', new THREE.BufferAttribute(new Float32Array(geo.getAttribute('position').count * 3).fill(1), 3));
    if (m.userData.own) m.geometry.dispose();
    const l = by.get(m.material as THREE.Material);
    if (l) l.push(geo);
    else by.set(m.material as THREE.Material, [geo]);
  }
  for (const [mat, geos] of by) {
    const m = new THREE.Mesh(mergeGeometries(geos)!, mat);
    geos.forEach((q) => q.dispose());
    m.userData.own = true;
    m.castShadow = !mat.transparent && mat !== yard;
    m.receiveShadow = true;
    if (mat.transparent) m.renderOrder = 3;
    out.add(m);
  }
  return out;
}

/** Poste e banco leves, repetidos às dezenas em cada plataforma. */
export function lampModel(): Model {
  const iron = new THREE.MeshLambertMaterial({ color: 0x2f4a48 });
  const glass = new THREE.MeshLambertMaterial({ color: 0xffe9b8, emissive: 0x5a4420 });
  const parts = [
    { geo: mergeGeometries([new THREE.CylinderGeometry(0.07, 0.12, 6.4, 6).translate(0, 3.2, 0), new THREE.BoxGeometry(1.7, 0.09, 0.09).translate(0.8, 6.3, 0), new THREE.ConeGeometry(0.42, 0.3, 8).translate(1.5, 6.2, 0)])!, mat: iron, name: '' },
    { geo: new THREE.SphereGeometry(0.2, 8, 6).translate(1.5, 6.02, 0), mat: glass, name: '' },
  ];
  return { parts, size: new THREE.Vector3(2, 6.4, 1), missing: false };
}
export function benchModel(): Model {
  const wood = new THREE.MeshLambertMaterial({ color: 0x8a5f3c });
  const geo = mergeGeometries([new THREE.BoxGeometry(2.1, 0.1, 0.55).translate(0, 0.48, 0), new THREE.BoxGeometry(2.1, 0.5, 0.08).translate(0, 0.8, -0.26), new THREE.BoxGeometry(0.1, 0.46, 0.5).translate(-0.9, 0.23, 0), new THREE.BoxGeometry(0.1, 0.46, 0.5).translate(0.9, 0.23, 0)])!;
  return { parts: [{ geo, mat: wood, name: '' }], size: new THREE.Vector3(2.1, 1, 0.6), missing: false };
}

export class StationsView {
  readonly group = new THREE.Group();
  readonly ghost = new THREE.Group();
  private views = new Map<number, THREE.Group>();
  private bodies: THREE.InstancedMesh;
  private heads: THREE.InstancedMesh;
  private glow: THREE.Points;
  private tick = 0;

  constructor(private sim: Sim, private m: StationModels) {
    const body = new THREE.CapsuleGeometry(0.24, 0.72, 3, 8).translate(0, 0.6, 0);
    this.bodies = new THREE.InstancedMesh(body, new THREE.MeshLambertMaterial(), PEOPLE);
    this.heads = new THREE.InstancedMesh(new THREE.SphereGeometry(0.19, 10, 8), new THREE.MeshLambertMaterial(), PEOPLE);
    for (const q of [this.bodies, this.heads]) {
      q.count = 0;
      q.castShadow = true;
      q.frustumCulled = false;
    }
    const c = document.createElement('canvas');
    c.width = c.height = 64;
    const x = c.getContext('2d')!;
    const gr = x.createRadialGradient(32, 32, 0, 32, 32, 32);
    gr.addColorStop(0, 'rgba(255,226,160,1)');
    gr.addColorStop(0.3, 'rgba(255,200,110,0.5)');
    gr.addColorStop(1, 'rgba(255,180,90,0)');
    x.fillStyle = gr;
    x.fillRect(0, 0, 64, 64);
    this.glow = new THREE.Points(new THREE.BufferGeometry(), new THREE.PointsMaterial({ map: new THREE.CanvasTexture(c), size: 9, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, opacity: 0, fog: false }));
    this.glow.frustumCulled = false;
    this.group.add(this.bodies, this.heads, this.glow, this.ghost);
  }

  sync(): void {
    for (const [id, g] of this.views) if (!this.sim.stations.has(id)) {
      this.group.remove(g);
      this.free(g);
      this.views.delete(id);
    }
    for (const s of this.sim.stations.values()) if (!this.views.has(s.id)) {
      const g = this.make(s.size, s.side, s.name, s.front);
      g.position.set(s.x, s.y, s.z);
      g.rotation.y = Math.atan2(s.dx, s.dz);
      this.views.set(s.id, g);
      this.group.add(g);
    }
    const pts: number[] = [];
    for (const s of this.sim.stations.values()) {
      const L = STATION_SIZES[s.size].length;
      for (let z = -L / 2 + 14; z <= L / 2 - 14; z += 26) for (const x of [-7.4, 7.4]) pts.push(s.x + s.dx * z + s.dz * x, s.y + 6.6, s.z + s.dz * z - s.dx * x);
    }
    this.glow.geometry.setAttribute('position', new THREE.Float32BufferAttribute(pts, 3));
  }

  rename(id: number): void {
    const g = this.views.get(id);
    if (!g) return;
    this.group.remove(g);
    this.free(g);
    this.views.delete(id);
    this.sync();
  }

  private free(g: THREE.Group): void {
    g.traverse((o) => {
      const m = o as THREE.Mesh;
      if (m.isMesh && m.userData.own) m.geometry.dispose();
    });
  }

  private make(size: number, side: number, name: string, front?: number): THREE.Group {
    const g = new THREE.Group();
    const L = STATION_SIZES[size].length;
    const D = L - 6;
    for (const s of [1, -1]) {
      slab(g, 6.05, 1.5, D, s * 6.975, 0, 0, stone);
      slab(g, 6.05, 0.06, D, s * 6.975, 0.76, 0, top);
      slab(g, 0.5, 0.05, D, s * 4.35, 0.785, 0, edge);
    }
    // Largo atrás da plataforma principal.
    const face = side > 0 ? -Math.PI / 2 : Math.PI / 2;
    if (front) {
      // Na cidade o largo é a própria calçada: vai da plataforma até o asfalto, no comprimento todo.
      const w = front + 2 - 9.9;
      slab(g, w, 0.3, L, side * (9.9 + w / 2), -0.5, 0, yard);
      // Vagas com entrada pela rua.
      for (const [z, d] of [[[-30, 12]], [[44, 20]], [[-41, 14], [43, 14]]][size]) {
        const q = front + 2.4 - 13;
        slab(g, q, 0.05, d, side * (13 + q / 2), -0.33, z, asphalt);
      }
      // Fileira junto à guia: canteiro, poste e banco, fora das vagas e da frente dos prédios.
      const busy = [[[-30, 9], [0, 13]], [[44, 13], [6, 17], [-46, 14]], [[-41, 10], [43, 10], [0, 32]]][size];
      for (let z = -L / 2 + 9, k = 0; z <= L / 2 - 9; z += 9, k += 1) {
        if (busy.some(([m, h]) => Math.abs(z - m) < h)) continue;
        if (k % 3 === 0) put(g, this.m.lamp, side * (front - 2.6), -0.35, z, face + Math.PI / 2, 0.85);
        else {
          slab(g, 2.6, 0.5, 5.2, side * (front - 4), -0.12, z, stone);
          slab(g, 2.1, 0.75, 4.7, side * (front - 4), 0.1, z, hedge);
          put(g, this.m.bench, side * (front - 7), -0.35, z, face);
        }
      }
    } else slab(g, 15, 0.1, Math.min(D, 96), side * 17.6, -0.55, 0, yard);
    if (size === 0) {
      put(g, this.m.small, side * 17.5, -0.5, 0, face, 0.85);
      put(g, this.m.shelter, side * 7.6, 0.78, 32, side > 0 ? Math.PI : 0);
      put(g, this.m.shelter, -side * 7.6, 0.78, 0, side > 0 ? 0 : Math.PI);
      put(g, this.m.car, side * 14, front ? -0.31 : -0.5, -30, 0.2);
    } else if (size === 1) {
      put(g, this.m.mid, side * 18.6, -0.5, 6, face, 1.08);
      put(g, this.m.warehouse, side * 18.5, -0.5, -46, face, 0.9);
      for (const z of [-44, -8, 28, 60]) put(g, this.m.shelter, -side * 7.6, 0.78, z, side > 0 ? 0 : Math.PI);
      for (const z of [40, 56]) put(g, this.m.shelter, side * 7.6, 0.78, z, side > 0 ? Math.PI : 0);
      for (const z of [38, 44, 50]) put(g, this.m.car, side * 20, front ? -0.31 : -0.5, z, Math.PI / 2);
    } else {
      put(g, this.m.big, side * 20, -0.5, 0, side > 0 ? Math.PI / 2 : -Math.PI / 2);
      const n = 8;
      for (let i = 0; i < n; i += 1) put(g, this.m.shed, 0, 0, (i - (n - 1) / 2) * 20);
      put(g, this.m.shedEnd, 0, 0, n * 10, 0);
      put(g, this.m.shedEnd, 0, 0, -n * 10, Math.PI);
      for (const z of [-118, 118]) for (const s of [1, -1]) put(g, this.m.shelter, s * 7.6, 0.78, z, s > 0 ? Math.PI : 0);
      for (const z of [-44, -38, 40, 46]) put(g, this.m.car, side * 23, front ? -0.31 : -0.5, z, Math.PI / 2);
    }
    for (let z = -L / 2 + 14; z <= L / 2 - 14; z += 26) {
      if (size === 2 && Math.abs(z) < 82) continue;
      for (const x of [-9, 9]) put(g, this.m.lamp, x, 0.78, z, x > 0 ? Math.PI : 0, 0.8);
      put(g, this.m.bench, side * 8.6, 0.78, z + 9, face);
    }
    for (const z of [-L / 2 + 22, L / 2 - 22]) for (const s of [1, -1]) {
      const l = makeLabel(name);
      l.position.set(s * 8.2, 5, z);
      l.scale.multiplyScalar(1.15);
      g.add(l);
    }
    return bake(g);
  }

  showGhost(p: StationPlan | null): void {
    for (const c of [...this.ghost.children]) {
      this.ghost.remove(c);
      this.free(c as THREE.Group);
    }
    if (!p) return;
    const g = this.make(p.size, p.side, p.city?.name ?? 'Estação', p.front);
    const tint = new THREE.MeshLambertMaterial({ color: p.ok ? 0xf2dca0 : 0xe2533f, transparent: true, opacity: 0.78, depthWrite: false, emissive: p.ok ? 0x5a4512 : 0x5a1008 });
    g.traverse((o) => {
      const m = o as THREE.Mesh;
      if (m.isMesh) {
        m.material = tint;
        m.castShadow = false;
      }
    });
    // Moldura da área e, na cidade, a faixa que encosta na rua.
    const line = new THREE.MeshBasicMaterial({ color: p.ok ? 0xffd24a : 0xff5a44, transparent: true, opacity: 0.92, depthTest: false, fog: false });
    const L = STATION_SIZES[p.size].length;
    const back = -10.6 * p.side;
    const front = (p.front ?? 25.2) * p.side;
    const w = 1.5;
    const bar = (sx: number, sz: number, x: number, z: number): void => {
      slab(g, sx, 0.1, sz, x, 0.5, z, line);
      g.children[g.children.length - 1].renderOrder = 25;
    };
    bar(w, L, back, 0);
    bar(p.front ? w * 2.6 : w, L, front, 0);
    for (const z of [-L / 2, L / 2]) bar(Math.abs(front - back), w, (front + back) / 2, z);
    g.position.set(p.x, p.y + 0.3, p.z);
    g.rotation.y = Math.atan2(p.dx, p.dz);
    this.ghost.add(g);
  }

  update(cam: THREE.Vector3, night: number, time: number): void {
    (this.glow.material as THREE.PointsMaterial).opacity = night * 0.9;
    this.glow.visible = night > 0.03;
    for (const [id, g] of this.views) {
      const s = this.sim.stations.get(id)!;
      g.visible = Math.hypot(s.x - cam.x, s.z - cam.z) < 3600;
    }
    this.tick += 1;
    if (this.tick % 12) return;
    let n = 0;
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const v = new THREE.Vector3();
    const sc = new THREE.Vector3();
    const col = new THREE.Color();
    for (const s of this.sim.stations.values()) {
      if (Math.hypot(s.x - cam.x, s.z - cam.z) > 420) continue;
      n = this.crowd(s, n, time, m, q, up, v, sc, col);
    }
    for (const b of [this.bodies, this.heads]) {
      b.count = n;
      b.instanceMatrix.needsUpdate = true;
      if (b.instanceColor) b.instanceColor.needsUpdate = true;
    }
  }

  private crowd(s: Station, n: number, time: number, m: THREE.Matrix4, q: THREE.Quaternion, up: THREE.Vector3, v: THREE.Vector3, sc: THREE.Vector3, col: THREE.Color): number {
    const L = STATION_SIZES[s.size].length;
    const people = Math.min([60, 150, 280][s.size], Math.ceil(this.sim.waitingAt(s) * 0.8));
    for (let i = 0; i < people && n < PEOPLE; i += 1, n += 1) {
      const h = (k: number): number => {
        const f = Math.sin(i * 12.9898 + k * 78.233 + s.id * 3.7) * 43758.5453;
        return f - Math.floor(f);
      };
      const lane = h(1) < 0.55 ? s.side : -s.side;
      const wander = Math.sin(time * 0.12 + i) * 0.7;
      const x = lane * (5.2 + h(2) * 3.6);
      const z = (h(3) - 0.5) * (L - 26) * (0.55 + 0.45 * h(4)) + wander;
      const px = s.x + s.dx * z + s.dz * x;
      const pz = s.z + s.dz * z - s.dx * x;
      const tall = 0.86 + h(5) * 0.24;
      q.setFromAxisAngle(up, h(6) * 6.28);
      m.compose(v.set(px, s.y + 0.78, pz), q, sc.set(1, tall, 1));
      this.bodies.setMatrixAt(n, m);
      this.bodies.setColorAt(n, col.setHex(CLOTHES[Math.floor(h(7) * CLOTHES.length)]));
      m.compose(v.set(px, s.y + 0.78 + 1.42 * tall, pz), q, sc.set(1, 1, 1));
      this.heads.setMatrixAt(n, m);
      this.heads.setColorAt(n, col.setHex(SKIN[Math.floor(h(8) * SKIN.length)]));
    }
    return n;
  }
}

export { Pool };
