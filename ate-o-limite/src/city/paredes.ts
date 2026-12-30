import type { Parede } from './cidade.ts';
import { chave, GradeCompacta } from './compacta.ts';

const CEL = 24;

/** As paredes de toda a cidade, que são umas 300 mil, guardadas em vetores. Uma corrida abre poucas centenas de quadrados. */
export class Paredes {
  private d = new Float32Array(6 * 4096); private q = new Uint8Array(4096); private n = 0;
  private cel = new Map<number, number[]>(); private grade: GradeCompacta<Parede> | null = null;
  get total() { return this.n; }

  poe(ax: number, az: number, bx: number, bz: number, y0: number, y1: number, quebra: boolean) {
    const id = this.n++;
    if (id >= this.q.length) { const d = new Float32Array(this.d.length * 1.5 - ((this.d.length * 1.5) % 6)); d.set(this.d); this.d = d; const q = new Uint8Array(d.length / 6); q.set(this.q); this.q = q; }
    this.d.set([ax, az, bx, bz, y0, y1], id * 6); this.q[id] = quebra ? 1 : 0;
    for (let i = Math.floor((Math.min(ax, bx) - 2) / CEL); i <= Math.floor((Math.max(ax, bx) + 2) / CEL); i++) for (let j = Math.floor((Math.min(az, bz) - 2) / CEL); j <= Math.floor((Math.max(az, bz) + 2) / CEL); j++) {
      const k = chave(i, j), l = this.cel.get(k); if (l) l.push(id); else this.cel.set(k, [id]);
    }
  }
  /** Acabou a montagem: daqui em diante só se consulta. */
  fecha() { this.d = this.d.slice(0, this.n * 6); this.q = this.q.slice(0, this.n); this.grade = new GradeCompacta(this.cel, CEL, (id) => this.uma(id), 1200); this.cel = new Map(); }
  private uma(id: number): Parede {
    const d = this.d, o = id * 6, ax = d[o], az = d[o + 1], bx = d[o + 2], bz = d[o + 3], l = Math.hypot(bx - ax, bz - az) || 1;
    return { ax, az, bx, bz, nx: -(bz - az) / l, nz: (bx - ax) / l, y0: d[o + 4], y1: d[o + 5], quebra: this.q[id] === 1, id };
  }
  at(x: number, z: number) { return this.grade!.at(x, z); }
  near(x: number, z: number, r: number, f: (p: Parede) => void) { this.grade!.near(x, z, r, f); }
  /** As muretas que se rompem: poucas, e o desenho precisa de todas. */
  quebraveis() { const r: Parede[] = []; for (let i = 0; i < this.n; i++) if (this.q[i]) r.push(this.uma(i)); return r; }
}
