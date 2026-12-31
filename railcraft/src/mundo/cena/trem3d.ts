// Trens: veículos sobre os truques, versão simples ao longe, fumaça, faróis e tombamento.

import * as THREE from 'three';
import { COUPLING, VEHICLES, consist } from '../catalogo';
import type { Sim, TrainUnit } from '../sim';
import type { Model } from './modelos';
import { RAIL_TOP } from './via3d';

interface Car {
  near: THREE.Group;
  far: THREE.Group;
  front: number;
  rear: number;
  flip: boolean;
}

export class TrainView3D {
  readonly group = new THREE.Group();
  readonly pos = new THREE.Vector3();
  readonly dir = new THREE.Vector3(0, 0, 1);
  readonly nose = new THREE.Vector3();
  readonly tail = new THREE.Vector3();
  private cars: Car[] = [];
  private lamps: THREE.Sprite[] = [];
  key = '';

  constructor(public t: TrainUnit, private models: Map<string, { near: Model; far: Model }>, private lampMat: THREE.SpriteMaterial) {
    this.build();
  }

  private build(): void {
    this.key = `${this.t.model.id}:${this.t.cars}`;
    this.group.clear();
    this.cars = [];
    let at = 0;
    for (const c of consist(this.t.model, this.t.cars)) {
      const m = this.models.get(c.v.id)!;
      const mk = (src: Model): THREE.Group => {
        const g = new THREE.Group();
        for (const p of src.parts) {
          const q = new THREE.Mesh(p.geo, p.mat);
          q.castShadow = q.receiveShadow = true;
          if (c.flip) q.rotation.y = Math.PI;
          g.add(q);
        }
        this.group.add(g);
        return g;
      };
      this.cars.push({ near: mk(m.near), far: mk(m.far), front: at + c.v.length * 0.18, rear: at + c.v.length * 0.82, flip: c.flip });
      at += c.v.length + COUPLING;
    }
    this.lamps = [0, 1].map(() => {
      const s = new THREE.Sprite(this.lampMat);
      s.scale.setScalar(4.5);
      this.group.add(s);
      return s;
    });
  }

  update(sim: Sim, cam: THREE.Vector3, night: number, lodDist: number, back: number): void {
    const t = this.t;
    if (this.key !== `${t.model.id}:${t.cars}`) this.build();
    if (t.state === 'deposito' || !t.path.length) {
      this.group.visible = false;
      return;
    }
    this.group.visible = true;
    // Com a inversão de marcha a cauda vira cabeça: a composição é desenhada a partir do lado fixo.
    const x = V[0];
    const y = V[1];
    const z = V[2];
    const m = new THREE.Matrix4();
    const p = { x: 0, y: 0, z: 0, mode: 0 };
    const q = { x: 0, y: 0, z: 0, mode: 0 };
    const tilt = t.state === 'acidente' ? Math.min(1, t.dwell / 0.7) * (t.dwell > 12.5 ? Math.max(0, 14 - t.dwell) / 1.5 : 1) : 0;
    this.cars.forEach((c, i) => {
      sim.pose(t, c.front + back, p);
      sim.pose(t, c.rear + back, q);
      z.set(p.x - q.x, p.y - q.y, p.z - q.z).normalize();
      x.set(z.z, 0, -z.x).normalize();
      y.crossVectors(z, x);
      m.makeBasis(x, y, z);
      const near = Math.hypot(p.x - cam.x, p.y - cam.y, p.z - cam.z) < lodDist;
      c.near.visible = near;
      c.far.visible = !near;
      const g = near ? c.near : c.far;
      g.quaternion.setFromRotationMatrix(m);
      g.position.set((p.x + q.x) / 2, (p.y + q.y) / 2 + RAIL_TOP, (p.z + q.z) / 2);
      if (tilt) {
        g.position.addScaledVector(x, (0.7 + 0.5 * (i % 3)) * tilt);
        g.quaternion.multiply(new THREE.Quaternion().setFromEuler(new THREE.Euler(0, (i % 2 ? 1 : -1) * 0.13 * tilt, -(0.3 + 0.12 * ((i * 5) % 3)) * tilt)));
      }
      if (i === 0) {
        this.pos.copy(g.position);
        this.dir.copy(z);
      }
    });
    sim.pose(t, back, p);
    this.nose.set(p.x, p.y + RAIL_TOP, p.z);
    sim.pose(t, t.length + back, q);
    this.tail.set(q.x, q.y + RAIL_TOP, q.z);
    this.lamps.forEach((l, i) => {
      l.visible = night > 0.1;
      l.position.copy(this.nose).addScaledVector(this.dir, 0.4);
      l.position.y += 2.1;
      l.position.x += this.dir.z * (i ? 0.75 : -0.75);
      l.position.z -= this.dir.x * (i ? 0.75 : -0.75);
    });
  }
}
const V = [new THREE.Vector3(), new THREE.Vector3(), new THREE.Vector3()];

interface Puff {
  p: THREE.Vector3;
  v: THREE.Vector3;
  age: number;
  life: number;
  size: number;
  tone: number;
}

/** Fumaça e vapor em pontos com tamanho próprio. */
export class Smoke {
  readonly points: THREE.Points;
  private puffs: Puff[] = [];
  private pos = new Float32Array(MAX * 3);
  private data = new Float32Array(MAX * 3);
  private mat: THREE.ShaderMaterial;
  constructor() {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('aData', new THREE.BufferAttribute(this.data, 3).setUsage(THREE.DynamicDrawUsage));
    this.mat = new THREE.ShaderMaterial({
      transparent: true, depthWrite: false, uniforms: { uH: { value: 800 }, uLight: { value: new THREE.Color(1, 1, 1) } },
      vertexShader: 'attribute vec3 aData; uniform float uH; varying float vA; varying float vT; void main(){ vA = aData.y; vT = aData.z; vec4 m = modelViewMatrix * vec4(position, 1.0); gl_Position = projectionMatrix * m; gl_PointSize = clamp(aData.x * uH * projectionMatrix[1][1] * 0.5 / max(-m.z, 1.0), 1.0, 380.0); }',
      fragmentShader: 'uniform vec3 uLight; varying float vA; varying float vT; void main(){ vec2 q = gl_PointCoord - 0.5; float r = length(q) * 2.0; float a = smoothstep(1.0, 0.15, r) * vA; if (a < 0.01) discard; gl_FragColor = vec4(vec3(vT) * uLight * (1.05 - q.y * 0.35), a); }',
    });
    this.points = new THREE.Points(g, this.mat);
    this.points.frustumCulled = false;
    this.points.renderOrder = 6;
  }
  emit(p: THREE.Vector3, v: THREE.Vector3, size: number, life: number, tone: number): void {
    if (this.puffs.length >= MAX) this.puffs.shift();
    this.puffs.push({ p: p.clone(), v: v.clone(), age: 0, life, size, tone });
  }
  update(dt: number, height: number, light: THREE.Color): void {
    this.mat.uniforms.uH.value = height;
    this.mat.uniforms.uLight.value.copy(light);
    this.puffs = this.puffs.filter((q) => (q.age += dt) < q.life);
    this.puffs.forEach((q, i) => {
      q.v.y *= 1 - dt * 0.5;
      q.v.x *= 1 - dt * 0.9;
      q.v.z *= 1 - dt * 0.9;
      q.p.addScaledVector(q.v, dt);
      const k = q.age / q.life;
      this.pos.set([q.p.x, q.p.y, q.p.z], i * 3);
      this.data.set([q.size * (0.5 + k * 2.4), (1 - k) * 0.55 * Math.min(1, k * 8 + 0.3), q.tone], i * 3);
    });
    const g = this.points.geometry;
    g.setDrawRange(0, this.puffs.length);
    g.getAttribute('position').needsUpdate = true;
    g.getAttribute('aData').needsUpdate = true;
  }
}
const MAX = 420;
export { VEHICLES };
