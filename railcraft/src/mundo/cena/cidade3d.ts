// Cidades: ruas, calçadas, prédios instanciados (perto e longe) e carros andando.

import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { BUILDINGS, Lot } from '../cidade';
import { BED_HALF } from '../malha';
import { FECHADA, PASSAGEM, Pad, avenue, inTown, roadAt } from '../ruas';
import type { BlockPlan, Sim } from '../sim';
import { Model, Pool, litWindows, model } from './modelos';

const FALLBACK_COLOR: Record<string, number> = { torre: 0x8fa3ad, predio: 0xc9b799, loja: 0xd8a77a, casa: 0xe6d8bd, igreja: 0xf1ead8, prefeitura: 0xe5cf9e, fabrica: 0xa8614a, escola: 0xe2c27a, mercado: 0xc77f55, fazenda: 0xd9c7a2 };
const FACE: Record<string, number> = {};

function streetTexture(): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = 128;
  c.height = 256;
  const g = c.getContext('2d')!;
  g.fillStyle = '#5b5a58';
  g.fillRect(0, 0, 128, 256);
  let s = 5;
  const r = (): number => ((s = (s * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 2600; i += 1) {
    const v = 70 + r() * 46;
    g.fillStyle = `rgba(${v},${v},${v - 3},0.35)`;
    g.fillRect(r() * 128, r() * 256, 2, 2);
  }
  g.fillStyle = 'rgba(236,206,120,0.85)';
  g.fillRect(61, 24, 5, 104);
  g.fillStyle = 'rgba(230,226,214,0.6)';
  g.fillRect(4, 0, 3, 256);
  g.fillRect(121, 0, 3, 256);
  const t = new THREE.CanvasTexture(c);
  t.wrapT = THREE.RepeatWrapping;
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}

export async function loadBuildings(progress: () => void): Promise<Map<string, { near: Model; far: Model }>> {
  const out = new Map<string, { near: Model; far: Model }>();
  await Promise.all(Object.entries(BUILDINGS).map(async ([id, [w, h, d]]) => {
    const color = FALLBACK_COLOR[id.split('_')[0]] ?? 0xcccccc;
    const fallback: [number, number, number, number] = [w * 0.82, h, d * 0.86, color];
    const near = await model(`mundo/${id}`, { yaw: FACE[id], fallback });
    const lod = await model(`mundo/${id}_lod`, { yaw: FACE[id], fallback });
    // Cabe no lote: reduz por igual o que for mais largo que a medida da planta.
    for (const m of [near, lod]) {
      const k = Math.min(1, w / m.size.x);
      if (!m.missing && k < 1) {
        for (const p of m.parts) p.geo.scale(k, k, k);
        m.size.multiplyScalar(k);
      }
    }
    for (const m of [near, lod]) for (const p of m.parts) if (p.mat instanceof THREE.MeshLambertMaterial) {
      // Modelos da comunidade trazem faces viradas; os dois lados evitam buracos.
      p.mat.side = THREE.DoubleSide;
      p.mat.shadowSide = THREE.DoubleSide;
      litWindows(p.mat);
    }
    out.set(id, { near, far: lod.missing && !near.missing ? near : lod });
    progress();
  }));
  return out;
}

function lampGlow(): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const g = c.getContext('2d')!;
  const r = g.createRadialGradient(32, 32, 0, 32, 32, 32);
  r.addColorStop(0, 'rgba(255,255,255,1)');
  r.addColorStop(0.12, 'rgba(255,240,210,0.7)');
  r.addColorStop(0.45, 'rgba(255,220,170,0.16)');
  r.addColorStop(1, 'rgba(255,200,140,0)');
  g.fillStyle = r;
  g.fillRect(0, 0, 64, 64);
  return new THREE.CanvasTexture(c);
}

/** Passagem de nível: centro, rumo da rua e quanto a cancela está fechada (0 a 1). */
interface Gate {
  city: number;
  x: number;
  y: number;
  z: number;
  ux: number;
  uz: number;
  half: number;
  at: number;
  shut: number;
  want: number;
}
/** O que muda num trecho de rua por causa da ferrovia, em metros desde o começo dele. */
interface Stretch {
  shut: number[];
  gates: number[];
  y: [number, number][] | null;
}
/** Poste à direita de quem chega, antes da rampa da via. */
const gatePost = (g: Gate, q: number): [number, number, number] => [g.x - g.ux * q * 7.4 - g.uz * q * (g.half + 0.9), g.y - 0.35, g.z - g.uz * q * 7.4 + g.ux * q * (g.half + 0.9)];
const painted = (geo: THREE.BufferGeometry, color: (x: number, y: number) => number): THREE.BufferGeometry => {
  const p = geo.getAttribute('position');
  const c = new THREE.Color();
  const out: number[] = [];
  for (let i = 0; i < p.count; i += 1) out.push(...c.setHex(color(p.getX(i), p.getY(i))).toArray());
  geo.setAttribute('color', new THREE.Float32BufferAttribute(out, 3));
  return geo;
};
/** Listras de verdade: uma caixa por faixa, com `n` ao longo de `len`. */
const stripes = (n: number, make: (k: number) => THREE.BufferGeometry): THREE.BufferGeometry => mergeGeometries(Array.from({ length: n }, (_, k) => painted(make(k), () => (k % 2 ? 0xf4ecd8 : 0xb3202c))));
const BOOM = stripes(7, (k) => new THREE.BoxGeometry(1 / 7, 0.13, 0.08).translate((k + 0.5) / 7, 0, 0));
const POST = mergeGeometries([
  stripes(5, (k) => new THREE.BoxGeometry(0.17, 0.62, 0.17).translate(0, 0.31 + k * 0.62, 0)),
  painted(new THREE.BoxGeometry(0.5, 0.95, 0.42).translate(0, 0.62, 0), () => 0x3a3a38),
  // Cruz de Santo André.
  ...[0.7, -0.7].map((a) => painted(new THREE.BoxGeometry(1.5, 0.2, 0.06).rotateZ(a).translate(0, 3.05, 0.1), () => 0xf4ecd8)),
]);

/** Coreto, bancos e postes de uma praça, numa malha só; a cor vem dos vértices e o desgaste, da textura. */
function plazaKit(): THREE.BufferGeometry {
  const out: THREE.BufferGeometry[] = [];
  const put = (g: THREE.BufferGeometry, c: number): void => void out.push(painted(g.index ? g.toNonIndexed() : g, () => c));
  const [iron, stone, roof, wood] = [0x24503f, 0xcdbf9f, 0x2f6d56, 0x8a5a34];
  put(new THREE.CylinderGeometry(4.3, 4.5, 1, 8).translate(0, 0.5, 0), stone);
  put(new THREE.CylinderGeometry(4.45, 4.45, 0.16, 8).translate(0, 1.05, 0), 0xe6dabb);
  for (let k = 0; k < 3; k += 1) put(new THREE.BoxGeometry(2, 0.34, 0.5).translate(0, 0.17 + k * 0.33, 5.2 - k * 0.42), stone);
  for (let k = 0; k < 8; k += 1) {
    const a = ((k + 0.5) * Math.PI) / 4;
    const [x, z] = [Math.sin(a) * 3.8, Math.cos(a) * 3.8];
    put(new THREE.CylinderGeometry(0.09, 0.12, 3.2, 8).translate(x, 2.7, z), iron);
    put(new THREE.SphereGeometry(0.17, 8, 6).translate(x, 4.2, z), iron);
    // Guarda-corpo, menos no lado da escada.
    if (k === 7) continue;
    const b = ((k + 1) * Math.PI) / 4;
    const rail = (y: number): THREE.BufferGeometry => new THREE.BoxGeometry(2.85, 0.07, 0.07).rotateY(b).translate(Math.sin(b) * 3.52, y, Math.cos(b) * 3.52);
    put(rail(2.05), iron);
    put(rail(1.35), iron);
    for (let q = -4; q <= 4; q += 1) put(new THREE.BoxGeometry(0.045, 0.7, 0.045).translate(q * 0.32, 1.7, 3.52).rotateY(b), iron);
  }
  put(new THREE.LatheGeometry([[4.75, 4.22], [4.6, 4.4], [3.9, 4.75], [2.5, 5.7], [1.35, 6.15], [1.2, 6.7], [0.8, 7.05], [0.12, 7.4], [0.07, 8.2], [0, 8.3]].map(([x, y]) => new THREE.Vector2(x, y)), 8).rotateY(Math.PI / 8), roof);
  put(new THREE.LatheGeometry([[0, 4.3], [4.7, 4.18]].map(([x, y]) => new THREE.Vector2(x, y)), 8).rotateY(Math.PI / 8), 0xd9ccaa);
  for (let k = 0; k < 8; k += 1) {
    const a = ((k + 0.5) * Math.PI) / 4;
    const bench = (g: THREE.BufferGeometry, c: number): void => put(g.rotateY(a).translate(Math.sin(a) * 8.2, 0, Math.cos(a) * 8.2), c);
    for (const q of [0, 0.17, 0.34]) bench(new THREE.BoxGeometry(2, 0.06, 0.14).translate(0, 0.52, q), wood);
    for (const q of [0.74, 0.92]) bench(new THREE.BoxGeometry(2, 0.13, 0.05).translate(0, q, 0.46), wood);
    for (const q of [-0.8, 0.8]) bench(new THREE.BoxGeometry(0.08, 0.95, 0.5).translate(q, 0.475, 0.22), iron);
  }
  for (const [x, z] of [[14, 0], [-14, 0], [0, 14], [0, -14]]) {
    const off = x ? [x, 3.4] : [3.4, z];
    put(new THREE.CylinderGeometry(0.07, 0.13, 3.5, 8).translate(off[0], 1.75, off[1]), iron);
    put(new THREE.SphereGeometry(0.3, 10, 8).translate(off[0], 3.7, off[1]), 0xfff1c4);
  }
  return mergeGeometries(out);
}
/** Pintura gasta: manchas claras e escuras que multiplicam a cor. */
function wornTexture(): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = c.height = 128;
  const g = c.getContext('2d')!;
  g.fillStyle = '#e9e5dc';
  g.fillRect(0, 0, 128, 128);
  let s = 11;
  const r = (): number => ((s = (s * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 900; i += 1) {
    g.fillStyle = r() < 0.5 ? `rgba(255,255,255,${0.05 + r() * 0.16})` : `rgba(60,44,30,${0.03 + r() * 0.12})`;
    g.fillRect(r() * 128, r() * 128, 1 + r() * 7, 1 + r() * 3);
  }
  const t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

interface Car {
  city: number;
  street: number;
  t: number;
  v: number;
  dir: 1 | -1;
  kind: number;
}

export class CitiesView {
  readonly group = new THREE.Group();
  private near = new Map<string, Pool>();
  private far = new Map<string, Pool>();
  private streets: THREE.Mesh[] = [];
  private stretch: (Stretch & { w: number })[][] = [];
  private keys: string[] = [];
  private lampAt: number[][] = [];
  private avenues: [number, number][][] = [];
  private gates: Gate[][] = [];
  private posts: THREE.InstancedMesh | null = null;
  private booms: THREE.InstancedMesh | null = null;
  private look = 0;
  private kit: THREE.BufferGeometry | null = null;
  private kitMat = new THREE.MeshLambertMaterial({ vertexColors: true, map: wornTexture(), side: THREE.DoubleSide });
  private gateMat = new THREE.MeshLambertMaterial({ vertexColors: true });
  private road = new THREE.MeshLambertMaterial({ map: streetTexture(), polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -14 });
  private pavement = new THREE.MeshLambertMaterial({ vertexColors: true, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -8 });
  private cars: Pool[];
  private fleet: Car[] = [];
  private last = new THREE.Vector3(1e9, 0, 0);
  private dirty = true;
  private grow = new Map<string, number>();
  private known = new Set<string>();
  private first = true;
  private lamps: THREE.Points;
  nearRange = 330;
  farRange = 4200;
  carRange = 480;

  constructor(private sim: Sim, buildings: Map<string, { near: Model; far: Model }>, cars: Model[]) {
    const max = new Map<string, number>();
    for (const p of sim.plans) for (const l of p.lots) max.set(l.type, (max.get(l.type) ?? 0) + 1);
    for (const [id, m] of buildings) {
      // Folga para os bairros que o jogador ainda vai abrir.
      const n = (max.get(id) ?? 0) + (/^(casa|loja|predio)/.test(id) ? 180 : 40);
      const a = new Pool(m.near, Math.min(n, 300));
      const b = new Pool(m.far, n, false);
      this.near.set(id, a);
      this.far.set(id, b);
      this.group.add(a.group, b.group);
    }
    this.cars = cars.map((c) => new Pool(c, 90));
    for (const c of this.cars) this.group.add(c.group);
    // Iluminação das esquinas e do meio das quadras; os pontos saem junto com as ruas.
    const lg = new THREE.BufferGeometry();
    lg.setAttribute('position', new THREE.Float32BufferAttribute([], 3));
    this.lamps = new THREE.Points(lg, new THREE.PointsMaterial({ map: lampGlow(), color: 0xffb35c, size: 22, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending }));
    this.lamps.visible = false;
    this.lamps.frustumCulled = false;
    this.group.add(this.lamps);
    this.buildStreets();
    let seed = 9;
    const r = (): number => ((seed = (seed * 16807) % 2147483647) / 2147483647);
    sim.world.cities.forEach((c, i) => {
      const s = sim.plans[i].streets;
      const n = Math.round(s.length * (c.tier >= 2 ? 0.9 : 0.5));
      for (let k = 0; k < n; k += 1) this.fleet.push({ city: i, street: Math.floor(r() * s.length), t: r(), v: 7 + r() * 5, dir: r() < 0.5 ? 1 : -1, kind: Math.floor(r() * cars.length) });
    });
  }

  /** Refaz as ruas das cidades em que a ferrovia mudou: param na estação, cruzam a via por passagem de nível. */
  private buildStreets(): void {
    this.sim.world.cities.forEach((c, i) => {
      const plan = this.sim.plans[i];
      const R = this.sim.span(c) + 20;
      const segs = this.sim.rails.segsNear(c.x - R, c.z - R, c.x + R, c.z + R, 40);
      const own = [...this.sim.stations.values()].filter((s) => s.city === i);
      const key = `${plan.version}|${own.map((s) => s.id).join()}|${segs.map((g) => g.edge).filter((e, k, l) => l.indexOf(e) === k).sort((x, y) => x - y).join()}`;
      if (this.keys[i] === key) return;
      this.keys[i] = key;
      const pads: Pad[] = [...this.sim.stations.values()].filter((s) => Math.hypot(s.x - c.x, s.z - c.z) < R + 700).map((s) => this.sim.pad(s));
      const pos: number[] = [];
      const uv: number[] = [];
      const idx: number[] = [];
      const lamps: number[] = [];
      const gates: Gate[] = [];
      const base = c.y + 0.07;
      const clear = (x: number, z: number, reach: number): boolean =>
        !segs.some((g) => Math.abs((g.ax + g.bx) / 2 - x) < reach && Math.abs((g.az + g.bz) / 2 - z) < reach) && !pads.some((q) => Math.hypot(q.x - x, q.z - z) < q.half + q.front + reach);
      /** Fita de asfalto por uma lista de pontos, já com paradas e rampas. */
      const pave = (pts: [number, number, number][], half: number): Stretch => {
        const s: Stretch = { shut: [], gates: [], y: null };
        let prev = -1;
        let along = 0;
        let run: { x: number; z: number; ux: number; uz: number; y: number; at: number }[] = [];
        const cross = (): void => {
          // Uma passagem por trecho seguido sobre a via, com cancela dos dois lados.
          if (!run.length) return;
          const m = run[Math.floor(run.length / 2)];
          s.gates.push(gates.length);
          gates.push({ city: i, x: m.x, z: m.z, y: m.y, ux: m.ux, uz: m.uz, half, at: m.at, shut: 0, want: 0 });
          run = [];
        };
        for (let k = 0; k < pts.length; k += 1) {
          const [x, z, y] = pts[k];
          const [ax, az] = pts[Math.max(0, k - 1)];
          const [bx, bz] = pts[Math.min(pts.length - 1, k + 1)];
          const L = Math.hypot(bx - ax, bz - az) || 1;
          const ux = (bx - ax) / L;
          const uz = (bz - az) / L;
          if (k) along += Math.hypot(x - pts[k - 1][0], z - pts[k - 1][1]);
          const q = roadAt(this.sim.rails, pads, x, z, ux, uz, y, half);
          if (q.state === PASSAGEM) run.push({ x, z, ux, uz, y: q.y, at: along });
          else cross();
          if (q.state === FECHADA) {
            s.shut.push(along);
            prev = -1;
            continue;
          }
          const o = pos.length / 3;
          for (const e of [-1, 1]) {
            pos.push(x + uz * half * e, q.y, z - ux * half * e);
            uv.push(e * 0.5 + 0.5, along / 12);
          }
          if (prev >= 0) idx.push(prev, o + 1, prev + 1, prev, o, o + 1);
          prev = o;
          if (q.y > y + 0.02) (s.y ??= []).push([along, q.y]);
        }
        cross();
        return s;
      };
      const lit = new Set<string>();
      this.stretch[i] = plan.streets.map((s) => {
        const L = Math.hypot(s.bx - s.ax, s.bz - s.az);
        const ux = (s.bx - s.ax) / L;
        const uz = (s.bz - s.az) / L;
        const w = s.width / 2;
        const far = !segs.length || clear((s.ax + s.bx) / 2, (s.az + s.bz) / 2, L / 2 + 20);
        const n = Math.ceil((L + 2 * w) / (far ? 10 : 1));
        const pts: [number, number, number][] = Array.from({ length: n + 1 }, (_, k) => {
          const q = -w + ((L + 2 * w) * k) / n;
          return [s.ax + ux * q, s.az + uz * q, base];
        });
        for (const k of [0, 0.5, 1]) {
          const x = s.ax + (s.bx - s.ax) * k;
          const z = s.az + (s.bz - s.az) * k;
          const id = `${Math.round(x / 4)},${Math.round(z / 4)}`;
          if (lit.has(id) || (!far && roadAt(this.sim.rails, pads, x, z, ux, uz, base, w).state !== 0)) continue;
          lit.add(id);
          lamps.push(x, c.y + 5.5, z);
        }
        return { ...pave(pts, w), w };
      });
      // Estação solta: avenida do largo até a rua, acompanhando o chão.
      this.avenues[i] = [];
      for (const st of own) {
        if (st.front) continue;
        const line = avenue(c, plan, this.sim.pad(st));
        const fine: [number, number, number][] = [];
        for (let k = 0; k + 1 < line.length; k += 1) for (let q = 0; q < 4; q += 1) {
          const x = line[k][0] + ((line[k + 1][0] - line[k][0]) * q) / 4;
          const z = line[k][1] + ((line[k + 1][1] - line[k][1]) * q) / 4;
          fine.push([x, z, Math.max(c.y - 30, this.sim.rails.ground(x, z)) + 0.14]);
        }
        this.avenues[i].push(...line);
        if (line.length) pave([...fine, [...line[line.length - 1], base]], 4.4);
      }
      const g = new THREE.BufferGeometry();
      g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
      g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
      g.setIndex(idx);
      g.computeVertexNormals();
      const m = new THREE.Mesh(g, this.road);
      m.receiveShadow = true;
      const plazas: THREE.Matrix4[] = [];
      const bp: number[] = [];
      const bc: number[] = [];
      const bi: number[] = [];
      const cs = Math.cos(c.rot);
      const sn = Math.sin(c.rot);
      const quad = (cx: number, cz: number, hw: number, hd: number, h: number, col: [number, number, number]): void => {
        const o = bp.length / 3;
        for (const [u, v] of [[-hw, -hd], [-hw, hd], [hw, hd], [hw, -hd]]) {
          bp.push(cx + u * cs + v * sn, c.y + h, cz - u * sn + v * cs);
          bc.push(...col);
        }
        bi.push(o, o + 1, o + 2, o, o + 2, o + 3);
      };
      // Via no nível da rua passa por cima do quarteirão, que fica inteiro; em corte ou aterro, abre-se a vala.
      const deep = segs.filter((q) => q.wl >= 0 && Math.abs((q.ay + q.by) / 2 - 0.62 - c.y) > 0.35);
      const cut = (x: number, z: number, w: number): boolean => deep.some((q) => {
        const dx = q.bx - q.ax;
        const dz = q.bz - q.az;
        const t = Math.max(0, Math.min(1, ((x - q.ax) * dx + (z - q.az) * dz) / (dx * dx + dz * dz)));
        return Math.hypot(q.ax + dx * t - x, q.az + dz * t - z) < Math.min(q.wl, BED_HALF) + Math.abs(q.ay + (q.by - q.ay) * t - 0.62 - c.y) * 1.6 + w;
      });
      for (const q of plan.blocks) {
        const inner: [number, number, number] = q.green ? [0.31, 0.44, 0.18] : [0.5, 0.47, 0.42];
        if (deep.length && cut(q.x, q.z, Math.hypot(q.hw, q.hd))) {
          const t = 4;
          const nu = Math.ceil((q.hw * 2) / t);
          const nv = Math.ceil((q.hd * 2) / t);
          for (let a = 0; a < nu; a += 1) for (let b = 0; b < nv; b += 1) {
            const u = -q.hw + ((a + 0.5) * q.hw * 2) / nu;
            const v = -q.hd + ((b + 0.5) * q.hd * 2) / nv;
            const x = q.x + u * cs + v * sn;
            const z = q.z - u * sn + v * cs;
            if (!cut(x, z, 2)) quad(x, z, q.hw / nu, q.hd / nv, 0.16, Math.abs(u) > q.hw - 3.4 || Math.abs(v) > q.hd - 3.4 ? [0.6, 0.57, 0.51] : inner);
          }
          continue;
        }
        quad(q.x, q.z, q.hw, q.hd, 0.16, [0.6, 0.57, 0.51]);
        quad(q.x, q.z, q.hw - 3.4, q.hd - 3.4, 0.2, inner);
        if (q.kind === 'praca') {
          // Passeios em cruz e largo no meio.
          const path: [number, number, number] = [0.66, 0.58, 0.44];
          quad(q.x, q.z, q.hw - 3.4, 2.4, 0.23, path);
          quad(q.x, q.z, 2.4, q.hd - 3.4, 0.235, path);
          quad(q.x, q.z, 10.5, 10.5, 0.24, path);
          plazas.push(new THREE.Matrix4().makeRotationY(c.rot).setPosition(q.x, c.y + 0.22, q.z));
        }
      }
      const bg = new THREE.BufferGeometry();
      bg.setAttribute('position', new THREE.Float32BufferAttribute(bp, 3));
      bg.setAttribute('color', new THREE.Float32BufferAttribute(bc, 3));
      bg.setIndex(bi);
      bg.computeVertexNormals();
      const bm = new THREE.Mesh(bg, this.pavement);
      bm.receiveShadow = true;
      const old = this.streets[i];
      if (old) {
        this.group.remove(old);
        old.geometry.dispose();
        (old.children[0] as THREE.Mesh).geometry.dispose();
      }
      m.add(bm);
      this.streets[i] = m;
      this.group.add(m);
      if (plazas.length) {
        const kit = new THREE.InstancedMesh((this.kit ??= plazaKit()), this.kitMat, plazas.length);
        plazas.forEach((q, k) => kit.setMatrixAt(k, q));
        kit.castShadow = kit.receiveShadow = true;
        kit.computeBoundingSphere();
        m.add(kit);
      }
      this.lampAt[i] = lamps;
      this.gates[i] = gates;
    });
    this.lamps.geometry.dispose();
    this.lamps.geometry = new THREE.BufferGeometry();
    this.lamps.geometry.setAttribute('position', new THREE.Float32BufferAttribute(this.lampAt.flat(), 3));
    this.placeGates();
  }

  /** Postes fixos das cancelas; as hastes se mexem em `moveGates`. */
  private placeGates(): void {
    const all = this.gates.flat();
    for (const q of [this.posts, this.booms]) if (q) {
      this.group.remove(q);
      q.dispose();
    }
    this.posts = this.booms = null;
    if (!all.length) return;
    const n = all.length * 2;
    this.posts = new THREE.InstancedMesh(POST, this.gateMat, n);
    this.booms = new THREE.InstancedMesh(BOOM, this.gateMat, n);
    const m = new THREE.Matrix4();
    all.forEach((g, i) => [1, -1].forEach((q, k) => this.posts!.setMatrixAt(i * 2 + k, m.makeRotationY(Math.atan2(-g.ux * q, -g.uz * q)).setPosition(...gatePost(g, q)))));
    for (const q of [this.posts, this.booms]) {
      q.castShadow = true;
      q.frustumCulled = false;
      this.group.add(q);
    }
    this.moveGates(0, true);
  }

  /** Fecha a cancela quando um trem se aproxima e abre depois que a cauda passa. */
  private moveGates(dt: number, force = false): void {
    if (!this.booms) return;
    const all = this.gates.flat();
    this.look -= dt;
    if (this.look <= 0) {
      this.look = 0.3;
      const p = { x: 0, y: 0, z: 0, mode: 0 };
      const at: [number, number, number][] = [];
      for (const t of this.sim.trains.values()) {
        if (t.state === 'deposito') continue;
        for (let b = 0; b <= t.length; b += 24) {
          this.sim.pose(t, b, p);
          at.push([p.x, p.z, b === 0 ? Math.max(38, Math.min(190, t.v * 7)) : 26]);
        }
      }
      for (const g of all) g.want = at.some(([x, z, r]) => Math.hypot(x - g.x, z - g.z) < r) ? 1 : 0;
    }
    let moved = force;
    const m = new THREE.Matrix4();
    const tilt = new THREE.Matrix4();
    all.forEach((g, i) => {
      if (g.shut === g.want && !force) return;
      moved = true;
      g.shut = g.want > g.shut ? Math.min(1, g.shut + dt / 1.6) : Math.max(0, g.shut - dt / 1.6);
      [1, -1].forEach((q, k) => {
        const [x, y, z] = gatePost(g, q);
        m.makeRotationY(Math.atan2(-g.ux * q, -g.uz * q)).multiply(tilt.makeRotationZ((1 - g.shut) * 1.36)).setPosition(x, y + 1.05, z);
        // A haste tem o comprimento da faixa.
        m.multiply(tilt.makeScale(g.half + 0.4, 1, 1));
        this.booms!.setMatrixAt(i * 2 + k, m);
      });
    });
    if (moved) this.booms.instanceMatrix.needsUpdate = true;
  }

  private razed: THREE.InstancedMesh | null = null;
  /** Marca em vermelho os prédios que a obra em prévia tiraria. */
  showRazed(list: Lot[]): void {
    const box = (this.razed ??= new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1).translate(0, 0.5, 0), new THREE.MeshBasicMaterial({ color: 0xe03a2c, transparent: true, opacity: 0.46, depthWrite: false, fog: false }), 160));
    if (!box.parent) {
      box.frustumCulled = false;
      box.renderOrder = 20;
      this.group.add(box);
    }
    const m = new THREE.Matrix4();
    const s = new THREE.Matrix4();
    box.count = Math.min(160, list.length);
    box.visible = box.count > 0;
    for (let i = 0; i < box.count; i += 1) {
      const l = list[i];
      const c = this.sim.world.cities.reduce((a, b) => (Math.hypot(a.x - l.x, a.z - l.z) < Math.hypot(b.x - l.x, b.z - l.z) ? a : b));
      box.setMatrixAt(i, m.makeRotationY(l.rot).setPosition(l.x, c.y + 0.1, l.z).multiply(s.makeScale(l.hw * 2 + 0.8, l.h * 1.12 + 1, l.hd * 2 + 0.8)));
    }
    box.instanceMatrix.needsUpdate = true;
  }

  private site: THREE.Group | null = null;
  private frames: THREE.InstancedMesh | null = null;
  /** Prévia de uma obra: a quadra com a rua em volta, e em dourado os prédios que vão subir. */
  showBlock(p: BlockPlan | null): void {
    if (this.site) {
      this.group.remove(this.site);
      this.site.traverse((o) => (o as THREE.Mesh).isMesh && (o as THREE.Mesh).geometry.dispose());
      this.site = null;
    }
    if (this.frames) this.frames.visible = false;
    if (!p?.city) return;
    const g = this.sim.plans[p.city.id].grid;
    const color = p.ok ? 0xffd24a : 0xff5a44;
    const site = new THREE.Group();
    const flat = (w: number, d: number, x: number, z: number, y: number, opacity: number, tint = color): void => {
      const m = new THREE.Mesh(new THREE.PlaneGeometry(w, d).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: tint, transparent: true, opacity, depthTest: false, fog: false }));
      m.position.set(x, y, z);
      m.renderOrder = 22;
      site.add(m);
    };
    flat(g.px - g.sw, g.pz - g.sw, 0, 0, 0.4, 0.34);
    // A rua nova aparece em cinza; na reforma, só a moldura.
    const t = p.fresh ? g.sw - 4 : 1.6;
    const [a, b] = p.fresh ? [g.px / 2, g.pz / 2] : [(g.px - g.sw) / 2, (g.pz - g.sw) / 2];
    for (const q of [-1, 1]) {
      flat(a * 2 + t, t, 0, q * b, 0.5, 0.72, p.fresh ? 0x5b5a58 : color);
      flat(t, b * 2 - t, q * a, 0, 0.5, 0.72, p.fresh ? 0x5b5a58 : color);
      if (p.fresh) {
        flat((g.px - g.sw) + 1.6, 1.6, 0, (q * (g.pz - g.sw)) / 2, 0.6, 0.95);
        flat(1.6, (g.pz - g.sw) - 1.6, (q * (g.px - g.sw)) / 2, 0, 0.6, 0.95);
      }
    }
    site.position.set(p.x, p.city.y, p.z);
    site.rotation.y = p.city.rot;
    this.group.add(site);
    this.site = site;
    const box = (this.frames ??= new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1).translate(0, 0.5, 0), new THREE.MeshLambertMaterial({ transparent: true, opacity: 0.62, depthWrite: false, fog: false }), 24));
    if (!box.parent) {
      box.frustumCulled = false;
      box.renderOrder = 23;
      this.group.add(box);
    }
    const mat = box.material as THREE.MeshLambertMaterial;
    mat.color.setHex(p.ok ? 0xf2d58a : 0xe2533f);
    mat.emissive.setHex(p.ok ? 0x5a4512 : 0x5a1008);
    const m = new THREE.Matrix4();
    const s = new THREE.Matrix4();
    box.count = Math.min(24, p.lots.length);
    p.lots.slice(0, 24).forEach((l, i) => box.setMatrixAt(i, m.makeRotationY(l.rot).setPosition(l.x, p.city!.y + 0.2, l.z).multiply(s.makeScale(l.hw * 1.8, l.h, l.hd * 1.8))));
    box.instanceMatrix.needsUpdate = true;
    box.visible = box.count > 0;
  }

  /** Bairro novo: mais ruas, e mais carros nelas. */
  townChanged(city: number): void {
    const n = this.sim.plans[city].streets.length;
    const want = Math.round(n * (this.sim.world.cities[city].tier >= 2 ? 0.9 : 0.5));
    const have = this.fleet.filter((c) => c.city === city).length;
    for (let k = have; k < want; k += 1) this.fleet.push({ city, street: n - 1 - ((k * 3) % Math.min(n, 6)), t: 0.5, v: 7 + (k % 5), dir: k % 2 ? 1 : -1, kind: k % this.cars.length });
    this.railsChanged();
  }

  /** Asfalto, calçada, quadra ou largo de estação. */
  paved(x: number, z: number): boolean {
    for (const c of this.sim.world.cities) if (Math.hypot(x - c.x, z - c.z) < this.sim.span(c) + 40 && inTown(c, this.sim.plans[c.id], x, z, 1)) return true;
    for (const s of this.sim.stations.values()) {
      const p = this.sim.pad(s);
      const b = ((x - p.x) * p.dz - (z - p.z) * p.dx) * p.side;
      if (Math.abs((x - p.x) * p.dx + (z - p.z) * p.dz) < p.half && b > -11 && b < p.front + 1) return true;
    }
    return this.avenues.some((l) => l?.some((q) => Math.hypot(q[0] - x, q[1] - z) < 5.6));
  }

  railsChanged(): void {
    this.buildStreets();
    this.dirty = true;
  }
  lotsChanged(): void {
    this.dirty = true;
  }

  update(cam: THREE.Vector3, dt: number, time: number, night: number): void {
    this.lamps.visible = night > 0.05;
    (this.lamps.material as THREE.PointsMaterial).opacity = night * 0.62;
    // Prédios novos crescem do chão nos primeiros segundos.
    let rising = false;
    for (const [k, v] of this.grow) {
      if (v >= 1) this.grow.delete(k);
      else {
        this.grow.set(k, Math.min(1, v + dt / 2.5));
        rising = true;
      }
    }
    if (this.dirty || rising || cam.distanceToSquared(this.last) > 45 * 45) {
      this.last.copy(cam);
      this.dirty = false;
      this.fill(cam);
    }
    this.moveGates(dt);
    for (const c of this.cars) c.begin();
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const p = new THREE.Vector3();
    const one = new THREE.Vector3(1, 1, 1);
    for (const c of this.fleet) {
      const city = this.sim.world.cities[c.city];
      const wide = this.sim.plans[c.city].reach + this.carRange;
      if (Math.abs(city.x - cam.x) > wide || Math.abs(city.z - cam.z) > wide || cam.y - city.y > this.carRange) continue;
      const st = this.sim.plans[c.city].streets;
      let s = st[c.street];
      const L = Math.hypot(s.bx - s.ax, s.bz - s.az);
      const way = this.stretch[c.city][c.street];
      let meters = c.t * L + way.w;
      if (way.shut.length || way.gates.length) {
        // Rua que termina na estação: o carro nasceu dentro dela ou chegou no fim, e volta.
        const next = way.shut.find((q) => Math.abs(q + (c.dir > 0 ? -1 : 1) * 5 - meters) < 5.5);
        if (way.shut.some((q) => Math.abs(q - meters) < 1.2)) {
          c.street = (c.street + 1) % st.length;
          c.t = 0.5;
          continue;
        }
        if (next !== undefined && (next - meters) * c.dir > 0) c.dir = -c.dir as 1 | -1;
      }
      const wait = way.gates.some((k) => {
        const g = this.gates[c.city][k];
        const ahead = (g.at - meters) * c.dir;
        return g.want === 1 && ahead > 8.5 && ahead < 13;
      });
      if (!wait) c.t += (c.v * c.dir * dt) / L;
      meters = c.t * L + way.w;
      if (c.t > 1 || c.t < 0) {
        // Na esquina, segue por outra rua que toque o mesmo ponto.
        const ex = c.t > 1 ? s.bx : s.ax;
        const ez = c.t > 1 ? s.bz : s.az;
        const opts: [number, 1 | -1][] = [];
        for (let i = 0; i < st.length; i += 1) {
          if (i === c.street) continue;
          if (Math.abs(st[i].ax - ex) < 1 && Math.abs(st[i].az - ez) < 1) opts.push([i, 1]);
          else if (Math.abs(st[i].bx - ex) < 1 && Math.abs(st[i].bz - ez) < 1) opts.push([i, -1]);
        }
        const o = opts.length ? opts[Math.floor(Math.abs(Math.sin(time * 7.7 + c.v * 91)) * opts.length) % opts.length] : null;
        if (o) {
          c.street = o[0];
          c.dir = o[1];
        } else c.dir = -c.dir as 1 | -1;
        c.t = c.dir > 0 ? 0 : 1;
        s = st[c.street];
      }
      const ux = (s.bx - s.ax) / L;
      const uz = (s.bz - s.az) / L;
      const off = s.width * 0.24 * c.dir;
      const ramp = this.stretch[c.city][c.street].y?.find((q) => Math.abs(q[0] - c.t * L - this.stretch[c.city][c.street].w) < 0.8);
      p.set(s.ax + (s.bx - s.ax) * c.t - uz * off, ramp ? ramp[1] + 0.03 : city.y + 0.1, s.az + (s.bz - s.az) * c.t + ux * off);
      if (p.distanceTo(cam) > this.carRange) continue;
      m.compose(p, q.setFromAxisAngle(up, Math.atan2(ux * c.dir, uz * c.dir)), one);
      this.cars[c.kind].add(m);
    }
    for (const c of this.cars) c.end();
  }

  private fill(cam: THREE.Vector3): void {
    for (const p of this.near.values()) p.begin();
    for (const p of this.far.values()) p.begin();
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const v = new THREE.Vector3();
    const s = new THREE.Vector3();
    this.sim.world.cities.forEach((c, ci) => {
      const plan = this.sim.plans[ci];
      const dc = Math.hypot(c.x - cam.x, c.z - cam.z) - plan.reach;
      plan.lots.forEach((l, i) => {
        if (!this.sim.lotStanding(ci, i)) return;
        const key = `${ci}:${i}`;
        if (!this.known.has(key)) {
          this.known.add(key);
          if (!this.first) this.grow.set(key, 0);
        }
        if (dc > this.farRange) return;
        const g = this.grow.get(key) ?? 1;
        const d = Math.hypot(l.x - cam.x, c.y + l.h * 0.4 - cam.y, l.z - cam.z);
        const k = 0.94 + ((i * 37) % 11) * 0.012;
        s.set(k, k * (0.05 + 0.95 * g), k);
        m.compose(v.set(l.x, c.y + 0.12, l.z), q.setFromAxisAngle(up, l.rot), s);
        const n = this.near.get(l.type)!;
        if (d < this.nearRange * (l.h > 60 ? 4.5 : l.h > 30 ? 2 : 1)) n.add(m);
        else this.far.get(l.type)!.add(m);
      });
    });
    this.first = false;
    for (const p of this.near.values()) p.end();
    for (const p of this.far.values()) p.end();
  }
}
