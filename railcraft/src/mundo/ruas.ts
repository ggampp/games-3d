// A malha de ruas como guia de obra: onde uma estação encosta na rua, por onde a via sai do bairro
// e como ruas, estações e trilhos se encontram. Não usa Three.js.

import type { City } from './gera';
import type { CityPlan, Lot } from './cidade';
import { STATION_SIZES } from './catalogo';
import { BED_DROP, Rails, Side } from './malha';

/** Do eixo da via até a guia da calçada, na frente do prédio, por tamanho de estação. */
export const FRONT = [27.5, 31, 33];
/** Do eixo da via até o fundo da plataforma de trás. */
export const BACK = 10.6;
/** Largo de uma estação solta, fora da malha de ruas. */
export const YARD = 25.2;

/** Direção das ruas: 0 ao longo do quarteirão, 1 na travessa. */
export type Axis = 0 | 1;

export const toLocal = (c: City, x: number, z: number): [number, number] => {
  const cs = Math.cos(c.rot);
  const sn = Math.sin(c.rot);
  return [(x - c.x) * cs - (z - c.z) * sn, (x - c.x) * sn + (z - c.z) * cs];
};
export const toWorld = (c: City, u: number, v: number): [number, number] => {
  const cs = Math.cos(c.rot);
  const sn = Math.sin(c.rot);
  return [c.x + u * cs + v * sn, c.z - u * sn + v * cs];
};

/** Há quarteirão (ou a rua em volta dele) neste ponto? */
export function inTown(c: City, plan: CityPlan, x: number, z: number, margin = 0): boolean {
  const g = plan.grid;
  const [u, v] = toLocal(c, x, z);
  for (const du of [-margin, margin]) for (const dv of [-margin, margin]) if (g.has.has(`${Math.round((u + du) / g.px)},${Math.round((v + dv) / g.pz)}`)) return true;
  return false;
}

/** Eixo da malha que acompanha a direção (dx, dz), ou null quando ela é atravessada. */
export function axisOf(c: City, dx: number, dz: number): Axis | null {
  const du = dx * Math.cos(c.rot) - dz * Math.sin(c.rot);
  const dv = dx * Math.sin(c.rot) + dz * Math.cos(c.rot);
  if (Math.abs(du) < 0.02) return 1;
  if (Math.abs(dv) < 0.02) return 0;
  return null;
}

/** Quanto falta, seguindo reto, para a via deixar o último quarteirão para trás. */
export function wayOut(c: City, plan: CityPlan, x: number, z: number, dx: number, dz: number): number {
  let last = 0;
  for (let d = 0; d < Math.max(c.radius * 2.6, plan.reach * 2.2); d += 6) if (inTown(c, plan, x + dx * d, z + dz * d, 9)) last = d + 6;
  return last;
}

export interface Spot {
  axis: Axis;
  x: number;
  z: number;
  dx: number;
  dz: number;
  /** Lado do prédio, na convenção da estação. */
  side: Side;
  /** Linha da rua da frente e lado dela em que a estação fica. */
  line: number;
  face: Side;
  dist: number;
}

/** Lugares de frente para uma rua perto de (x, z), do mais próximo ao mais distante. */
export function spots(c: City, plan: CityPlan, x: number, z: number, size: number): Spot[] {
  const g = plan.grid;
  const [cu, cv] = toLocal(c, x, z);
  const h = STATION_SIZES[size].length / 2 + 2;
  const out: Spot[] = [];
  for (const axis of [0, 1] as Axis[]) {
    const [along, across, pa, pc] = axis === 0 ? [cu, cv, g.px, g.pz] : [cv, cu, g.pz, g.px];
    const block = (a: number, b: number): boolean => g.has.has(axis === 0 ? `${a},${b}` : `${b},${a}`);
    // Trecho de rua da frente no ponto `s`, na linha entre as fileiras `k` e `k + 1`.
    const street = (s: number, k: number): boolean => {
      const i = Math.round(s / pa);
      return block(i, k) || block(i, k + 1);
    };
    // Centro na esquina ou no meio da quadra: o que cortar menos travessas e não terminar em cima de uma.
    const phase = [0, 0.5].map((p) => {
      let cut = 0;
      for (let k = -6; k <= 6; k += 1) {
        const d = Math.abs((k + 0.5 - p) * pa);
        if (Math.abs(d - h) < g.sw / 2) cut += 10;
        else if (d < h) cut += 1;
      }
      return { p, cut };
    }).sort((a, b) => a.cut - b.cut)[0].p;
    const k0 = Math.round(across / pc - 0.5);
    const s0 = Math.round(along / pa - phase);
    for (let k = k0 - 1; k <= k0 + 1; k += 1) for (const face of [1, -1] as Side[]) for (let i = s0 - 1; i <= s0 + 1; i += 1) {
      const s = (i + phase) * pa;
      if (!street(s - 14, k) || !street(s + 14, k)) continue;
      const t = (k + 0.5) * pc + face * (g.sw / 2 + FRONT[size]);
      const [wx, wz] = axis === 0 ? toWorld(c, s, t) : toWorld(c, t, s);
      const [dx, dz] = axis === 0 ? [Math.cos(c.rot), -Math.sin(c.rot)] : [Math.sin(c.rot), Math.cos(c.rot)];
      out.push({ axis, x: wx, z: wz, dx, dz, side: (axis === 0 ? face : -face) as Side, line: k, face, dist: Math.hypot(wx - x, wz - z) });
    }
  }
  return out.sort((a, b) => a.dist - b.dist);
}

/** Área de uma estação: ao longo da via e do fundo da plataforma até a frente. */
export interface Pad {
  x: number;
  z: number;
  dx: number;
  dz: number;
  side: Side;
  half: number;
  front: number;
}

/** A área toca o lote? Retângulos giráveis, com um metro de folga para muro de divisa. */
export function padHits(p: Pad, l: Lot): boolean {
  const [ox, oz] = [p.dz * p.side, -p.dx * p.side];
  const mid = (p.front - BACK) / 2;
  const cx = l.x - (p.x + ox * mid);
  const cz = l.z - (p.z + oz * mid);
  const ha = p.half - 1;
  const hb = (p.front + BACK) / 2 - 1;
  const [ux, uz, vx, vz] = [Math.cos(l.rot), -Math.sin(l.rot), Math.sin(l.rot), Math.cos(l.rot)];
  const apart = (ax: number, az: number): boolean =>
    Math.abs(cx * ax + cz * az) > ha * Math.abs(p.dx * ax + p.dz * az) + hb * Math.abs(ox * ax + oz * az) + l.hw * Math.abs(ux * ax + uz * az) + l.hd * Math.abs(vx * ax + vz * az);
  return !(apart(p.dx, p.dz) || apart(ox, oz) || apart(ux, uz) || apart(vx, vz));
}

/** A área invade quarteirão ou rua? */
export function padInTown(c: City, plan: CityPlan, p: Pad): boolean {
  const [ox, oz] = [p.dz * p.side, -p.dx * p.side];
  for (let a = -p.half; a <= p.half; a += p.half / 6) for (const b of [-BACK, 0, p.front]) if (inTown(c, plan, p.x + p.dx * a + ox * b, p.z + p.dz * a + oz * b)) return true;
  return false;
}

/** Avenida de uma estação solta: sai do largo de frente e chega na rua pela continuação dela. */
export function avenue(c: City, plan: CityPlan, p: Pad): [number, number][] {
  const [ox, oz] = [p.dz * p.side, -p.dx * p.side];
  const sx = p.x + ox * (p.front - 1);
  const sz = p.z + oz * (p.front - 1);
  let best: { x: number; z: number; ex: number; ez: number; d: number } | null = null;
  const axes = [toWorld(c, 1, 0), toWorld(c, 0, 1)].map(([x, z]) => [x - c.x, z - c.z]);
  for (const s of plan.streets) for (const [x, z] of [[s.ax, s.az], [s.bx, s.bz]]) {
    const d = Math.hypot(x - sx, z - sz);
    if (d > 620 || (best && d >= best.d)) continue;
    // Só do lado do largo, para não atravessar a via.
    if ((x - p.x) * ox + (z - p.z) * oz < p.front - 1) continue;
    let e = [0, 0];
    let k = -1;
    for (const [ax, az] of axes) for (const q of [1, -1]) {
      const dot = ((sx - x) * ax * q + (sz - z) * az * q) / Math.max(1, d);
      if (dot > k) {
        k = dot;
        e = [ax * q, az * q];
      }
    }
    best = { x, z, ex: e[0], ez: e[1], d };
  }
  if (!best || best.d < 3) return [];
  const r = best.d * 0.38;
  const P = [[sx, sz], [sx + ox * r, sz + oz * r], [best.x + best.ex * r, best.z + best.ez * r], [best.x, best.z]];
  const n = Math.max(2, Math.ceil(best.d / 4));
  return Array.from({ length: n + 1 }, (_, i) => {
    const t = i / n;
    const w = [(1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3];
    return [0, 1].map((a) => w.reduce((s, q, j) => s + q * P[j][a], 0)) as [number, number];
  });
}

export const LIVRE = 0;
export const FECHADA = 1;
export const PASSAGEM = 2;
/** Meia largura da passagem de nível e comprimento da rampa de cada lado. */
const CROSS = 5;
const RAMP = 9;

/** O que acontece com uma rua num ponto: passa, para, ou cruza a via no nível dela. */
export function roadAt(rails: Rails, pads: Pad[], x: number, z: number, ux: number, uz: number, y: number, half: number): { state: number; y: number; d: number } {
  for (const p of pads) {
    const a = Math.abs((x - p.x) * p.dx + (z - p.z) * p.dz);
    const b = ((x - p.x) * p.dz - (z - p.z) * p.dx) * p.side;
    if (a < p.half + 0.5 && b > -BACK - 0.6 && b < p.front - 0.5) return { state: FECHADA, y, d: 0 };
  }
  let best = { state: LIVRE, y, d: 1e9 };
  for (const g of rails.segsNear(x, z, x, z, 40)) {
    const e = rails.edges.get(g.edge)!;
    if (e.station !== null) continue;
    const dx = g.bx - g.ax;
    const dz = g.bz - g.az;
    const L = Math.hypot(dx, dz) || 1;
    const t = Math.max(0, Math.min(1, ((x - g.ax) * dx + (z - g.az) * dz) / (L * L)));
    const d = Math.hypot(g.ax + dx * t - x, g.az + dz * t - z);
    if (d > 34 || d >= best.d) continue;
    const top = g.ay + (g.by - g.ay) * t;
    if (g.wl < 0) {
      // Túnel não atrapalha; viaduto só quando passa rente.
      const over = top - y;
      if (over > 5.4 || over < 0 || d > 6 + half) continue;
      best = { state: FECHADA, y, d };
      continue;
    }
    const step = Math.abs(top - BED_DROP - y);
    if (step > 1.1) {
      if (d < 8.5 + step * 1.6 + 1) best = { state: FECHADA, y, d };
      continue;
    }
    if (Math.abs((ux * dx + uz * dz) / L) > 0.82) {
      if (d < CROSS + 1.5 + half) best = { state: FECHADA, y, d };
      continue;
    }
    if (d > CROSS + RAMP) continue;
    const k = Math.min(1, Math.max(0, (d - CROSS) / RAMP));
    const s = k * k * (3 - 2 * k);
    best = { state: d < CROSS ? PASSAGEM : LIVRE, y: Math.max(y, (top + 0.13) * (1 - s) + y * s), d };
  }
  return best;
}
