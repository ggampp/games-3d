// Via dupla em 3D: lastro com dormentes, trilhos, viadutos, túneis, cruzamentos de
// ponta de estação e a prévia do traçado.

import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { Vec3, leftOf, smootherstep } from '../../core/math';
import type { Polyline } from '../../rail/curve';
import { Edge, PONTE, Plan, Rails, SOLO, TRACK_OFF, TUNEL } from '../malha';
import type { Portal } from './chao';
import type { Model } from './modelos';

export const GAUGE = 1.6;
export const RAIL_TOP = 0.2;
const PIECE = 200;
const TILE = 9.6;
const HALF_W = 5.4;

interface Frame {
  p: Vec3;
  l: Vec3;
  t: Vec3;
  s: number;
}

export function framesOf(path: Polyline, from: number, to: number, step: number): Frame[] {
  const out: Frame[] = [];
  const n = Math.max(1, Math.ceil((to - from) / step - 0.01));
  for (let i = 0; i <= n; i += 1) {
    const s = from + ((to - from) * i) / n;
    const a = path.pointAt(Math.max(0, s - 3));
    const b = path.pointAt(Math.min(path.length, s + 3));
    const d = Math.hypot(b.x - a.x, b.y - a.y, b.z - a.z) || 1;
    const t = { x: (b.x - a.x) / d, y: (b.y - a.y) / d, z: (b.z - a.z) / d };
    out.push({ p: path.pointAt(s), t, l: leftOf(t), s });
  }
  return out;
}

class Ribbon {
  pos: number[] = [];
  uv: number[] = [];
  col: number[] = [];
  idx: number[] = [];
  /** Seção (lateral, altura, tom) extrudada; `shift` desloca a seção inteira em cada quadro. */
  add(fr: Frame[], sec: [number, number, number][], shade?: (i: number) => number, shift?: (i: number) => number, vScale = TILE): void {
    const base = this.pos.length / 3;
    const m = sec.length;
    fr.forEach((f, i) => {
      const k = shade ? shade(i) : 1;
      const o = shift ? shift(i) : 0;
      for (const [l, y, c] of sec) {
        this.pos.push(f.p.x + f.l.x * (l + o), f.p.y + y, f.p.z + f.l.z * (l + o));
        this.uv.push(l / (HALF_W * 2) + 0.5, f.s / vScale);
        this.col.push(c * k, c * k, c * k);
      }
    });
    for (let i = 0; i < fr.length - 1; i += 1) for (let j = 0; j < m - 1; j += 1) {
      const a = base + i * m + j;
      this.idx.push(a, a + 1, a + m, a + 1, a + m + 1, a + m);
    }
  }
  build(): THREE.BufferGeometry {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.pos, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(this.uv, 2));
    g.setAttribute('color', new THREE.Float32BufferAttribute(this.col, 3));
    g.setIndex(this.idx);
    g.computeVertexNormals();
    return g;
  }
}

/** Lastro visto de cima: brita, dormentes e brilho dos trilhos, para duas vias. */
function ballastTexture(): THREE.CanvasTexture {
  const S = 1024;
  const c = document.createElement('canvas');
  c.width = c.height = S;
  const g = c.getContext('2d')!;
  g.fillStyle = '#7f7568';
  g.fillRect(0, 0, S, S);
  let seed = 11;
  const r = (): number => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 26000; i += 1) {
    const v = 86 + r() * 96;
    g.fillStyle = `rgba(${v + 10},${v + 2},${v - 10},0.55)`;
    const q = 2 + r() * 5;
    g.fillRect(r() * S, r() * S, q, q * (0.6 + r() * 0.6));
  }
  const px = S / (HALF_W * 2);
  const py = S / TILE;
  for (const o of [-TRACK_OFF, TRACK_OFF]) {
    const cx = (o + HALF_W) * px;
    // Faixa escurecida por óleo e sombra entre os trilhos.
    const grd = g.createLinearGradient(cx - 1.9 * px, 0, cx + 1.9 * px, 0);
    grd.addColorStop(0, 'rgba(50,40,32,0)');
    grd.addColorStop(0.5, 'rgba(50,40,32,0.42)');
    grd.addColorStop(1, 'rgba(50,40,32,0)');
    g.fillStyle = grd;
    g.fillRect(cx - 1.9 * px, 0, 3.8 * px, S);
    for (let k = 0; k < 15; k += 1) {
      const y = ((k + 0.5) * S) / 15;
      const w = 2.55 * px;
      const h = 0.25 * py;
      g.fillStyle = 'rgba(30,22,16,0.5)';
      g.fillRect(cx - w / 2 - 2, y - h / 2 + 4, w + 6, h + 4);
      const v = 70 + r() * 26;
      g.fillStyle = `rgb(${v + 14},${v - 4},${v - 22})`;
      g.fillRect(cx - w / 2, y - h / 2, w, h);
      g.fillStyle = 'rgba(255,230,200,0.13)';
      g.fillRect(cx - w / 2, y - h / 2, w, 3);
      for (let q = 0; q < 5; q += 1) {
        g.fillStyle = `rgba(30,20,12,${0.12 + r() * 0.15})`;
        g.fillRect(cx - w / 2, y - h / 2 + r() * h, w, 1.4);
      }
    }
    for (const q of [-GAUGE / 2, GAUGE / 2]) {
      g.fillStyle = 'rgba(28,20,15,0.55)';
      g.fillRect(cx + q * px - 8, 0, 17, S);
      g.fillStyle = '#b9b4aa';
      g.fillRect(cx + q * px - 3, 0, 6, S);
    }
  }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.wrapS = THREE.ClampToEdgeWrapping;
  t.wrapT = THREE.RepeatWrapping;
  t.anisotropy = 8;
  return t;
}

const railSection = (c: number): [number, number, number][] => [[c + 0.075, 0, 0.5], [c + 0.04, RAIL_TOP, 1.25], [c - 0.04, RAIL_TOP, 1.25], [c - 0.075, 0, 0.5]];

interface Piece {
  mid: THREE.Vector3;
  near: THREE.Object3D[];
}

interface EdgeView {
  group: THREE.Group;
  pieces: Piece[];
  portals: Portal[];
  key: string;
}

export class TrackView3D {
  readonly group = new THREE.Group();
  readonly ghost = new THREE.Group();
  private views = new Map<number, EdgeView>();
  private ballast = new THREE.MeshLambertMaterial({ map: ballastTexture(), vertexColors: true, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -6 });
  private rail = new THREE.MeshStandardMaterial({ color: 0xa8a49c, vertexColors: true, roughness: 0.35, metalness: 0.55 });
  private tube = new THREE.MeshBasicMaterial({ color: 0xffd9ac, vertexColors: true, side: THREE.DoubleSide, fog: false });
  private planks = new THREE.MeshLambertMaterial({ color: 0x6b513b });

  private pole = poleGeometry();
  private poleMat = new THREE.MeshLambertMaterial({ color: 0x5b4432 });
  /** Sinal de entrada de cada ponta de estação e a via que ele protege. */
  readonly signals: { group: THREE.Group; green: THREE.Mesh[]; red: THREE.Mesh[]; station: number; dir: 1 | -1 }[] = [];
  private lens = {
    greenOn: new THREE.MeshBasicMaterial({ color: 0x5dffa0, fog: false }), greenOff: new THREE.MeshLambertMaterial({ color: 0x123b22 }),
    redOn: new THREE.MeshBasicMaterial({ color: 0xff4a3a, fog: false }), redOff: new THREE.MeshLambertMaterial({ color: 0x43110c }),
  };

  constructor(private rails: Rails, private arch: Model, private pillar: Model, private portal: Model, private signal: Model) {
    this.group.add(this.ghost);
  }

  /** Refaz os trechos que mudaram; devolve as caixas afetadas. */
  sync(): { x0: number; z0: number; x1: number; z1: number }[] {
    const boxes: { x0: number; z0: number; x1: number; z1: number }[] = [];
    const mark = (g: THREE.Object3D): void => {
      const b = new THREE.Box3().setFromObject(g);
      if (!b.isEmpty()) boxes.push({ x0: b.min.x, z0: b.min.z, x1: b.max.x, z1: b.max.z });
    };
    for (const [id, v] of this.views) {
      const e = this.rails.edges.get(id);
      if (e && this.keyOf(e) === v.key) continue;
      mark(v.group);
      this.group.remove(v.group);
      v.group.traverse((o) => {
        const m = o as THREE.Mesh;
        if (m.isMesh && m.userData.own) m.geometry.dispose();
      });
      this.views.delete(id);
    }
    for (const e of this.rails.edges.values()) if (!this.views.has(e.id)) {
      const v = this.make(e);
      this.views.set(e.id, v);
      this.group.add(v.group);
      mark(v.group);
    }
    if (boxes.length) this.placeSignals();
    return boxes;
  }

  /** Um sinal por sentido de chegada, 96 m antes de cada estação. */
  private placeSignals(): void {
    for (const s of this.signals) this.group.remove(s.group);
    this.signals.length = 0;
    if (this.signal.missing) return;
    for (const st of this.rails.edges.values()) {
      if (st.station === null) continue;
      for (const dir of [1, -1] as const) {
        const node = dir === 1 ? st.a : st.b;
        const side = dir === 1 ? st.sa : st.sb;
        for (const l of this.rails.links(node)) {
          if (l.side === side) continue;
          const e = this.rails.edges.get(l.edge)!;
          if (e.station !== null || e.path.length < 110) continue;
          const fromA = e.a === node && e.sa === l.side;
          const s = fromA ? 96 : e.path.length - 96;
          const mode = e.modes[Math.round((s / e.path.length) * (e.modes.length - 1))];
          if (mode === TUNEL) continue;
          const p = e.path.pointAt(s);
          const t = e.path.tangentAt(s);
          const h = Math.hypot(t.x, t.z);
          // Sentido de quem chega à estação.
          const k = fromA ? -1 : 1;
          const dx = (t.x / h) * k;
          const dz = (t.z / h) * k;
          const g = new THREE.Group();
          const green: THREE.Mesh[] = [];
          const red: THREE.Mesh[] = [];
          for (const part of this.signal.parts) {
            const m = new THREE.Mesh(part.geo, part.mat);
            m.castShadow = true;
            if (/verde/i.test(part.name)) green.push(m);
            else if (/vermelho/i.test(part.name)) red.push(m);
            g.add(m);
          }
          g.position.set(p.x - dz * 5.4, p.y - 0.4, p.z + dx * 5.4);
          g.rotation.y = Math.atan2(-dx, -dz);
          this.group.add(g);
          this.signals.push({ group: g, green, red, station: st.id, dir });
        }
      }
    }
  }

  updateSignals(free: (station: number, dir: 1 | -1) => boolean): void {
    for (const s of this.signals) {
      const ok = free(s.station, s.dir);
      for (const m of s.green) m.material = ok ? this.lens.greenOn : this.lens.greenOff;
      for (const m of s.red) m.material = ok ? this.lens.redOff : this.lens.redOn;
    }
  }

  /** O desenho de um trecho depende também dos vizinhos (cruzamentos e bocas de túnel). */
  private keyOf(e: Edge): string {
    const n = [e.a, e.b].map((q) => this.rails.links(q).map((l) => {
      const o = this.rails.edges.get(l.edge)!;
      return `${l.edge}${o.station !== null ? 's' : ''}`;
    }).join('.')).join('|');
    return `${e.id}:${e.path.length.toFixed(1)}:${n}`;
  }

  portals(): Portal[] {
    return [...this.views.values()].flatMap((v) => v.portals);
  }

  private make(e: Edge): EdgeView {
    const group = new THREE.Group();
    const pieces: Piece[] = [];
    const portals: Portal[] = [];
    const L = e.path.length;
    const lift = 0.006 * (e.id % 6);
    const modeAt = (s: number): number => e.modes[Math.min(e.modes.length - 1, Math.max(0, Math.round((s / L) * (e.modes.length - 1))))];
    const own = (geo: THREE.BufferGeometry, mat: THREE.Material, cast = false): THREE.Mesh => {
      const m = new THREE.Mesh(geo, mat);
      m.userData.own = true;
      m.receiveShadow = true;
      m.castShadow = cast;
      group.add(m);
      return m;
    };
    const count = Math.max(1, Math.round(L / PIECE));
    for (let k = 0; k < count; k += 1) {
      const a = (L * k) / count;
      const b = (L * (k + 1)) / count;
      const fr = framesOf(e.path, a, b, 8);
      const dark = (i: number): number => (modeAt(fr[i].s) === TUNEL ? 0.2 : 1);
      const bed = new Ribbon();
      bed.add(fr, [[HALF_W + 0.35, -0.75, 0.86], [4.2, -0.02 + lift, 1], [-4.2, -0.02 + lift, 1], [-HALF_W - 0.35, -0.75, 0.86]], dark);
      own(bed.build(), this.ballast);
      const rl = new Ribbon();
      for (const o of [-TRACK_OFF, TRACK_OFF]) for (const q of [-GAUGE / 2, GAUGE / 2]) rl.add(fr, railSection(o + q), dark);
      const near = own(rl.build(), this.rail);
      const mid = e.path.pointAt((a + b) / 2);
      pieces.push({ mid: new THREE.Vector3(mid.x, mid.y, mid.z), near: [near] });
    }
    // Cruzamento em X junto às pontas de estação.
    for (const [node, first] of [[e.a, true], [e.b, false]] as const) {
      if (e.station !== null) break;
      if (!this.rails.links(node).some((l) => l.edge !== e.id && this.rails.edges.get(l.edge)!.station !== null)) continue;
      if (L < 90) continue;
      const fr = framesOf(e.path, first ? 10 : L - 74, first ? 74 : L - 10, 4);
      const x = new Ribbon();
      for (const dir of [1, -1]) for (const q of [-GAUGE / 2, GAUGE / 2]) x.add(fr, railSection(q), undefined, (i) => dir * TRACK_OFF * (-1 + 2 * smootherstep(i / (fr.length - 1))));
      const m = own(x.build(), this.rail);
      const mid = fr[8].p;
      pieces.push({ mid: new THREE.Vector3(mid.x, mid.y, mid.z), near: [m] });
      const ties: THREE.Matrix4[] = [];
      for (let i = 0; i < fr.length; i += 1) {
        const f = fr[i];
        const mx = new THREE.Matrix4().makeBasis(new THREE.Vector3(f.l.x, 0, f.l.z), new THREE.Vector3(0, 1, 0), new THREE.Vector3(f.t.x, 0, f.t.z).normalize());
        mx.scale(new THREE.Vector3(7.4, 0.08, 0.3)).setPosition(f.p.x, f.p.y + 0.012, f.p.z);
        ties.push(mx);
      }
      const im = new THREE.InstancedMesh(BOX, this.planks, ties.length);
      ties.forEach((t, i) => im.setMatrixAt(i, t));
      im.computeBoundingSphere();
      im.receiveShadow = true;
      group.add(im);
    }
    // Postes de telégrafo a cada 45 m, fora de pontes, túneis e estações.
    if (e.station === null) {
      const list: THREE.Matrix4[] = [];
      for (let s = 20; s < L - 10; s += 45) {
        if (modeAt(s) !== SOLO || modeAt(Math.max(0, s - 16)) !== SOLO || modeAt(Math.min(L, s + 16)) !== SOLO) continue;
        const f = framesOf(e.path, s, Math.min(L, s + 0.5), 8)[0];
        const m = new THREE.Matrix4().makeRotationY(Math.atan2(f.t.x, f.t.z));
        list.push(m.setPosition(f.p.x + f.l.x * 7.1, f.p.y - 0.8, f.p.z + f.l.z * 7.1));
      }
      if (list.length) {
        const im = new THREE.InstancedMesh(this.pole, this.poleMat, list.length);
        list.forEach((q, i) => im.setMatrixAt(i, q));
        im.computeBoundingSphere();
        im.castShadow = true;
        group.add(im);
      }
    }
    // Trechos contínuos de viaduto e túnel.
    let i = 0;
    const cum = e.path.cum;
    while (i < e.modes.length) {
      const m = e.modes[i];
      let j = i;
      while (j + 1 < e.modes.length && e.modes[j + 1] === m) j += 1;
      const s0 = i === 0 ? 0 : (cum[i - 1] + cum[i]) / 2;
      const s1 = j === e.modes.length - 1 ? L : (cum[j] + cum[j + 1]) / 2;
      if (m === PONTE) this.bridge(group, e, s0, s1);
      else if (m === TUNEL) {
        this.tunnel(group, e, s0, s1);
        const open = (node: number, atEnd: boolean): boolean => {
          if (!atEnd) return true;
          return !this.rails.links(node).some((l) => {
            if (l.edge === e.id) return false;
            const o = this.rails.edges.get(l.edge)!;
            return o.modes[o.a === node ? 0 : o.modes.length - 1] === TUNEL;
          });
        };
        if (open(e.a, i === 0)) portals.push(this.mouth(group, e, s0, -1));
        if (open(e.b, j === e.modes.length - 1)) portals.push(this.mouth(group, e, s1, 1));
      }
      i = j + 1;
    }
    return { group, pieces, portals, key: this.keyOf(e) };
  }

  private bridge(group: THREE.Group, e: Edge, s0: number, s1: number): void {
    const n = Math.max(1, Math.round((s1 - s0) / 20));
    const d = (s1 - s0) / n;
    const arcs: THREE.Matrix4[] = [];
    const pil: THREE.Matrix4[] = [];
    const basis = (a: Vec3, b: Vec3, sz: number): THREE.Matrix4 => {
      const t = new THREE.Vector3(b.x - a.x, b.y - a.y, b.z - a.z).normalize();
      const x = new THREE.Vector3(t.z, 0, -t.x).normalize();
      const y = new THREE.Vector3().crossVectors(t, x);
      return new THREE.Matrix4().makeBasis(x, y, t).scale(new THREE.Vector3(1, 1, sz));
    };
    for (let i = 0; i < n; i += 1) {
      const a = e.path.pointAt(s0 + d * i);
      const b = e.path.pointAt(s0 + d * (i + 1));
      arcs.push(basis(a, b, (Math.hypot(b.x - a.x, b.z - a.z) / 20) * 1.012).setPosition((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2));
    }
    for (let i = 0; i <= n; i += 1) {
      const p = e.path.pointAt(s0 + d * i);
      const t = e.path.tangentAt(Math.min(e.path.length, s0 + d * i));
      const h = Math.hypot(t.x, t.z);
      const g = this.rails.world.height(p.x, p.z);
      const m = new THREE.Matrix4().makeBasis(new THREE.Vector3(t.z / h, 0, -t.x / h), new THREE.Vector3(0, 1, 0), new THREE.Vector3(t.x / h, 0, t.z / h));
      for (let y = p.y - 8.9; y > g - 3; y -= 10) pil.push(m.clone().setPosition(p.x, y, p.z));
    }
    const place = (src: Model, list: THREE.Matrix4[]): void => {
      if (!list.length) return;
      for (const part of src.parts) {
        const im = new THREE.InstancedMesh(part.geo, part.mat, list.length);
        list.forEach((q, i) => im.setMatrixAt(i, q));
        im.computeBoundingSphere();
        im.castShadow = im.receiveShadow = true;
        group.add(im);
      }
    };
    place(this.arch, arcs);
    place(this.pillar, pil);
  }

  private tunnel(group: THREE.Group, e: Edge, s0: number, s1: number): void {
    const fr = framesOf(e.path, s0, s1, 8);
    const sec: [number, number, number][] = [[-5.1, -0.7, 0.10], [-5.1, 3.6, 0.13]];
    for (let k = 0; k <= 8; k += 1) {
      const a = Math.PI - (k / 8) * Math.PI;
      sec.push([Math.cos(a) * 5.1, 3.6 + Math.sin(a) * 4.4, 0.12]);
    }
    sec.push([5.1, 3.6, 0.13], [5.1, -0.7, 0.10]);
    const r = new Ribbon();
    r.add(fr, sec, (i) => (i % 3 === 0 ? 1.5 : 0.55));
    const m = new THREE.Mesh(r.build(), this.tube);
    m.userData.own = true;
    group.add(m);
  }

  private mouth(group: THREE.Group, e: Edge, s: number, dir: 1 | -1): Portal {
    const p = e.path.pointAt(s);
    const t = e.path.tangentAt(Math.min(Math.max(s, 0.1), e.path.length - 0.1));
    const h = Math.hypot(t.x, t.z);
    const dx = (t.x / h) * dir;
    const dz = (t.z / h) * dir;
    for (const part of this.portal.parts) {
      const m = new THREE.Mesh(part.geo, part.mat);
      m.position.set(p.x, p.y, p.z);
      m.rotation.y = Math.atan2(dx, dz);
      m.castShadow = m.receiveShadow = true;
      group.add(m);
    }
    return { x: p.x, y: p.y, z: p.z, dx, dz };
  }

  /** Esconde os trilhos em relevo longe da câmera; de longe a textura basta. */
  update(cam: THREE.Vector3, reach: number): void {
    for (const v of this.views.values()) for (const p of v.pieces) {
      const on = p.mid.distanceTo(cam) < reach;
      for (const o of p.near) o.visible = on;
    }
  }

  clearGhost(): void {
    for (const c of [...this.ghost.children]) {
      this.ghost.remove(c);
      (c as THREE.Mesh).geometry?.dispose();
    }
  }

  /** Prévia: faixa colorida por tipo de obra, com estacas até o chão nos viadutos. */
  showGhost(plan: Plan, wide = 5.2): void {
    this.clearGhost();
    if (plan.pts.length < 2) return;
    const pos: number[] = [];
    const col: number[] = [];
    const idx: number[] = [];
    const cOk = [new THREE.Color(0xf2d489), new THREE.Color(0x6fc3e8), new THREE.Color(0xf08a3c)];
    const bad = new THREE.Color(0xe04a3a);
    const p = plan.pts;
    for (let i = 0; i < p.length; i += 1) {
      const a = p[Math.max(0, i - 1)];
      const b = p[Math.min(p.length - 1, i + 1)];
      const l = leftOf({ x: b.x - a.x, y: 0, z: b.z - a.z });
      const c = plan.ok ? cOk[plan.modes[i] ?? SOLO] : bad;
      const y = p[i].y + 0.9;
      pos.push(p[i].x + l.x * wide, y, p[i].z + l.z * wide, p[i].x - l.x * wide, y, p[i].z - l.z * wide);
      col.push(c.r, c.g, c.b, c.r, c.g, c.b);
      if (i) {
        const k = i * 2;
        idx.push(k - 2, k, k - 1, k - 1, k, k + 1);
      }
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
    g.setIndex(idx);
    const m = new THREE.Mesh(g, GHOST);
    m.renderOrder = 20;
    m.frustumCulled = false;
    this.ghost.add(m);
    const line: number[] = [];
    for (let i = 0; i < p.length; i += 4) {
      const h = this.rails.world.height(p[i].x, p[i].z);
      line.push(p[i].x, p[i].y + 0.9, p[i].z, p[i].x, Math.max(0, h), p[i].z);
    }
    const lg = new THREE.BufferGeometry();
    lg.setAttribute('position', new THREE.Float32BufferAttribute(line, 3));
    const lm = new THREE.LineSegments(lg, GHOST_LINE);
    lm.renderOrder = 21;
    lm.frustumCulled = false;
    this.ghost.add(lm);
  }
}

function poleGeometry(): THREE.BufferGeometry {
  const parts = [new THREE.CylinderGeometry(0.09, 0.14, 7.6, 6).translate(0, 3.8, 0), new THREE.BoxGeometry(1.9, 0.12, 0.12).translate(0, 7, 0), new THREE.BoxGeometry(1.4, 0.12, 0.12).translate(0, 6.3, 0)];
  for (const x of [-0.8, -0.35, 0.35, 0.8]) parts.push(new THREE.BoxGeometry(0.09, 0.18, 0.09).translate(x, 7.15, 0));
  return mergeGeometries(parts)!;
}
const BOX = new THREE.BoxGeometry(1, 1, 1);
const GHOST = new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, opacity: 0.72, depthTest: false, depthWrite: false, side: THREE.DoubleSide, fog: false });
const GHOST_LINE = new THREE.LineBasicMaterial({ color: 0xfff3cf, transparent: true, opacity: 0.55, depthTest: false, fog: false });
