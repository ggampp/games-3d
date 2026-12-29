import { clamp, Grid, hash, lerp, Rng, smooth } from '../core/util.ts';
import { LAGOA, MORROS, NOS, TERRAS, TIPOS, TRECHOS, type No, type Regiao, type Tipo } from './ruas.ts';

export interface Segmento { ax: number; ay: number; az: number; bx: number; by: number; bz: number; dx: number; dz: number; len: number; s: number; meia: number; via: number; tipo: Tipo }
export interface Via {
  i: number; a: string; b: string; tipo: Tipo; nome: string; regiao: Regiao; meia: number; faixas: number; limite: number;
  px: number[]; py: number[]; pz: number[]; s: number[]; len: number;
}
export interface Parede { ax: number; az: number; bx: number; bz: number; nx: number; nz: number; y0: number; y1: number; quebra: boolean; id: number }
export interface Predio { x: number; z: number; w: number; d: number; h: number; yaw: number; y: number; estilo: number; cor: number }
export type TipoObj = 'poste' | 'arvore' | 'palmeira' | 'quiosque' | 'cone' | 'placa' | 'portao' | 'lixeira' | 'conteiner' | 'cabine' | 'barril';
export interface Objeto { id: number; tipo: TipoObj; x: number; y: number; z: number; yaw: number; r: number; alt: number; n: number }
export interface Rampa { x: number; z: number; yaw: number; comp: number; larg: number; y0: number; y1: number; tipo: 'salto' | 'plataforma' | 'acesso'; salto: number }
export type TipoServico = 'oficina' | 'posto' | 'pintura' | 'ferrovelho';
export interface Servico { id: number; tipo: TipoServico; x: number; y: number; z: number; yaw: number }
export interface Chao { y: number; tipo: 'terra' | 'pista' | 'rampa' | 'agua'; via: number; salto: number }

const PASSO = 8;
export const CEL = 12, TX0 = -2304, TZ0 = -1104, TNX = 384, TNZ = 222;

/** Distância com sinal até o polígono: positiva dentro. */
function dentro(p: number[][], x: number, z: number) {
  let d = Infinity, c = false;
  for (let i = 0, j = p.length - 1; i < p.length; j = i++) {
    const [ax, az] = p[j], [bx, bz] = p[i];
    const ex = bx - ax, ez = bz - az, t = clamp(((x - ax) * ex + (z - az) * ez) / (ex * ex + ez * ez), 0, 1);
    d = Math.min(d, Math.hypot(x - ax - ex * t, z - az - ez * t));
    if (az > z !== bz > z && x < ((bx - ax) * (z - az)) / (bz - az) + ax) c = !c;
  }
  return c ? d : -d;
}

export class Cidade {
  vias: Via[] = [];
  segs: Segmento[] = [];
  gradeSeg = new Grid<Segmento>(40);
  /** Vias que saem de cada cruzamento. */
  ligacoes: Record<string, { via: number; outro: string }[]> = {};
  raioNo: Record<string, number> = {};
  alturas = new Float32Array((TNX + 1) * (TNZ + 1));
  buracos = new Set<number>();
  paredes: Parede[] = [];
  gradePar = new Grid<Parede>(24);
  predios: Predio[] = [];
  objetos: Objeto[] = [];
  gradeObj = new Grid<Objeto>(24);
  rampas: Rampa[] = [];
  gradeRampa = new Grid<Rampa>(40);
  servicos: Servico[] = [];
  marcos: { tipo: 'igreja' | 'disco' | 'guindaste' | 'navio' | 'arcos' | 'garagem' | 'barca'; x: number; y: number; z: number; yaw: number }[] = [];
  placas = 0;
  portoes = 0;
  saltos = 0;
  private reservas: number[][] = [];

  constructor() {
    this.montaVias();
    this.montaRelevo();
    this.montaParedes();
    this.montaEspeciais();
    this.montaPredios();
    this.montaObjetos();
  }

  // ------------------------------------------------------------ ruas
  private montaVias() {
    for (const id in NOS) { this.ligacoes[id] = []; this.raioNo[id] = 0; }
    TRECHOS.forEach((t, i) => {
      const a = NOS[t.a], b = NOS[t.b], T = TIPOS[t.tipo];
      const pts = [[a.x, a.z, a.y], ...t.via.map((v) => [v[0], v[1], v[2] ?? NaN]), [b.x, b.z, b.y]];
      for (let k = 1; k < pts.length - 1; k++) if (Number.isNaN(pts[k][2])) {
        let q = k; while (Number.isNaN(pts[q][2])) q++;
        pts[k][2] = lerp(pts[k - 1][2], pts[q][2], 1 / (q - k + 1));
      }
      const px: number[] = [], py: number[] = [], pz: number[] = [];
      for (let k = 0; k < pts.length - 1; k++) {
        const p0 = pts[Math.max(0, k - 1)], p1 = pts[k], p2 = pts[k + 1], p3 = pts[Math.min(pts.length - 1, k + 2)];
        const n = Math.max(1, Math.round(Math.hypot(p2[0] - p1[0], p2[1] - p1[1]) / PASSO));
        for (let m = 0; m < n; m++) {
          const u = m / n, u2 = u * u, u3 = u2 * u;
          const f = (c: number) => 0.5 * (2 * p1[c] + (p2[c] - p0[c]) * u + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * u2 + (3 * p1[c] - p0[c] - 3 * p2[c] + p3[c]) * u3);
          px.push(f(0)); pz.push(f(1)); py.push(lerp(p1[2], p2[2], smooth(0, 1, u) * 0.5 + u * 0.5));
        }
      }
      px.push(b.x); pz.push(b.z); py.push(b.y);
      const s = [0];
      for (let k = 1; k < px.length; k++) s.push(s[k - 1] + Math.hypot(px[k] - px[k - 1], pz[k] - pz[k - 1]));
      const regiao = t.tipo === 'ponte' || t.tipo === 'servico' ? 'ponte' : a.r;
      const v: Via = { i, a: t.a, b: t.b, tipo: t.tipo, nome: t.nome, regiao, meia: T.meia, faixas: T.faixas, limite: T.limite, px, py, pz, s, len: s[s.length - 1] };
      this.vias.push(v);
      for (let k = 0; k < px.length - 1; k++) {
        const len = s[k + 1] - s[k];
        const g: Segmento = { ax: px[k], ay: py[k], az: pz[k], bx: px[k + 1], by: py[k + 1], bz: pz[k + 1], dx: (px[k + 1] - px[k]) / len, dz: (pz[k + 1] - pz[k]) / len, len, s: s[k], meia: T.meia, via: i, tipo: t.tipo };
        this.segs.push(g);
        const m = T.meia + 4;
        this.gradeSeg.add(Math.min(g.ax, g.bx) - m, Math.min(g.az, g.bz) - m, Math.max(g.ax, g.bx) + m, Math.max(g.az, g.bz) + m, g);
      }
      this.ligacoes[t.a].push({ via: i, outro: t.b });
      this.ligacoes[t.b].push({ via: i, outro: t.a });
      for (const n of [t.a, t.b]) this.raioNo[n] = Math.max(this.raioNo[n], T.meia * 1.12);
    });
  }

  /** Ponto da via a s metros do começo, com deslocamento lateral para a direita de quem vai de a para b. */
  ponto(v: Via, s: number, lado = 0) {
    s = clamp(s, 0, v.len);
    let k = Math.min(v.px.length - 2, Math.floor((s / v.len) * (v.px.length - 1)));
    while (k > 0 && v.s[k] > s) k--;
    while (k < v.px.length - 2 && v.s[k + 1] < s) k++;
    const l = v.s[k + 1] - v.s[k], t = (s - v.s[k]) / l, dx = (v.px[k + 1] - v.px[k]) / l, dz = (v.pz[k + 1] - v.pz[k]) / l;
    return { x: lerp(v.px[k], v.px[k + 1], t) - dz * lado, y: lerp(v.py[k], v.py[k + 1], t), z: lerp(v.pz[k], v.pz[k + 1], t) + dx * lado, dx, dz, inclina: (v.py[k + 1] - v.py[k]) / l };
  }

  // ------------------------------------------------------------ relevo
  private montaRelevo() {
    const inf = this.segs.filter((g) => g.tipo !== 'ponte' && !(g.tipo === 'servico' && g.ay > 7));
    const grade = new Grid<Segmento>(48);
    for (const g of inf) grade.add(Math.min(g.ax, g.bx) - 60, Math.min(g.az, g.bz) - 60, Math.max(g.ax, g.bx) + 60, Math.max(g.az, g.bz) + 60, g);
    for (let j = 0; j <= TNZ; j++) for (let i = 0; i <= TNX; i++) {
      const x = TX0 + i * CEL, z = TZ0 + j * CEL;
      let d = -Infinity;
      for (const p of TERRAS) d = Math.max(d, dentro(p, x, z));
      let h = -8 + 11.7 * smooth(-40, 30, d);
      const terra = smooth(0, 50, d);
      if (terra > 0) {
        for (const [mx, mz, r, a, k] of MORROS) {
          if (!r) continue;
          const q = Math.hypot(x - mx, z - mz) / r;
          if (q < 1.6) h += terra * a * Math.pow(Math.max(0, 1 - (q / 1.6) ** 2), 1 + k * 0.6) * (0.92 + 0.16 * hash(i, j));
        }
        const dl = dentro(LAGOA, x, z);
        if (dl > -26) h = lerp(h, -4.5, smooth(-26, 12, dl));
      }
      const mar = d < 6;
      let soma = 0, peso = 0, max = 0, teto = -Infinity;
      for (const g of grade.at(x, z)) {
        const t = clamp(((x - g.ax) * g.dx + (z - g.az) * g.dz) / g.len, 0, 1);
        const dist = Math.hypot(x - g.ax - g.dx * g.len * t, z - g.az - g.dz * g.len * t), y = lerp(g.ay, g.by, t);
        if (g.tipo === 'tunel') {
          const s = g.s + t * g.len, V = this.vias[g.via], fora = Math.min(s - this.boca(V, V.a), V.len - s - this.boca(V, V.b));
          if (fora > 11) { if (dist < g.meia + 12) { if (mar) h = Math.min(h, -3); else teto = Math.max(teto, y + 9.5); } continue; }
        }
        const w = 1 - smooth(g.meia + 13, g.meia + 44, dist);
        if (w > 0) { const w3 = w ** 6; soma += w3 * y; peso += w3; max = Math.max(max, w); }
      }
      if (peso > 0 && max > 0) h = lerp(h, soma / peso - 0.35, max);
      if (teto > -Infinity && max < 0.97) h = Math.max(h, teto);
      this.alturas[j * (TNX + 1) + i] = h;
    }
    for (const v of this.vias) if (v.tipo === 'tunel') for (const ini of [true, false]) for (let q0 = this.boca(v, ini ? v.a : v.b), s = q0; s < q0 + 40; s += 4) for (let l = -v.meia - 6; l <= v.meia + 6; l += 5) {
      const p = this.ponto(v, ini ? s : v.len - s, l);
      const i = Math.floor((p.x - TX0) / CEL), j = Math.floor((p.z - TZ0) / CEL), k = j * (TNX + 1) + i, A = this.alturas;
      const q = [A[k], A[k + 1], A[k + TNX + 1], A[k + TNX + 2]];
      if (Math.max(...q) - Math.min(...q) > 3.5 || (s < q0 + 26 && Math.max(...q) > p.y + 1 && Math.min(...q) < p.y + 7)) this.buracos.add(j * TNX + i);
    }
  }

  /** Distância do cruzamento até a entrada do túnel. */
  boca(_v: Via, no: string) {
    return this.ligacoes[no].length > 2 ? this.raioNo[no] + 12 : 4;
  }

  terreno(x: number, z: number) {
    const u = clamp((x - TX0) / CEL, 0, TNX - 0.001), v = clamp((z - TZ0) / CEL, 0, TNZ - 0.001);
    const i = Math.floor(u), j = Math.floor(v), fx = u - i, fz = v - j, k = j * (TNX + 1) + i, A = this.alturas;
    const a = A[k], b = A[k + 1], c = A[k + TNX + 1], d = A[k + TNX + 2];
    return fx + fz <= 1 ? a + (b - a) * fx + (c - a) * fz : d + (c - d) * (1 - fx) + (b - d) * (1 - fz);
  }

  /** O que há debaixo de um ponto na altura y. Reaproveita `out` para não criar lixo. */
  chao(x: number, z: number, y: number, out: Chao = { y: 0, tipo: 'terra', via: -1, salto: -1 }): Chao {
    let melhor = -Infinity;
    out.via = -1; out.salto = -1; out.tipo = 'terra';
    for (const r of this.gradeRampa.at(x, z)) {
      const s = Math.sin(r.yaw), c = Math.cos(r.yaw), dx = x - r.x, dz = z - r.z, f = dx * s + dz * c, l = dx * c - dz * s;
      if (f < 0 || f > r.comp || Math.abs(l) > r.larg / 2) continue;
      const h = lerp(r.y0, r.y1, f / r.comp);
      if (h <= y + 1.3 && h > melhor) { melhor = h; out.tipo = 'rampa'; out.salto = r.salto; }
    }
    for (const g of this.gradeSeg.at(x, z)) {
      const f = (x - g.ax) * g.dx + (z - g.az) * g.dz;
      if (f < -1 || f > g.len + 1) continue;
      if (Math.abs((x - g.ax) * -g.dz + (z - g.az) * g.dx) > g.meia + 0.6) continue;
      const h = lerp(g.ay, g.by, clamp(f / g.len, 0, 1));
      if (h <= y + 2.6 && h > melhor) { melhor = h; out.tipo = 'pista'; out.via = g.via; out.salto = -1; }
    }
    if (melhor > -Infinity) {
      const t = out.via >= 0 && this.vias[out.via].tipo !== 'tunel' ? this.terreno(x, z) : -99;
      if (t > melhor + 0.4 && t <= y + 1.2) { melhor = t; out.tipo = 'terra'; out.via = -1; }
      out.y = melhor;
      return out;
    }
    const h = this.terreno(x, z);
    out.y = h;
    if (h < -1.2) out.tipo = 'agua';
    return out;
  }

  /** Via mais próxima, para recolocar o carro na pista. */
  viaPerto(x: number, z: number, y: number, raio = 220) {
    let m: { via: Via; s: number; lado: number; d: number } | null = null;
    this.gradeSeg.near(x, z, raio, (g) => {
      const t = clamp(((x - g.ax) * g.dx + (z - g.az) * g.dz) / g.len, 0, 1), px = g.ax + g.dx * g.len * t, pz = g.az + g.dz * g.len * t;
      const d = Math.hypot(x - px, z - pz) + Math.abs(lerp(g.ay, g.by, t) - y) * 1.2;
      if (!m || d < m.d) m = { via: this.vias[g.via], s: g.s + t * g.len, lado: (x - px) * -g.dz + (z - pz) * g.dx, d };
    });
    return m as { via: Via; s: number; lado: number; d: number } | null;
  }

  noPerto(x: number, z: number): string {
    let m = '', d = Infinity;
    for (const id in NOS) { const n = NOS[id], q = (n.x - x) ** 2 + (n.z - z) ** 2; if (q < d) { d = q; m = id; } }
    return m;
  }

  /** Caminho mais curto entre cruzamentos. `evita` encarece vias já usadas, para variar rotas. */
  rota(de: string, para: string, evita?: Set<number>): { via: number; direto: boolean }[] {
    const custo: Record<string, number> = { [de]: 0 }, veio: Record<string, { via: number; de: string }> = {}, feito = new Set<string>(), B = NOS[para];
    for (;;) {
      let m = '', f = Infinity;
      for (const n in custo) if (!feito.has(n)) { const c = custo[n] + Math.hypot(NOS[n].x - B.x, NOS[n].z - B.z) * 0.9; if (c < f) { f = c; m = n; } }
      if (!m) return [];
      if (m === para) break;
      feito.add(m);
      for (const l of this.ligacoes[m]) {
        const v = this.vias[l.via], c = custo[m] + v.len * (v.tipo === 'rua' ? 1.15 : v.tipo === 'servico' ? 1.5 : 1) * (evita?.has(l.via) ? 1.7 : 1);
        if (c < (custo[l.outro] ?? Infinity)) { custo[l.outro] = c; veio[l.outro] = { via: l.via, de: m }; }
      }
    }
    const r: { via: number; direto: boolean }[] = [];
    for (let n = para; n !== de; n = veio[n].de) r.unshift({ via: veio[n].via, direto: this.vias[veio[n].via].a === veio[n].de });
    return r;
  }

  // ------------------------------------------------------------ paredes
  private parede(ax: number, az: number, bx: number, bz: number, y0: number, y1: number, quebra: boolean) {
    const l = Math.hypot(bx - ax, bz - az);
    if (l < 0.01) return;
    const p: Parede = { ax, az, bx, bz, nx: -(bz - az) / l, nz: (bx - ax) / l, y0, y1, quebra, id: this.paredes.length };
    this.paredes.push(p);
    this.gradePar.add(Math.min(ax, bx) - 2, Math.min(az, bz) - 2, Math.max(ax, bx) + 2, Math.max(az, bz) + 2, p);
  }
  private caixa(x: number, z: number, yaw: number, w: number, d: number, y0: number, y1: number, quebra = false) {
    const s = Math.sin(yaw), c = Math.cos(yaw), q = [[-w / 2, -d / 2], [w / 2, -d / 2], [w / 2, d / 2], [-w / 2, d / 2]].map(([l, f]) => [x + l * c + f * s, z - l * s + f * c]);
    for (let i = 0; i < 4; i++) this.parede(q[i][0], q[i][1], q[(i + 1) % 4][0], q[(i + 1) % 4][1], y0, y1, quebra);
  }
  private montaParedes() {
    for (const v of this.vias) {
      const folga = (n: string) => (v.tipo === 'tunel' ? this.boca(v, n) : n === 'mocangue' ? (v.tipo === 'ponte' ? 30 : 26) : v.tipo === 'ponte' ? 4 : this.raioNo[n] + 5);
      const solida = v.tipo === 'tunel', sempre = solida || v.tipo === 'ponte' || v.tipo === 'servico';
      const ini = folga(v.a), fim = v.len - folga(v.b);
      for (const l of [-1, 1]) for (let s = ini; s < fim - 1; s += PASSO) {
        const e = Math.min(fim, s + PASSO), p = this.ponto(v, s, l * (v.meia + 0.3)), q = this.ponto(v, e, l * (v.meia + 0.3));
        if (!sempre) {
          const f = this.ponto(v, s, l * (v.meia + 20));
          const queda = p.y - this.terreno(f.x, f.z);
          if (v.tipo === 'serra' ? queda < 2.5 || Math.floor(s / 40) % 6 === 5 : v.nome !== 'Acesso do Caju' || queda < 4) continue;
        }
        if (!solida && (!this.livre(p.x, p.z, 0.4, v.i, p.y) || !this.livre(q.x, q.z, 0.4, v.i, q.y))) continue;
        this.parede(p.x, p.z, q.x, q.z, Math.min(p.y, q.y) - 1, Math.max(p.y, q.y) + (solida ? 6.5 : 1.15), !solida);
      }
    }
  }

  // ------------------------------------------------------------ saltos, serviços, pátios
  via(nome: string, a?: string) {
    const v = this.vias.find((q) => q.nome === nome && (!a || q.a === a));
    if (!v) throw new Error(`via desconhecida: ${nome} ${a ?? ''}`);
    return v;
  }
  private rampa(r: Rampa) {
    this.rampas.push(r);
    const e = r.comp + r.larg;
    this.gradeRampa.add(r.x - e, r.z - e, r.x + e, r.z + e, r);
  }
  objeto(tipo: TipoObj, x: number, z: number, yaw: number, r: number, alt: number, y?: number, n = -1) {
    const o: Objeto = { id: this.objetos.length, tipo, x, y: y ?? this.chao(x, z, 200).y, z, yaw, r, alt, n };
    this.objetos.push(o);
    this.gradeObj.add(x - r - 1, z - r - 1, x + r + 1, z + r + 1, o);
    return o;
  }
  private montaEspeciais() {
    // Super saltos: [rua, cruzamento de origem, fração do trecho, lado, altura, sentido]
    const S: [string, string, number, number, number, number][] = [
      ['Avenida Presidente Vargas', 'vargas1', 0.3, 1, 3.2, 1], ['Avenida Rio Branco', 'gamboa3', 0.2, -1, 3, 1], ['Rua do Riachuelo', 'lapa1', 0.3, 1, 2.8, 1],
      ['Avenida Rodrigues Alves', 'caju3', 0.25, -1, 3.4, 1], ['Rua de Santana', 'uruguaiana1', 0.25, 1, 2.8, 1],
      ['Aterro do Flamengo', 'lapa5', 0.35, -1, 3.6, 1], ['Avenida Atlântica', 'leme', 0.2, -1, 3.2, 1], ['Avenida Vieira Souto', 'arpoador', 0.3, -1, 3.2, 1],
      ['Jardim Botânico', 'lagoaN', 0.3, 1, 3, 1], ['Rua do Catete', 'lapa3', 0.3, 1, 3, 1],
      ['Ponte Rio–Niterói', 'ponteO', 0.62, 1, 3.4, 1], ['Ponte Rio–Niterói', 'mocangue', 0.4, -1, 3, 1],
      ['Avenida do Contorno', 'contorno1', 0.3, 1, 3.2, 1], ['Alameda São Boaventura', 'barcas1', 0.3, -1, 3.4, 1], ['Avenida Amaral Peixoto', 'barcas2', 0.25, 1, 3, 1],
      ['Praia de Icaraí', 'praia', 0.3, 1, 3.2, 1], ['Orla de Charitas', 'charitas', 0.3, 1, 3.2, 1], ['Descida do Parque da Cidade', 'mirante', 0.55, 1, 2.6, 1],
      ['Praia de Itacoatiara', 'itacoatiara', 0.3, -1, 3.4, 1], ['Avenida Roberto Silveira', 'icarai2', 0.3, 1, 3, 1],
    ];
    for (const [nome, a, f, lado, alt] of S) {
      const v = this.via(nome, a), p = this.ponto(v, v.len * f, lado * (v.meia - 2.6)), yaw = Math.atan2(p.dx, p.dz), n = this.saltos++;
      const h = this.ponto(v, v.len * f + 15).y;
      this.rampa({ x: p.x, z: p.z, yaw, comp: 15, larg: 5.2, y0: p.y, y1: h + alt, tipo: 'salto', salto: n });
      this.reservas.push([p.x, p.z, 14]);
      const q = this.ponto(v, Math.min(v.len - 8, v.len * f + 44), lado * (v.meia - 2.6));
      this.objeto('placa', q.x, q.z, yaw, 3.4, 3.2, q.y + alt + 0.6, this.placas++);
    }
    // Marcos: caricaturas próprias, com colisão só onde o carro pode encostar.
    const marco = (tipo: Cidade['marcos'][number]['tipo'], x: number, z: number, yaw: number, reserva: number, y = this.terreno(x, z)) => { this.marcos.push({ tipo, x, y, z, yaw }); if (reserva) this.reservas.push([x, z, reserva]); };
    const ca = this.ponto(this.via('Avenida Presidente Vargas', 'vargas4'), 70, -34);
    marco('igreja', ca.x, ca.z, 0, 30); this.caixa(ca.x, ca.z, 0, 22, 30, 0, 30);
    const cat = this.via('Rua do Catete', 'lapa3'), ar = this.ponto(cat, 62), ya = Math.atan2(ar.dx, ar.dz);
    marco('arcos', ar.x, ar.z, ya, 24);
    for (let i = -6; i <= 6; i++) { const l = i * 9 + (i < 0 ? -4.5 : 4.5); if (i === 0) continue; const x = ar.x - ar.dz * l, z = ar.z + ar.dx * l; this.reservas.push([x, z, 14]); this.caixa(x, z, ya, 2.6, 4, 0, 18); }
    marco('disco', 985, 590, 0, 24); this.caixa(985, 590, 0, 7, 7, 0, 9);
    marco('guindaste', 930, -735, 0.5, 0); marco('guindaste', 1010, -742, -0.3, 0); marco('guindaste', 1075, -720, 0.2, 0);
    marco('navio', 985, -672, Math.PI / 2, 0, 0); marco('barca', 800, -40, 0.2, 0, 0); marco('barca', -680, 60, 2.6, 0, 0);
    // Edifício-garagem do Castelo: rampa em dois lances, terraço e salto para a avenida.
    const g = this.ponto(this.via('Rua da Alfândega', 'uruguaiana3'), 95, 34), yg = Math.atan2(g.dx, g.dz), gs = Math.sin(yg), gc = Math.cos(yg);
    const local = (l: number, f: number) => [g.x + l * gc + f * gs, g.z - l * gs + f * gc];
    this.reservas.push([g.x, g.z, 62]);
    this.marcos.push({ tipo: 'garagem', x: g.x, y: 3.8, z: g.z, yaw: yg });
    const [r1x, r1z] = local(13, -60), [tx, tz] = local(0, 0), [sx, sz] = local(-11, 40);
    this.rampa({ x: r1x, z: r1z, yaw: yg, comp: 60, larg: 9, y0: 3.8, y1: 13, tipo: 'acesso', salto: -1 });
    this.rampa({ x: tx, z: tz, yaw: yg, comp: 42, larg: 36, y0: 13, y1: 13, tipo: 'plataforma', salto: -1 });
    this.rampa({ x: sx, z: sz, yaw: yg, comp: 12, larg: 8, y0: 13, y1: 15.6, tipo: 'acesso', salto: -1 });
    // Estaleiro: pátio de contêineres e o cargueiro com rampa dos dois lados.
    const e = [985, -690];
    this.reservas.push([e[0], e[1], 95]);
    this.rampa({ x: e[0] - 95, z: e[1] + 18, yaw: Math.PI / 2, comp: 34, larg: 11, y0: this.terreno(e[0] - 95, e[1] + 18), y1: 11, tipo: 'acesso', salto: -1 });
    this.rampa({ x: e[0] - 35, z: e[1] + 18, yaw: Math.PI / 2, comp: 76, larg: 17, y0: 10.4, y1: 10.4, tipo: 'plataforma', salto: -1 });
    this.rampa({ x: e[0] + 62, z: e[1] + 18, yaw: Math.PI / 2, comp: 30, larg: 11, y0: 9.6, y1: this.terreno(e[0] + 92, e[1] + 18), tipo: 'acesso', salto: -1 });
    const R = new Rng(77);
    for (let i = 0; i < 26; i++) {
      const x = e[0] - 85 + (i % 9) * 22 + R.range(-3, 3), z = e[1] - 40 + Math.floor(i / 9) * 26 + (i >= 9 ? 38 : 0) + R.range(-3, 3);
      if (this.terreno(x, z) < 1.5) continue;
      this.objeto('conteiner', x, z, R.next() < 0.5 ? 0 : Math.PI / 2, 3, 2.7);
    }
    // Pedreira de Pendotiba: área aberta com rampas em círculo.
    const pd = NOS.pendotiba;
    this.reservas.push([pd.x - 70, pd.z - 60, 70]);
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2, x = pd.x - 70 + Math.sin(a) * 34, z = pd.z - 60 + Math.cos(a) * 34, y = this.terreno(x, z);
      this.rampa({ x, z, yaw: a + Math.PI / 2, comp: 13, larg: 7, y0: y - 0.2, y1: y + 3.4, tipo: 'acesso', salto: -1 });
    }
    // Praça do pedágio.
    const pg = this.via('Praça do Pedágio');
    for (let i = -3; i <= 3; i++) if (i) { const p = this.ponto(pg, 40, i * 3.9 - Math.sign(i) * 1.9); this.objeto('cabine', p.x, p.z, Math.atan2(p.dx, p.dz), 0.9, 3, p.y); }
    // Serviços que funcionam em movimento.
    const Q: [TipoServico, string, string, number, number][] = [
      ['oficina', 'Avenida Rio Branco', 'uruguaiana3', 0.5, 1], ['oficina', 'Avenida Atlântica', 'leme', 0.75, 1], ['oficina', 'Avenida do Contorno', 'contorno2', 0.5, 1], ['oficina', 'Orla de Charitas', 'charitas', 0.75, -1],
      ['posto', 'Avenida Rodrigues Alves', 'caju1', 0.5, 1], ['posto', 'Jardim Botânico', 'lagoaN', 0.75, -1], ['posto', 'Rua Marquês do Paraná', 'inga1', 0.5, 1], ['posto', 'Avenida Quintino Bocaiúva', 'saofrancisco', 0.4, -1],
      ['pintura', 'Rua Tiradentes', 'gamboa2', 0.5, 1], ['pintura', 'Avenida Vieira Souto', 'arpoador', 0.7, 1], ['pintura', 'Avenida Amaral Peixoto', 'barreto2', 0.5, 1],
      ['ferrovelho', 'Rua Francisco Bicalho', 'gamboa0', 0.5, 1], ['ferrovelho', 'Rua do Barreto', 'barreto2', 0.5, 1], ['ferrovelho', 'Rua do Humaitá', 'lagoaL', 0.5, 1],
    ];
    for (const [tipo, nome, a, f, lado] of Q) {
      const v = this.via(nome, a), p = this.ponto(v, v.len * f, lado * (v.meia + 5));
      this.servicos.push({ id: this.servicos.length, tipo, x: p.x, y: p.y, z: p.z, yaw: Math.atan2(p.dx, p.dz) });
      this.reservas.push([p.x, p.z, 20]);
    }
  }

  /** Até onde dá para ir de um ponto a outro sem entrar numa parede sólida (0 a 1). Usado pela câmera. */
  alcance(x0: number, z0: number, x1: number, z1: number, y: number) {
    let t = 1;
    const dx = x1 - x0, dz = z1 - z0;
    this.gradePar.near((x0 + x1) / 2, (z0 + z1) / 2, Math.hypot(dx, dz) / 2 + 1, (p) => {
      if (p.quebra || p.y1 < y || p.y0 > y + 1) return;
      const ex = p.bx - p.ax, ez = p.bz - p.az, det = dx * ez - dz * ex;
      if (Math.abs(det) < 1e-6) return;
      const a = ((p.ax - x0) * ez - (p.az - z0) * ex) / det, b = ((p.ax - x0) * dz - (p.az - z0) * dx) / det;
      if (a > 0 && a < t && b >= -0.02 && b <= 1.02) t = a;
    });
    return t;
  }

  livre(x: number, z: number, folga: number, semVia = -1, y = NaN) {
    let ok = true;
    this.gradeSeg.near(x, z, folga + 18, (g) => {
      if (!ok || g.via === semVia) return;
      if (g.tipo === 'tunel' && Math.min(g.s, this.vias[g.via].len - g.s) > 40) return;
      const t = clamp((x - g.ax) * g.dx + (z - g.az) * g.dz, 0, g.len);
      if (Math.abs(lerp(g.ay, g.by, t / g.len) - y) > 5) return;
      if (Math.hypot(x - g.ax - g.dx * t, z - g.az - g.dz * t) < g.meia + folga) ok = false;
    });
    return ok;
  }

  // ------------------------------------------------------------ prédios
  private montaPredios() {
    const R = new Rng(2026), ocup = new Grid<Predio>(40);
    const altura: Record<Regiao, [number, number]> = { centro: [16, 74], zonasul: [18, 40], niteroi: [12, 46], morros: [6, 14], ponte: [6, 10] };
    for (const v of this.vias) {
      if (v.tipo === 'ponte' || v.tipo === 'servico' || v.tipo === 'tunel' || v.tipo === 'serra' || v.nome === 'Acesso do Caju' || v.nome === 'Praça do Pedágio' || v.nome === 'Aterro do Flamengo') continue;
      for (const lado of [-1, 1]) {
        let s = this.raioNo[v.a] + 7;
        while (s < v.len - this.raioNo[v.b] - 12) {
          const w = R.range(13, 27), d = R.range(12, 20), p = this.ponto(v, s + w / 2, lado * (v.meia + 5.5 + d / 2));
          s += w + (R.next() < 0.22 ? R.range(5, 9) : R.range(0.6, 2));
          const yaw = Math.atan2(p.dx, p.dz), sn = Math.sin(yaw), c = Math.cos(yaw);
          // Do lado do mar não se constrói: a orla fica aberta para a praia.
          const vista = this.ponto(v, s - w / 2, lado * (v.meia + 66)), beira = this.ponto(v, s - w / 2, lado * (v.meia + 40));
          if (this.terreno(vista.x, vista.z) < 1.5 || this.terreno(beira.x, beira.z) < 1.5) continue;
          let ok = true, lo = Infinity, hi = -Infinity;
          // Lado longo ao longo da rua: w vai no eixo da frente do prédio (f), d no lateral (l).
          for (const [l, f] of [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5], [0, 0], [0.5, 0], [-0.5, 0]]) {
            const x = p.x + l * d * c + f * w * sn, z = p.z - l * d * sn + f * w * c, h = this.terreno(x, z);
            lo = Math.min(lo, h); hi = Math.max(hi, h);
            if (!this.livre(x, z, 3.2, l * lado < 0 ? v.i : -1)) ok = false;
            for (const [rx, rz, rr] of this.reservas) if (Math.hypot(x - rx, z - rz) < rr) ok = false;
          }
          if (!ok || lo < 2 || hi - lo > 6) continue;
          const raio = Math.hypot(w, d) / 2;
          ocup.near(p.x, p.z, raio + 18, (o) => { if (ok && toca(p.x, p.z, yaw, d, w, o.x, o.z, o.yaw, o.w, o.d)) ok = false; });
          if (!ok) continue;
          const [a0, a1] = altura[v.regiao], nobre = v.tipo === 'expressa' || v.tipo === 'avenida' ? 1.15 : 0.8;
          const h = Math.round((a0 + (a1 - a0) * R.next() ** 1.7) * nobre / 3.2) * 3.2;
          const b: Predio = { x: p.x, z: p.z, w: d, d: w, h: h + (hi - lo), yaw, y: lo - 0.5, estilo: R.int(4), cor: R.int(1000) };
          this.predios.push(b);
          ocup.add(p.x - raio, p.z - raio, p.x + raio, p.z + raio, b);
          this.caixa(b.x, b.z, yaw, b.w, b.d, b.y - 2, b.y + b.h, false);
        }
      }
    }
  }

  // ------------------------------------------------------------ objetos quebráveis
  private montaObjetos() {
    const R = new Rng(515);
    const naPraia = new Set(['Avenida Atlântica', 'Avenida Vieira Souto', 'Avenida Delfim Moreira', 'Praia de Icaraí', 'Praia de Itacoatiara', 'Orla de Charitas', 'Enseada de Botafogo', 'Aterro do Flamengo', 'Avenida Quintino Bocaiúva']);
    const cabe = (x: number, z: number, y: number, via: number) => {
      if (!this.livre(x, z, 1.2, via) || Math.abs(this.terreno(x, z) - y) > 3) return false;
      for (const r of this.rampas) if (Math.hypot(x - r.x, z - r.z) < 26) return false;
      for (const s of this.servicos) if (Math.hypot(x - s.x, z - s.z) < 15) return false;
      return true;
    };
    for (const v of this.vias) {
      if (v.tipo === 'tunel' || v.tipo === 'servico') continue;
      const ini = this.raioNo[v.a] + 6, fim = v.len - this.raioNo[v.b] - 6, praia = naPraia.has(v.nome);
      if (v.tipo === 'ponte') {
        for (let s = 20; s < v.len - 20; s += 44) for (const l of [-1, 1]) { const p = this.ponto(v, s, l * (v.meia - 0.5)); this.objeto('poste', p.x, p.z, Math.atan2(p.dx, p.dz) + (l > 0 ? Math.PI : 0), 0.3, 9, p.y); }
        continue;
      }
      let k = 0;
      for (let s = ini; s < fim; s += 13, k++) for (const l of [-1, 1]) {
        const p = this.ponto(v, s + (l > 0 ? 6 : 0), l * (v.meia + 2)), yaw = Math.atan2(p.dx, p.dz);
        if (!cabe(p.x, p.z, p.y, v.i)) continue;
        if (k % 3 === 0) this.objeto('poste', p.x, p.z, yaw + (l > 0 ? Math.PI : 0), 0.3, 8.5, p.y - 0.2);
        else if (v.tipo === 'serra') { if (k % 3 === 1) this.objeto('arvore', p.x - p.dz * l * 5, p.z + p.dx * l * 5, R.range(0, 6), 0.6, 7); }
        else if (praia && k % 6 === 4 && l === (v.nome === 'Orla de Charitas' ? 1 : -1)) this.objeto('quiosque', p.x - p.dz * l * 3, p.z + p.dx * l * 3, yaw, 1.9, 3);
        else if (k % 3 === 1) this.objeto(praia ? 'palmeira' : 'arvore', p.x, p.z, R.range(0, 6), 0.5, praia ? 9 : 6, p.y - 0.2);
        else if (R.next() < 0.25) this.objeto('lixeira', p.x, p.z, yaw, 0.6, 1.2, p.y);
      }
    }
    // Portões amarelos: 100, espalhados pelas calçadas de todas as regiões.
    const cand = this.vias.filter((v) => v.len > 90 && v.tipo !== 'tunel' && v.tipo !== 'ponte' && v.tipo !== 'servico');
    for (let t = 0; this.portoes < 100 && t < 4000; t++) {
      const v = cand[t % cand.length], l = R.next() < 0.5 ? -1 : 1, p = this.ponto(v, R.range(ini0(v, this), v.len - ini0(v, this)), l * (v.meia + 2.9));
      if (!this.livre(p.x, p.z, 2, v.i) || Math.abs(this.terreno(p.x, p.z) - p.y) > 2.2) continue;
      let ok = true;
      this.gradeObj.near(p.x, p.z, 16, (o) => { if ((o.tipo === 'portao' && Math.hypot(o.x - p.x, o.z - p.z) < 60) || Math.hypot(o.x - p.x, o.z - p.z) < 3.4) ok = false; });
      for (const r of this.rampas) if (Math.hypot(p.x - r.x, p.z - r.z) < 26) ok = false;
      if (ok) this.objeto('portao', p.x, p.z, Math.atan2(p.dx, p.dz), 1.9, 1.7, p.y - 0.1, this.portoes++);
    }
    // Placas no chão: completam as 40.
    for (let t = 0; this.placas < 40 && t < 4000; t++) {
      const v = cand[(t * 7) % cand.length], l = R.next() < 0.5 ? -1 : 1, p = this.ponto(v, R.range(0.3, 0.7) * v.len, l * (v.meia + 3));
      let ok = this.livre(p.x, p.z, 2, v.i) && Math.abs(this.terreno(p.x, p.z) - p.y) < 2;
      this.gradeObj.near(p.x, p.z, 200, (o) => { if (o.tipo === 'placa' && Math.hypot(o.x - p.x, o.z - p.z) < 170) ok = false; });
      if (ok) this.objeto('placa', p.x, p.z, Math.atan2(p.dx, p.dz), 2.6, 3.6, p.y, this.placas++);
    }
  }

  regiao(x: number, z: number): Regiao {
    if (x > -740 && x < 780 && z < 300) return 'ponte';
    if (x < 0) return z < 200 ? 'centro' : 'zonasul';
    return z < 640 && !(x > 1560 && z > 420) ? 'niteroi' : 'morros';
  }
}

const ini0 = (v: Via, c: Cidade) => Math.min(v.len * 0.4, Math.max(c.raioNo[v.a], c.raioNo[v.b]) + 12);

/** Dois retângulos girados se tocam? */
function toca(ax: number, az: number, ay: number, aw: number, ad: number, bx: number, bz: number, by: number, bw: number, bd: number) {
  const E = [[Math.cos(ay), -Math.sin(ay)], [Math.sin(ay), Math.cos(ay)], [Math.cos(by), -Math.sin(by)], [Math.sin(by), Math.cos(by)]], H = [aw / 2, ad / 2, bw / 2, bd / 2];
  for (const e of E) {
    let r = 0;
    for (let i = 0; i < 4; i++) r += H[i] * Math.abs(E[i][0] * e[0] + E[i][1] * e[1]);
    if (Math.abs((bx - ax) * e[0] + (bz - az) * e[1]) > r) return false;
  }
  return true;
}

export const nos: Record<string, No> = NOS;
