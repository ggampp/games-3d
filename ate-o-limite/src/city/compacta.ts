/**
 * A cidade pronta tem centenas de milhares de peças, e solta em objetos ela não cabe folgada numa TV.
 * Aqui ela fica em vetores de números; o objeto nasce quando alguém passa perto e some quando a lista de quadrados abertos enche.
 */

/** O que a grade de busca oferece, solta (Grid, na montagem) ou compacta (depois). */
export interface Perto<T> { at(x: number, z: number): readonly T[]; near(x: number, z: number, r: number, f: (v: T) => void): void }

/** Número do quadrado (i, j), o mesmo de Grid. */
export const chave = (i: number, j: number) => (i + 2048) * 4096 + (j + 2048);

/** Grade de busca em dois vetores: onde começa a lista de cada quadrado, e as listas, uma atrás da outra. */
export class GradeCompacta<T> implements Perto<T> {
  private i0 = 0; private j0 = 0; private ni = 0; private nj = 0; private ini: Uint32Array; private ids: Uint32Array;
  private abertas = new Map<number, T[]>(); private vivas = new Map<number, T>();
  readonly cell: number; private abre: (id: number) => T; private limite: number;
  /** `abre` monta a peça de número `id`. `limite`: quantos quadrados ficam abertos ao mesmo tempo. */
  constructor(cel: ReadonlyMap<number, readonly number[]>, cell: number, abre: (id: number) => T, limite: number) {
    this.cell = cell; this.abre = abre; this.limite = limite; let a = Infinity, b = -Infinity, c = Infinity, d = -Infinity, n = 0;
    for (const [k, l] of cel) { const i = Math.floor(k / 4096), j = k % 4096; a = Math.min(a, i); b = Math.max(b, i); c = Math.min(c, j); d = Math.max(d, j); n += l.length; }
    if (n) { this.i0 = a - 2048; this.j0 = c - 2048; this.ni = b - a + 1; this.nj = d - c + 1; }
    const I = (this.ini = new Uint32Array(this.ni * this.nj + 1)), q = (this.ids = new Uint32Array(n)); let p = 0;
    for (let m = 0; m < this.ni * this.nj; m++) { I[m] = p; const l = cel.get(chave(Math.floor(m / this.nj) + this.i0, (m % this.nj) + this.j0)); if (l) for (const id of l) q[p++] = id; }
    I[this.ni * this.nj] = p;
  }
  private lugar(i: number, j: number) { i -= this.i0; j -= this.j0; return i < 0 || j < 0 || i >= this.ni || j >= this.nj ? -1 : i * this.nj + j; }
  /** As peças de um quadrado. Enquanto ele estiver aberto, os objetos são sempre os mesmos. */
  private quadrado(m: number): readonly T[] {
    if (m < 0 || this.ini[m] === this.ini[m + 1]) return VAZIO;
    let r = this.abertas.get(m); if (r) return r;
    if (this.abertas.size >= this.limite) { this.abertas.clear(); this.vivas.clear(); }
    r = []; for (let p = this.ini[m]; p < this.ini[m + 1]; p++) { const id = this.ids[p]; let v = this.vivas.get(id); if (v === undefined) this.vivas.set(id, (v = this.abre(id))); r.push(v); }
    this.abertas.set(m, r); return r;
  }
  at(x: number, z: number) { return this.quadrado(this.lugar(Math.floor(x / this.cell), Math.floor(z / this.cell))); }
  near(x: number, z: number, r: number, f: (v: T) => void) {
    const c = this.cell, visto = new Set<number>();
    for (let i = Math.floor((x - r) / c); i <= Math.floor((x + r) / c); i++) for (let j = Math.floor((z - r) / c); j <= Math.floor((z + r) / c); j++) {
      const m = this.lugar(i, j), l = this.quadrado(m); for (let k = 0; k < l.length; k++) { const id = this.ids[this.ini[m] + k]; if (!visto.has(id)) { visto.add(id); f(l[k]); } }
    }
  }
}

/** Lista de fichas de números, `n` por peça. Os dois primeiros são sempre x e z. Percorrer monta um objeto de cada vez. */
export class Fichas<T> implements Iterable<T> {
  readonly length: number; private d: Float64Array | Float32Array; private n: number; private le: (d: ArrayLike<number>, o: number, i: number) => T;
  constructor(l: readonly T[], d: Float64Array | Float32Array, n: number, grava: (v: T, d: Float64Array | Float32Array, o: number) => void, le: (d: ArrayLike<number>, o: number, i: number) => T) {
    this.length = l.length; this.d = d; this.n = n; this.le = le; l.forEach((v, i) => grava(v, d, i * n));
  }
  de(i: number) { return this.le(this.d, i * this.n, i); }
  x(i: number) { return this.d[i * this.n]; }
  z(i: number) { return this.d[i * this.n + 1]; }
  *[Symbol.iterator]() { for (let i = 0; i < this.length; i++) yield this.de(i); }
  /** Só as que estão no retângulo, sem montar as outras. */
  *dentro(x0: number, x1: number, z0: number, z1: number) { for (let i = 0; i < this.length; i++) { const x = this.x(i), z = this.z(i); if (x > x0 && x < x1 && z > z0 && z < z1) yield this.de(i); } }
  filter(f: (v: T) => unknown) { const r: T[] = []; for (const v of this) if (f(v)) r.push(v); return r; }
}
const VAZIO: never[] = [];
