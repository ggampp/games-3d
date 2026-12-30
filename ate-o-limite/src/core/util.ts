export const clamp = (v: number, a: number, b: number) => (v < a ? a : v > b ? b : v);
export const lerp = (a: number, b: number, t: number) => a + (b - a) * t;
export const smooth = (a: number, b: number, v: number) => {
  const t = clamp((v - a) / (b - a), 0, 1);
  return t * t * (3 - 2 * t);
};
/** Aproxima a de b, igual em qualquer taxa de quadros. */
export const damp = (a: number, b: number, k: number, dt: number) => lerp(b, a, Math.exp(-k * dt));
export const wrap = (a: number) => {
  a = (a + Math.PI) % (Math.PI * 2);
  return a < 0 ? a + Math.PI : a - Math.PI;
};
export const dampAngle = (a: number, b: number, k: number, dt: number) => a + wrap(b - a) * (1 - Math.exp(-k * dt));

/** Sorteio com semente: a mesma semente dá sempre a mesma sequência. */
export class Rng {
  private s: number;
  constructor(seed: number) {
    this.s = seed >>> 0 || 1;
  }
  next() {
    this.s = (this.s + 0x6d2b79f5) >>> 0;
    let t = this.s;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }
  range(a: number, b: number) {
    return a + (b - a) * this.next();
  }
  int(n: number) {
    return Math.floor(this.next() * n);
  }
  pick<T>(l: readonly T[]): T {
    return l[this.int(l.length)];
  }
}

export const hash = (a: number, b: number, c = 0) => {
  let h = Math.imul(a | 0, 374761393) ^ Math.imul(b | 0, 668265263) ^ Math.imul(c | 0, 1274126177);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
};

/** Grade uniforme para achar o que está perto sem percorrer tudo. */
export class Grid<T> {
  private m = new Map<number, T[]>();
  readonly cell: number;
  constructor(cell: number) {
    this.cell = cell;
  }
  private key(i: number, j: number) {
    return (i + 2048) * 4096 + (j + 2048);
  }
  add(x0: number, z0: number, x1: number, z1: number, v: T) {
    const c = this.cell;
    for (let i = Math.floor(x0 / c); i <= Math.floor(x1 / c); i++)
      for (let j = Math.floor(z0 / c); j <= Math.floor(z1 / c); j++) {
        const k = this.key(i, j);
        const l = this.m.get(k);
        if (l) l.push(v);
        else this.m.set(k, [v]);
      }
  }
  at(x: number, z: number): readonly T[] {
    return this.m.get(this.key(Math.floor(x / this.cell), Math.floor(z / this.cell))) ?? VAZIO;
  }
  /** A mesma grade, com o número de cada peça no lugar dela. */
  numeros(f: (v: T) => number) { const r = new Map<number, number[]>(); for (const [k, l] of this.m) r.set(k, l.map(f)); return r; }
  near(x: number, z: number, r: number, f: (v: T) => void) {
    const c = this.cell;
    const visto = new Set<T>();
    for (let i = Math.floor((x - r) / c); i <= Math.floor((x + r) / c); i++)
      for (let j = Math.floor((z - r) / c); j <= Math.floor((z + r) / c); j++)
        for (const v of this.m.get(this.key(i, j)) ?? VAZIO)
          if (!visto.has(v)) {
            visto.add(v);
            f(v);
          }
  }
}
const VAZIO: never[] = [];

export type V3 = [number, number, number];
export type Quat = [number, number, number, number];

/** Rotação do carro: guinada, depois inclinação para a frente (pitch) e para o lado (roll). Ordem YXZ. */
export function quatYPR(yaw: number, pitch: number, roll: number, out: Quat = [0, 0, 0, 1]): Quat {
  const c1 = Math.cos(pitch / 2), c2 = Math.cos(yaw / 2), c3 = Math.cos(roll / 2);
  const s1 = Math.sin(pitch / 2), s2 = Math.sin(yaw / 2), s3 = Math.sin(roll / 2);
  out[0] = s1 * c2 * c3 + c1 * s2 * s3;
  out[1] = c1 * s2 * c3 - s1 * c2 * s3;
  out[2] = c1 * c2 * s3 - s1 * s2 * c3;
  out[3] = c1 * c2 * c3 + s1 * s2 * s3;
  return out;
}
export function rotate(q: Quat, v: V3): V3 {
  const [x, y, z, w] = q;
  const tx = 2 * (y * v[2] - z * v[1]), ty = 2 * (z * v[0] - x * v[2]), tz = 2 * (x * v[1] - y * v[0]);
  return [v[0] + w * tx + y * tz - z * ty, v[1] + w * ty + z * tx - x * tz, v[2] + w * tz + x * ty - y * tx];
}
export const unrotate = (q: Quat, v: V3): V3 => rotate([-q[0], -q[1], -q[2], q[3]], v);
