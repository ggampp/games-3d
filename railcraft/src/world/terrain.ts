// Grade de alturas da bancada. `base` é o relevo esculpido pelo jogador; `final` é o
// relevo depois de acomodar o leito da via, que os pincéis nunca destroem.

import { clamp, fbm, lerp, smoothstep, valueNoise } from '../core/math';
import { RAIL_LIMITS } from '../rail/layout';
import type { Network } from '../rail/network';

export const WATER_LEVEL = -0.7;
export const WATER_FLOOR = -2.6;
export const MAX_BRIDGE_SPAN = 70;

export type BrushKind = 'elevar' | 'rebaixar' | 'nivelar' | 'agua';

export interface Rect {
  x0: number;
  z0: number;
  x1: number;
  z1: number;
}
export interface TerrainPatch {
  rect: Rect;
  before: Float32Array;
  after: Float32Array;
}

export interface TerrainData {
  cols: number;
  rows: number;
  cell: number;
  /** Alturas em centímetros, Int16 little-endian em base64. */
  heights: string;
}

export class Terrain {
  readonly cell = 2;
  readonly cols: number;
  readonly rows: number;
  readonly halfW: number;
  readonly halfD: number;
  base: Float32Array;
  final: Float32Array;
  /** Peso do leito por célula (0..1), útil para pintar lastro e barrar objetos. */
  bed: Float32Array;

  constructor(width: number = RAIL_LIMITS.bench.width, depth: number = RAIL_LIMITS.bench.depth) {
    this.cols = Math.round(width / this.cell) + 1;
    this.rows = Math.round(depth / this.cell) + 1;
    this.halfW = width / 2;
    this.halfD = depth / 2;
    const n = this.cols * this.rows;
    this.base = new Float32Array(n);
    this.final = new Float32Array(n);
    this.bed = new Float32Array(n);
  }

  idx(ix: number, iz: number): number {
    return iz * this.cols + ix;
  }
  gx(ix: number): number {
    return ix * this.cell - this.halfW;
  }
  gz(iz: number): number {
    return iz * this.cell - this.halfD;
  }

  private sample(arr: Float32Array, x: number, z: number): number {
    const fx = clamp((x + this.halfW) / this.cell, 0, this.cols - 1.0001);
    const fz = clamp((z + this.halfD) / this.cell, 0, this.rows - 1.0001);
    const ix = Math.floor(fx);
    const iz = Math.floor(fz);
    const tx = fx - ix;
    const tz = fz - iz;
    const i = this.idx(ix, iz);
    const a = arr[i];
    const b = arr[i + 1];
    const c = arr[i + this.cols];
    const d = arr[i + this.cols + 1];
    return lerp(lerp(a, b, tx), lerp(c, d, tx), tz);
  }

  heightAt(x: number, z: number): number {
    return this.sample(this.final, x, z);
  }
  baseAt(x: number, z: number): number {
    return this.sample(this.base, x, z);
  }
  bedAt(x: number, z: number): number {
    return this.sample(this.bed, x, z);
  }
  isWater(x: number, z: number): boolean {
    return this.heightAt(x, z) < WATER_LEVEL - 0.05;
  }
  inside(x: number, z: number, margin = 0): boolean {
    return Math.abs(x) <= this.halfW - margin && Math.abs(z) <= this.halfD - margin;
  }

  /** Recalcula `final`: aterro e corte sob a via, com transição suave até o relevo natural. */
  conform(net: Network): void {
    const { cols, rows, cell } = this;
    this.final.set(this.base);
    this.bed.fill(0);
    const inner = 3.6;
    const outer = 11;
    const reach = Math.ceil(outer / cell);
    for (const seg of net.segments.values()) {
      const pts = seg.path.resample(2);
      for (const p of pts) {
        // Sobre água a via segue em ponte: o leito não aterra o rio.
        if (this.baseAt(p.x, p.z) < WATER_LEVEL + 0.15) continue;
        const cx = Math.round((p.x + this.halfW) / cell);
        const cz = Math.round((p.z + this.halfD) / cell);
        for (let iz = Math.max(0, cz - reach); iz <= Math.min(rows - 1, cz + reach); iz += 1) {
          for (let ix = Math.max(0, cx - reach); ix <= Math.min(cols - 1, cx + reach); ix += 1) {
            const d = Math.hypot(this.gx(ix) - p.x, this.gz(iz) - p.z);
            if (d > outer) continue;
            const w = 1 - smoothstep((d - inner) / (outer - inner));
            const i = this.idx(ix, iz);
            if (w > this.bed[i]) {
              this.bed[i] = w;
              // Não aterra células que são água por desenho.
              if (this.base[i] < WATER_LEVEL + 0.15 && w < 0.999) continue;
              this.final[i] = lerp(this.base[i], p.y - 0.5, w);
            }
          }
        }
      }
    }
  }

  /** Aplica um pincel em `base` e devolve o retângulo de células alterado. */
  brush(kind: BrushKind, x: number, z: number, radius: number, strength: number, level = 0): Rect {
    const { cols, rows, cell } = this;
    const r = Math.ceil(radius / cell);
    const cx = Math.round((x + this.halfW) / cell);
    const cz = Math.round((z + this.halfD) / cell);
    const rect: Rect = {
      x0: Math.max(0, cx - r),
      z0: Math.max(0, cz - r),
      x1: Math.min(cols - 1, cx + r),
      z1: Math.min(rows - 1, cz + r),
    };
    for (let iz = rect.z0; iz <= rect.z1; iz += 1) {
      for (let ix = rect.x0; ix <= rect.x1; ix += 1) {
        const d = Math.hypot(this.gx(ix) - x, this.gz(iz) - z);
        if (d > radius) continue;
        // Queda suave até a borda do pincel.
        const fall = 1 - smoothstep(d / radius);
        const i = this.idx(ix, iz);
        const h = this.base[i];
        if (kind === 'elevar') this.base[i] = Math.min(38, h + strength * fall);
        else if (kind === 'rebaixar') this.base[i] = Math.max(WATER_LEVEL + 0.25, h - strength * fall);
        else if (kind === 'nivelar') this.base[i] = lerp(h, level, Math.min(1, strength * fall * 1.6));
        else this.base[i] = lerp(h, WATER_FLOOR, Math.min(1, strength * fall * 1.4));
      }
    }
    return rect;
  }

  copyRect(rect: Rect): Float32Array {
    const w = rect.x1 - rect.x0 + 1;
    const h = rect.z1 - rect.z0 + 1;
    const out = new Float32Array(w * h);
    for (let iz = 0; iz < h; iz += 1) {
      const from = this.idx(rect.x0, rect.z0 + iz);
      out.set(this.base.subarray(from, from + w), iz * w);
    }
    return out;
  }

  pasteRect(rect: Rect, data: Float32Array): void {
    const w = rect.x1 - rect.x0 + 1;
    const h = rect.z1 - rect.z0 + 1;
    for (let iz = 0; iz < h; iz += 1) {
      this.base.set(data.subarray(iz * w, iz * w + w), this.idx(rect.x0, rect.z0 + iz));
    }
  }

  serialize(): TerrainData {
    const n = this.base.length;
    const bytes = new Uint8Array(n * 2);
    const view = new DataView(bytes.buffer);
    for (let i = 0; i < n; i += 1) view.setInt16(i * 2, Math.round(clamp(this.base[i], -300, 300) * 100), true);
    let bin = '';
    for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
    return { cols: this.cols, rows: this.rows, cell: this.cell, heights: btoa(bin) };
  }

  /** Carrega alturas validadas. Devolve false se o formato não confere. */
  load(data: TerrainData): boolean {
    if (data.cols !== this.cols || data.rows !== this.rows || data.cell !== this.cell) return false;
    let bin: string;
    try {
      bin = atob(data.heights);
    } catch {
      return false;
    }
    if (bin.length !== this.base.length * 2) return false;
    const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i += 1) bytes[i] = bin.charCodeAt(i);
    const view = new DataView(bytes.buffer);
    for (let i = 0; i < this.base.length; i += 1) this.base[i] = view.getInt16(i * 2, true) / 100;
    return true;
  }
}

/**
 * Copia o relevo para uma bancada de outro tamanho, mantendo o centro. O que sobra é
 * cortado; o que falta nasce como terreno baixo, emendado suavemente à borda antiga.
 */
export function resizeTerrain(old: Terrain, width: number, depth: number, seed = 1): Terrain {
  const next = new Terrain(width, depth);
  const noise = valueNoise(seed + 311);
  for (let iz = 0; iz < next.rows; iz += 1) {
    for (let ix = 0; ix < next.cols; ix += 1) {
      const x = next.gx(ix);
      const z = next.gz(iz);
      const outX = Math.max(0, Math.abs(x) - old.halfW);
      const outZ = Math.max(0, Math.abs(z) - old.halfD);
      const edge = old.baseAt(clamp(x, -old.halfW, old.halfW), clamp(z, -old.halfD, old.halfD));
      const out = Math.hypot(outX, outZ);
      let h = edge;
      if (out > 0) {
        const flat = 0.25 + (fbm(noise, x * 0.035, z * 0.035, 3) - 0.5) * 1.2;
        // A água da borda não se espalha pela área nova.
        h = lerp(Math.max(edge, WATER_LEVEL + 0.4), flat, smoothstep(out / 26));
      }
      next.base[next.idx(ix, iz)] = h;
    }
  }
  return next;
}

/** Une dois retângulos de células. */
export function unionRect(a: Rect | null, b: Rect): Rect {
  if (!a) return { ...b };
  return { x0: Math.min(a.x0, b.x0), z0: Math.min(a.z0, b.z0), x1: Math.max(a.x1, b.x1), z1: Math.max(a.z1, b.z1) };
}

/** Trechos em que a via passa sobre água ou vão: [segmento, início, fim] em metros. */
export interface BridgeSpan {
  seg: string;
  from: number;
  to: number;
}
export function bridgeSpans(terrain: Terrain, net: Network): BridgeSpan[] {
  const spans: BridgeSpan[] = [];
  for (const seg of net.segments.values()) {
    let start = -1;
    const step = 2;
    const n = Math.ceil(seg.length / step);
    for (let i = 0; i <= n; i += 1) {
      const s = Math.min(seg.length, i * step);
      const p = seg.path.pointAt(s);
      const gap = terrain.heightAt(p.x, p.z) < p.y - 1.35;
      if (gap && start < 0) start = s;
      if ((!gap || i === n) && start >= 0) {
        const end = gap ? s : s - step;
        if (end - start >= 2) spans.push({ seg: seg.id, from: Math.max(0, start - 3), to: Math.min(seg.length, end + 3) });
        start = -1;
      }
    }
  }
  return spans;
}

/** Relevo inicial da Serra do Café: planalto da estação, morros ao norte, rio e lagoa. */
export function generateSerra(terrain: Terrain, seed: number): void {
  const noise = valueNoise(seed);
  const detail = valueNoise(seed + 77);
  const { cols, rows } = terrain;
  // Rio: entra pela borda norte e deságua na lagoa do miolo da linha interna.
  const riverX = (z: number): number => 42 + Math.sin((z + 150) * 0.045) * 9 - smoothstep((z + 150) / 150) * 78;
  for (let iz = 0; iz < rows; iz += 1) {
    for (let ix = 0; ix < cols; ix += 1) {
      const x = terrain.gx(ix);
      const z = terrain.gz(iz);
      let h = (fbm(detail, x * 0.035, z * 0.035, 3) - 0.5) * 1.3 + 0.25;
      // Morros ao norte e nos cantos, com encostas para as lavouras.
      const north = smoothstep((-z - 104) / 44);
      const west = smoothstep((-x - 176) / 22) * smoothstep((40 - z) / 60);
      const east = smoothstep((x - 178) / 20) * smoothstep((30 - z) / 60);
      const ridge = fbm(noise, x * 0.011 + 3.1, z * 0.011 + 8.4, 4);
      h += north * (5 + ridge * 19) + (west + east) * (3 + ridge * 9);
      // Colina baixa no miolo leste, atrás do armazém.
      const knoll = Math.exp(-((x - 52) ** 2 + (z + 38) ** 2) / (2 * 26 ** 2));
      h += knoll * 4.2 * (0.6 + ridge * 0.8);
      // Rio e lagoa.
      if (z < -14) {
        const d = Math.abs(x - riverX(z));
        const width = 5.5 + smoothstep((z + 60) / 46) * 3;
        const cut = 1 - smoothstep((d - width) / 7);
        h = lerp(h, WATER_FLOOR, cut);
      }
      const lake = Math.hypot((x + 36) / 30, (z + 6) / 19);
      h = lerp(h, WATER_FLOOR, 1 - smoothstep((lake - 0.8) / 0.42));
      terrain.base[terrain.idx(ix, iz)] = h;
    }
  }
}
