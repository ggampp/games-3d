import { clamp, lerp, smooth } from '../core/util.ts';
import type { Ficha, Forma } from '../drive/carros.ts';

/** Peças do carro. O miolo nunca se solta. E = esquerda (+x), D = direita (-x). */
export const PECAS = ['miolo', 'parachoqueF', 'parachoqueT', 'capo', 'malas', 'portaE', 'portaD', 'paralamaE', 'paralamaD', 'lateralE', 'lateralD', 'teto',
  'parabrisa', 'vidroT', 'vidroE', 'vidroD', 'farolE', 'farolD', 'lanternaE', 'lanternaD'] as const;
export type Peca = (typeof PECAS)[number];
export const P = Object.fromEntries(PECAS.map((p, i) => [p, i])) as Record<Peca, number>;

export interface Molde {
  pos: Float32Array; cor: Float32Array; pinta: Float32Array; peca: Uint8Array; idx: Uint16Array;
  /** Normal suave, aspereza e metal por vértice. A cor já vem com a sombra de contato. */
  nor: Float32Array; rm: Float32Array;
  /** Meias medidas da caixa e do miolo rígido. */
  w: number; l: number; alt: number; soleira: number; cinto: number;
  dobra: Record<number, { x: number; y: number; z: number; eixo: 'x' | 'y' | 'z'; ang: number }>;
  rodas: [number, number, number][];
}

interface Perfil { cinto: number; frente: number; tras: number; bico: number; zf: number; zft: number; zrt: number; zr: number; topo: number; soleira: number; asa?: boolean }
const PERFIS: Record<Forma, Perfil> = {
  //          altura do cinto, do bico e da traseira; pontos da cabine ao longo do comprimento
  cupe: { cinto: 0.62, frente: 0.5, tras: 0.66, bico: 0.3, zf: 0.17, zft: 0.02, zrt: -0.16, zr: -0.36, topo: 0.7, soleira: 0.16, asa: true },
  sedan: { cinto: 0.62, frente: 0.55, tras: 0.62, bico: 0.2, zf: 0.2, zft: 0.07, zrt: -0.18, zr: -0.3, topo: 0.74, soleira: 0.18 },
  hatch: { cinto: 0.6, frente: 0.54, tras: 0.64, bico: 0.26, zf: 0.25, zft: 0.09, zrt: -0.3, zr: -0.46, topo: 0.76, soleira: 0.18 },
  fusca: { cinto: 0.56, frente: 0.42, tras: 0.44, bico: 0.45, zf: 0.17, zft: 0.06, zrt: -0.1, zr: -0.32, topo: 0.72, soleira: 0.2 },
  picape: { cinto: 0.58, frente: 0.56, tras: 0.55, bico: 0.14, zf: 0.22, zft: 0.12, zrt: -0.05, zr: -0.09, topo: 0.78, soleira: 0.26 },
  van: { cinto: 0.52, frente: 0.46, tras: 0.52, bico: 0.2, zf: 0.41, zft: 0.24, zrt: -0.46, zr: -0.49, topo: 0.88, soleira: 0.16 },
  onibus: { cinto: 0.46, frente: 0.44, tras: 0.46, bico: 0.06, zf: 0.495, zft: 0.475, zrt: -0.49, zr: -0.498, topo: 0.95, soleira: 0.13 },
  caminhao: { cinto: 0.44, frente: 0.42, tras: 0.32, bico: 0.06, zf: 0.48, zft: 0.44, zrt: 0.27, zr: 0.26, topo: 0.92, soleira: 0.18 },
  tanque: { cinto: 0.46, frente: 0.44, tras: 0.33, bico: 0.08, zf: 0.48, zft: 0.43, zrt: 0.27, zr: 0.26, topo: 0.92, soleira: 0.18 },
  buggy: { cinto: 0.52, frente: 0.4, tras: 0.5, bico: 0.4, zf: 0.16, zft: 0.06, zrt: -0.14, zr: -0.2, topo: 0.74, soleira: 0.24 },
  moto: { cinto: 0.5, frente: 0.5, tras: 0.5, bico: 0, zf: 0, zft: 0, zrt: 0, zr: 0, topo: 0.5, soleira: 0.2 },
};

const VIDRO = [0.1, 0.15, 0.2], ESCURO = [0.055, 0.06, 0.07], CROMO = [0.62, 0.66, 0.7], FAROL = [1.5, 1.42, 1.1], LANTERNA = [1.25, 0.09, 0.07];

const cache = new Map<string, Molde>();
/** Molde do carro a partir da ficha. As cores da lataria ficam brancas, com `pinta` 1, para receber a tinta depois. */
export function molde(f: Ficha): Molde {
  let m = cache.get(f.id);
  if (!m) {
    m = f.forma === 'moto' ? moto(f) : carro(f);
    const g = malha(f.modelo ?? f.id, f.pele);
    if (g) m = { ...m, ...g, ...(f.forma === 'moto' ? {} : { dobra: dobras(g, m), rodas: encaixa(g, m, f) }) };
    cache.set(f.id, m);
  }
  return m;
}

/** Vão embaixo de uma tampa: trecho ao longo do carro, meia largura e altura livre em cada ponta. O chão é o do carro. */
export interface Cofre { a: number; b: number; w: number; ha: number; hb: number }
export interface Vaos { capo: Cofre | null; malas: Cofre | null; piso: number; /** Meia largura do miolo escuro na altura das portas. */ dentro: number; /** Pontos do miolo escuro, que afundam quando a tampa abre. */ nucleo: Uint8Array; /** Centro de cada vidro (para-brisa, traseiro, esquerdo e direito), de onde a trinca é medida. */ vidros: ([number, number, number] | null)[] }
const vaosDe = new WeakMap<Molde, Vaos>();
export function vaos(m: Molde): Vaos {
  let q = vaosDe.get(m); if (q) return q;
  const N = m.peca.length, nucleo = new Uint8Array(N); let dentro = 0;
  for (let v = 0; v < N; v++) if (m.peca[v] === P.miolo && !m.pinta[v] && m.rm[v * 2] > 0.78 && m.rm[v * 2 + 1] < 0.05) { nucleo[v] = 1; if (Math.abs(m.pos[v * 3 + 2]) < 0.8) dentro = Math.max(dentro, Math.abs(m.pos[v * 3])); }
  const cofre = (p: number, frente: boolean): Cofre | null => {
    // Vale a chapa pintada; se ela for só um detalhe, como no capô preto do Marreta, vale a peça toda.
    const larg = (so: boolean) => { let w = 0; for (let v = 0; v < N; v++) if (m.peca[v] === p && (!so || m.pinta[v])) w = Math.max(w, Math.abs(m.pos[v * 3])); return w; }, so = larg(true) > larg(false) * 0.6;
    let a = 99, b = -99, w = 0; for (let v = 0; v < N; v++) if (m.peca[v] === p && (!so || m.pinta[v])) { const z = m.pos[v * 3 + 2]; a = Math.min(a, z); b = Math.max(b, z); w = Math.max(w, Math.abs(m.pos[v * 3])); }
    // Tampa em pé, de van e perua: o vão entra no carro. A altura vai só até a cintura.
    if (b - a > 0.08 && b - a < 0.42) { if (frente) a = b - 0.55; else b = a + 0.72; }
    if (b - a < 0.42 || w < 0.3 || (frente ? b < 0 : a > 0)) return null;
    const alt = (z0: number, z1: number) => { let h = 0, n = 0; for (let v = 0; v < N; v++) if (m.peca[v] === p && (!so || m.pinta[v]) && m.pos[v * 3 + 2] >= z0 && m.pos[v * 3 + 2] <= z1 && Math.abs(m.pos[v * 3]) < w * 0.6) { h += m.pos[v * 3 + 1]; n++; } return Math.max(m.soleira + 0.36, Math.min(n ? h / n - 0.05 : m.cinto * 0.8, m.cinto)); }, t = (b - a) * 0.35;
    return { a, b, w: w * 0.94, ha: alt(a, a + t), hb: alt(b - t, b) };
  };
  const vidros = [P.parabrisa, P.vidroT, P.vidroE, P.vidroD].map((p): [number, number, number] | null => { const lo = [9, 9, 9], hi = [-9, -9, -9]; for (let v = 0; v < N; v++) if (m.peca[v] === p) for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], m.pos[v * 3 + k]); hi[k] = Math.max(hi[k], m.pos[v * 3 + k]); } return lo[0] > hi[0] ? null : [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2]; });
  q = { capo: cofre(P.capo, true), malas: cofre(P.malas, false), piso: m.soleira + 0.03, dentro: dentro || m.w * 0.8, nucleo, vidros }; vaosDe.set(m, q); return q;
}

/** Aço com calota: o Fusca e os carros de passeio do trânsito. Os outros têm roda de liga. */
export const rodaDeAco = (f: Ficha) => f.forma === 'fusca' || (f.id.startsWith('t_') && f.comp < 7);
/** Largura do pneu de cada carro, em metros. */
export const larguraRoda = (f: Ficha) => (f.forma === 'moto' ? 0.16 : rodaDeAco(f) ? 0.21 : f.comp > 7 ? 0.42 : 0.25);
/** Rodas por dentro da lataria: mede a borda de cada arco na malha e recua a roda até ela ficar coberta. */
function encaixa(g: Pick<Molde, 'pos' | 'peca'>, m: Molde, f: Ficha): Molde['rodas'] {
  const E = new Set<number>([P.paralamaE, P.lateralE, P.paralamaD, P.lateralD, P.portaE, P.portaD]);
  return m.rodas.map(([x, y, z]) => {
    // Em cada pedaço do alto do arco, até onde vai a lataria; vale o pedaço mais estreito.
    const alto = new Array<number>(6).fill(0), s = Math.sign(x);
    for (let i = 0; i < g.peca.length; i++) {
      if (!E.has(g.peca[i])) continue;
      const px = g.pos[i * 3] * s, dy = g.pos[i * 3 + 1] - y, dz = g.pos[i * 3 + 2] - z, d = Math.hypot(dy, dz), a = Math.atan2(dy, dz);
      if (d < f.roda * 1.05 || d > f.roda * 1.3 || a < 0.5 || a > 2.64) continue;
      const k = Math.min(5, Math.floor(((a - 0.5) / 2.14) * 6)); alto[k] = Math.max(alto[k], px);
    }
    const borda = Math.min(...alto.filter((v) => v > m.w * 0.6));
    return [s * Math.min(Math.abs(x), Math.min(borda, m.w) - larguraRoda(f) / 2 - 0.05), y, z];
  });
}

/** Dobradiças no lugar certo da malha: capô atrás, tampa na frente (ou no alto, em hatch e van), portas na frente. */
function dobras(g: Pick<Molde, 'pos' | 'peca'>, m: Molde): Molde['dobra'] {
  const cx = (p: number, teto = 99) => { let a = 99, b = -99, h = -99; for (let i = 0; i < g.peca.length; i++) if (g.peca[i] === p && g.pos[i * 3 + 1] < teto) { a = Math.min(a, g.pos[i * 3 + 2]); b = Math.max(b, g.pos[i * 3 + 2]); h = Math.max(h, g.pos[i * 3 + 1]); } return { a, b, h }; };
  const d: Molde['dobra'] = {}, baixo = m.cinto * 0.85;
  for (const [k, v] of Object.entries(m.dobra)) {
    const p = Number(k), c = cx(p, p === P.capo || p === P.malas ? 99 : baixo);
    if (c.a > c.b) continue;
    d[p] = p === P.capo ? { ...v, y: c.h - 0.04, z: c.a } : p === P.malas ? { ...v, y: c.h - 0.06, z: c.b } : v.eixo !== 'y' ? v : p === P.paralamaE || p === P.paralamaD ? { ...v, z: c.a } : { ...v, z: c.b };
  }
  return d;
}

/** Forma simples do mesmo carro, para quem está longe: umas dez vezes menos triângulos. */
export function moldeLonge(f: Ficha): Molde {
  const m = f.forma === 'moto' ? moto(f) : carro(f), N = m.nor, p = m.pos, a = m.idx;
  for (let i = 0; i < a.length; i += 3) {
    const [x, y, z] = [a[i] * 3, a[i + 1] * 3, a[i + 2] * 3], ux = p[y] - p[x], uy = p[y + 1] - p[x + 1], uz = p[y + 2] - p[x + 2], vx = p[z] - p[x], vy = p[z + 1] - p[x + 1], vz = p[z + 2] - p[x + 2];
    const n = [uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx];
    for (const v of [x, y, z]) for (let k = 0; k < 3; k++) N[v + k] += n[k];
  }
  for (let i = 0; i < N.length; i += 3) { const l = Math.hypot(N[i], N[i + 1], N[i + 2]) || 1; N[i] /= l; N[i + 1] /= l; N[i + 2] /= l; }
  return m;
}

type Bytes = string | ArrayLike<number> & { buffer: ArrayBufferLike };
interface Bruto { v: number; pos: Bytes; nor: Bytes; ao: Bytes; cls: Bytes; peca: Bytes; idx: Bytes }
interface Modelos { classes: { nome: string; cor: number[]; r: number; m: number }[]; modelos: Record<string, Bruto | undefined> }
let M: Modelos = { classes: [], modelos: {} };
/** Recebe `modelos.json`, antes de qualquer molde. Fora do código ele ocupa um terço da memória. Testes e a garagem de provas usam `modelosDireto.ts`. */
export function usaModelos(d: unknown) { M = d as Modelos; cache.clear(); }
const bytes = (s: Bytes): ArrayBuffer => (typeof s === 'string' ? Uint8Array.from(atob(s), (c) => c.charCodeAt(0)).buffer : s.buffer as ArrayBuffer);
/** Luzes acesas passam de 1 para brilhar; o resto usa a cor do modelo. */
const ACESA: Record<string, number> = { farol: 1.5, lanterna: 1.45, seta: 1.25, op_giro: 1.4 };
/** Cor de tela para luz linear, como a do Sculta. */
const linear = (c: number) => [16, 8, 0].map((d) => { const v = ((c >> d) & 255) / 255; return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; });
/** Tira as peças opcionais que a pintura não pediu. Os pontos vão junto: quem mede o carro olha todos. */
function semOpcionais(b: Bruto, pele: Record<string, number>): Bruto {
  const c = new Uint8Array(bytes(b.cls)), fora = M.classes.map((q) => q.nome.startsWith('op_') && !(q.nome in pele));
  if (!c.some((k) => fora[k])) return b;
  const novo = new Int32Array(b.v).fill(-1), fica: number[] = []; for (let i = 0; i < b.v; i++) if (!fora[c[i]]) novo[i] = fica.push(i) - 1;
  const junta = (s: Bytes, A: typeof Int16Array | typeof Int8Array | typeof Uint8Array, n: number) => { const a = new A(bytes(s)), r = new A(fica.length * n); fica.forEach((i, k) => { for (let q = 0; q < n; q++) r[k * n + q] = a[i * n + q]; }); return r; };
  const idx = new Uint16Array(bytes(b.idx)).filter((_, i, a) => novo[a[i - (i % 3)]] >= 0).map((i) => novo[i]);
  return { v: fica.length, pos: junta(b.pos, Int16Array, 3), nor: junta(b.nor, Int8Array, 3), ao: junta(b.ao, Uint8Array, 1), cls: junta(b.cls, Uint8Array, 1), peca: junta(b.peca, Uint8Array, 1), idx };
}
/** Malha feita no Sculta (scripts/modela_carros.mjs), aberta para o formato do jogo. `pele`: cores e peças opcionais desta pintura. */
export function malha(id: string, pele: Record<string, number> = {}): (Pick<Molde, 'pos' | 'cor' | 'pinta' | 'peca' | 'idx' | 'nor' | 'rm'> & { liga: Float32Array }) | null {
  const cru = M.modelos[id];
  if (!cru) return null;
  const b = semOpcionais(cru, pele), cores = M.classes.map((q) => (q.nome in pele ? linear(pele[q.nome]) : q.cor));
  const p = new Int16Array(bytes(b.pos)), n = new Int8Array(bytes(b.nor)), ao = new Uint8Array(bytes(b.ao)), c = new Uint8Array(bytes(b.cls)), N = b.v;
  const pos = Float32Array.from(p, (v) => v / 2000), nor = Float32Array.from(n, (v) => v / 127), cor = new Float32Array(N * 3), pinta = new Float32Array(N), liga = new Float32Array(N), rm = new Float32Array(N * 2);
  for (let i = 0; i < N; i++) {
    const q = M.classes[c[i]], luz = ACESA[q.nome], s = luz ?? 0.3 + 0.7 * (ao[i] / 255);
    for (let k = 0; k < 3; k++) cor[i * 3 + k] = cores[c[i]][k] * s;
    pinta[i] = q.nome === 'tinta' ? 1 : 0; liga[i] = q.nome === 'liga' ? 1 : 0; rm[i * 2] = q.r; rm[i * 2 + 1] = q.m;
  }
  return { pos, cor, pinta, liga, peca: new Uint8Array(bytes(b.peca)), idx: new Uint16Array(bytes(b.idx)), nor, rm };
}

class Obra {
  pos: number[] = []; cor: number[] = []; pinta: number[] = []; peca: number[] = []; idx: number[] = [];
  grade(p: number, n: number, m: number, fn: (u: number, v: number) => number[], cor: number[] | null, vira = false) {
    const b = this.pos.length / 3;
    for (let j = 0; j <= m; j++) for (let i = 0; i <= n; i++) {
      this.pos.push(...fn(i / n, j / m));
      this.cor.push(...(cor ?? [1, 1, 1]));
      this.pinta.push(cor ? 0 : 1);
      this.peca.push(p);
    }
    for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) {
      const a = b + j * (n + 1) + i, q = [a, a + 1, a + n + 2, a + n + 1];
      if (vira) this.idx.push(q[0], q[2], q[1], q[0], q[3], q[2]); else this.idx.push(q[0], q[1], q[2], q[0], q[2], q[3]);
    }
  }
  caixa(p: number, x: number, y: number, z: number, w: number, h: number, l: number, cor: number[] | null, n = 1) {
    const f = (a: number, b: number, c: number) => [x + a * w / 2, y + b * h / 2, z + c * l / 2], k = (t: number) => t * 2 - 1;
    this.grade(p, n, n, (u, v) => f(1, k(v), -k(u)), cor); this.grade(p, n, n, (u, v) => f(-1, k(v), k(u)), cor);
    this.grade(p, n, n, (u, v) => f(k(u), 1, -k(v)), cor); this.grade(p, n, n, (u, v) => f(k(u), -1, k(v)), cor);
    this.grade(p, n, n, (u, v) => f(k(u), k(v), 1), cor); this.grade(p, n, n, (u, v) => f(-k(u), k(v), -1), cor);
  }
  pronto(resto: Omit<Molde, 'pos' | 'cor' | 'pinta' | 'peca' | 'idx' | 'nor' | 'rm'>): Molde {
    return { nor: new Float32Array(this.pos.length), rm: new Float32Array((this.pos.length / 3) * 2).fill(0.35), pos: new Float32Array(this.pos), cor: new Float32Array(this.cor), pinta: new Float32Array(this.pinta), peca: new Uint8Array(this.peca), idx: new Uint16Array(this.idx), ...resto };
  }
}

function carro(f: Ficha): Molde {
  const q = PERFIS[f.forma], o = new Obra(), W = f.larg / 2, L = f.comp, H = f.alt, M = L / 2, grande = f.comp > 7;
  const sol = q.soleira * (grande ? H * 0.9 : 1), cinto = q.cinto * H, ra = f.roda * 1.24, ex = f.eixo;
  const zf = q.zf * L, zft = q.zft * L, zrt = q.zrt * L, zr = q.zr * L, topo = W * q.topo;
  // Altura do capô, da linha das janelas e do porta-malas ao longo do carro.
  const alto = (z: number) => (z > zf ? lerp(cinto, q.frente * H, ((z - zf) / Math.max(0.01, M - zf)) ** 1.6) : z < zr ? lerp(cinto, q.tras * H, ((zr - z) / Math.max(0.01, M + zr)) ** 1.3) : cinto);
  const largo = (z: number) => W * (1 - q.bico * 0.36 * Math.abs(z / M) ** 5 - (Math.abs(z) > M * 0.92 ? 0.05 : 0));
  const base = (z: number) => {
    let y = sol;
    for (const c of [ex, -ex]) { const d = Math.abs(z - c); if (d < ra) y = Math.max(y, f.roda * 0.9 + Math.sqrt(ra * ra - d * d)); }
    return Math.min(y, alto(z) - 0.05);
  };
  const lado = (z: number, v: number, s: number) => { const y = lerp(base(z), alto(z), v); return [s * largo(z) * (0.93 + 0.07 * Math.sin(Math.PI * clamp(0.15 + v * 0.75, 0, 1))), y, z]; };
  const faixas: [number, number, number, number][] = [ // de trás para a frente: início, fim, peça à esquerda, peça à direita
    [-M, -M + 0.09 * L, P.parachoqueT, P.parachoqueT], [-M + 0.09 * L, zr > -0.2 * L && !grande ? -0.16 * L : -0.14 * L, P.lateralE, P.lateralD],
    [-0.15 * L, 0.14 * L, P.portaE, P.portaD], [0.14 * L, M - 0.09 * L, P.paralamaE, P.paralamaD], [M - 0.09 * L, M, P.parachoqueF, P.parachoqueF],
  ];
  faixas[1][1] = -0.15 * L;
  for (const s of [1, -1]) for (const [a, b, pe, pd] of faixas) {
    const n = Math.max(2, Math.round((b - a) / (grande ? 0.5 : 0.17)));
    o.grade(s > 0 ? pe : pd, n, 4, (u, v) => lado(lerp(a, b, u), v, s), null, s > 0);
  }
  // Frente e traseira.
  const cara = (s: number, y0: number, y1: number, x0: number, x1: number, p: number, cor: number[] | null, nx = 4, ny = 2, sai = 0) => {
    const zc = s * M, hy = alto(zc), we = largo(zc);
    o.grade(p, nx, ny, (u, v) => { const x = lerp(x0, x1, u) * we; return [x * (0.94 + 0.06 * v), lerp(sol + (hy - sol) * y0, sol + (hy - sol) * y1, v), zc + s * (0.05 * (1 - (x / we) ** 2) + sai)]; }, cor, s < 0);
  };
  cara(1, 0, 0.52, -1, 1, P.parachoqueF, null, 8, 2);
  cara(1, 0.12, 0.4, -0.5, 0.5, P.parachoqueF, ESCURO, 4, 1, 0.02);
  cara(1, 0.52, 1, -0.55, 0.55, P.miolo, grande ? null : ESCURO, 5, 2);
  cara(1, 0.52, 1, 0.55, 1, P.farolE, FAROL, 2, 2); cara(1, 0.52, 1, -1, -0.55, P.farolD, FAROL, 2, 2);
  cara(-1, 0, 0.5, -1, 1, P.parachoqueT, null, 8, 2);
  cara(-1, 0.5, 1, -0.55, 0.55, P.miolo, null, 5, 2);
  cara(-1, 0.14, 0.34, -0.25, 0.25, P.parachoqueT, [0.85, 0.86, 0.88], 1, 1, 0.02);
  cara(-1, 0.55, 1, 0.55, 1, P.lanternaE, LANTERNA, 2, 2); cara(-1, 0.55, 1, -1, -0.55, P.lanternaD, LANTERNA, 2, 2);
  // Capô e porta-malas.
  const tampa = (a: number, b: number, p: number, n: number) => o.grade(p, 6, n, (u, v) => { const z = lerp(a, b, v), x = lerp(-1, 1, u); return [x * largo(z) * 0.995, alto(z) + 0.05 * (1 - x * x), z]; }, null, true);
  if (M - zf > 0.12) tampa(zf - 0.02, M, P.capo, grande ? 2 : 6);
  if (zr + M > 0.12) tampa(-M, zr + 0.02, P.malas, grande ? 4 : 5);
  // Cabine.
  if (f.forma !== 'buggy') {
    const we = (z: number) => largo(z) * 0.95, ys = H - 0.06;
    o.grade(P.parabrisa, 6, 3, (u, v) => { const x = lerp(-1, 1, u); return [x * lerp(we(zf), topo, v), lerp(cinto + 0.03, ys, v), lerp(zf, zft, v) + 0.05 * (1 - x * x)]; }, VIDRO);
    o.grade(P.vidroT, 6, 3, (u, v) => { const x = lerp(1, -1, u); return [x * lerp(we(zr), topo, v), lerp(cinto + 0.03, ys, v), lerp(zr, zrt, v) - 0.03 * (1 - x * x)]; }, VIDRO);
    for (const s of [1, -1]) {
      o.grade(s > 0 ? P.vidroE : P.vidroD, Math.max(4, Math.round((zf - zr) / (grande ? 1 : 0.4))), 2, (u, v) => { const z = lerp(lerp(zr, zf, u), lerp(zrt, zft, u), v); return [s * lerp(we(lerp(zr, zf, u)), topo, v), lerp(cinto, ys, v), z]; }, VIDRO, s > 0);
      // Colunas: dão leitura de carro mesmo de longe.
      const col = grande && f.forma === 'onibus' ? [0, 0.2, 0.4, 0.6, 0.8, 1] : f.forma === 'van' ? [0, 0.42, 0.74, 1] : [0, 0.5, 1];
      for (const c of col) o.grade(P.teto, 1, 2, (u, v) => { const k = clamp(c + (u - 0.5) * (0.13 / Math.max(0.5, zf - zr)) * 1.5, -0.01, 1.01), z = lerp(lerp(zr, zf, k), lerp(zrt, zft, k), v); return [s * (lerp(we(z), topo, v) + 0.012), lerp(cinto, ys, v), z]; }, null, s > 0);
    }
    o.grade(P.teto, 6, Math.max(3, Math.round((zft - zrt) / (grande ? 1.2 : 0.4))), (u, v) => { const x = lerp(-1, 1, u), b = 1 - x * x; return [x * topo * 1.03, ys + 0.06 * smooth(0, 0.7, b), lerp(zrt - 0.03, zft + 0.03, v)]; }, null, true);
  } else {
    for (const s of [1, -1]) for (const z of [zf, zr]) o.caixa(P.teto, s * W * 0.7, (cinto + H) / 2, z, 0.07, H - cinto, 0.07, CROMO);
    for (const s of [1, -1]) o.caixa(P.teto, s * W * 0.7, H, (zf + zr) / 2, 0.07, 0.07, zf - zr, CROMO);
    for (const z of [zf, zr]) o.caixa(P.teto, 0, H, z, W * 1.4, 0.07, 0.07, CROMO);
    o.caixa(P.miolo, W * 0.36, cinto + 0.12, -0.3, 0.5, 0.62, 0.16, ESCURO); o.caixa(P.miolo, -W * 0.36, cinto + 0.12, -0.3, 0.5, 0.62, 0.16, ESCURO);
  }
  // Fundo e miolo escuro: é o que aparece quando uma peça se solta.
  o.caixa(P.miolo, 0, sol + 0.03, 0, W * 1.7, 0.06, L * 0.94, ESCURO);
  const teto0 = Math.min(cinto, q.frente * H, q.tras * H) * 0.93;
  o.caixa(P.miolo, 0, (sol + teto0) / 2, 0, W * 1.36, teto0 - sol, L * 0.8, ESCURO);
  if (f.forma === 'caminhao') { o.caixa(P.malas, 0, (H + 1.05) / 2 + 0.05, -M + 0.36 * L, W * 2, H - 1.0, 0.72 * L, null, 4); }
  if (f.forma === 'tanque') {
    const r = W * 0.96, yc = 1.1 + r;
    o.grade(P.malas, 14, 6, (u, v) => [Math.cos(u * 6.2832) * r, yc + Math.sin(u * 6.2832) * r * 0.86, lerp(-M, 0.22 * L, v)], [0.86, 0.88, 0.9], true);
    for (const s of [1, -1]) o.grade(P.malas, 14, 1, (u, v) => [Math.cos(u * 6.2832) * r * v, yc + Math.sin(u * 6.2832) * r * 0.86 * v, s > 0 ? 0.22 * L : -M], [0.95, 0.55, 0.12]);
  }
  if (f.forma === 'picape') for (const s of [1, -1]) o.caixa(P.malas, s * W * 0.86, cinto + 0.1, (-M + zr) / 2, 0.1, 0.24, zr + M - 0.1, null);
  if (q.asa && f.comp > 4.3) { o.caixa(P.malas, 0, q.tras * H + 0.26, -M + 0.2, W * 1.8, 0.05, 0.32, null, 2); for (const s of [1, -1]) o.caixa(P.malas, s * W * 0.6, q.tras * H + 0.13, -M + 0.22, 0.06, 0.24, 0.16, ESCURO); }
  // Faixa central nos carros do jogador, para dar cara de brinquedo de corrida.
  if (!f.id.startsWith('t_') && f.classe !== 'manobra' && M - zf > 0.5) o.grade(P.capo, 2, 5, (u, v) => { const z = lerp(zf, M - 0.03, v), x = lerp(-0.16, 0.16, u); return [x * W, alto(z) + 0.062, z]; }, [0.96, 0.96, 0.93], true);

  const rodas: [number, number, number][] = [[W * 0.86, f.roda, ex], [-W * 0.86, f.roda, ex], [W * 0.86, f.roda, -ex], [-W * 0.86, f.roda, -ex]];
  return o.pronto({
    w: W, l: M, alt: H, soleira: sol, cinto, rodas,
    dobra: {
      [P.capo]: { x: 0, y: cinto, z: zf, eixo: 'x', ang: -0.85 }, [P.malas]: { x: 0, y: cinto, z: zr, eixo: 'x', ang: 0.8 },
      [P.portaE]: { x: W, y: 0, z: 0.14 * L, eixo: 'y', ang: -0.9 }, [P.portaD]: { x: -W, y: 0, z: 0.14 * L, eixo: 'y', ang: 0.9 },
      [P.parachoqueF]: { x: W * 0.9, y: sol + 0.2, z: M - 0.1, eixo: 'z', ang: 0.2 }, [P.parachoqueT]: { x: -W * 0.9, y: sol + 0.2, z: -M + 0.1, eixo: 'z', ang: -0.2 },
      [P.paralamaE]: { x: W, y: 0, z: 0.14 * L, eixo: 'y', ang: 0.22 }, [P.paralamaD]: { x: -W, y: 0, z: 0.14 * L, eixo: 'y', ang: -0.22 },
      [P.lateralE]: { x: W, y: 0, z: -0.15 * L, eixo: 'y', ang: -0.2 }, [P.lateralD]: { x: -W, y: 0, z: -0.15 * L, eixo: 'y', ang: 0.2 },
    },
  });
}

function moto(f: Ficha): Molde {
  const o = new Obra(), r = f.roda, e = f.eixo;
  o.caixa(P.miolo, 0, 0.52, 0.02, 0.24, 0.3, 0.75, ESCURO, 2);
  o.caixa(P.capo, 0, 0.82, 0.2, 0.3, 0.22, 0.5, null, 3);
  o.caixa(P.malas, 0, 0.84, -0.42, 0.24, 0.1, 0.62, ESCURO, 3);
  o.caixa(P.lateralE, 0.12, 0.8, -0.62, 0.08, 0.16, 0.42, null, 2); o.caixa(P.lateralD, -0.12, 0.8, -0.62, 0.08, 0.16, 0.42, null, 2);
  o.caixa(P.paralamaE, 0.09, 0.55, e - 0.08, 0.05, 0.7, 0.07, CROMO, 2); o.caixa(P.paralamaD, -0.09, 0.55, e - 0.08, 0.05, 0.7, 0.07, CROMO, 2);
  o.caixa(P.parachoqueF, 0, 0.72, e + 0.02, 0.2, 0.06, 0.5, null, 2);
  o.caixa(P.farolE, 0, 0.98, e - 0.02, 0.2, 0.17, 0.12, FAROL); o.caixa(P.lanternaE, 0, 0.86, -0.86, 0.16, 0.08, 0.06, LANTERNA);
  o.caixa(P.parachoqueT, -0.17, 0.4, -0.5, 0.11, 0.11, 0.7, CROMO, 2);
  o.caixa(P.teto, 0, 1.08, e - 0.18, 0.72, 0.05, 0.06, ESCURO);
  // Piloto: um boneco de teste, bem amarelo.
  const A = [0.95, 0.76, 0.12];
  o.caixa(P.miolo, 0, 1.17, -0.12, 0.42, 0.56, 0.3, A, 2); o.caixa(P.miolo, 0, 1.6, 0.0, 0.27, 0.29, 0.3, [0.16, 0.17, 0.2], 2); o.caixa(P.miolo, 0, 1.6, 0.14, 0.23, 0.12, 0.06, VIDRO);
  for (const s of [1, -1]) { o.caixa(P.miolo, s * 0.29, 1.2, 0.18, 0.1, 0.11, 0.56, A); o.caixa(P.miolo, s * 0.2, 0.8, 0.02, 0.14, 0.14, 0.46, [0.15, 0.17, 0.24]); o.caixa(P.miolo, s * 0.2, 0.52, -0.12, 0.12, 0.46, 0.14, [0.15, 0.17, 0.24]); }
  return o.pronto({ w: f.larg / 2, l: f.comp / 2, alt: f.alt, soleira: 0.3, cinto: 0.8, rodas: [[0, r, e], [0, r, -e]], dobra: { [P.capo]: { x: 0, y: 0.8, z: 0, eixo: 'x', ang: -0.4 } } });
}
