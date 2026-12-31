import { clamp, hash } from '../core/util.ts';
import { P, vaos, type Molde } from './forma.ts';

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

/** Ruído suave de 0 a 1: pontos vizinhos recebem valores parecidos, e a chapa dobra em vez de estilhaçar. */
function ruido(x: number, y: number, z: number, s: number) {
  const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z); let u = x - i, v = y - j, w = z - k; u *= u * (3 - 2 * u); v *= v * (3 - 2 * v); w *= w * (3 - 2 * w);
  const h = (a: number, b: number, c: number) => hash(i + a, (j + b) * 8191 + k + c, s), l = (a: number, b: number, t: number) => a + (b - a) * t;
  return l(l(l(h(0, 0, 0), h(1, 0, 0), u), l(h(0, 1, 0), h(1, 1, 0), u), v), l(l(h(0, 0, 1), h(1, 0, 1), u), l(h(0, 1, 1), h(1, 1, 1), u), v), w);
}
/** Dois campos de ruído por modelo, feitos uma vez. Cada batida mistura os dois num ponto diferente: sai um amassado próprio sem refazer a conta. */
const campos = new WeakMap<Float32Array, [Float32Array, Float32Array]>();
function campo(b: Float32Array) {
  let q = campos.get(b); if (q) return q; const N = b.length / 3; q = [new Float32Array(N), new Float32Array(N)];
  for (let v = 0, i = 0; v < N; v++, i += 3) { q[0][v] = ruido(b[i] * 3.4, b[i + 1] * 3.4, b[i + 2] * 3.4, 5); q[1][v] = ruido(b[i] * 3.4 + 40, b[i + 1] * 3.4, b[i + 2] * 3.4, 23); }
  campos.set(b, q); return q;
}
/** A zona de cada roda, e a do canto ao lado, que também a entorta. */
const RODA_ZONA = [[3, 0], [5, 2], [9, 9], [11, 11]];
const VIDROS = [P.parabrisa, P.vidroT, P.vidroE, P.vidroD];

/** Lataria de um carro: a forma atual, as doze zonas e o estado de cada peça. */
export class Dano {
  pos: Float32Array;
  zonas = new Float32Array(12);
  pecas = new Uint8Array(20);
  rodas: boolean[];
  /** Quanto cada roda está torta, de 0 a 1. */
  tortas = new Float32Array(4);
  /** Quanto da tinta saiu em cada ponto, de 0 a 1. */
  lata: Float32Array;
  /** Onde cada vidro foi atingido, a partir do centro dele. */
  private trinca: ([number, number] | null)[] = [null, null, null, null];
  /** Luz da chapa amassada e, por ponto, o que o desenho precisa: amassado, tinta perdida e cor de tinta; no vidro trincado, o lugar dentro da teia. */
  private nor: Float32Array; private gasto: Uint8Array; private feito = -1; private am: Float32Array | null = null;
  choques: Choque[] = [];
  versao = 0;
  /** Quantas vezes já foi consertado. */
  consertos = 0;
  readonly m: Molde;

  constructor(m: Molde) {
    this.m = m;
    this.pos = m.pos.slice(); this.nor = m.nor.slice(); this.lata = new Float32Array(m.peca.length); this.gasto = new Uint8Array(m.peca.length * 4);
    this.rodas = m.rodas.map(() => true);
  }

  limpa() {
    this.pos.set(this.m.pos);
    this.zonas.fill(0); this.pecas.fill(0); this.rodas.fill(true);
    this.choques.length = 0; this.tortas.fill(0); this.lata.fill(0); this.trinca.fill(null);
    this.versao++; this.consertos++;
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
    // A chapa cede e enruga em sanfona, com pregas atravessadas ao empurrão. Tudo depende só da posição original: peça miúda acompanha a lataria.
    const [c0, c1] = campo(b), mistura = hash(c.sem, 7) * 2.4 - 0.7;
    const prega = Math.min(0.062, fundo * 0.2), raspa = clamp(c.f / 38, 0.1, 0.82), iw = 1 / (m.w * m.w), il = 1 / (m.l * m.l), ih = 1 / (m.alt * m.alt);
    for (let i = 0; i < pos.length; i += 3) {
      const px = pos[i] - c.x, py = (pos[i + 1] - c.y) * 0.8, pz = pos[i + 2] - c.z, d2 = px * px + py * py + pz * pz;
      if (d2 >= R * R) continue; const d = Math.sqrt(d2);
      const q = 1 - d / R, s = q * q * (3 - 2 * q), n = clamp(c0[i / 3] + (c1[i / 3] - c0[i / 3]) * mistura, 0, 1), k = fundo * s * (0.6 + 0.8 * n);
      // Para fora do carro, como num ovo: é para lá que a chapa espremida salta.
      const ox = b[i] * iw, oy = (b[i + 1] - m.cinto * 0.4) * ih, oz = b[i + 2] * il, on = 1 / (Math.hypot(ox, oy, oz) || 1), t = Math.sin((b[i] * c.dx + b[i + 1] * c.dy + b[i + 2] * c.dz) * 26 + n * 8) * prega * s * on;
      let nx = pos[i] + c.dx * k + ox * t, ny = pos[i + 1] + c.dy * k + oy * t, nz = pos[i + 2] + c.dz * k + oz * t;
      const v = i / 3; this.lata[v] = Math.min(1, this.lata[v] + s * s * raspa * (0.55 + 0.9 * n));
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
    for (let r = 0; r < this.rodas.length; r++) { const [a, b] = this.rodas.length === 2 ? [1, 1] : RODA_ZONA[r]; this.tortas[r] = this.rodas.length === 2 ? 0 : clamp((Math.max(this.zonas[a], this.zonas[b] * 0.62) - 0.3) / 0.85, 0, 1); }
    // O tranco corre pela estrutura e trinca vidro que nem foi tocado.
    vaos(m).vidros.forEach((o, i) => {
      if (!o || this.pecas[VIDROS[i]] !== INTEIRA && this.trinca[i]) return;
      const tranco = c.f * clamp(1 - Math.hypot(c.x - o[0], (c.y - o[1]) * 0.6, c.z - o[2]) / (m.l * 1.35), 0, 1);
      if (tranco > 7 && this.pecas[VIDROS[i]] === INTEIRA) { this.pecas[VIDROS[i]] = AMASSADA; mudou.push({ peca: VIDROS[i], estado: AMASSADA }); }
      if (this.pecas[VIDROS[i]] !== INTEIRA) this.trinca[i] = [clamp((i < 2 ? c.x - o[0] : c.z - o[2]) * 0.6, -0.36, 0.36) + (hash(c.sem, i) - 0.5) * 0.2, (hash(c.sem, i, 1) - 0.5) * 0.16];
    });
    return mudou;
  }

  /** Refaz a luz da chapa e os dados do desenho. Só quando a forma mudou. */
  private prepara() {
    if (this.feito === this.versao) return; this.feito = this.versao;
    const { pos, m, nor, gasto, lata } = this, b = m.pos, N = m.peca.length, x = m.idx, O = m.nor, am = (this.am ??= new Float32Array(N)), V = vaos(m).vidros, miolo = vaos(m).nucleo;
    for (let v = 0, i = 0; v < N; v++, i += 3) { const X = pos[i] - b[i], Y = pos[i + 1] - b[i + 1], Z = pos[i + 2] - b[i + 2]; am[v] = X || Y || Z ? Math.min(1, Math.sqrt(X * X + Y * Y + Z * Z) * 7) : 0; }
    nor.fill(0);
    for (let t = 0; t < x.length; t += 3) {
      const a = x[t], c = x[t + 1], d = x[t + 2]; if (am[a] + am[c] + am[d] < 0.01) continue; const A = a * 3, C = c * 3, D = d * 3;
      const ux = pos[C] - pos[A], uy = pos[C + 1] - pos[A + 1], uz = pos[C + 2] - pos[A + 2], vx = pos[D] - pos[A], vy = pos[D + 1] - pos[A + 1], vz = pos[D + 2] - pos[A + 2], nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      nor[A] += nx; nor[A + 1] += ny; nor[A + 2] += nz; nor[C] += nx; nor[C + 1] += ny; nor[C + 2] += nz; nor[D] += nx; nor[D + 1] += ny; nor[D + 2] += nz;
    }
    for (let v = 0, i = 0; v < N; v++, i += 3) {
      const k = am[v], g = v * 4, w = m.peca[v] >= P.parabrisa && m.peca[v] <= P.vidroD ? m.peca[v] - P.parabrisa : -1, l = k < 0.004 ? 0 : Math.sqrt(nor[i] * nor[i] + nor[i + 1] * nor[i + 1] + nor[i + 2] * nor[i + 2]);
      if (k < 0.004 || l < 1e-9) { nor[i] = O[i]; nor[i + 1] = O[i + 1]; nor[i + 2] = O[i + 2]; }
      else {
        const s = (nor[i] * O[i] + nor[i + 1] * O[i + 1] + nor[i + 2] * O[i + 2] < 0 ? -1 : 1) / l, q = Math.min(1, k * 4), X = O[i] + (nor[i] * s - O[i]) * q, Y = O[i + 1] + (nor[i + 1] * s - O[i + 1]) * q, Z = O[i + 2] + (nor[i + 2] * s - O[i + 2]) * q, n = Math.sqrt(X * X + Y * Y + Z * Z) || 1;
        nor[i] = X / n; nor[i + 1] = Y / n; nor[i + 2] = Z / n;
      }
      const vidro = w >= 0 && m.rm[v * 2] < 0.13 && m.rm[v * 2 + 1] > 0.7, o = vidro ? V[w] : null, c = vidro ? this.trinca[w] : null;
      if (vidro) { if (o && c) { gasto[g] = gasto[g + 1] = 255; gasto[g + 2] = clamp(((w < 2 ? b[i] - o[0] : b[i + 2] - o[2]) - c[0]) / 2.6 + 0.5, 0, 1) * 255; gasto[g + 3] = clamp((b[i + 1] - o[1] - c[1]) / 2.6 + 0.5, 0, 1) * 255; } else gasto[g] = gasto[g + 1] = gasto[g + 2] = gasto[g + 3] = 0; }
      else if (miolo[v]) gasto[g] = gasto[g + 1] = gasto[g + 2] = gasto[g + 3] = 0;
      else { gasto[g] = k * 255; gasto[g + 1] = lata[v] * 255; gasto[g + 2] = 0; gasto[g + 3] = m.pinta[v] ? 255 : 0; }
    }
  }
  private aberta(p: number) { return this.pecas[p] >= PENDURADA; }
  /** O que está à mostra por baixo da lataria, para o desenho montar: um bit por vão, porta e cubo de roda, mais o quanto a frente e a traseira encolheram. */
  get aVista() {
    const v = vaos(this.m), z = this.zonas; let k = 0;
    if (v.capo && this.aberta(P.capo)) k |= 1; if (v.malas && this.aberta(P.malas)) k |= 2; if (this.aberta(P.portaE)) k |= 4; if (this.aberta(P.portaD)) k |= 8;
    if (this.rodas.length === 4) this.rodas.forEach((r, i) => { if (!r) k |= 16 << i; });
    return k && k | (Math.min(3, Math.floor((z[1] + (z[0] + z[2]) / 2) * 1.5)) << 8) | (Math.min(3, Math.floor((z[10] + (z[9] + z[11]) / 2) * 1.5)) << 10);
  }

  private avanca(p: number, q: number, mudou: Mudanca[]) {
    let e = q >= 1.45 ? ARRANCADA : q >= 1 ? PENDURADA : q >= 0.3 ? AMASSADA : INTEIRA;
    if (FRAGIL.has(p)) e = q >= 1 ? ARRANCADA : q >= 0.4 ? AMASSADA : INTEIRA;
    if (DURA.has(p)) e = Math.min(e, AMASSADA);
    if (e === PENDURADA && !this.m.dobra[p]) e = AMASSADA;
    if (e > this.pecas[p]) { this.pecas[p] = e; mudou.push({ peca: p, estado: e }); }
  }

  /** Escreve a forma para desenhar: esconde o que caiu e gira o que está pendurado. */
  escreve(out: Float32Array, balanco = 0, nor?: Float32Array, gasto?: Uint8Array) {
    const { pos, pecas, m } = this, V = vaos(m), frente = V.capo && this.aberta(P.capo) ? V.capo.a + 0.02 : 99, tras = V.malas && this.aberta(P.malas) ? V.malas.b - 0.02 : -99, N = this.nor;
    if (nor || gasto) { this.prepara(); gasto?.set(this.gasto); }
    for (let i = 0, v = 0; i < pos.length; i += 3, v++) {
      const p = m.peca[v], e = pecas[p];
      if (e === ARRANCADA) { out[i] = 0; out[i + 1] = m.soleira + 0.1; out[i + 2] = 0; continue; }
      let x = pos[i], y = pos[i + 1], z = pos[i + 2];
      if (nor) { nor[i] = N[i]; nor[i + 1] = N[i + 1]; nor[i + 2] = N[i + 2]; }
      // Tampa aberta: o miolo escuro recua até a parede da cabine e abre lugar para o motor ou o porta-malas.
      if (V.nucleo[v]) { if (m.pos[i + 2] > frente) z = frente; else if (m.pos[i + 2] < tras) z = tras; }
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
