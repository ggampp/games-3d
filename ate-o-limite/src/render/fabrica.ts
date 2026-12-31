import * as THREE from 'three';
import { clamp, hash, smooth } from '../core/util.ts';
import { ALT_CALCADA, BEIRA, CEL, FAVELA, FUME, SOBRADO, VIDRO, type Calcada, type Cidade, type Modelo, type Muro, type Predio, type Rampa, type Servico, type Via } from '../city/cidade.ts';
import { abreMalha, Blocos, type Malha, type MalhaCrua, type Pronto } from './blocos.ts';
import { MOLDES } from '../city/edificios.ts';
import { ASFALTO as T_ASFALTO, CONCRETO, CONTEINER, daFachada, LAJE, LOJA, ONDA, PEDRA, TELHA, TERRENO } from './camadas.ts';

/** Lado de um quarteirão de desenho, em metros. */
export const BL = 384;
export const chaveBloco = (x: number, z: number) => `${Math.floor(x / BL)},${Math.floor(z / BL)}`;
const C = (h: number) => new THREE.Color(h);
const ASFALTO = C(0x6a6a6b), ASFALTO_PONTE = C(0x747476), CALCADA = C(0xdccbb0), FAIXA = C(0xf3efe2), AMARELA = C(0xf0b93a), RAMPINHA = C(0xc9bfa9), MEIOFIO = C(0xb9b4a8), BRANCO = C(0xffffff), LAMA = C(0x8d8156);
/** Cores de parede por tipo de fachada, na ordem de `estilo`: bege, creme e pastilha nos prédios; só os sobrados são coloridos. */
const PALETAS = [
  [0xf5efe0, 0xe9dcc3, 0xf0e4d2, 0xd9cdb8, 0xe3c9ac, 0xd3d9d5], [0xffffff, 0xe6e2d8, 0xd3dade], [0xf2cf7a, 0xe8a07c, 0xe9b9ae, 0x9fc4cf, 0xb9cf9f, 0xf4ead2, 0xd98a6a, 0xf0dfb8, 0xf7f1e2], [0xf1e8d6, 0xe2d3bb, 0xd8dcd2],
  [0xefe3c9, 0xdcc6a0, 0xc6d0ca, 0xd6bd9a, 0xc4a884, 0xf4ece0, 0xa9c0ba, 0xe2bfa4, 0xb4c4d0, 0xf0e8d8], [0xf0e8d8, 0xdfd3bd, 0xd2cbbd, 0xe6d6b8, 0xf6f0e4], [0xfff6e4, 0xf3e2c0, 0xf2d8bc, 0xe2d8c8, 0xf6e6c6, 0xdfe2d6],
  [0xf6ecda, 0xf0c8a4, 0xa8d0cc, 0xf2cf74, 0xe4aaa8, 0xd6dccc], [0xfaf0dc, 0xf0d6a4, 0xe4cab0, 0xd0dcc8, 0xf4dccc, 0xece6da, 0xc4d6da], [0xffffff, 0xf0ece2, 0xdfe4e6],
];
const corDe = (p: Predio) => { const l = PALETAS[p.estilo]; return l[p.cor % l.length]; };
/** Avenidas de frente para o mar: calçadão de ondas. */
const ORLA = /Jornalista Alberto|Almirante Tamandaré|Sylvio Picanço|Florestan Fernandes|Praia d[eo]|Avenida Atlântica|Quintino Bocaiúva|Avenida Rio Branco|Beira-Mar/;

type Aqui = { vias: Via[]; nos: string[]; /** Números em cid.predios. */ predios: number[]; rampas: Rampa[]; marcos: Cidade['marcos']; servicos: Servico[]; modelos: Modelo[]; fios: number[][]; muros: Muro[]; piscinas: Cidade['piscinas'] };
export interface Pecas { solo: Pronto | null; pred: Pronto | null; luz: Pronto | null }
/** Recebe o que cai fora do quarteirão pedido e joga fora. */
class Nada extends Blocos { override quad() { /* fora */ } override tri() { /* fora */ } }

/** Fabrica a geometria da cidade, um quarteirão por vez. Só contas: roda também fora da página (fabrica.worker.ts). */
export class Fabrica {
  private cid: Cidade;
  private indice = new Map<string, Aqui>();
  private aqui!: Aqui; private celas: [number, number, number, number] = [0, 0, 0, 0];
  private malhas = new Map<string, Malha>(); private crus: Record<string, MalhaCrua>;
  constructor(cid: Cidade, crus: Record<string, MalhaCrua>) {
    this.cid = cid; this.crus = crus;
    const em = (x: number, z: number) => { const k = chaveBloco(x, z); let a = this.indice.get(k); if (!a) this.indice.set(k, (a = { vias: [], nos: [], predios: [], rampas: [], marcos: [], servicos: [], modelos: [], fios: [], muros: [], piscinas: [] })); return a; };
    for (const v of cid.vias) { const tem = new Set<Aqui>(), f = v.meia + 26; for (let i = 0; i < v.px.length; i++) for (const a of [-f, f]) for (const b of [-f, f]) { const q = em(v.px[i] + a, v.pz[i] + b); if (!tem.has(q)) { tem.add(q); q.vias.push(v); } } }
    for (const id in cid.ligacoes) if (cid.ligacoes[id].length) em(cid.nos[id].x, cid.nos[id].z).nos.push(id);
    for (let i = 0; i < cid.predios.length; i++) em(cid.predios.x(i), cid.predios.z(i)).predios.push(i);
    for (const p of cid.rampas) em(p.x, p.z).rampas.push(p);
    for (const p of cid.marcos) em(p.x, p.z).marcos.push(p);
    for (const p of cid.servicos) em(p.x, p.z).servicos.push(p);
    for (const p of cid.modelos) em(p.x, p.z).modelos.push(p);
    for (const p of cid.fios) em(p[0], p[2]).fios.push(p);
    for (const p of cid.muros) em((p.ax + p.bx) / 2, (p.az + p.bz) / 2).muros.push(p); for (const p of cid.piscinas) em(p[0], p[2]).piscinas.push(p);
    // As ruas de cada quarteirão seguem a ordem do mapa, para as pistas sobrepostas ficarem sempre iguais.
    for (const a of this.indice.values()) a.vias.sort((p, q) => p.i - q.i);
  }

  /** Todos os quarteirões do mapa. */
  chaves() { const c = this.cid, r: string[] = []; for (let j = Math.floor(c.tz0 / BL); j * BL < c.tz0 + c.tnz * CEL; j++) for (let i = Math.floor(c.tx0 / BL); i * BL < c.tx0 + c.tnx * CEL; i++) r.push(`${i},${j}`); return r; }

  pecas(k: string): Pecas {
    const c = this.cid, [bi, bj] = k.split(',').map(Number), cel = (b: number, t0: number, n: number) => clamp(Math.ceil((b * BL - t0) / CEL), 0, n);
    this.aqui = this.indice.get(k) ?? { vias: [], nos: [], predios: [], rampas: [], marcos: [], servicos: [], modelos: [], fios: [], muros: [], piscinas: [] };
    this.celas = [cel(bi, c.tx0, c.tnx), cel(bi + 1, c.tx0, c.tnx), cel(bj, c.tz0, c.tnz), cel(bj + 1, c.tz0, c.tnz)];
    const solo = new Map<string, Blocos>(), pred = new Map<string, Blocos>(), luz = new Map<string, Blocos>(), nada = new Nada();
    const em = (m: Map<string, Blocos>, x: number, z: number) => { if (chaveBloco(x, z) !== k) return nada; let b = m.get(k); if (!b) m.set(k, (b = new Blocos())); return b; };
    this.terreno(solo, em); this.ruas(solo, luz, em); this.predios(solo, pred, em); this.rampas(solo, luz, em); this.marcos(solo, em); this.modelos(solo, pred, em); this.lotes(em(solo, (bi + 0.5) * BL, (bj + 0.5) * BL)); this.fiacao(em(solo, (bi + 0.5) * BL, (bj + 0.5) * BL));
    const d = (m: Map<string, Blocos>) => { const b = m.get(k); return b && !b.vazio ? b.dados() : null; };
    return { solo: d(solo), pred: d(pred), luz: d(luz) };
  }

  private terreno(solo: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    const A = this.cid.alturas, areia = C(0xf3dfae), grama = C(0x8cc063), mata = C(0x457f4b), pedra = C(0xa39a8d), piso = C(0x8b887e), quintal = C(0x7fa257), fundo = C(0x2d8f9c), K = [new THREE.Color(), new THREE.Color(), new THREE.Color()];
    const [i0, i1, j0, j1] = this.celas;
    for (let j = j0; j < j1; j++) for (let i = i0; i < i1; i++) {
      const k = j * (this.cid.tnx + 1) + i, h = [A[k], A[k + 1], A[k + this.cid.tnx + 1], A[k + this.cid.tnx + 2]];
      if (Math.max(...h) < -7.5 || this.cid.buracos.has(j * this.cid.tnx + i)) continue;
      const x = this.cid.tx0 + i * CEL, z = this.cid.tz0 + j * CEL, b = em(solo, x, z), a = [x, h[0], z], c = [x + CEL, h[1], z], d = [x, h[2], z + CEL], e = [x + CEL, h[3], z + CEL];
      const m = (h[0] + h[1] + h[2] + h[3]) / 4, inc = (Math.max(...h) - Math.min(...h)) / CEL, denso = this.cid.denso(x + 6, z + 6), urb = !this.cid.ehVerde(i, j) && m < 34 && (denso || this.cid.bairro(x, z) !== 'casa') && !this.cid.ehTrevo(x + 6, z + 6);
      b.camada = TERRENO;
      // Cor por vértice: a areia se funde com a grama em vez de fazer dentes.
      const w = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], copa = this.cid.areia(x + 6, z + 6), praia = copa ? 1 : this.praia(i, j), lagoa = !copa && this.naLagoa(i, j), D = (X: number, Z: number) => (denso || !urb ? (Number(this.cid.denso(X - 6, Z - 6)) + Number(this.cid.denso(X + 6, Z - 6)) + Number(this.cid.denso(X - 6, Z + 6)) + Number(this.cid.denso(X + 6, Z + 6))) / 4 : 1);
      const t = (q: number, n: number, y: number) => {
        // Margem de lagoa é mato e lama, não areia.
        const sa = lagoa ? (1 - smooth(0.2, 1.3, y)) * 0.55 : Math.max(1 - smooth(2.7, 3.45, y), praia * (1 - (copa ? smooth(this.cid.orlaIcarai(x, z) ? 15 : 8, this.cid.orlaIcarai(x, z) ? 18 : 10, y) : smooth(4.4, 5.4, y)))), ma = urb ? 0 : smooth(13, 20, y), pe = inc > 0.95 ? smooth(0.95, 1.5, inc) : 0;
        w[n * 4] = sa * (1 - pe); w[n * 4 + 1] = ma * (1 - sa) * (1 - pe); w[n * 4 + 2] = pe; const X = x + (n === 2 || (n === 0 && q) ? CEL : 0), Z = z + (n === 1 || (n === 2 && q) ? CEL : 0), qu = urb ? smooth(0.5, 0.75, 0.5 + 0.3 * Math.sin(X * 0.051 + Math.sin(Z * 0.033)) + 0.3 * Math.cos(Z * 0.061 - X * 0.021)) * 0.8 : 0;
        const cheio = urb ? (denso ? D(X, Z) : 1) : 0;
        w[n * 4 + 3] = urb ? (1 - sa) * (1 - ma) * (1 - pe) * (1 - qu) * cheio : 0;
        const cor = K[n].copy(urb ? piso : grama).lerp(quintal, qu); if (cheio < 1 && urb) cor.lerp(grama, 1 - cheio); if (lagoa) cor.lerp(mata, 0.45 * (1 - smooth(1.5, 4.2, y))); cor.lerp(lagoa ? LAMA : areia, sa);
        if (ma > 0) cor.lerp(mata, ma * (0.6 + hash(i, j, 5) * 0.4));
        // No mar a areia segue debaixo d'água: na beira, a água rasa deixa vê-la.
        if (lagoa && y < 0.2) cor.lerp(fundo, clamp(0.4 - y * 0.3, 0, 1));
        if (inc > 0.95) cor.lerp(pedra, smooth(0.95, 1.5, inc));
        return cor.multiplyScalar(0.95 + hash(i * 2 + q, j, 9) * 0.08);
      };
      b.tri(a, d, c, t(0, 0, h[0]), t(0, 1, h[2]), t(0, 2, h[1]), w); b.tri(c, d, e, t(1, 0, h[1]), t(1, 1, h[2]), t(1, 2, h[3]), w);
      b.camada = 0;
    }
  }
  /** Água de lagoa a menos de 60 m, e nada de mar? */
  private naLagoa(i: number, j: number) {
    const c = this.cid, W = c.aguas(); let l = false; for (let b = -5; b <= 5; b++) for (let a = -5; a <= 5; a++) { const x = i + a, z = j + b; if (x < 0 || z < 0 || x >= c.tnx || z >= c.tnz) continue; const q = W[z * c.tnx + x]; if (q === 1) return false; if (q === 2) l = true; } return l;
  }
  /** 1 junto ao mar, 0 a mais de 75 m: é onde o chão plano vira areia. */
  private praia(i: number, j: number) {
    const A = this.cid.alturas; let m = 99;
    for (let b = -6; b <= 6; b++) for (let a = -6; a <= 6; a++) { const x = i + a, z = j + b; if (x < 0 || z < 0 || x > this.cid.tnx || z > this.cid.tnz) continue; if (A[z * (this.cid.tnx + 1) + x] < 0 && this.cid.queAgua(this.cid.tx0 + x * CEL + 1, this.cid.tz0 + z * CEL + 1) !== 2) m = Math.min(m, Math.hypot(a, b)); }
    return 1 - smooth(4.4, 6, m);
  }

  private fita(v: Via, em: (x: number, z: number) => Blocos, l0: number, l1: number, dy: number, cor: THREE.Color, s0 = 0, s1 = v.len, passo = 8, cam = 0) {
    const n = Math.max(1, Math.round((s1 - s0) / passo));
    let p = this.cid.ponto(v, s0, l0), q = this.cid.ponto(v, s0, l1);
    for (let i = 1; i <= n; i++) {
      const s = s0 + ((s1 - s0) * i) / n, p2 = this.cid.ponto(v, s, l0), q2 = this.cid.ponto(v, s, l1);
      const b = em(p.x, p.z), a = s0 + ((s1 - s0) * (i - 1)) / n; b.camada = cam;
      b.quad([q.x, q.y + dy, q.z], [q2.x, q2.y + dy, q2.z], [p2.x, p2.y + dy, p2.z], [p.x, p.y + dy, p.z], cor, cam ? [a, l1, s, l1, s, l0, a, l0] : undefined); b.camada = 0;
      p = p2; q = q2;
    }
  }

  /** Perto das esquinas a calçada vem em pedaços de 2 m, para a conta ficar rente à outra rua. No desenho, os iguais se juntam até 8 m. */
  private emenda(l: Calcada[]) {
    const r: Calcada[] = []; for (const c of l) { const u = r[r.length - 1]; if (u && u.lado === c.lado && u.larg === c.larg && u.quina === c.quina && Math.abs(u.e - c.s) < 0.01 && c.e - u.s < 8.5) u.e = c.e; else r.push({ ...c }); } return r;
  }

  private ruas(solo: Map<string, Blocos>, luz: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    const cid = this.cid, S = (x: number, z: number) => em(solo, x, z), concreto = C(0xb3b0a8), escuro = C(0x8d8b86);
    for (const v of this.aqui.vias) {
      const m = v.meia, dy = v.tipo === 'local' ? 0.012 + (v.i % 4) * 0.004 : 0.03 + (v.i % 7) * 0.012, ponte = v.tipo === 'ponte' || v.tipo === 'servico' || !!v.alto;
      this.fita(v, S, -m, m, dy, ponte ? ASFALTO_PONTE : ASFALTO, 0, v.len, 8, T_ASFALTO);
      const ra = cid.raioNo[v.a] + 1, rb = v.len - cid.raioNo[v.b] - 1;
      this.saias(v, S);
      for (const c of this.emenda(cid.calcadas(v))) {
        this.fita(v, S, c.lado > 0 ? m : -m - c.larg, c.lado > 0 ? m + c.larg : -m, c.quina ? -0.02 : ALT_CALCADA, CALCADA, c.s, c.e, 8, ORLA.test(v.nome) ? ONDA : PEDRA);
        // Meio-fio: fecha o degrau entre a pista e a calçada.
        if (!c.quina) for (let s = c.s, n = Math.max(1, Math.round((c.e - c.s) / 8)), k = 0; k < n; k++) { const e = s + (c.e - c.s) / n, p = cid.ponto(v, s, c.lado * (m - 0.02)), q = cid.ponto(v, e, c.lado * (m - 0.02)); S(p.x, p.z).quad([p.x, p.y - 0.08, p.z], [q.x, q.y - 0.08, q.z], [q.x, q.y + ALT_CALCADA + 0.005, q.z], [p.x, p.y + ALT_CALCADA + 0.005, p.z], MEIOFIO); s = e; }
        // Borda de fora: desce até o terreno, sem deixar uma vala entre a calçada e o prédio.
        if (c.quina) continue;
        const l = c.lado * (m + c.larg), p = cid.ponto(v, c.s, l), q = cid.ponto(v, c.e, l), fora = c.larg < 4 ? 0.05 : BEIRA, P = cid.ponto(v, c.s, l + c.lado * fora), R = cid.ponto(v, c.e, l + c.lado * fora), a = cid.terreno(P.x, P.z), e = cid.terreno(R.x, R.z); if (Math.max(p.y - a, q.y - e) < 0.05) continue;
        const Q = [[p.x, p.y + ALT_CALCADA, p.z], [q.x, q.y + ALT_CALCADA, q.z], [R.x, Math.min(q.y, e) - 0.1, R.z], [P.x, Math.min(p.y, a) - 0.1, P.z]], b = S(p.x, p.z), uv = [c.s, l, c.e, l, c.e, l + c.lado * fora, c.s, l + c.lado * fora]; b.camada = PEDRA;
        if (c.lado > 0) b.quad(Q[0], Q[1], Q[2], Q[3], RAMPINHA, uv); else b.quad(Q[1], Q[0], Q[3], Q[2], RAMPINHA, [uv[2], uv[3], uv[0], uv[1], uv[6], uv[7], uv[4], uv[5]]);
        b.camada = 0;
      }
      if (v.tipo === 'local') { if (v.alto) this.obraPonte(v, S, concreto, escuro); continue; } // sem faixa pintada
      // Pintura no chão
      for (const l of [-1, 1]) this.fita(v, S, l * (m - 0.5) - 0.09, l * (m - 0.5) + 0.09, dy + 0.02, FAIXA, ra, rb, 16);
      if (v.faixas > 1 && !v.mao) for (const l of [-0.28, 0.28]) this.fita(v, S, l - 0.09, l + 0.09, dy + 0.02, AMARELA, ra, rb, 16);
      for (let s = ra + 2; s < rb - 3; s += v.faixas > 1 ? 11 : 8) {
        if (v.mao) { for (let f = 1; f < v.faixas; f++) { const o = ((f / v.faixas) * 2 - 1) * (m - 0.8); this.fita(v, S, o - 0.09, o + 0.09, dy + 0.02, FAIXA, s, s + 4.2, 5); } continue; }
        if (v.faixas === 1) { this.fita(v, S, -0.1, 0.1, dy + 0.02, AMARELA, s, s + 3.6, 4); continue; }
        for (let f = 1; f < v.faixas; f++) for (const l of [-1, 1]) { const o = l * (f * (m - 0.8)) / v.faixas; this.fita(v, S, o - 0.09, o + 0.09, dy + 0.02, FAIXA, s, s + 4.2, 5); }
      }
      if (rb - ra > 30 && !ponte && v.tipo !== 'tunel') for (const e of [ra + 1, rb - 4]) if (cid.praca(e === ra + 1 ? v.a : v.b) && v.tipo !== 'rodovia' && v.tipo !== 'alca') for (let o = -m + 1.4; o < m - 1; o += 1.5) this.fita(v, S, o, o + 0.75, dy + 0.02, FAIXA, e, e + 3, 4);
      if (v.tipo === 'serra') for (let s = ra; s < rb; s += 22) { const p = cid.ponto(v, s, m + 0.9); S(p.x, p.z).caixa(p.x, p.y, p.z, 0.18, 0.9, 0.18, 0xe8e4da); }
      if (ponte) this.obraPonte(v, S, concreto, escuro);
      if (v.tipo === 'tunel') this.obraTunel(v, S, (x, z) => em(luz, x, z));
    }
    // Miolo dos cruzamentos
    for (const id of this.aqui.nos) {
      const l = cid.ligacoes[id]; if (!l.length || !cid.praca(id)) continue;
      const v = cid.vias[l[0].via], p = cid.ponto(v, v.a === id ? 0 : v.len), r = cid.raioNo[id] * (l.length > 1 ? 1.04 : 1), b = S(p.x, p.z), n = 18; b.camada = T_ASFALTO;
      for (let i = 0; i < n; i++) { const a = (i / n) * 6.2832, c = ((i + 1) / n) * 6.2832; b.tri([p.x, p.y + 0.085, p.z], [p.x + Math.sin(a) * r, p.y + 0.085, p.z + Math.cos(a) * r], [p.x + Math.sin(c) * r, p.y + 0.085, p.z + Math.cos(c) * r], ASFALTO); }
      b.camada = 0;
    }
  }

  /** Muros de frente com portão, e as piscinas. */
  private lotes(b: Blocos) {
    for (const m of this.aqui.muros) {
      const l = Math.hypot(m.bx - m.ax, m.bz - m.az), yaw = Math.atan2(m.bx - m.ax, m.bz - m.az), P = (t: number) => [m.ax + (m.bx - m.ax) * t, m.az + (m.bz - m.az) * t], v = m.vao < 0 ? 0 : Math.min(0.42, 3.1 / l), peca = (a: number, e: number, h: number, w: number, cor: number) => { if (e - a < 0.02) return; const [x0, z0] = P(a), [x1, z1] = P(e), nx = Math.cos(yaw) * w / 2, nz = -Math.sin(yaw) * w / 2, y = m.y, Y = m.y + h, c = C(cor), pe = c.clone().multiplyScalar(0.78);
        // Frente, fundo e topo: a base e as juntas ninguém vê.
        b.quad([x1 + nx, y, z1 + nz], [x0 + nx, y, z0 + nz], [x0 + nx, Y, z0 + nz], [x1 + nx, Y, z1 + nz], pe, undefined, c); b.quad([x0 - nx, y, z0 - nz], [x1 - nx, y, z1 - nz], [x1 - nx, Y, z1 - nz], [x0 - nx, Y, z0 - nz], pe, undefined, c); b.quad([x0 - nx, Y, z0 - nz], [x1 - nx, Y, z1 - nz], [x1 + nx, Y, z1 + nz], [x0 + nx, Y, z0 + nz], c); };
      if (!v) { peca(0, 1, m.h, 0.18, m.cor); continue; }
      peca(0, m.vao, m.h, 0.18, m.cor); peca(m.vao + v, 1, m.h, 0.18, m.cor); peca(m.vao, m.vao + v, m.h * 0.94, 0.08, [0x4a5a52, 0x6e4a34, 0x2f3438, 0xd9d6cc][Math.floor(m.vao * 97) % 4]);
    }
    for (const [x, y, z, yaw] of this.aqui.piscinas) { b.caixa(x, y - 0.4, z, 3.6, 0.55, 5.6, 0xe9e2d2, yaw); b.caixa(x, y - 0.3, z, 2.8, 0.47, 4.8, 0x35b6d6, yaw); }
  }

  /** Três fios com barriga entre um poste e outro. */
  private fiacao(b: Blocos) {
    const N = 4, cor = C(0x24282c);
    for (const [ax, ay, az, bx, by, bz] of this.aqui.fios) {
      const l = Math.hypot(bx - ax, bz - az), nx = (bz - az) / l, nz = -(bx - ax) / l;
      for (const [o, h, q] of [[-0.45, 0, 0.7], [0.45, 0, 0.8], [0, -0.75, 1.05]]) { const P = (t: number, d: number) => [ax + (bx - ax) * t + nx * o, ay + (by - ay) * t + h - 4 * q * t * (1 - t) + d, az + (bz - az) * t + nz * o]; for (let i = 0; i < N; i++) b.quad(P(i / N, 0), P((i + 1) / N, 0), P((i + 1) / N, 0.05), P(i / N, 0.05), cor); }
    }
  }

  /** Laterais das ruas: do meio-fio até o terreno, onde a rua fica mais alta que ele. */
  private saias(v: Via, S: (x: number, z: number) => Blocos) {
    if (v.alto) return;
    const m = v.meia + 0.02, cor = C(0x9d9990), pe = C(0x6f6f74);
    for (const l of [-1, 1]) for (let s = 0; s < v.len - 0.1; s += 8) {
      const e = Math.min(v.len, s + 8), p = this.cid.ponto(v, s, l * m), q = this.cid.ponto(v, e, l * m), tem = v.tipo === 'local' && this.cid.largCalcada(v.i, s + 0.5, l) > 0 && this.cid.largCalcada(v.i, (s + e) / 2, l) > 0 && this.cid.largCalcada(v.i, e - 0.5, l) > 0, a = Math.min(p.y, this.cid.terreno(p.x, p.z)) - 0.5, c = Math.min(q.y, this.cid.terreno(q.x, q.z)) - 0.5;
      if (tem) continue; // a calçada já fecha esse lado
      const b = S(p.x, p.z); b.camada = CONCRETO; const Q = [[p.x, p.y + 0.02, p.z], [q.x, q.y + 0.02, q.z], [q.x, c, q.z], [p.x, a, p.z]] as [number[], number[], number[], number[]];
      if (l > 0) b.quad(Q[0], Q[1], Q[2], Q[3], cor, undefined, pe); else b.quad(Q[1], Q[0], Q[3], Q[2], cor, undefined, pe); b.camada = 0;
    }
  }

  private obraPonte(v: Via, S: (x: number, z: number) => Blocos, concreto: THREE.Color, escuro: THREE.Color) {
    const m = v.meia + 0.55, f = (s: number, l: number, dy: number) => { const p = this.cid.ponto(v, s, l); return [p.x, p.y + dy, p.z]; }, alta = v.tipo === 'ponte', e = alta ? 2.4 : 1;
    for (let s = 0; s < v.len - 0.1; s += 8) {
      const t = Math.min(v.len, s + 8), b = S(f(s, 0, 0)[0], f(s, 0, 0)[2]); b.camada = CONCRETO;
      b.quad(f(s, m, 0.05), f(t, m, 0.05), f(t, m, -e), f(s, m, -e), concreto); b.quad(f(t, -m, 0.05), f(s, -m, 0.05), f(s, -m, -e), f(t, -m, -e), concreto);
      b.quad(f(s, m, -e), f(t, m, -e), f(t, -m, -e), f(s, -m, -e), escuro); b.camada = 0;
    }
    if (v.alto) { for (const p of this.cid.pilares) if (p.via === v.i) { const b = S(p.x, p.z); b.camada = CONCRETO; b.caixa(p.x, p.y0, p.z, 1.9, p.y1 - p.y0, 1.9, 0xc4c0b6, p.yaw); b.caixa(p.x, p.y1 - 0.1, p.z, v.meia * 1.7, 1.1, 2.4, 0xb3afa5, p.yaw); b.camada = 0; } return; }
    for (let s = 24; s < v.len - 10; s += alta ? 58 : 40) {
      const p = this.cid.ponto(v, s), yaw = Math.atan2(p.dx, p.dz), b = S(p.x, p.z), chao = Math.max(-6, this.cid.terreno(p.x, p.z) - 1);
      if (p.y - chao < 6) continue;
      b.camada = CONCRETO;
      if (alta) for (const l of [-9, 9]) { const q = this.cid.ponto(v, s, l); b.caixa(q.x, chao, q.z, 3.2, p.y - e - chao, 4.5, 0xc4c0b6, yaw); }
      b.caixa(p.x, p.y - e - 1.8, p.z, alta ? 27 : 7, 1.8, alta ? 5.5 : 3, 0xb3afa5, yaw);
      if (!alta) b.caixa(p.x, chao, p.z, 2.4, p.y - e - chao, 2.4, 0xc4c0b6, yaw);
      b.camada = 0;
    }
  }

  private obraTunel(v: Via, S: (x: number, z: number) => Blocos, L: (x: number, z: number) => Blocos) {
    const a = this.cid.boca(v, v.a), b = v.len - this.cid.boca(v, v.b), m = v.meia + 0.5, H = 6.6;
    const f = (s: number, l: number, dy: number) => { const p = this.cid.ponto(v, s, l); return [p.x, p.y + dy, p.z]; }, par = C(0x9aa4a8), azul = C(0x3f7f93), teto = C(0x6d7478);
    for (let s = a; s < b - 0.1; s += 8) {
      const t = Math.min(b, s + 8), q = S(f(s, 0, 0)[0], f(s, 0, 0)[2]);
      q.quad(f(t, m, 0), f(s, m, 0), f(s, m, 1.5), f(t, m, 1.5), azul); q.quad(f(s, -m, 0), f(t, -m, 0), f(t, -m, 1.5), f(s, -m, 1.5), azul);
      q.quad(f(t, m, 1.5), f(s, m, 1.5), f(s, m, H - 1), f(t, m, H - 1), par); q.quad(f(s, -m, 1.5), f(t, -m, 1.5), f(t, -m, H - 1), f(s, -m, H - 1), par);
      q.quad(f(t, m, H - 1), f(s, m, H - 1), f(s, m - 2, H), f(t, m - 2, H), par); q.quad(f(s, -m, H - 1), f(t, -m, H - 1), f(t, -m + 2, H), f(s, -m + 2, H), par);
      q.quad(f(t, m - 2, H), f(s, m - 2, H), f(s, -m + 2, H), f(t, -m + 2, H), teto);
      const l = L(f(s, 0, 0)[0], f(s, 0, 0)[2]);
      for (const o of [-3.4, 3.4]) l.quad(f(t - 3, o + 0.3, H - 0.05), f(s, o + 0.3, H - 0.05), f(s, o - 0.3, H - 0.05), f(t - 3, o - 0.3, H - 0.05), C(0xffe2a0));
    }
    // Fachada das bocas
    for (const [s, d] of [[a, -1], [b, 1]] as const) {
      const p = this.cid.ponto(v, s), yaw = Math.atan2(p.dx, p.dz), q = S(p.x, p.z); q.camada = CONCRETO;
      for (const l of [-1, 1]) { const c = this.cid.ponto(v, s + d * 0.4, l * (m + 8)); q.caixa(c.x, p.y - 3, c.z, 16, 13.5, 1.6, 0xd8cfbd, yaw); }
      q.caixa(p.x + p.dx * d * 0.4, p.y + H - 0.1, p.z + p.dz * d * 0.4, m * 2 + 1, 4, 1.6, 0xd8cfbd, yaw); q.camada = 0;
      q.caixa(p.x + p.dx * d * 0.7, p.y + H + 0.9, p.z + p.dz * d * 0.7, m * 1.3, 1.5, 1.6, 0x2c7a4b, yaw);
    }
  }

  private predios(solo: Map<string, Blocos>, pred: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    for (const i of this.aqui.predios) {
      const p = this.cid.predios.de(i);
      if (p.forma) { this.contorno(p, em(pred, p.x, p.z), em(solo, p.x, p.z)); continue; }
      const b = em(pred, p.x, p.z), s = em(solo, p.x, p.z), cor = p.tipo ? MOLDES[p.tipo].cor! : corDe(p), loja = [0xf1dcc0, 0xe8cdb2, 0xd9e0cf, 0xd3dce6, 0xf4e2b8][p.cor % 5];
      if (p.estilo === FAVELA && p.casa) { this.barraco(p, b, s); continue; }
      if (p.casa) { // casa baixa: parede, janelas e telhado
        b.camada = daFachada(p.estilo); b.caixa(p.x, p.y, p.z, p.w, p.h, p.d, cor, p.yaw, 3.6, 0xb7b2a8, 1, (p.cor % 97) / 4, 0); b.camada = 0;
        s.camada = TELHA; s.telhado(p.x, p.y + p.h, p.z, p.w + 0.9, 1.7, p.d + 0.9, p.cor % 5 ? 0xc8694a : 0xa3968a, p.yaw, 0.5); s.camada = 0;
        continue;
      }
      // Miolo de quarteirão, longe de qualquer rua: só paredes e laje. Loja e marquise ali ninguém vê.
      if (this.cid.livre(p.x, p.z, Math.hypot(p.w, p.d) / 2 + 17)) {
        b.camada = daFachada(p.estilo); b.caixa(p.x, p.y, p.z, p.w, p.h, p.d, cor, p.yaw, 3.6, 0xb7b2a8, 1, (p.cor % 97) / 4, Math.floor(p.cor / 10) / 4); b.camada = 0;
        if (p.h > 14) s.caixa(p.x, p.y + p.h, p.z, p.w * 0.3, 2.4, p.d * 0.25, 0xd9d4c7, p.yaw); continue;
      }
      if (p.h < 6) { s.caixa(p.x, p.y, p.z, p.w, p.h, p.d, loja, p.yaw); s.caixa(p.x, p.y + p.h, p.z, p.w + 0.5, 0.3, p.d + 0.5, 0xb7b2a8, p.yaw); continue; }
      s.caixa(p.x, p.y, p.z, p.w + 0.3, 4.4, p.d + 0.3, loja, p.yaw);
      s.caixa(p.x, p.y + 4.4, p.z, p.w + 1.7, 0.35, p.d + 1.7, 0xf4efe4, p.yaw);
      // Lojas no térreo, nas quatro faces: cinco metros cada, começando numa loja sorteada.
      const sn = Math.sin(p.yaw), co = Math.cos(p.yaw), branco = 0xffffff; b.camada = LOJA;
      [[1, 0, p.d, p.w], [-1, 0, p.d, p.w], [0, 1, p.w, p.d], [0, -1, p.w, p.d]].forEach(([nx, nz, larg, prof], i) => {
        const n = Math.max(1, Math.round(larg / 5)), e = prof / 2 + 0.19, u = ((p.cor >> i) % 3) / 3, fila = ((p.cor >> (i + 2)) & 1) * 0.5 + 0.5;
        const P = (a: number, y: number) => { const l = nx * e + nz * a, f = nz * e - nx * a; return [p.x + l * co + f * sn, p.y + y, p.z - l * sn + f * co]; };
        b.quad(P(-larg / 2, 0.45), P(larg / 2, 0.45), P(larg / 2, 4.38), P(-larg / 2, 4.38), branco, [u, 0.004 - fila, u + n / 3, 0.004 - fila, u + n / 3, 0.498 - fila, u, 0.498 - fila]);
      });
      const vidro = p.estilo === VIDRO || p.estilo === FUME; b.camada = daFachada(p.estilo); const du = (p.cor % 97) / 4, dv = Math.floor(p.cor / 10) / 4;
      const h = p.h - 4.4;
      if (vidro && h > 26) { const h1 = Math.round(h * 0.62 / 3.2) * 3.2; b.caixa(p.x, p.y + 4.4, p.z, p.w, h1, p.d, cor, p.yaw, 3.6, 0xb7b2a8, 1, du, dv); b.caixa(p.x, p.y + 4.4 + h1, p.z, p.w * 0.66, h - h1, p.d * 0.66, cor, p.yaw, 3.6, 0xb7b2a8, 1, du, dv); }
      else b.caixa(p.x, p.y + 4.4, p.z, p.w, h, p.d, cor, p.yaw, 3.6, p.estilo === SOBRADO ? 0xc97b5a : 0xb7b2a8, 1, du, dv);
      b.camada = 0;
      const top = p.y + p.h;
      if (p.estilo !== SOBRADO || p.h > 14) { // laje: um tapete fino sobre o topo liso do prédio
        const k = vidro && h > 26 ? 0.33 : 0.5, sn2 = Math.sin(p.yaw), co2 = Math.cos(p.yaw), Q = (a: number, e: number) => [p.x + a * p.w * co2 + e * p.d * sn2, top + 0.05, p.z - a * p.w * sn2 + e * p.d * co2]; s.camada = LAJE; s.quad(Q(-k, k), Q(k, k), Q(k, -k), Q(-k, -k), 0xb5b0a5); s.camada = 0; s.caixa(p.x, top, p.z, p.w * 0.3, 2.4, p.d * 0.25, 0xd9d4c7, p.yaw); if (p.cor % 3 === 0) s.cilindro(p.x + 2, top, p.z + 2, 1.2, 1.2, 2, 0x4c9bd1, 7); }
      else { s.camada = TELHA; s.telhado(p.x, top, p.z, p.w + 0.9, 1.8, p.d + 0.9, 0xc8694a, p.yaw, 0.55); s.camada = 0; }
    }
  }

  private rampas(solo: Map<string, Blocos>, luz: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    for (const r of this.aqui.rampas) {
      const b = em(solo, r.x, r.z), s = Math.sin(r.yaw), c = Math.cos(r.yaw), P = (l: number, f: number, y: number) => [r.x + l * c + f * s, y, r.z - l * s + f * c], w = r.larg / 2, n = r.tipo === 'salto' ? 5 : 1;
      const cor = r.tipo === 'salto' ? C(0xff7a1a) : r.tipo === 'plataforma' ? C(0xa8a7a0) : C(0x8f97a3), Y = (f: number) => r.y0 + (r.y1 - r.y0) * (f / r.comp) + 0.06;
      for (let i = 0; i < n; i++) { const a = (r.comp * i) / n, e = (r.comp * (i + 1)) / n, k = r.tipo === 'salto' && i % 2 ? C(0xfff3dc) : cor; b.quad(P(-w, a, Y(a)), P(-w, e, Y(e)), P(w, e, Y(e)), P(w, a, Y(a)), k); b.quad(P(w, a, Y(a) - 0.3), P(w, e, Y(e) - 0.3), P(-w, e, Y(e) - 0.3), P(-w, a, Y(a) - 0.3), C(0x6b6f78)); }
      for (const l of [-w, w]) b.quad(...(l < 0 ? [P(l, 0, Y(0) - 0.3), P(l, r.comp, Y(r.comp) - 0.3), P(l, r.comp, Y(r.comp)), P(l, 0, Y(0))] : [P(l, r.comp, Y(r.comp) - 0.3), P(l, 0, Y(0) - 0.3), P(l, 0, Y(0)), P(l, r.comp, Y(r.comp))]) as [number[], number[], number[], number[]], C(0x3a3d45));
      b.quad(P(-w, r.comp, Y(r.comp) - 0.3), P(w, r.comp, Y(r.comp) - 0.3), P(w, r.comp, Y(r.comp)), P(-w, r.comp, Y(r.comp)), C(0x3a3d45));
      // Frisos azuis acesos nas bordas da rampa.
      if (r.tipo === 'salto') { const u = em(luz, r.x, r.z); for (const l of [-w, w - 0.22]) u.quad(P(l, 0, Y(0) + 0.05), P(l, r.comp, Y(r.comp) + 0.05), P(l + 0.22, r.comp, Y(r.comp) + 0.05), P(l + 0.22, 0, Y(0) + 0.05), C(0x2f8dff)); }
      const passo = r.tipo === 'plataforma' ? 9 : 5;
      for (let f = passo; f <= r.comp; f += passo) for (const l of [-w + 0.3, w - 0.3]) { const p = P(l, f - 0.3, 0), g = this.cid.terreno(p[0], p[2]), q = this.cid.chao(p[0], p[2], r.y0 < 9 && r.tipo === 'salto' ? r.y0 + 0.5 : g + 1).y, y = Math.max(-6, Math.min(q, Y(f))); if (Y(f) - y > 0.6) b.caixa(p[0], y, p[2], 0.35, Y(f) - y - 0.2, 0.35, 0x5a5f69, r.yaw); }
    }
  }

  /** Prédio de contorno livre: lojas embaixo, janelas em cada parede e laje no topo. */
  private contorno(p: Predio, b: Blocos, s: Blocos) {
    const F = p.forma!, n = F.length / 2, X = (i: number) => p.x + F[(i % n) * 2], Z = (i: number) => p.z + F[(i % n) * 2 + 1], cor = C(p.tipo ? MOLDES[p.tipo].cor! : corDe(p)), pe = cor.clone().multiplyScalar(0.8), topo = p.y + p.h, rua = !p.casa && !this.cid.livre(p.x, p.z, Math.hypot(p.w, p.d) / 2 + 17), terreo = rua ? Math.min(4.4, p.h) : 0, h = p.h - terreo, du = (p.cor % 97) / 4, dv = p.casa ? 0 : Math.floor(p.cor / 10) / 4, fila = (p.cor & 1) * 0.5 + 0.5, loja = C([0xf1dcc0, 0xe8cdb2, 0xd9e0cf, 0xd3dce6, 0xf4e2b8][p.cor % 5]), beira = C(0xf4efe4);
    for (let i = 0; i < n; i++) {
      const ax = X(i), az = Z(i), bx = X(i + 1), bz = Z(i + 1), l = Math.hypot(bx - ax, bz - az); if (l < 0.3) continue; const nx = (bz - az) / l, nz = -(bx - ax) / l;
      const lado = (y0: number, y1: number, fora: number, k: THREE.Color, uv?: number[], kt?: THREE.Color, q = b) => q.quad([bx + nx * fora, y0, bz + nz * fora], [ax + nx * fora, y0, az + nz * fora], [ax + nx * fora, y1, az + nz * fora], [bx + nx * fora, y1, bz + nz * fora], k, uv, kt);
      if (terreo) {
        const v = Math.max(1, Math.round(l / 5)), u = ((p.cor >> i % 5) % 3) / 3;
        // Parede que não dá para a rua fica lisa embaixo.
        const frente = !this.cid.livre((ax + bx) / 2 + nx * 9, (az + bz) / 2 + nz * 9, 9);
        if (frente && l > 3 && terreo > 4) { b.camada = LOJA; lado(p.y, p.y + terreo, 0, BRANCO, [u, 0.004 - fila, u + v / 3, 0.004 - fila, u + v / 3, 0.498 - fila, u, 0.498 - fila]); b.camada = 0; } else lado(p.y, p.y + terreo, 0, loja, undefined, loja, s);
        // Marquise: frente e tampa.
        if (h > 0.5 && frente) { lado(p.y + terreo, p.y + terreo + 0.35, 0.8, beira, undefined, beira, s); s.quad([ax, p.y + terreo + 0.35, az], [ax + nx * 0.8, p.y + terreo + 0.35, az + nz * 0.8], [bx + nx * 0.8, p.y + terreo + 0.35, bz + nz * 0.8], [bx, p.y + terreo + 0.35, bz], beira); }
      }
      if (h > 0.5) { const m = Math.max(1, Math.round(l / 3.6)) / 4, v = Math.max(1, Math.round(h / 3.2)) / 4; if (l > 1.6 && h > 2.2) b.camada = daFachada(p.estilo); lado(p.y + terreo, topo, 0, pe, [du + m, dv, du, dv, du, dv + v, du + m, dv + v], cor); b.camada = 0; }
    }
    // Laje: o contorno em triângulos. A platibanda some na conta: a borda fica só um fio acima.
    const v = Array.from({ length: n }, (_, i) => new THREE.Vector2(X(i), Z(i))); s.camada = LAJE; const k = C(0xb5b0a5);
    for (const [a, c, d] of THREE.ShapeUtils.triangulateShape(v, [])) { const P = (i: number) => [v[i].x, topo, v[i].y], sobe = (v[c].y - v[a].y) * (v[d].x - v[a].x) - (v[c].x - v[a].x) * (v[d].y - v[a].y) > 0; if (sobe) s.tri(P(a), P(c), P(d), k); else s.tri(P(a), P(d), P(c), k); }
    s.camada = 0;
    // Caixa-d'água no canto mais largo: perto do centro, se ele estiver dentro do contorno.
    if (!p.casa && p.h > 9) { let dentro = false; for (let i = 0, j = n - 1; i < n; j = i++) if ((Z(i) > p.z) !== (Z(j) > p.z) && p.x < ((X(j) - X(i)) * (p.z - Z(i))) / (Z(j) - Z(i)) + X(i)) dentro = !dentro; if (dentro) s.caixa(p.x, topo, p.z, Math.min(5, p.w * 0.25), 2.4, Math.min(5, p.d * 0.25), 0xd9d4c7, p.yaw); }
  }
  /** Casa de favela: tijolo à vista ou reboco pintado, laje e, em muitas, a caixa-d'água azul. */
  private barraco(p: Predio, b: Blocos, s: Blocos) {
    b.camada = daFachada(FAVELA); b.caixa(p.x, p.y, p.z, p.w, p.h, p.d, corDe(p), p.yaw, 3.4, 0xaaa59a, 1, (p.cor % 16) / 4, Math.floor(p.cor / 16) / 4, 0.86); b.camada = 0;
    const sn = Math.sin(p.yaw), c = Math.cos(p.yaw), l = p.w * 0.24 * (p.cor % 2 ? 1 : -1), f = p.d * 0.22, x = p.x + l * c + f * sn, z = p.z - l * sn + f * c, y = p.y + p.h;
    if (p.cor % 5 < 2) s.cilindro(x, y, z, 0.62, 0.72, 1.05, 0x2f74c0, 6); else if (p.cor % 5 === 2) { const cor = C(0xb9b2a4), pe = C(0x8e887c), L = (u: number, v: number, h: number) => [p.x + u * p.w * c + v * p.d * sn, y + h, p.z - u * p.w * sn + v * p.d * c]; s.quad(L(-0.52, 0.52, 2.2), L(0.52, 0.52, 2.2), L(0.52, -0.52, 2.7), L(-0.52, -0.52, 2.7), cor, undefined, pe); s.caixa(x, y, z, 0.12, 2.3, 0.12, 0x7d776c); s.caixa(2 * p.x - x, y, 2 * p.z - z, 0.12, 2.3, 0.12, 0x7d776c); }
  }
  /** Especiais e pontos famosos. Um alicerce de pedra cobre o desnível do terreno. */
  private modelos(solo: Map<string, Blocos>, pred: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    for (const m of this.aqui.modelos) {
      let g = this.malhas.get(m.m); if (!g) { if (!this.crus[m.m]) continue; this.malhas.set(m.m, (g = abreMalha(this.crus[m.m]))); }
      em(pred, m.x, m.z).malha(g, m.x, m.y, m.z, m.yaw, m.sx, m.sy, m.sz);
      if (m.y - m.base > 0.9 && m.d > 9) { const s = em(solo, m.x, m.z); s.camada = CONCRETO; s.caixa(m.x, m.base, m.z, m.w + 1.5, m.y - m.base, m.d + 1.5, 0xc9bfa9, m.yaw); s.camada = 0; }
    }
  }
  private marcos(solo: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    for (const m of this.aqui.marcos) {
      const b = em(solo, m.x, m.z), s = Math.sin(m.yaw), c = Math.cos(m.yaw), P = (l: number, f: number): [number, number] => [m.x + l * c + f * s, m.z - l * s + f * c];
      if (m.tipo === 'arcos') {
        const branco = 0xf7f4ea, pes = this.cid.pesDosArcos(m.x, m.y, m.z, m.yaw), larg = (y: number, h: number, w: number, d: number, k: number) => b.caixa(m.x, m.y + y, m.z, w, h, d, k, m.yaw);
        for (const [x, z] of pes) { const y = Math.min(m.y, this.cid.terreno(x, z)) - 1; b.caixa(x, y, z, 2.6, m.y + 16 - y, 4, branco, m.yaw); }
        // Os arcos: a fila de cima inteira, apoiada na viga; a de baixo só entre dois pés vizinhos.
        const tem = (l: number) => pes.some(([x, z]) => Math.hypot(x - m.x - c * l, z - m.z + s * l) < 1), arco = (l0: number, y0: number, alto: number) => { for (let i = 0; i < 8; i++) { const a = -1 + i / 4, e = a + 0.25, Y = (u: number) => y0 + alto * Math.sqrt(Math.max(0, 1 - u * u)), V = (u: number, y: number, f: number) => { const [x, z] = P(l0 + u * 3.3, f); return [x, m.y + y, z]; }, topo = y0 + alto + 1.2;
          for (const f of [-2, 2]) { const q = [V(a, Y(a), f), V(e, Y(e), f), V(e, topo, f), V(a, topo, f)]; b.quad(q[0], q[1], q[2], q[3], branco); b.quad(q[3], q[2], q[1], q[0], branco); } const t = [V(a, Y(a), -2), V(a, Y(a), 2), V(e, Y(e), 2), V(e, Y(e), -2)]; b.quad(t[0], t[1], t[2], t[3], 0xd9d3c2); b.quad(t[3], t[2], t[1], t[0], 0xd9d3c2); } };
        for (let l = -67.5; l <= 67.5; l += 9) { const [x, z] = P(l, 0); b.caixa(x, m.y + 10, z, 2.4, 6, 4, branco, m.yaw); if (l < 67) { arco(l + 4.5, 11.4, 3.2); if (tem(l) && tem(l + 9)) arco(l + 4.5, 4.6, 3.6); } }
        larg(15.5, 3.4, 148, 4.2, branco); larg(9.2, 1, 148, 4, 0xeae5d6); larg(18.9, 0.6, 149, 5, 0xe2dccb);
      } else if (m.tipo === 'amanha') { // museu branco, comprido e baixo, com abas em leque
        for (let f = -48; f < 48; f += 8) { const [x, z] = P(0, f + 4), k = 1 - ((f + 4) / 62) ** 2; b.caixa(x, m.y - 1, z, 24 * k + 3, 7 + 6 * k, 8.2, 0x35566b, m.yaw); b.caixa(x, m.y + 6 + 6 * k, z, 38 * k + 6, 1, 5, 0xffffff, m.yaw); b.caixa(x, m.y + 7 + 6 * k, z, 24 * k, 1.6, 3, 0xf1f4f6, m.yaw); }
        for (const e of [-1, 1]) { const [x, z] = P(0, e * 66); b.caixa(x, m.y + 11, z, 15, 1.4, 40, 0xffffff, m.yaw); }
      } else if (m.tipo === 'roda') {
        const R = 38, yc = m.y + 43, V = (a: number, r: number, l: number) => { const [x, z] = P(l, Math.sin(a) * r); return [x, yc + Math.cos(a) * r, z]; }, dois = (a: number[], d: number[], e: number[], f: number[], k: number) => { b.quad(a, d, e, f, k); b.quad(f, e, d, a, k); };
        b.caixa(m.x, m.y - 1, m.z, 12, 4, 26, 0xf4f1e8, m.yaw);
        for (const l of [-3.4, 3.4]) { for (const f of [-13, 13]) { const [x, z] = P(l * 1.7, f), [u, w] = P(l, 0); for (const [dx, dz] of [[c * 0.7, -s * 0.7], [s * 0.7, c * 0.7]]) dois([x - dx, m.y, z - dz], [x + dx, m.y, z + dz], [u + dx, yc, w + dz], [u - dx, yc, w - dz], 0xf7f7f4); } for (let i = 0; i < 32; i++) { const a = (i / 32) * 6.2832, e = ((i + 1) / 32) * 6.2832; dois(V(a, R - 1.3, l), V(e, R - 1.3, l), V(e, R, l), V(a, R, l), 0xffffff); } }
        for (let i = 0; i < 32; i++) { const a = (i / 32) * 6.2832, e = ((i + 1) / 32) * 6.2832; dois(V(a, R, -3.4), V(e, R, -3.4), V(e, R, 3.4), V(a, R, 3.4), i % 2 ? 0xe63946 : 0xffffff); }
        for (let i = 0; i < 16; i++) { const a = (i / 16) * 6.2832; dois(V(a, 2, -0.25), V(a, 2, 0.25), V(a, R, 0.25), V(a, R, -0.25), 0xcfd8dc); const [gx, gy, gz] = V(a, R + 2.6, 0); b.caixa(gx, gy - 1.6, gz, 3, 3, 3, [0x2a9d8f, 0xffc400, 0xe63946, 0x3f88c5][i % 4], m.yaw); }
      } else if (m.tipo === 'catedral') { // cone de concreto com quatro vitrais
        b.cilindro(m.x, m.y - 1, m.z, 29, 15, 56, 0xb9b2a4, 26); b.cilindro(m.x, m.y + 55, m.z, 15, 13, 1.5, 0xd8d2c4, 26); for (const [w, d] of [[10, 1.4], [1.4, 10]]) b.caixa(m.x, m.y + 57, m.z, w, 1.2, d, 0xf3efe2);
        for (let i = 0; i < 4; i++) { const a = m.yaw + (i * Math.PI) / 2, V = (l: number, k: number) => { const r = 29.35 - (14 * (k + 1)) / 56; return [m.x + Math.sin(a) * r + Math.cos(a) * l, m.y + k, m.z + Math.cos(a) * r - Math.sin(a) * l]; }; for (let q = 0; q < 9; q++) { const y0 = 7 + q * 5.2; b.quad(V(-2.6, y0), V(2.6, y0), V(2.6, y0 + 4.8), V(-2.6, y0 + 4.8), [0xd1495b, 0xedae49, 0x30a5a0, 0x3f6fb5, 0x7bb662][(q + i) % 5]); } }
      } else if (m.tipo === 'apoteose') { // o arco em M
        const L: [number, number][] = [[-15, -1], [-13.5, 10], [-10.5, 20], [-6.5, 26], [-3, 22], [0, 13], [3, 22], [6.5, 26], [10.5, 20], [13.5, 10], [15, -1]], k = 0xf4f1e8;
        for (let i = 0; i < L.length - 1; i++) { const [a, y] = L[i], [e, u] = L[i + 1], n = Math.hypot(e - a, u - y), px = ((u - y) / n) * 1.3, py = (-(e - a) / n) * 1.3, V = (l: number, h: number, f: number) => { const [x, z] = P(l, f); return [x, m.y + h, z]; };
          for (const f of [-1.6, 1.6]) { const q = [V(a - px, y - py, f), V(e - px, u - py, f), V(e + px, u + py, f), V(a + px, y + py, f)]; b.quad(q[0], q[1], q[2], q[3], k); b.quad(q[3], q[2], q[1], q[0], k); }
          for (const t of [-1, 1]) { const q = [V(a + px * t, y + py * t, -1.6), V(e + px * t, u + py * t, -1.6), V(e + px * t, u + py * t, 1.6), V(a + px * t, y + py * t, 1.6)]; b.quad(q[0], q[1], q[2], q[3], k); b.quad(q[3], q[2], q[1], q[0], k); } }
      } else if (m.tipo === 'guindaste') {
        for (const [l, f] of [[-5, -4], [5, -4], [-5, 4], [5, 4]]) { const [x, z] = P(l, f); b.caixa(x, m.y - 3, z, 1.1, 27, 1.1, 0xf2a71b, m.yaw); }
        b.caixa(m.x, m.y + 23, m.z, 12, 2, 10, 0xf2a71b, m.yaw); const [x, z] = P(0, 14); b.caixa(x, m.y + 25, z, 2, 2, 52, 0xe08e0b, m.yaw); b.caixa(m.x, m.y + 27, m.z, 4, 4, 4, 0x35495e, m.yaw);
        const [u, w] = P(0, 30); b.caixa(u, m.y + 12, w, 0.2, 13, 0.2, 0x333333); b.caixa(u, m.y + 9.4, w, 2.6, 2.6, 6, 0xbc4749, m.yaw + 0.4);
      } else if (m.tipo === 'navio') {
        b.caixa(m.x, -2, m.z, 19, 12.2, 82, 0xb23a48, m.yaw, 0, 0x9a9a94, 1); const [x, z] = P(0, 46); b.caixa(x, -2, z, 13, 12.6, 12, 0xb23a48, m.yaw, 0, 0x9a9a94, 1.2);
        for (let f = -34; f <= 34; f += 8.5) for (const l of [-5.4, 0, 5.4]) { const n = 1 + (Math.abs(Math.round(f * 3 + l * 7 + m.x)) % 3), [q, r] = P(l, f); b.camada = CONTEINER; b.caixa(q, 10, r, 4.8, n * 2.7, 8, [0x3f88c5, 0xf2a71b, 0x2a9d8f, 0xe4572e, 0xd9dde1][Math.abs(Math.round(f + l * 3 + m.z)) % 5], m.yaw, 1.5); b.camada = 0; }
        const [u, w] = P(0, -48); b.caixa(u, 8, w, 14, 18, 9, 0xf4f1e8, m.yaw); b.caixa(u, 26, w, 4, 5, 4, 0x35495e, m.yaw);
      } else if (m.tipo === 'pracinhas') { // dois pilares finos e a laje no alto
        b.caixa(m.x, m.y - 1, m.z, 34, 2, 26, 0xcfcac0, m.yaw); for (const l of [-3.2, 3.2]) { const [x, z] = P(l, 0); b.caixa(x, m.y + 1, z, 1.5, 30, 3.4, 0xe9e5da, m.yaw); }
        b.caixa(m.x, m.y + 29, m.z, 15, 1.4, 9, 0xf4f1e8, m.yaw); b.caixa(m.x, m.y + 30.4, m.z, 13, 0.8, 7, 0xd9d4c7, m.yaw); const [x, z] = P(0, 9); b.caixa(x, m.y + 1, z, 5, 1.2, 3, 0x8d8b86, m.yaw);
      } else if (m.tipo === 'mam') { // caixa de vidro pendurada numa fila de pórticos inclinados
        b.caixa(m.x, m.y + 4, m.z, 20, 8, 84, 0x35566b, m.yaw); b.caixa(m.x, m.y + 12, m.z, 23, 1.2, 86, 0xe9e5da, m.yaw); b.caixa(m.x, m.y - 1, m.z, 12, 5, 60, 0xd9d4c7, m.yaw);
        for (let f = -42; f <= 42; f += 12) for (const l of [-1, 1]) { const a = P(l * 9, f - 0.8), e = P(l * 9, f + 0.8), u = P(l * 14.5, f - 0.8), w = P(l * 14.5, f + 0.8), q = [[a[0], m.y - 1, a[1]], [e[0], m.y - 1, e[1]], [w[0], m.y + 14, w[1]], [u[0], m.y + 14, u[1]]]; b.quad(q[0], q[1], q[2], q[3], 0xf4f1e8); b.quad(q[3], q[2], q[1], q[0], 0xf4f1e8); const [x, z] = P(l * 12.6, f); b.caixa(x, m.y + 4, z, 1.4, 10, 1.6, 0xf4f1e8, m.yaw); }
      } else if (m.tipo === 'outeiro') { // igrejinha branca de oito lados, com uma torre
        b.cilindro(m.x, m.y - 2, m.z, 7.5, 7.5, 13, 0xffffff, 8); b.cilindro(m.x, m.y + 11, m.z, 8, 8, 0.8, 0xb9a27a, 8); b.bola(m.x, m.y + 11.6, m.z, 6.6, 0xc8694a, 4, 12, 5);
        const [x, z] = P(0, 8.5); b.caixa(x, m.y - 2, z, 5, 19, 5, 0xffffff, m.yaw); b.caixa(x, m.y + 17, z, 5.6, 0.7, 5.6, 0xb9a27a, m.yaw); b.cilindro(x, m.y + 17.7, z, 2.4, 0.2, 4.4, 0xffffff, 8); const [u, w] = P(0, 11.1); b.caixa(u, m.y, w, 2, 4.4, 0.3, 0x7a4a2a, m.yaw);
      } else if (m.tipo === 'palace') { // hotel branco de fachada comprida: corpo, alas mais altas, cornijas e fila de arcos
        b.caixa(m.x, m.y - 1, m.z, 20, 25, 62, 0xfaf6ec, m.yaw); for (const f of [-24, 24]) { const [x, z] = P(0, f); b.caixa(x, m.y - 1, z, 22, 29, 12, 0xfffdf6, m.yaw); b.caixa(x, m.y + 28, z, 23, 0.8, 13, 0xd9cdb0, m.yaw); }
        b.caixa(m.x, m.y + 24, m.z, 21, 0.8, 63, 0xd9cdb0, m.yaw); b.caixa(m.x, m.y + 6, m.z, 21, 0.5, 63, 0xd9cdb0, m.yaw);
        for (const l of [-1, 1]) for (let f = -29; f <= 29; f += 4.15) { const ala = Math.abs(f) > 18 ? 11.12 : 10.12; for (let k = 0; k < 6; k++) { const [x, z] = P(l * ala, f); b.caixa(x, m.y + 7.4 + k * 2.9, z, 0.2, 1.9, 1.7, 0x5b87a0, m.yaw); } const [x, z] = P(l * ala, f); b.caixa(x, m.y + 0.4, z, 0.2, 4.6, 2.6, 0x3e5868, m.yaw); }
        const [x, z] = P(0, 0); b.cilindro(x, m.y + 24, z, 0.25, 0.15, 12, 0x8c8c86, 6); b.caixa(x, m.y + 33, z, 0.2, 2.4, 3.6, 0x2c9a4b, m.yaw);
      } else if (m.tipo === 'forte') { // casamata baixa com duas cúpulas de canhão
        b.cilindro(m.x, m.y - 2, m.z, 15, 12, 7, 0x9a978c, 12); b.caixa(m.x, m.y - 2, m.z, 34, 4.5, 24, 0xb3afa5, m.yaw); for (const [l, r] of [[-3, 4.6], [7, 3]]) { const [x, z] = P(l, 3); b.bola(x, m.y + 4.6, z, r, 0x6f7469, r * 0.6, 12, 5); for (const e of [-0.9, 0.9]) { const [u, w] = P(l + e, 3 + r + 2.4); b.caixa(u, m.y + 5.4, w, 0.5, 0.5, 6, 0x4b5049, m.yaw); } }
      } else if (m.tipo === 'posto') { // posto de salva-vidas: torre em T, amarela e branca
        b.caixa(m.x, m.y - 1, m.z, 3.4, 4, 3.4, 0xf4f1e8, m.yaw); b.caixa(m.x, m.y + 3, m.z, 2, 3.4, 2, 0xf4f1e8, m.yaw); b.caixa(m.x, m.y + 6.2, m.z, 5.4, 2.6, 4.4, 0xffc400, m.yaw); b.caixa(m.x, m.y + 8.8, m.z, 6, 0.4, 5, 0xf4f1e8, m.yaw); b.caixa(m.x, m.y + 6.9, m.z, 5.5, 1.1, 4.5, 0x35566b, m.yaw);
      } else if (m.tipo === 'bondinho' && m.ate) { // estações, dois cabos com barriga e um carro em cada
        const [ax, ay, az] = [m.x, m.y + 9, m.z], [ex, ey, ez] = [m.ate[0], m.ate[1] + 9, m.ate[2]], comp = Math.hypot(ex - ax, ez - az), n = 24;
        for (const [x, y, z] of [[ax, ay, az], [ex, ey, ez]]) { b.caixa(x, y - 14, z, 17, 13, 20, 0xe9e5da, m.yaw); b.caixa(x, y - 1, z, 19, 1.2, 22, 0xe4572e, m.yaw); b.caixa(x, y - 7, z, 17.2, 3, 20.2, 0x35566b, m.yaw); }
        for (const l of [-4, 4]) {
          const Q = (t: number): [number, number, number] => [ax + (ex - ax) * t + l * c, ay + (ey - ay) * t - comp * 0.035 * 4 * t * (1 - t), az + (ez - az) * t - l * s];
          for (let i = 0; i < n; i++) { const p = Q(i / n), q = Q((i + 1) / n); for (const [dx, dy, dz] of [[0, 0.22, 0], [c * 0.22, 0, -s * 0.22]]) { const t = [[p[0] - dx, p[1] - dy, p[2] - dz], [q[0] - dx, q[1] - dy, q[2] - dz], [q[0] + dx, q[1] + dy, q[2] + dz], [p[0] + dx, p[1] + dy, p[2] + dz]]; b.quad(t[0], t[1], t[2], t[3], 0x2f343a); b.quad(t[3], t[2], t[1], t[0], 0x2f343a); } }
          const [x, y, z] = Q(l < 0 ? 0.36 : 0.64); b.caixa(x, y - 2.4, z, 0.4, 2.4, 0.4, 0x2f343a, m.yaw); b.caixa(x, y - 7, z, 5, 4.6, 9, 0xffc400, m.yaw); b.caixa(x, y - 5.4, z, 5.2, 2.2, 9.2, 0x35566b, m.yaw); b.caixa(x, y - 2.6, z, 5.2, 0.4, 9.2, 0xf4f1e8, m.yaw);
        }
      } else if (m.tipo === 'barca') {
        b.caixa(m.x, -0.6, m.z, 11, 3.6, 34, 0xf4f1e8, m.yaw); b.caixa(m.x, 3, m.z, 9.5, 3, 28, 0x3f88c5, m.yaw); b.caixa(m.x, 6, m.z, 6, 2.4, 9, 0xf4f1e8, m.yaw);
      }
    }
    for (const s of this.aqui.servicos) {
      const b = em(solo, s.x, s.z), cor = { oficina: 0x2a9d8f, posto: 0xe63946, pintura: 0x9b5de5, ferrovelho: 0x8d6e4a }[s.tipo], sn = Math.sin(s.yaw), c = Math.cos(s.yaw);
      for (const l of [-4.4, 4.4]) for (const f of [-5, 5]) b.caixa(s.x + l * c + f * sn, s.y - 0.5, s.z - l * sn + f * c, 0.6, 6, 0.6, 0xf4f1e8, s.yaw);
      b.caixa(s.x, s.y + 5.4, s.z, 10.4, 1.5, 12, cor, s.yaw); b.caixa(s.x, s.y + 6.9, s.z, 9, 0.4, 10.4, 0xffffff, s.yaw);
      b.quad(...([[-4, -5], [-4, 5], [4, 5], [4, -5]].map(([l, f]) => [s.x + l * c + f * sn, s.y + 0.13, s.z - l * sn + f * c]) as [number[], number[], number[], number[]]), C(cor));
      const b2 = s.tipo === 'oficina' ? [[0, 0, 1, 2.6], [0, 0, 2.6, 1]] : s.tipo === 'posto' ? [[0, 0, 1.6, 2.4]] : s.tipo === 'pintura' ? [[-1, 0, 0.8, 2], [0, 0, 0.8, 2.4], [1, 0, 0.8, 2]] : [[0, 0, 2.6, 0.8], [0.4, 0.9, 1.4, 0.8]];
      b2.forEach(([l, y, w, h], i) => b.caixa(s.x + l * c, s.y + 8.4 + y + (s.tipo === 'oficina' && i ? 0.8 : 0) - (s.tipo === 'oficina' ? 0.6 : 0), s.z - l * sn, w, h, 0.7, s.tipo === 'pintura' ? [0xffd166, 0x06d6a0, 0xef476f][i] : cor, s.yaw));
    }
  }
}
