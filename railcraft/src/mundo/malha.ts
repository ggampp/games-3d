// Malha ferroviária do mundo aberto: nós, trechos de via dupla, traçado por arcos,
// perfil que acompanha o relevo, viadutos, túneis, custo e busca de caminho.

import { Vec3, clamp } from '../core/math';
import { Polyline } from '../rail/curve';
import { BUILD_HALF, World } from './gera';

/** Afastamento de cada via em relação ao eixo da via dupla. */
export const TRACK_OFF = 2.2;
/** Meia largura do leito em solo. */
export const BED_HALF = 8;
/** Meia largura do pátio nivelado das estações. */
export const STATION_HALF = 26;
/** O chão fica este tanto abaixo da base dos trilhos. */
export const BED_DROP = 0.62;
export const MAX_GRADE = 0.035;
export const MIN_RADIUS = 120;
export const STEP = 8;
const MAX_FILL = 8;
const MAX_CUT = 11;
const FILL_SLOPE = 1.6;
const CUT_SLOPE = 1.35;
const CELL = 64;

export const SOLO = 0;
export const PONTE = 1;
export const TUNEL = 2;

export const PRICE = {
  track: 95,
  earth: 7,
  bridge: 620,
  tunnel: 980,
  refund: 0.35,
};

export type Side = 1 | -1;

export interface RailNode {
  id: number;
  x: number;
  y: number;
  z: number;
  /** Direção unitária "para a frente" no plano. */
  dx: number;
  dz: number;
  /** Rampa ao longo de (dx, dz). */
  g: number;
}

export interface Edge {
  id: number;
  a: number;
  b: number;
  /** Lado do nó por onde o trecho sai: +1 na direção do nó, -1 na oposta. */
  sa: Side;
  sb: Side;
  path: Polyline;
  modes: Uint8Array;
  /** Velocidade permitida em cada ponto, m/s. */
  limit: Float32Array;
  station: number | null;
  cost: number;
}

export interface DirEdge {
  edge: number;
  dir: Side;
}

/** Ponta do traçado: livre, num nó, ou no meio de um trecho. */
export interface Anchor {
  x: number;
  z: number;
  node?: number;
  side?: Side;
  edge?: number;
  s?: number;
  /** Ponta livre com direção já decidida (rumo ao resto do traçado) e altura. */
  dir?: [number, number];
  y?: number;
}

export interface Plan {
  ok: boolean;
  error?: string;
  pts: Vec3[];
  modes: Uint8Array;
  length: number;
  cost: number;
  minRadius: number;
  maxGrade: number;
  bridge: number;
  tunnel: number;
  limit: number;
  /** Direções de saída (início) e chegada (fim). */
  d0: [number, number];
  d1: [number, number];
  from: Anchor;
  to: Anchor;
}

export interface Seg {
  ax: number;
  ay: number;
  az: number;
  bx: number;
  by: number;
  bz: number;
  wl: number;
  wr: number;
  /** 1: não estende o corte além da ponta A; 2: idem na ponta B (bocas de túnel). */
  cap: number;
  edge: number;
}

/** Aceleração lateral aceita pelos passageiros: define a velocidade em curva. */
export const LATERAL = 1.7;
export const LINE_MAX = 90;

export function speedLimits(pts: Vec3[]): Float32Array {
  const n = pts.length;
  const out = new Float32Array(n);
  for (let i = 0; i < n; i += 1) {
    const a = pts[Math.max(0, i - 2)];
    const c = pts[Math.min(n - 1, i + 2)];
    const b = pts[clamp(i, 1, n - 2)] ?? pts[i];
    const abx = b.x - a.x, abz = b.z - a.z, bcx = c.x - b.x, bcz = c.z - b.z, acx = c.x - a.x, acz = c.z - a.z;
    const cross = Math.abs(abx * bcz - abz * bcx);
    const prod = Math.hypot(abx, abz) * Math.hypot(bcx, bcz) * Math.hypot(acx, acz);
    const R = cross < 1e-3 ? 1e6 : prod / (2 * cross);
    out[i] = Math.min(LINE_MAX, Math.sqrt(LATERAL * R));
  }
  return out;
}

/** Arco que sai de P na direção D e chega em Q. */
function arc(px: number, pz: number, dx: number, dz: number, qx: number, qz: number): { pts: [number, number][]; r: number; ex: number; ez: number } {
  const cx = qx - px;
  const cz = qz - pz;
  const c = Math.hypot(cx, cz);
  const cross = (dx * cz - dz * cx) / (c || 1);
  const dt = (dx * cx + dz * cz) / (c || 1);
  const theta = Math.atan2(cross, dt);
  // Direção de chegada: reflexão da saída em torno da corda.
  const ux = cx / (c || 1);
  const uz = cz / (c || 1);
  const ex = 2 * dt * ux - dx;
  const ez = 2 * dt * uz - dz;
  const pts: [number, number][] = [];
  if (Math.abs(theta) < 1e-4) {
    const n = Math.max(1, Math.round(c / STEP));
    for (let i = 0; i <= n; i += 1) pts.push([px + (cx * i) / n, pz + (cz * i) / n]);
    return { pts, r: 1e6, ex: ux, ez: uz };
  }
  const r = c / (2 * Math.sin(Math.abs(theta)));
  const sg = Math.sign(theta);
  const ox = px - dz * r * sg;
  const oz = pz + dx * r * sg;
  const L = r * 2 * Math.abs(theta);
  const n = Math.max(2, Math.round(L / STEP));
  const a0 = Math.atan2(pz - oz, px - ox);
  for (let i = 0; i <= n; i += 1) {
    const a = a0 + sg * ((2 * Math.abs(theta) * i) / n);
    pts.push([ox + Math.cos(a) * r, oz + Math.sin(a) * r]);
  }
  pts[pts.length - 1] = [qx, qz];
  return { pts, r, ex, ez };
}

export class Rails {
  readonly nodes = new Map<number, RailNode>();
  readonly edges = new Map<number, Edge>();
  private at = new Map<number, { edge: number; side: Side }[]>();
  private hash = new Map<number, Seg[]>();
  private nextNode = 1;
  private nextEdge = 1;
  version = 0;

  constructor(readonly world: World) {}

  links(node: number): { edge: number; side: Side }[] {
    return this.at.get(node) ?? [];
  }
  sideEdges(node: number, side: Side): number[] {
    return this.links(node).filter((l) => l.side === side).map((l) => l.edge);
  }

  addNode(x: number, y: number, z: number, dx: number, dz: number, g = 0, id = this.nextNode): RailNode {
    const n = { id, x, y, z, dx, dz, g };
    this.nodes.set(id, n);
    this.nextNode = Math.max(this.nextNode, id + 1);
    return n;
  }

  insertEdge(e: Omit<Edge, 'limit' | 'path' | 'id'> & { pts: Vec3[]; id?: number }): Edge {
    const id = e.id ?? this.nextEdge;
    this.nextEdge = Math.max(this.nextEdge, id + 1);
    const path = new Polyline(e.pts);
    const edge: Edge = { id, a: e.a, b: e.b, sa: e.sa, sb: e.sb, modes: e.modes, station: e.station, cost: e.cost, path, limit: speedLimits(path.pts) };
    this.edges.set(id, edge);
    for (const [node, side] of [[e.a, e.sa], [e.b, e.sb]] as const) {
      const l = this.at.get(node) ?? [];
      l.push({ edge: id, side });
      this.at.set(node, l);
    }
    this.addSegs(edge, e.station !== null ? [STATION_HALF, STATION_HALF] : [BED_HALF, BED_HALF]);
    this.version += 1;
    return edge;
  }

  private addSegs(e: Edge, w: [number, number]): void {
    const p = e.path.pts;
    for (let i = 0; i < p.length - 1; i += 1) {
      const m = Math.max(e.modes[i], e.modes[i + 1]);
      // Pontes e túneis não mexem no chão, mas contam para cruzamentos.
      const cap = (i > 0 && e.modes[i - 1] === TUNEL ? 1 : 0) | (i + 2 < p.length && e.modes[i + 2] === TUNEL ? 2 : 0);
      const seg: Seg = { ax: p[i].x, ay: p[i].y, az: p[i].z, bx: p[i + 1].x, by: p[i + 1].y, bz: p[i + 1].z, wl: m ? -1 : w[0], wr: m ? -1 : w[1], cap, edge: e.id };
      const key = this.key(Math.floor((seg.ax + seg.bx) / 2 / CELL), Math.floor((seg.az + seg.bz) / 2 / CELL));
      const list = this.hash.get(key);
      if (list) list.push(seg);
      else this.hash.set(key, [seg]);
    }
  }

  private key(ix: number, iz: number): number {
    return (ix + 512) * 2048 + iz + 512;
  }

  removeEdge(id: number): void {
    const e = this.edges.get(id);
    if (!e) return;
    this.edges.delete(id);
    for (const [k, list] of this.hash) {
      const left = list.filter((s) => s.edge !== id);
      if (left.length === list.length) continue;
      if (left.length) this.hash.set(k, left);
      else this.hash.delete(k);
    }
    for (const n of new Set([e.a, e.b])) {
      const l = this.links(n).filter((q) => q.edge !== id);
      if (l.length) this.at.set(n, l);
      else {
        this.at.delete(n);
        this.nodes.delete(n);
      }
    }
    this.version += 1;
  }

  /** Divide um trecho comum em `s`; devolve o nó novo e os dois pedaços. */
  splitEdge(id: number, s: number): { node: RailNode; first: Edge; second: Edge } {
    const e = this.edges.get(id)!;
    const p = e.path.pointAt(s);
    const t = e.path.tangentAt(s);
    const h = Math.hypot(t.x, t.z);
    const cut = e.path.cum.findIndex((c) => c > s);
    const left = [...e.path.pts.slice(0, cut), p];
    const right = [p, ...e.path.pts.slice(cut)];
    const ml = new Uint8Array([...e.modes.slice(0, cut), e.modes[cut]]);
    const mr = new Uint8Array([e.modes[cut], ...e.modes.slice(cut)]);
    const { a, b, sa, sb, cost } = e;
    // Segura os nós das pontas enquanto o trecho antigo sai.
    const na = this.nodes.get(a)!;
    const nb = this.nodes.get(b)!;
    this.removeEdge(id);
    this.nodes.set(a, na);
    this.nodes.set(b, nb);
    const node = this.addNode(p.x, p.y, p.z, t.x / h, t.z / h, t.y / h);
    const k = s / e.path.length;
    const first = this.insertEdge({ a, sa, b: node.id, sb: -1, pts: left, modes: ml, station: null, cost: cost * k });
    const second = this.insertEdge({ a: node.id, sa: 1, b, sb, pts: right, modes: mr, station: null, cost: cost * (1 - k) });
    return { node, first, second };
  }

  /** Segmentos perto de um retângulo, para acomodar o relevo. */
  segsNear(x0: number, z0: number, x1: number, z1: number, reach = 64): Seg[] {
    const out: Seg[] = [];
    if (this.hash.size === 0) return out;
    for (let ix = Math.floor((x0 - reach) / CELL); ix <= Math.floor((x1 + reach) / CELL); ix += 1)
      for (let iz = Math.floor((z0 - reach) / CELL); iz <= Math.floor((z1 + reach) / CELL); iz += 1) {
        const l = this.hash.get(this.key(ix, iz));
        if (l) for (const s of l) out.push(s);
      }
    return out;
  }

  /** Altura do chão já com cortes e aterros. `extra` alarga o leito nos níveis distantes do relevo. */
  ground(x: number, z: number, segs = this.segsNear(x, z, x, z), extra = 0): number {
    return conform(this.world.height(x, z), x, z, segs, extra);
  }

  /** Ponto da malha mais próximo de (x, z). */
  nearest(x: number, z: number, reach: number): { edge: Edge; s: number; d: number; x: number; y: number; z: number } | null {
    let best: { seg: Seg; t: number; d: number } | null = null;
    for (const g of this.segsNear(x, z, x, z, reach + 8)) {
      const dx = g.bx - g.ax;
      const dz = g.bz - g.az;
      const t = clamp(((x - g.ax) * dx + (z - g.az) * dz) / (dx * dx + dz * dz || 1), 0, 1);
      const d = Math.hypot(g.ax + dx * t - x, g.az + dz * t - z);
      if (d <= reach && (!best || d < best.d)) best = { seg: g, t, d };
    }
    if (!best) return null;
    const edge = this.edges.get(best.seg.edge)!;
    const i = edge.path.pts.findIndex((p) => p.x === best!.seg.ax && p.z === best!.seg.az);
    const s = edge.path.cum[i] + (edge.path.cum[i + 1] - edge.path.cum[i]) * best.t;
    const p = edge.path.pointAt(s);
    return { edge, s, d: best.d, x: p.x, y: p.y, z: p.z };
  }

  nearestNode(x: number, z: number, reach: number): RailNode | null {
    let best: RailNode | null = null;
    let bd = reach;
    for (const n of this.nodes.values()) {
      const d = Math.hypot(n.x - x, n.z - z);
      if (d < bd) {
        bd = d;
        best = n;
      }
    }
    return best;
  }

  // --- Traçado -------------------------------------------------------------

  /** Saída de uma ponta do traçado rumo a (tx, tz): escolhe o lado do nó ou da via. */
  exit(a: Anchor, tx: number, tz: number): { x: number; y: number; z: number; dx: number; dz: number; g: number; side: Side } | null {
    if (a.dir) return { x: a.x, y: a.y!, z: a.z, dx: a.dir[0], dz: a.dir[1], g: 0, side: 1 };
    if (a.node !== undefined) {
      const n = this.nodes.get(a.node);
      if (!n) return null;
      const free = ([1, -1] as Side[]).filter((q) => this.sideEdges(n.id, q).length === 0);
      const toward: Side = (tx - n.x) * n.dx + (tz - n.z) * n.dz >= 0 ? 1 : -1;
      const side = a.side ?? (free.length === 1 ? free[0] : toward);
      return { x: n.x, y: n.y, z: n.z, dx: n.dx * side, dz: n.dz * side, g: n.g * side, side };
    }
    if (a.edge !== undefined && a.s !== undefined) {
      const e = this.edges.get(a.edge);
      if (!e) return null;
      const p = e.path.pointAt(a.s);
      const t = e.path.tangentAt(a.s);
      const h = Math.hypot(t.x, t.z);
      const side: Side = a.side ?? ((tx - p.x) * t.x + (tz - p.z) * t.z >= 0 ? 1 : -1);
      return { x: p.x, y: p.y, z: p.z, dx: (t.x / h) * side, dz: (t.z / h) * side, g: (t.y / h) * side, side };
    }
    return null;
  }

  /** `lead`: metros em linha reta antes da primeira curva e depois da última, para sair de um bairro sem cortar quadras. */
  plan(from: Anchor, to: Anchor, straightGrade = false, lift = 0, lead: [number, number] = [0, 0]): Plan {
    const fail = (error: string, pts: Vec3[] = []): Plan => ({
      ok: false, error, pts, modes: new Uint8Array(pts.length), length: 0, cost: 0, minRadius: 0, maxGrade: 0, bridge: 0, tunnel: 0, limit: 0, d0: [1, 0], d1: [1, 0], from, to,
    });
    const A = this.exit(from, to.x, to.z);
    const o0 = A ?? { x: from.x, z: from.z };
    const B = this.exit(to, o0.x, o0.z);
    const o1 = B ?? { x: to.x, z: to.z };
    const ahead = (o: { x: number; z: number }, d: { dx: number; dz: number } | null, m: number): { x: number; z: number } => (d && m ? { x: o.x + d.dx * m, z: o.z + d.dz * m } : o);
    const p0 = ahead(o0, A, lead[0]);
    const p1 = ahead(o1, B, lead[1]);
    const chord = Math.hypot(p1.x - p0.x, p1.z - p0.z);
    if (chord < 24) return fail('Trecho curto demais');
    if (chord > 2600) return fail('Trecho longo demais: vá por partes');
    let flat: [number, number][];
    let r = 1e6;
    let d0: [number, number];
    let d1: [number, number];
    if (!A && !B) {
      d0 = d1 = [(p1.x - p0.x) / chord, (p1.z - p0.z) / chord];
      flat = arc(p0.x, p0.z, d0[0], d0[1], p1.x, p1.z).pts;
    } else if (A && !B) {
      const w = arc(p0.x, p0.z, A.dx, A.dz, p1.x, p1.z);
      if (((p1.x - p0.x) * A.dx + (p1.z - p0.z) * A.dz) / chord < 0.17) return fail('Curva fechada demais: afaste o ponto para a frente da via');
      flat = w.pts;
      r = w.r;
      d0 = [A.dx, A.dz];
      d1 = [w.ex, w.ez];
    } else if (!A && B) {
      const w = arc(p1.x, p1.z, B.dx, B.dz, p0.x, p0.z);
      if (((p0.x - p1.x) * B.dx + (p0.z - p1.z) * B.dz) / chord < 0.17) return fail('Curva fechada demais: comece mais à frente da via');
      flat = w.pts.reverse();
      r = w.r;
      d0 = [-w.ex, -w.ez];
      d1 = [-B.dx, -B.dz];
    } else {
      // Biarco: dois arcos tangentes entre si e às duas pontas.
      const [ax, az, bx, bz] = [A!.dx, A!.dz, -B!.dx, -B!.dz];
      const vx = p1.x - p0.x;
      const vz = p1.z - p0.z;
      const vt = vx * (ax + bx) + vz * (az + bz);
      const dd = 2 * (1 - (ax * bx + az * bz));
      let d: number;
      if (dd < 1e-5) {
        const k = 4 * (vx * bx + vz * bz);
        d = Math.abs(k) < 1e-5 ? -1 : (vx * vx + vz * vz) / k;
      } else d = (-vt + Math.sqrt(vt * vt + dd * (vx * vx + vz * vz))) / dd;
      if (!(d > 0) || d > 20000) return fail('Não há curva possível entre estas pontas: aproxime por outro lado');
      const qx = (p0.x + ax * d + p1.x - bx * d) / 2;
      const qz = (p0.z + az * d + p1.z - bz * d) / 2;
      const w1 = arc(p0.x, p0.z, ax, az, qx, qz);
      const w2 = arc(p1.x, p1.z, -bx, -bz, qx, qz);
      flat = [...w1.pts, ...w2.pts.reverse().slice(1)];
      r = Math.min(w1.r, w2.r);
      d0 = [ax, az];
      d1 = [bx, bz];
      if ((qx - p0.x) * ax + (qz - p0.z) * az < 0 || (p1.x - qx) * bx + (p1.z - qz) * bz < 0) return fail('Curva fechada demais entre estas pontas');
    }
    const reach = (o: { x: number; z: number }, d: { dx: number; dz: number }, m: number): [number, number][] => {
      const k = Math.ceil(m / STEP);
      return Array.from({ length: k }, (_, i) => [o.x + (d.dx * m * i) / k, o.z + (d.dz * m * i) / k]);
    };
    if (A && lead[0]) flat = [...reach(o0, A, lead[0]), ...flat];
    if (B && lead[1]) flat = [...flat, ...reach(o1, B, lead[1]).reverse()];
    const n = flat.length;
    const natural = flat.map(([x, z]) => this.world.height(x, z));
    const flatPts = (): Vec3[] => flat.map(([x, z], i) => ({ x, y: Math.max(1, natural[i]) + 1.2, z }));
    if (flat.some(([x, z]) => Math.abs(x) > BUILD_HALF || Math.abs(z) > BUILD_HALF)) return fail('Fora da região da companhia', flatPts());
    if (r < MIN_RADIUS) return fail(`Curva de ${Math.round(r)} m de raio; o mínimo é ${MIN_RADIUS} m`, flatPts());

    const s: number[] = [0];
    for (let i = 1; i < n; i += 1) s.push(s[i - 1] + Math.hypot(flat[i][0] - flat[i - 1][0], flat[i][1] - flat[i - 1][1]));
    const L = s[n - 1];
    const g = natural.map((h) => h + BED_DROP + 0.1);
    for (let i = 0; i < n; i += 1) if (natural[i] < 1) for (let k = Math.max(0, i - 4); k <= Math.min(n - 1, i + 4); k += 1) g[k] = Math.max(g[k], 7.5);
    const y0 = A ? A.y : g[0];
    const G = MAX_GRADE;
    if (B && Math.abs(B.y - y0) > G * L + 0.01) return fail(`Rampa de ${((Math.abs(B.y - y0) / L) * 100).toFixed(1).replace('.', ',')}%; o máximo é 3,5%. Alongue o trecho`, flatPts());
    // Relevo suavizado, alvo de quem acompanha o terreno.
    const half = 10;
    const soft = g.map((_, i) => {
      let sum = 0;
      let w = 0;
      for (let k = -half; k <= half; k += 1) {
        const q = half + 1 - Math.abs(k);
        sum += g[clamp(i + k, 0, n - 1)] * q;
        w += q;
      }
      // Levanta o alvo sobre a água para sobrar vão embaixo da ponte.
      return natural[i] < 1 ? Math.max(sum / w, 7.5) : sum / w;
    });
    const solve = (y1: number): { y: number[]; modes: Uint8Array; cost: number; bridge: number; tunnel: number; maxGrade: number } => {
      const T = straightGrade ? s.map((q) => y0 + ((y1 - y0) * q) / L) : soft.slice();
      T[0] = y0;
      T[n - 1] = y1;
      if (A && n > 3) T[1] = y0 + clamp(A.g, -G, G) * s[1];
      if (B && n > 3) T[n - 2] = y1 + clamp(B.g, -G, G) * (L - s[n - 2]);
      for (let i = 0; i < n; i += 1) T[i] = clamp(T[i], Math.max(y0 - G * s[i], y1 - G * (L - s[i])), Math.min(y0 + G * s[i], y1 + G * (L - s[i])));
      const up = T.slice();
      const lo = T.slice();
      for (let i = 1; i < n; i += 1) {
        up[i] = Math.min(up[i], up[i - 1] + G * (s[i] - s[i - 1]));
        lo[i] = Math.max(lo[i], lo[i - 1] - G * (s[i] - s[i - 1]));
      }
      for (let i = n - 2; i >= 0; i -= 1) {
        up[i] = Math.min(up[i], up[i + 1] + G * (s[i + 1] - s[i]));
        lo[i] = Math.max(lo[i], lo[i + 1] - G * (s[i + 1] - s[i]));
      }
      let y = up.map((u, i) => (u + lo[i]) / 2);
      const i0 = A && n > 3 ? 2 : 1;
      const i1 = B && n > 3 ? n - 2 : n - 1;
      for (let pass = 0; pass < 14; pass += 1) {
        const q = y.slice();
        for (let i = i0; i < i1; i += 1) q[i] = (y[i - 1] + 2 * y[i] + y[i + 1]) / 4;
        y = q;
      }
      // Solo, viaduto ou túnel.
      const modes = new Uint8Array(n);
      for (let i = 0; i < n; i += 1) {
        const d = y[i] - BED_DROP - natural[i];
        modes[i] = natural[i] < 0.8 || d > MAX_FILL ? PONTE : d < -MAX_CUT ? TUNEL : SOLO;
      }
      tidy(modes, natural);
      let cost = 0;
      let bridge = 0;
      let tunnel = 0;
      let maxGrade = 0;
      for (let i = 1; i < n; i += 1) {
        const ds = s[i] - s[i - 1];
        const m = Math.max(modes[i], modes[i - 1]);
        maxGrade = Math.max(maxGrade, Math.abs(y[i] - y[i - 1]) / ds);
        if (m === PONTE) {
          bridge += ds;
          cost += ds * (PRICE.bridge + Math.max(0, y[i] - natural[i]) * 6);
        } else if (m === TUNEL) {
          tunnel += ds;
          cost += ds * PRICE.tunnel;
        } else cost += ds * (PRICE.track + Math.abs(y[i] - BED_DROP - natural[i]) * PRICE.earth);
      }
      return { y, modes, cost, bridge, tunnel, maxGrade };
    };
    let best: ReturnType<typeof solve>;
    if (B) best = solve(B.y);
    else {
      // Ponta livre: experimenta alturas e fica com a obra mais barata, sem se afastar do chão à toa.
      const lowest = y0 - G * L;
      const highest = y0 + G * L;
      const end = g[n - 1];
      const tries = [clamp(end, lowest, highest)];
      if (Math.abs(lift) < 0.01) for (let k = 0; k <= 10; k += 1) tries.push(lowest + ((highest - lowest) * k) / 10);
      let score = Infinity;
      best = solve(tries[0]);
      let at = tries[0];
      for (const y1 of tries) {
        const r2 = y1 === tries[0] ? best : solve(y1);
        const v = r2.cost + Math.abs(y1 - end) * 700;
        if (v < score) {
          score = v;
          best = r2;
          at = y1;
        }
      }
      if (lift) best = solve(clamp(at + lift, lowest, highest));
    }
    const { y, modes, cost, bridge, tunnel, maxGrade } = best;
    const pts = flat.map(([x, z], i) => ({ x, y: y[i], z }));
    const plan: Plan = {
      ok: true, pts, modes, length: L, cost: Math.round(cost / 100) * 100, minRadius: r, maxGrade, bridge, tunnel,
      limit: Math.min(LINE_MAX, Math.sqrt(LATERAL * r)), d0, d1, from, to,
    };
    const clash = this.clash(plan);
    if (clash) return { ...plan, ok: false, error: clash };
    return plan;
  }

  /** Cruzamento com vias existentes: só por cima (viaduto) ou por baixo (túnel). */
  private clash(plan: Plan): string | null {
    const near = new Set<number>();
    const share = (a: Anchor): void => {
      if (a.edge !== undefined) near.add(a.edge);
      if (a.node !== undefined) for (const l of this.links(a.node)) near.add(l.edge);
    };
    share(plan.from);
    share(plan.to);
    const p = plan.pts;
    const n = p.length;
    let along = 0;
    for (let i = 0; i < n; i += 1) {
      if (i) along += Math.hypot(p[i].x - p[i - 1].x, p[i].z - p[i - 1].z);
      const edge = Math.min(along, plan.length - along);
      for (const g of this.segsNear(p[i].x, p[i].z, p[i].x, p[i].z, 16)) {
        const dx = g.bx - g.ax;
        const dz = g.bz - g.az;
        const t = clamp(((p[i].x - g.ax) * dx + (p[i].z - g.az) * dz) / (dx * dx + dz * dz || 1), 0, 1);
        const d = Math.hypot(g.ax + dx * t - p[i].x, g.az + dz * t - p[i].z);
        const other = this.edges.get(g.edge)!;
        const lim = other.station !== null ? 20 : 10.5;
        if (d > lim) continue;
        if (near.has(g.edge) && edge < 330) continue;
        const dy = p[i].y - (g.ay + (g.by - g.ay) * t);
        const m = plan.modes[i];
        if (Math.abs(dy) > 7.6 && ((dy > 0 && (m === PONTE || g.wl < 0)) || (dy < 0 && (m === TUNEL || g.wl < 0)))) continue;
        return other.station !== null ? 'Passa por cima de uma estação' : 'Cruza uma linha existente. Ligue nela, ou passe por cima ou por baixo com folga de 8 m';
      }
    }
    return null;
  }

  /** Executa o traçado aprovado. `onSplit` avisa quando um trecho antigo foi dividido. */
  build(plan: Plan, onSplit?: (old: Edge, first: Edge, second: Edge) => void): Edge {
    const end = (a: Anchor, first: boolean): { node: number; side: Side } => {
      const p = first ? plan.pts[0] : plan.pts[plan.pts.length - 1];
      // Direção que sai do nó para dentro do trecho novo.
      const [ox, oz] = first ? plan.d0 : [-plan.d1[0], -plan.d1[1]];
      if (a.edge !== undefined && this.edges.has(a.edge)) {
        const old = this.edges.get(a.edge)!;
        const r = this.splitEdge(a.edge, a.s!);
        onSplit?.(old, r.first, r.second);
        return { node: r.node.id, side: ox * r.node.dx + oz * r.node.dz >= 0 ? 1 : -1 };
      }
      if (a.node !== undefined) {
        const n = this.nodes.get(a.node)!;
        return { node: n.id, side: ox * n.dx + oz * n.dz >= 0 ? 1 : -1 };
      }
      const q = first ? plan.pts[1] : plan.pts[plan.pts.length - 2];
      const g = (q.y - p.y) / Math.max(1, Math.hypot(q.x - p.x, q.z - p.z));
      return { node: this.addNode(p.x, p.y, p.z, ox, oz, g).id, side: 1 };
    };
    const a = end(plan.from, true);
    const b = end(plan.to, false);
    return this.insertEdge({ a: a.node, sa: a.side, b: b.node, sb: b.side, pts: plan.pts, modes: plan.modes, station: null, cost: plan.cost });
  }

  // --- Caminhos ------------------------------------------------------------

  /** Trechos alcançáveis logo depois de percorrer `e`. */
  next(e: DirEdge): DirEdge[] {
    const edge = this.edges.get(e.edge);
    if (!edge) return [];
    const node = e.dir === 1 ? edge.b : edge.a;
    const side = e.dir === 1 ? edge.sb : edge.sa;
    const out: DirEdge[] = [];
    for (const l of this.links(node)) {
      if (l.side === side) continue;
      const o = this.edges.get(l.edge)!;
      out.push({ edge: l.edge, dir: o.a === node && o.sa === l.side ? 1 : -1 });
    }
    return out;
  }

  /** Menor caminho de `from` (exclusive) até a estação `to` (inclusive), sem inverter no meio. */
  route(from: DirEdge, to: number): { path: DirEdge[]; length: number } | null {
    const id = (d: DirEdge): number => d.edge * 2 + (d.dir === 1 ? 1 : 0);
    const best = new Map<number, number>([[id(from), 0]]);
    const prev = new Map<number, DirEdge>();
    const open: { d: DirEdge; c: number }[] = [{ d: from, c: 0 }];
    while (open.length) {
      let k = 0;
      for (let i = 1; i < open.length; i += 1) if (open[i].c < open[k].c) k = i;
      const { d, c } = open.splice(k, 1)[0];
      if (c > (best.get(id(d)) ?? Infinity)) continue;
      if (d.edge === to && c > 0) {
        const path: DirEdge[] = [];
        let q: DirEdge | undefined = d;
        while (q && !(q.edge === from.edge && q.dir === from.dir && path.length)) {
          path.unshift(q);
          q = prev.get(id(q));
        }
        if (path[0] && path[0].edge === from.edge && path[0].dir === from.dir && path.length > 1) path.shift();
        return { path, length: c };
      }
      for (const nx of this.next(d)) {
        const e = this.edges.get(nx.edge)!;
        const w = c + e.path.length + (e.station !== null && e.id !== to ? 150 : 0);
        if (w < (best.get(id(nx)) ?? Infinity)) {
          best.set(id(nx), w);
          prev.set(id(nx), d);
          open.push({ d: nx, c: w });
        }
      }
    }
    return null;
  }

  /** Caminho entre duas estações, em qualquer sentido de saída. */
  between(fromEdge: number, to: number): { path: DirEdge[]; length: number; dir: Side } | null {
    const a = this.route({ edge: fromEdge, dir: 1 }, to);
    const b = this.route({ edge: fromEdge, dir: -1 }, to);
    if (a && (!b || a.length <= b.length)) return { ...a, dir: 1 };
    return b ? { ...b, dir: -1 } : null;
  }

  totalLength(): number {
    let t = 0;
    for (const e of this.edges.values()) t += e.path.length;
    return t;
  }

  // --- Gravação ------------------------------------------------------------

  toJSON(): unknown {
    const q = (v: number): number => Math.round(v * 100) / 100;
    return {
      n: [...this.nodes.values()].map((n) => [n.id, q(n.x), q(n.y), q(n.z), +n.dx.toFixed(5), +n.dz.toFixed(5), +n.g.toFixed(5)]),
      e: [...this.edges.values()].map((e) => ({
        i: e.id, a: e.a, b: e.b, A: e.sa, B: e.sb, c: Math.round(e.cost), s: e.station, m: [...e.modes].join(''),
        p: e.path.pts.flatMap((p) => [q(p.x), q(p.y), q(p.z)]),
      })),
    };
  }

  load(data: any): void {
    for (const [id, x, y, z, dx, dz, g] of data.n) this.addNode(x, y, z, dx, dz, g, id);
    for (const e of data.e) {
      const pts: Vec3[] = [];
      for (let i = 0; i < e.p.length; i += 3) pts.push({ x: e.p[i], y: e.p[i + 1], z: e.p[i + 2] });
      this.insertEdge({ id: e.i, a: e.a, b: e.b, sa: e.A, sb: e.B, cost: e.c, station: e.s, pts, modes: Uint8Array.from(e.m, Number) });
    }
  }
}

/** Junta pedaços curtos de viaduto e túnel para a obra não virar um colar de contas. */
function tidy(modes: Uint8Array, natural: number[]): void {
  const n = modes.length;
  const runs = (): { m: number; a: number; b: number }[] => {
    const out: { m: number; a: number; b: number }[] = [];
    for (let i = 0; i < n; i += 1) {
      const l = out[out.length - 1];
      if (l && l.m === modes[i]) l.b = i;
      else out.push({ m: modes[i], a: i, b: i });
    }
    return out;
  };
  for (const r of runs()) {
    if (r.m !== SOLO || r.a === 0 || r.b === n - 1) continue;
    if (r.b - r.a < 5 && modes[r.a - 1] === modes[r.b + 1]) modes.fill(modes[r.a - 1], r.a, r.b + 1);
  }
  for (const r of runs()) {
    if (r.m === SOLO) continue;
    let water = false;
    for (let i = r.a; i <= r.b; i += 1) if (natural[i] < 0.8) water = true;
    if (!water && r.b - r.a < (r.m === TUNEL ? 6 : 3)) modes.fill(SOLO, r.a, r.b + 1);
  }
}

/** Aplica cortes e aterros à altura natural. */
export function conform(h: number, x: number, z: number, segs: Seg[], extra = 0): number {
  for (let k = 0; k < segs.length; k += 1) {
    const g = segs[k];
    if (g.wl < 0) continue;
    const dx = g.bx - g.ax;
    const dz = g.bz - g.az;
    const t = ((x - g.ax) * dx + (z - g.az) * dz) / (dx * dx + dz * dz);
    if ((t < 0 && g.cap & 1) || (t > 1 && g.cap & 2)) continue;
    const c = t < 0 ? 0 : t > 1 ? 1 : t;
    const px = x - g.ax - dx * c;
    const pz = z - g.az - dz * c;
    const d2 = px * px + pz * pz;
    const reach = (g.wl > g.wr ? g.wl : g.wr) + extra + 34;
    if (d2 > reach * reach) continue;
    const w = (dx * pz - dz * px > 0 ? g.wr : g.wl) + extra;
    const d = Math.sqrt(d2) - w;
    const bed = g.ay + (g.by - g.ay) * c - BED_DROP;
    if (d <= 0) {
      h = bed;
      continue;
    }
    const top = bed + d / CUT_SLOPE;
    const low = bed - d / FILL_SLOPE;
    if (h > top) h = top;
    else if (h < low) h = low;
  }
  return h;
}
