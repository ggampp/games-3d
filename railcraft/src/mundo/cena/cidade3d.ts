// Cidades: ruas, calçadas, prédios instanciados (perto e longe) e carros andando.

import * as THREE from 'three';
import { BUILDINGS } from '../cidade';
import type { Sim } from '../sim';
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
      const n = (max.get(id) ?? 0) + 4;
      const a = new Pool(m.near, Math.min(n, 260));
      const b = new Pool(m.far, n, false);
      this.near.set(id, a);
      this.far.set(id, b);
      this.group.add(a.group, b.group);
    }
    this.cars = cars.map((c) => new Pool(c, 90));
    for (const c of this.cars) this.group.add(c.group);
    this.buildStreets();
    // Iluminação das esquinas e do meio das quadras.
    const at: number[] = [];
    sim.world.cities.forEach((c, i) => {
      const seen = new Set<string>();
      for (const s of sim.plans[i].streets) for (const k of [0, 0.5, 1]) {
        const x = s.ax + (s.bx - s.ax) * k;
        const z = s.az + (s.bz - s.az) * k;
        const key = `${Math.round(x / 4)},${Math.round(z / 4)}`;
        if (seen.has(key)) continue;
        seen.add(key);
        at.push(x, c.y + 5.5, z);
      }
    });
    const lg = new THREE.BufferGeometry();
    lg.setAttribute('position', new THREE.Float32BufferAttribute(at, 3));
    this.lamps = new THREE.Points(lg, new THREE.PointsMaterial({ map: lampGlow(), color: 0xffb35c, size: 22, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending }));
    this.lamps.visible = false;
    this.group.add(this.lamps);
    let seed = 9;
    const r = (): number => ((seed = (seed * 16807) % 2147483647) / 2147483647);
    sim.world.cities.forEach((c, i) => {
      const s = sim.plans[i].streets;
      const n = Math.round(s.length * (c.tier >= 2 ? 0.9 : 0.5));
      for (let k = 0; k < n; k += 1) this.fleet.push({ city: i, street: Math.floor(r() * s.length), t: r(), v: 7 + r() * 5, dir: r() < 0.5 ? 1 : -1, kind: Math.floor(r() * cars.length) });
    });
  }

  private buildStreets(): void {
    const road = new THREE.MeshLambertMaterial({ map: streetTexture(), polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -14 });
    const pave = new THREE.MeshLambertMaterial({ vertexColors: true, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -8 });
    this.sim.world.cities.forEach((c, i) => {
      const plan = this.sim.plans[i];
      const segs = this.sim.rails.segsNear(c.x - c.radius * 1.3, c.z - c.radius * 1.3, c.x + c.radius * 1.3, c.z + c.radius * 1.3, 40);
      const hit = (x: number, z: number, w: number): boolean => segs.some((g) => {
        if (g.wl < 0) return false;
        const dx = g.bx - g.ax;
        const dz = g.bz - g.az;
        const t = Math.max(0, Math.min(1, ((x - g.ax) * dx + (z - g.az) * dz) / (dx * dx + dz * dz)));
        return Math.hypot(g.ax + dx * t - x, g.az + dz * t - z) < Math.min(g.wl, 25) + w;
      });
      const pos: number[] = [];
      const uv: number[] = [];
      const idx: number[] = [];
      const y = c.y + 0.07;
      for (const s of plan.streets) {
        const L = Math.hypot(s.bx - s.ax, s.bz - s.az);
        const ux = (s.bx - s.ax) / L;
        const uz = (s.bz - s.az) / L;
        const w = s.width / 2;
        // Pedaços de 10 m; os que caem sobre a via férrea ficam de fora.
        const n = Math.ceil((L + s.width) / 10);
        for (let k = 0; k < n; k += 1) {
          const a = -w + ((L + 2 * w) * k) / n;
          const b = -w + ((L + 2 * w) * (k + 1)) / n;
          const mx = s.ax + ux * (a + b) * 0.5;
          const mz = s.az + uz * (a + b) * 0.5;
          if (segs.length && hit(mx, mz, 1)) continue;
          const o = pos.length / 3;
          for (const [q, e] of [[a, -1], [a, 1], [b, 1], [b, -1]]) {
            pos.push(s.ax + ux * q + uz * w * e, y, s.az + uz * q - ux * w * e);
            uv.push(e * 0.5 + 0.5, q / 12);
          }
          idx.push(o, o + 2, o + 1, o, o + 3, o + 2);
        }
      }
      // Avenida da estação: do largo até a rua mais próxima, acompanhando o chão.
      for (const st of this.sim.stations.values()) {
        if (st.city !== i) continue;
        const sx = st.x + st.dz * st.side * 26;
        const sz = st.z - st.dx * st.side * 26;
        let best: [number, number] | null = null;
        let bd = 620;
        for (const s of plan.streets) for (const [x, z] of [[s.ax, s.az], [s.bx, s.bz]]) {
          const d = Math.hypot(x - sx, z - sz);
          // Só do lado do largo, para não atravessar a via.
          if (d < bd && ((x - st.x) * st.dz - (z - st.z) * st.dx) * st.side > 24) {
            bd = d;
            best = [x, z];
          }
        }
        if (!best || bd < 12) continue;
        const n = Math.max(1, Math.round(bd / 9));
        const ux = (best[0] - sx) / bd;
        const uz = (best[1] - sz) / bd;
        for (let k = 0; k <= n; k += 1) {
          const q = (bd * k) / n;
          for (const e of [-1, 1]) {
            const x = sx + ux * q + uz * 5 * e;
            const z = sz + uz * q - ux * 5 * e;
            pos.push(x, Math.max(c.y - 30, this.sim.rails.ground(x, z)) + 0.14, z);
            uv.push(e * 0.5 + 0.5, q / 12);
          }
          if (k) {
            const o = pos.length / 3 - 4;
            idx.push(o, o + 3, o + 1, o, o + 2, o + 3);
          }
        }
      }
      const g = new THREE.BufferGeometry();
      g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
      g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
      g.setIndex(idx);
      g.computeVertexNormals();
      const m = new THREE.Mesh(g, road);
      m.receiveShadow = true;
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
      for (const b of plan.blocks) {
        if (segs.length && hit(b.x, b.z, Math.min(b.hw, b.hd))) {
          // Quarteirão cortado pela ferrovia: ladrilhos menores, sem os que caem na via.
          const t = 11;
          const nu = Math.ceil((b.hw * 2) / t);
          const nv = Math.ceil((b.hd * 2) / t);
          for (let p = 0; p < nu; p += 1) for (let q = 0; q < nv; q += 1) {
            const u = -b.hw + ((p + 0.5) * b.hw * 2) / nu;
            const v = -b.hd + ((q + 0.5) * b.hd * 2) / nv;
            const x = b.x + u * cs + v * sn;
            const z = b.z - u * sn + v * cs;
            if (!hit(x, z, 5)) quad(x, z, b.hw / nu, b.hd / nv, 0.13, b.green ? [0.33, 0.45, 0.2] : [0.56, 0.53, 0.47]);
          }
          continue;
        }
        quad(b.x, b.z, b.hw, b.hd, 0.16, [0.6, 0.57, 0.51]);
        quad(b.x, b.z, b.hw - 3.4, b.hd - 3.4, 0.2, b.green ? [0.31, 0.44, 0.18] : [0.5, 0.47, 0.42]);
      }
      const bg = new THREE.BufferGeometry();
      bg.setAttribute('position', new THREE.Float32BufferAttribute(bp, 3));
      bg.setAttribute('color', new THREE.Float32BufferAttribute(bc, 3));
      bg.setIndex(bi);
      bg.computeVertexNormals();
      const bm = new THREE.Mesh(bg, pave);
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
    });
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
    for (const c of this.cars) c.begin();
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const p = new THREE.Vector3();
    const one = new THREE.Vector3(1, 1, 1);
    for (const c of this.fleet) {
      const city = this.sim.world.cities[c.city];
      if (Math.abs(city.x - cam.x) > city.radius + this.carRange || Math.abs(city.z - cam.z) > city.radius + this.carRange || cam.y - city.y > this.carRange) continue;
      const st = this.sim.plans[c.city].streets;
      let s = st[c.street];
      const L = Math.hypot(s.bx - s.ax, s.bz - s.az);
      c.t += (c.v * c.dir * dt) / L;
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
      p.set(s.ax + (s.bx - s.ax) * c.t - uz * off, city.y + 0.1, s.az + (s.bz - s.az) * c.t + ux * off);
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
      const dc = Math.hypot(c.x - cam.x, c.z - cam.z) - c.radius;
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
