import { clamp, hash } from '../core/util.ts';
import { P, type Molde } from './forma.ts';

/** Um choque, na posição do próprio carro. É só isso que o replay precisa guardar para refazer o amassado. */
export interface Choque {
  /** Ponto atingido e direção para onde a lataria é empurrada (unitária). */
  x: number; y: number; z: number; dx: number; dy: number; dz: number;
  /** Velocidade do encontro, em m/s. */
  f: number; sem: number;
}
export const INTEIRA = 0, AMASSADA = 1, PENDURADA = 2, ARRANCADA = 3;
export interface Mudanca { peca: number; estado: number }

export const FUNDO_MAX = 0.45;
/** Para cada zona (fileira × coluna), as peças e quanto cada uma aguenta. */
const ZONAS: [number, number][][] = [
  [[P.farolE, 0.1], [P.parachoqueF, 0.75]], [[P.parachoqueF, 0.6], [P.capo, 1.2]], [[P.farolD, 0.1], [P.parachoqueF, 0.75]],
  [[P.paralamaE, 0.75]], [[P.capo, 0.7], [P.parabrisa, 0.28]], [[P.paralamaD, 0.75]],
  [[P.portaE, 0.65], [P.vidroE, 0.18]], [[P.teto, 1.5], [P.parabrisa, 0.4], [P.vidroT, 0.4]], [[P.portaD, 0.65], [P.vidroD, 0.18]],
  [[P.lanternaE, 0.1], [P.lateralE, 0.9], [P.parachoqueT, 0.8]], [[P.malas, 0.7], [P.parachoqueT, 0.6], [P.vidroT, 0.3]], [[P.lanternaD, 0.1], [P.lateralD, 0.9], [P.parachoqueT, 0.8]],
];
export const NOMES_ZONA = ['frente esquerda', 'frente', 'frente direita', 'para-lama esquerdo', 'capô', 'para-lama direito', 'porta esquerda', 'teto', 'porta direita', 'traseira esquerda', 'traseira', 'traseira direita'];
/** Vidros e luzes não ficam pendurados: quebram de uma vez. */
const FRAGIL = new Set([P.farolE, P.farolD, P.lanternaE, P.lanternaD, P.parabrisa, P.vidroT, P.vidroE, P.vidroD]);
const DURA = new Set([P.miolo, P.teto]);

/** Lataria de um carro: a forma atual, as doze zonas e o estado de cada peça. */
export class Dano {
  pos: Float32Array;
  zonas = new Float32Array(12);
  pecas = new Uint8Array(20);
  rodas: boolean[];
  choques: Choque[] = [];
  versao = 0;
  readonly m: Molde;

  constructor(m: Molde) {
    this.m = m;
    this.pos = m.pos.slice();
    this.rodas = m.rodas.map(() => true);
  }

  limpa() {
    this.pos.set(this.m.pos);
    this.zonas.fill(0); this.pecas.fill(0); this.rodas.fill(true);
    this.choques.length = 0;
    this.versao++;
  }

  centroZona(i: number): [number, number, number] {
    const { w, l, cinto } = this.m;
    return [(1 - (i % 3)) * w * 0.75, i === 7 ? this.m.alt * 0.85 : cinto * 0.6, (0.78 - Math.floor(i / 3) * 0.52) * l];
  }

  /** Aplica o choque e devolve as peças que mudaram de estado. O mesmo choque dá sempre o mesmo resultado. */
  aplica(c: Choque): Mudanca[] {
    this.choques.push(c);
    this.versao++;
    const { m, pos } = this, b = m.pos, R = clamp(0.5 + c.f * 0.026, 0.5, 1.5) * (m.l > 3.5 ? 1.5 : 1), fundo = clamp(c.f * 0.019, 0.02, FUNDO_MAX);
    const mx = m.w * 0.5, mz = m.l * 0.5, my = m.soleira + (m.cinto - m.soleira) * 0.75;
    // O sorteio é por palmo de chapa (11 cm): peça miúda acompanha a lataria em vez de virar lasca.
    for (let i = 0; i < pos.length; i += 3) {
      const d = Math.hypot(pos[i] - c.x, (pos[i + 1] - c.y) * 0.8, pos[i + 2] - c.z);
      if (d >= R) continue;
      const q = 1 - d / R, u = Math.round(b[i] * 9), w = Math.round(b[i + 1] * 9) * 8191 + Math.round(b[i + 2] * 9), k = fundo * q * q * (3 - 2 * q) * (0.55 + 0.9 * hash(u, w, c.sem));
      let nx = pos[i] + c.dx * k + (hash(u, w, c.sem + 1) - 0.5) * k * 0.35, ny = pos[i + 1] + c.dy * k + (hash(u, w, c.sem + 2) - 0.5) * k * 0.35, nz = pos[i + 2] + c.dz * k;
      // Limite de afundamento em relação à forma original.
      const ex = nx - b[i], ey = ny - b[i + 1], ez = nz - b[i + 2], e = Math.hypot(ex, ey, ez);
      if (e > FUNDO_MAX) { const t = FUNDO_MAX / e; nx = b[i] + ex * t; ny = b[i + 1] + ey * t; nz = b[i + 2] + ez * t; }
      // Miolo rígido: a lataria nunca atravessa o centro do carro.
      if (Math.abs(b[i]) >= mx && Math.abs(nx) < mx && Math.abs(nz) < mz && ny < my) nx = Math.sign(b[i]) * mx;
      if (Math.abs(b[i + 2]) >= mz && Math.abs(nz) < mz && Math.abs(nx) < mx && ny < my) nz = Math.sign(b[i + 2]) * mz;
      pos[i] = nx; pos[i + 1] = Math.max(0.05, ny); pos[i + 2] = nz;
    }
    const mudou: Mudanca[] = [], alcance = R * 0.75 + 0.35;
    for (let i = 0; i < 12; i++) {
      const [x, y, z] = this.centroZona(i), ax = Math.max(0, Math.abs(c.x - x) - m.w * 0.3), az = Math.max(0, Math.abs(c.z - z) - m.l * 0.24), ay = Math.max(0, Math.abs(c.y - y) - 0.3);
      const p = clamp(1 - Math.hypot(ax, ay * 0.7, az) / alcance, 0, 1);
      if (p <= 0) continue;
      this.zonas[i] += (c.f / 24) * p * p;
      for (const [peca, dura] of ZONAS[i]) this.avanca(peca, this.zonas[i] / dura, mudou);
      const r = i === 3 ? 0 : i === 5 ? 1 : i === 9 ? 2 : i === 11 ? 3 : -1;
      if (r >= 0 && r < this.rodas.length && this.rodas[r] && this.zonas[i] > 1.15) { this.rodas[r] = false; mudou.push({ peca: 100 + r, estado: ARRANCADA }); }
    }
    return mudou;
  }

  private avanca(p: number, q: number, mudou: Mudanca[]) {
    let e = q >= 1.45 ? ARRANCADA : q >= 1 ? PENDURADA : q >= 0.3 ? AMASSADA : INTEIRA;
    if (FRAGIL.has(p)) e = q >= 1 ? ARRANCADA : q >= 0.4 ? AMASSADA : INTEIRA;
    if (DURA.has(p)) e = Math.min(e, AMASSADA);
    if (e === PENDURADA && !this.m.dobra[p]) e = AMASSADA;
    if (e > this.pecas[p]) { this.pecas[p] = e; mudou.push({ peca: p, estado: e }); }
  }

  /** Escreve a forma para desenhar: esconde o que caiu e gira o que está pendurado. */
  escreve(out: Float32Array, balanco = 0, nor?: Float32Array, am?: Float32Array) {
    const { pos, pecas, m } = this;
    for (let i = 0, v = 0; i < pos.length; i += 3, v++) {
      const p = m.peca[v], e = pecas[p];
      if (e === ARRANCADA) { out[i] = 0; out[i + 1] = m.soleira + 0.1; out[i + 2] = 0; continue; }
      let x = pos[i], y = pos[i + 1], z = pos[i + 2];
      const N = m.nor;
      if (nor) { nor[i] = N[i]; nor[i + 1] = N[i + 1]; nor[i + 2] = N[i + 2]; }
      // Onde a lataria cedeu, o desenho troca a curva lisa por facetas: metal dobrado.
      if (am) am[v] = Math.min(1, Math.hypot(x - m.pos[i], y - m.pos[i + 1], z - m.pos[i + 2]) * 22);
      if (e === PENDURADA) {
        const d = m.dobra[p], a = d.ang * (1 + balanco), s = Math.sin(a), c = Math.cos(a);
        x -= d.x; y -= d.y; z -= d.z;
        if (d.eixo === 'x') { const t = y * c - z * s; z = y * s + z * c; y = t; }
        else if (d.eixo === 'y') { const t = x * c + z * s; z = z * c - x * s; x = t; }
        else { const t = x * c - y * s; y = x * s + y * c; x = t; }
        x += d.x; y += d.y; z += d.z;
        if (nor) { // a peça pendurada leva a luz junto
          const a0 = nor[i], b0 = nor[i + 1], c0 = nor[i + 2];
          if (d.eixo === 'x') { nor[i + 1] = b0 * c - c0 * s; nor[i + 2] = b0 * s + c0 * c; } else if (d.eixo === 'y') { nor[i] = a0 * c + c0 * s; nor[i + 2] = c0 * c - a0 * s; } else { nor[i] = a0 * c - b0 * s; nor[i + 1] = a0 * s + b0 * c; }
        }
      }
      out[i] = x; out[i + 1] = y; out[i + 2] = z;
    }
  }

  /** Soma do estrago, para o prejuízo e para a Fúria na Pista. */
  get total() { let s = 0; for (const z of this.zonas) s += Math.min(z, 1.5); return s; }
  get temPendurada() { return this.pecas.includes(PENDURADA); }
}
