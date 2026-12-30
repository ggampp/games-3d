import type { Parede } from './cidade.ts';

/** Quantos quadrados ficam abertos ao mesmo tempo. Uma corrida toca poucas centenas. */
const ABERTOS = 1200, CEL = 24;
const chave = (i: number, j: number) => (i + 2048) * 4096 + (j + 2048);

/**
 * As paredes de toda a cidade, que são umas 300 mil. Como objetos soltos elas ocupavam 93 MB, quase metade da memória do mapa.
 * Aqui ficam só os números, em vetores; o objeto nasce quando alguém passa perto e some quando a lista de quadrados abertos enche.
 */
export class Paredes {
  private d = new Float32Array(6 * 4096); private q = new Uint8Array(4096); private n = 0;
  private cel = new Map<number, number[]>();
  private abertas = new Map<number, Parede[]>(); private vivas = new Map<number, Parede>();
  get total() { return this.n; }

  poe(ax: number, az: number, bx: number, bz: number, y0: number, y1: number, quebra: boolean) {
    const id = this.n++;
    if (id >= this.q.length) { const d = new Float32Array(this.d.length * 1.5 - ((this.d.length * 1.5) % 6)); d.set(this.d); this.d = d; const q = new Uint8Array(d.length / 6); q.set(this.q); this.q = q; }
    this.d.set([ax, az, bx, bz, y0, y1], id * 6); this.q[id] = quebra ? 1 : 0;
    for (let i = Math.floor((Math.min(ax, bx) - 2) / CEL); i <= Math.floor((Math.max(ax, bx) + 2) / CEL); i++) for (let j = Math.floor((Math.min(az, bz) - 2) / CEL); j <= Math.floor((Math.max(az, bz) + 2) / CEL); j++) {
      const k = chave(i, j), l = this.cel.get(k); if (l) l.push(id); else this.cel.set(k, [id]); this.abertas.delete(k);
    }
  }
  /** O objeto de uma parede. Enquanto ela estiver aberta, é sempre o mesmo. */
  private uma(id: number): Parede {
    let p = this.vivas.get(id);
    if (!p) { const d = this.d, o = id * 6, ax = d[o], az = d[o + 1], bx = d[o + 2], bz = d[o + 3], l = Math.hypot(bx - ax, bz - az) || 1; this.vivas.set(id, (p = { ax, az, bx, bz, nx: -(bz - az) / l, nz: (bx - ax) / l, y0: d[o + 4], y1: d[o + 5], quebra: this.q[id] === 1, id })); }
    return p;
  }
  private quadrado(k: number): readonly Parede[] {
    const a = this.abertas.get(k); if (a) return a;
    const l = this.cel.get(k); if (!l) return VAZIO;
    if (this.abertas.size >= ABERTOS) { this.abertas.clear(); this.vivas.clear(); }
    const r = l.map((id) => this.uma(id)); this.abertas.set(k, r); return r;
  }
  at(x: number, z: number) { return this.quadrado(chave(Math.floor(x / CEL), Math.floor(z / CEL))); }
  near(x: number, z: number, r: number, f: (p: Parede) => void) {
    const visto = new Set<number>();
    for (let i = Math.floor((x - r) / CEL); i <= Math.floor((x + r) / CEL); i++) for (let j = Math.floor((z - r) / CEL); j <= Math.floor((z + r) / CEL); j++) for (const p of this.quadrado(chave(i, j))) if (!visto.has(p.id)) { visto.add(p.id); f(p); }
  }
  /** As muretas que se rompem: poucas, e o desenho precisa de todas. */
  quebraveis() { const r: Parede[] = []; for (let i = 0; i < this.n; i++) if (this.q[i]) r.push(this.uma(i)); this.vivas.clear(); this.abertas.clear(); return r; }
}
const VAZIO: readonly Parede[] = [];
