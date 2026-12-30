import { Fichas, GradeCompacta, type Perto } from './compacta.ts';
import { Paredes } from './paredes.ts';
import { FAMOSOS, MOLDES, type Especial } from './edificios.ts';
import { clamp, Grid, hash, lerp, Rng } from '../core/util.ts';
import { TIPOS, type Planta, type No, type Regiao, type Tipo } from './ruas.ts';

export interface Segmento { ax: number; ay: number; az: number; bx: number; by: number; bz: number; dx: number; dz: number; len: number; s: number; meia: number; via: number; tipo: Tipo; /** Posição na rua. */ k: number }
export interface Via {
  i: number; a: string; b: string; tipo: Tipo; nome: string; regiao: Regiao; meia: number; faixas: number; limite: number;
  px: number[]; py: number[]; pz: number[]; s: number[]; len: number;
  /** Mão única, de a para b. Pista elevada: não assenta o terreno e tem mureta. */
  mao?: boolean; alto?: boolean;
  /** Sobra de uma avenida partida pelas ruas de bairro. */
  corte?: boolean;
}
/** Muro de frente de lote: de a até b, com o pé em `y`. `vao`: onde fica o portão, de 0 a 1. */
export interface Muro { ax: number; az: number; bx: number; bz: number; y: number; h: number; cor: number; vao: number }
export interface Parede { ax: number; az: number; bx: number; bz: number; nx: number; nz: number; y0: number; y1: number; quebra: boolean; id: number }
export interface Predio { x: number; z: number; w: number; d: number; h: number; yaw: number; y: number; estilo: number; cor: number; casa?: boolean;
  /** Contorno, quando não é um retângulo: x e z a partir do centro, com o lado de fora à direita de quem anda. */ forma?: number[];
  tipo?: Especial }
/** Modelo pronto posto no mapa, com a frente virada para `yaw`. `base`: até onde desce o alicerce. */
export interface Modelo { m: string; nome: string; x: number; y: number; z: number; yaw: number; sx: number; sy: number; sz: number; base: number; w: number; d: number; famoso?: boolean; placa?: [number, number, number] }
export type TipoObj = 'poste' | 'arvore' | 'palmeira' | 'quiosque' | 'cone' | 'placa' | 'portao' | 'lixeira' | 'conteiner' | 'cabine' | 'barril' | 'seta' | 'salto' | 'sombreiro' | 'ipe' | 'orelhao' | 'banca' | 'ponto' | 'barraca';
/** `esc`: tamanho em relação ao modelo. `var`: qual das cores ou espécies. */
export interface Objeto { id: number; tipo: TipoObj; x: number; y: number; z: number; yaw: number; r: number; alt: number; n: number; esc?: number; var?: number }
/** Fachadas, na ordem de `estilo` em Predio. */
export const VARANDA = 0, VIDRO = 1, SOBRADO = 2, COBOGO = 3, PASTILHA = 4, REPARTICAO = 5, DECO = 6, FAVELA = 7, GRADE = 8, FUME = 9;
export interface Rampa { x: number; z: number; yaw: number; comp: number; larg: number; y0: number; y1: number; tipo: 'salto' | 'plataforma' | 'acesso'; salto: number }
export type TipoServico = 'oficina' | 'posto' | 'pintura' | 'ferrovelho';
export interface Servico { id: number; tipo: TipoServico; x: number; y: number; z: number; yaw: number }
export interface Chao { y: number; tipo: 'terra' | 'pista' | 'rampa' | 'agua'; via: number; salto: number }

/** `quina`: pedaço que entra por baixo da rua vizinha, só para não sobrar buraco na esquina. */
export interface Calcada { s: number; e: number; lado: number; larg: number; quina?: boolean }

const PASSO = 8, LARG_CALCADA = 4.4;
/** Número dos portões que abrem um atalho. */
export const ATALHO = -2;
/** Largura da rampinha que desce da calçada até o terreno. */
export const BEIRA = 2;
/** Quanto a calçada fica acima da pista. */
export const ALT_CALCADA = 0.1;
export const CEL = 12;
/** `var` do poste de via expressa e ponte, que não tem cruzeta nem fios. */
export const EXPRESSA = 9;
/** Bytes guardados em base64. */
export function bytes(b64: string) { const s = atob(b64), u = new Uint8Array(s.length); for (let i = 0; i < u.length; i++) u[i] = s.charCodeAt(i); return u; }
/** A oeste desta linha é o lado do Rio; a leste, Niterói. */
const RIO = -4600;
/** No Rio, a sul desta linha é a Zona Sul: Aterro, Flamengo, Botafogo, Urca e Copacabana. */
const SUL = 3450;

export class Cidade {
  vias: Via[] = [];
  gradeSeg: Perto<Segmento> = new Grid<Segmento>(40);
  /** Vias que saem de cada cruzamento. */
  ligacoes: Record<string, { via: number; outro: string }[]> = {};
  raioNo: Record<string, number> = {};
  /** Grade do terreno: canto e número de quadrados. */
  readonly tx0: number; readonly tz0: number; readonly tnx: number; readonly tnz: number;
  alturas: Float32Array;
  buracos = new Set<number>();
  /** As paredes invisíveis das batidas, guardadas só em números. Quem só desenha não as tem. */
  readonly gradePar = new Paredes();
  predios!: Fichas<Predio>;
  modelos: Modelo[] = [];
  objetos!: Fichas<Objeto>;
  gradeObj: Perto<Objeto> = new Grid<Objeto>(24);
  /** Só durante a montagem: depois viram as listas compactas acima. */
  private novosP: Predio[] = []; private novosO: Objeto[] = [];
  /** Fiação de poste a poste, nas ruas estreitas: as duas pontas. */
  fios: number[][] = [];
  rampas: Rampa[] = [];
  gradeRampa = new Grid<Rampa>(40);
  servicos: Servico[] = [];
  marcos: { tipo: 'guindaste' | 'navio' | 'arcos' | 'barca' | 'amanha' | 'roda' | 'catedral' | 'apoteose' | 'pracinhas' | 'mam' | 'outeiro' | 'palace' | 'forte' | 'posto' | 'bondinho'; x: number; y: number; z: number; yaw: number;
    /** Outra ponta do cabo do bondinho. */ ate?: [number, number, number] }[] = [];
  placas = 0;
  portoes = 0;
  /** Lugares guardados para marcos, rampas e serviços: x, z e raio. */
  private reservas = new Grid<[number, number, number]>(60);
  private reserva(x: number, z: number, r: number) { this.reservas.add(x - r, z - r, x + r, z + r, [x, z, r]); }
  private reservado(x: number, z: number) { for (const [rx, rz, r] of this.reservas.at(x, z)) if ((x - rx) ** 2 + (z - rz) ** 2 < r * r) return true; return false; }
  readonly mapa: Planta;
  readonly nos: Record<string, No>;
  private verde!: Uint8Array;
  private nome: Record<number, string> = {};
  /** A cidade está pronta: troca os objetos soltos por vetores e larga o que só servia para montar. Ruas, prédios e objetos ocupavam 58 MB assim. */
  private compacta() {
    this.ocup = new Grid(40); this.quintais = []; this.reservas = new Grid(60); this.gradeAtalho = null; this.passeios.clear(); this.gradePar.fecha();
    if (this.soDesenho) { this.novosO = []; this.gradeObj = new Grid(24); this.largs.clear(); } // quem só monta quarteirões não usa os objetos
    this.predios = fichasPredio(this.novosP); this.objetos = fichasObjeto(this.novosO); this.novosP = []; this.novosO = [];
    // Um trecho é só a rua e a posição nela: o resto se refaz a partir da rua.
    const via: number[] = [], pos: number[] = [], num = new Map<number, number>(); for (const v of this.vias) { num.set(v.i, via.length); for (let k = 0; k < v.px.length - 1; k++) { via.push(v.i); pos.push(k); } }
    const V = Uint16Array.from(via), K = Uint16Array.from(pos), S = this.gradeSeg as Grid<Segmento>, O = this.gradeObj as Grid<Objeto>;
    this.gradeSeg = new GradeCompacta(S.numeros((g) => num.get(g.via)! + g.k), S.cell, (id) => trecho(this.vias[V[id]], K[id]), 3000);
    this.gradeObj = new GradeCompacta(O.numeros((o) => o.id), O.cell, (id) => this.objetos.de(id), 1500);
  }
  private idNo(i: number) { return this.nome[i] ?? `n${i}`; }

  private readonly soDesenho: boolean;
  /** `soDesenho`: para o processo que só monta quarteirões, sem paredes. */
  constructor(mapa: Planta, soDesenho = false) {
    this.soDesenho = soDesenho;
    this.mapa = mapa;
    [this.tx0, this.tz0, this.tnx, this.tnz] = mapa.grade;
    this.alturas = new Float32Array((this.tnx + 1) * (this.tnz + 1));
    for (const [nome, i] of Object.entries(mapa.lugares)) this.nome[i] = nome;
    this.nos = Object.fromEntries(mapa.nos.map(([x, z, y], i) => [this.idNo(i), { x, z, y, r: (x < RIO ? 'rio' : 'niteroi') as Regiao }]));
    this.montaVias(mapa); this.montaRelevo(mapa);
    this.montaParedes();
    this.favela = mapa.epoca ? bytes(mapa.epoca.favela) : null;
    this.montaEspeciais(); this.montaPrediosReais(mapa); this.montaFavelas(mapa);
    this.montaLotes(); this.montaPredios(); if (mapa.epoca) this.montaMiolos();
    this.montaObjetos(); this.montaSinais();
    this.compacta();
  }

  // ------------------------------------------------------------ do mapa para o jogo
  private montaVias(r: Planta) {
    for (const id in this.nos) { this.ligacoes[id] = []; this.raioNo[id] = 0; }
    r.trechos.forEach((t, i) => {
      const px = t.pts.map((p) => p[0]), pz = t.pts.map((p) => p[1]), py = t.pts.map((p) => p[2]), s = [0];
      for (let k = 1; k < px.length; k++) s.push(s[k - 1] + Math.max(0.01, Math.hypot(px[k] - px[k - 1], pz[k] - pz[k - 1])));
      this.registra({ i, a: this.idNo(t.a), b: this.idNo(t.b), tipo: t.tipo, nome: t.nome, regiao: t.nome.startsWith('Ponte') ? 'ponte' : px[0] < RIO ? 'rio' : 'niteroi', meia: t.meia, faixas: t.faixas, limite: TIPOS[t.tipo].limite, px, py, pz, s, len: s[s.length - 1], mao: !!t.mao, alto: !!t.alto, corte: !!t.corte });
    });
  }
  private montaRelevo(r: Planta) {
    const h = new Int16Array(bytes(r.alturas).buffer);
    for (let i = 0; i < h.length; i++) this.alturas[i] = h[i] / 20;
    this.verde = bytes(r.verde); this.inventa = r.inventa ? bytes(r.inventa) : null;
    this.abreBocas();
  }
  /** O quadrado do terreno é mata, parque ou gramado? */
  ehVerde(i: number, j: number) { return (this.verde[j * Math.ceil(this.tnx / 8) + (i >> 3)] >> (i & 7) & 1) === 1; }
  private inventa: Uint8Array | null = null;
  /** Em Niterói o mapa aberto só traz uma parte dos prédios: ali se completa em todo lugar que não seja praça ou parque. */
  private podeInventar(x: number, z: number) { const i = Math.floor((x - this.tx0) / CEL), j = Math.floor((z - this.tz0) / CEL); return !this.inventa || (!!this.mapa.epoca && x > RIO && !this.ehVerde(i, j)) || ((this.inventa[j * Math.ceil(this.tnx / 8) + (i >> 3)] >> (i & 7)) & 1) === 1; }
  /** Miolo de trevo: perto de rodovia ou alça e longe de rua comum. É gramado, não calçamento. */
  ehTrevo(x: number, z: number) {
    let r = Infinity, c = Infinity;
    this.gradeSeg.near(x, z, 80, (g) => { const t = clamp((x - g.ax) * g.dx + (z - g.az) * g.dz, 0, g.len), d = Math.hypot(x - g.ax - g.dx * t, z - g.az - g.dz * t); if (g.tipo === 'rodovia' || g.tipo === 'alca') r = Math.min(r, d); else c = Math.min(c, d); });
    return r < 70 && c > 26;
  }
  /** Cruzamento comum, plano e com semáforo. Esquina de rua de bairro não tem. Entradas de viaduto e de rodovia ficam de fora. */
  praca(no: string) {
    let r = this.pracas.get(no);
    if (r === undefined) this.pracas.set(no, (r = (this.ligacoes[no].every((l) => this.vias[l.via].tipo !== 'local') || this.ligacoes[no].filter((l) => this.vias[l.via].tipo !== 'local').length > 2) && this.ligacoes[no].every((l) => { const v = this.vias[l.via]; return !v.alto && v.tipo !== 'rodovia' && v.tipo !== 'alca' && Math.abs(this.ponto(v, v.a === no ? 6 : v.len - 6).inclina) < 0.035; })));
    return r;
  }
  private pracas = new Map<string, boolean>();
  /** Onde o passeio começa: na ponte, chegando a Niterói. */
  inicio() { return this.vias.find((v) => v.a === 'ponte')!; }
  /** Avenidas compridas, da mais longa para a mais curta. */
  private avenidas() { return this.vias.filter((v) => !v.alto && !v.corte && (v.tipo === 'avenida' || v.tipo === 'expressa' || v.tipo === 'rua') && v.len > 150).sort((a, b) => b.len - a.len); }
  private montaEspeciais() {
    const av = this.avenidas();
    // Marcos: caricaturas próprias, no canto livre mais perto do lugar de verdade. Largura e fundo são os da base, onde o carro bate.
    const marco = (tipo: Cidade['marcos'][number]['tipo'], x0: number, z0: number, yaw: number, folga: number, w: number, d: number, alt: number) => {
      for (let r = 0; r < 220; r += 8) for (let a = 0; a < 6.28; a += r ? 0.4 : 9) {
        const x = x0 + Math.sin(a) * r, z = z0 + Math.cos(a) * r, y = this.terreno(x, z);
        if (y < 2.5 || !this.livre(x, z, folga)) continue;
        this.marcos.push({ tipo, x, y, z, yaw }); this.reserva(x, z, folga + 8); if (w) this.caixa(x, z, yaw, w, d, y - 2, y + alt); return;
      }
    };
    for (const f of FAMOSOS) this.famoso(f);
    marco('amanha', -6785, 1122, 0.35, 20, 24, 96, 14);          // museu no píer Mauá
    marco('roda', -8950, 1010, 1.15, 16, 12, 9, 8);              // roda-gigante do Porto
    marco('catedral', -6918, 2936, 0, 30, 42, 42, 50);
    marco('apoteose', -8462, 3270, 0.3, 15, 0, 0, 0);
    // Arcos da Lapa: atravessam a avenida; onde passa carro não há pé de arco.
    const la = this.viaPerto(-6846, 3184, this.terreno(-6846, 3184), 160);
    if (la) { const p = this.ponto(la.via, la.s), yaw = Math.atan2(p.dx, p.dz); this.marcos.push({ tipo: 'arcos', x: p.x, y: p.y, z: p.z, yaw }); for (const l of this.pesDosArcos(p.x, p.y, p.z, yaw)) { this.reserva(l[0], l[1], 13); this.caixa(l[0], l[1], yaw, 2.6, 4, p.y - 3, p.y + 18); } this.reserva(p.x, p.z, 20); }
    // Zona Sul
    marco('mam', -5990, 3290, 0.25, 22, 26, 88, 12);
    marco('pracinhas', -5897, 3490, 0.2, 14, 10, 10, 30);
    marco('outeiro', -6440, 4210, 0.6, 11, 14, 14, 16);
    marco('palace', -6790, 9120, -0.62, 24, 22, 64, 30);
    marco('forte', -7560, 11310, 0.3, 20, 24, 24, 8);
    for (const [x, z] of [[-5640, 8960], [-6330, 9120], [-6990, 9540], [-7400, 9960], [-7640, 10420], [-7700, 10860]]) marco('posto', x, z, 0.9, 3, 4, 4, 7);
    // Bondinho: da Praia Vermelha ao Morro da Urca, e dali ao Pão de Açúcar. As estações ficam no ponto mais alto por perto.
    const topo = (x0: number, z0: number, r: number) => { let m = [x0, this.terreno(x0, z0), z0]; for (let a = -r; a <= r; a += CEL) for (let b = -r; b <= r; b += CEL) { const h = this.terreno(x0 + a, z0 + b); if (h > m[1]) m = [x0 + a, h, z0 + b]; } return m as [number, number, number]; };
    const urca = topo(-4760, 7500, 180), pao = topo(-4236, 7198, 160), pv: [number, number, number] = [-5290, this.terreno(-5290, 7850), 7850];
    for (const [a, b] of [[pv, urca], [urca, pao]]) this.marcos.push({ tipo: 'bondinho', x: a[0], y: a[1], z: a[2], yaw: Math.atan2(b[0] - a[0], b[2] - a[2]), ate: b });
    // Cais do Caju: guindastes virados para o mar, com navio encostado; na baía, navios fundeados e as barcas.
    for (const [x, z] of [[-9640, -900], [-9930, -560], [-10190, -250]]) marco('guindaste', x, z, 0.85, 9, 0, 0, 0);
    for (const [tipo, x, z, yaw] of [['navio', -9560, -590, -0.72], ['navio', -3750, -1130, 1.3], ['navio', -5600, -2420, 1.9], ['navio', -6900, 250, 0.6], ['barca', -4700, 1750, 1.45], ['barca', -2500, 1050, -1.5], ['barca', -3600, 2500, 1.7]] as const) if (this.terreno(x, z) < -2) this.marcos.push({ tipo, x, y: 0, z, yaw });
    // Rampas de salto e serviços nas maiores avenidas de cada lado da baía.
    for (const lado of ['niteroi', 'rio', 'sul'] as const) {
      const l = av.filter((v) => (this.zonaSul(v.px[0], v.pz[0]) ? 'sul' : v.regiao) === lado); if (!l.length) continue;
      l.slice(0, 14).forEach((v, i) => {
        const f = v.mao ? 1 : i % 2 ? -1 : 1, s = v.len * 0.4, p = this.ponto(v, s, f * (v.meia - 2.8)), q = this.ponto(v, s + f * 15);
        if (v.meia < 6 || Math.abs(p.inclina) > 0.03) return;
        this.rampa({ x: p.x, z: p.z, yaw: Math.atan2(p.dx * f, p.dz * f), comp: 15, larg: 4.8, y0: p.y, y1: q.y + 2.8, tipo: 'salto', salto: -1 });
        this.reserva(p.x, p.z, 12);
      });
      const ja = this.servicos.length;
      (['oficina', 'posto', 'pintura', 'ferrovelho', 'oficina', 'posto'] as TipoServico[]).forEach((tipo, i) => {
        const v = l[(i * 3 + 1) % l.length];
        for (const d of [1, -1]) for (const f of [0.68, 0.55, 0.8]) {
          const p = this.ponto(v, v.len * f, d * (v.meia + 5));
          if (this.servicos.length > ja + i || !this.livre(p.x, p.z, 6, v.i) || Math.abs(this.terreno(p.x, p.z) - p.y) > 1.2) continue;
          this.servicos.push({ id: this.servicos.length, tipo, x: p.x, y: p.y, z: p.z, yaw: Math.atan2(p.dx, p.dz) }); this.reserva(p.x, p.z, 16);
        }
      });
    }
  }
  /** Qual das direções (radianos) dá para a rua mais perto. */
  private paraRua(x: number, z: number, l: number[]) {
    const q = l.length > 1 ? this.viaPerto(x, z, this.terreno(x, z), 160) : null; if (!q) return l[0];
    const p = this.ponto(q.via, q.s), k = (a: number) => Math.sin(a) * (p.x - x) + Math.cos(a) * (p.z - z); return l.reduce((a, b) => (k(b) > k(a) + 1e-6 ? b : a));
  }
  /** Na frente dos pontos famosos nada se inventa: x, z, direção, meia largura e alcance. */
  private clareiras: number[][] = [];
  /** Ponto famoso no lugar de verdade. As pistas do jogo são largas: se não couber, ele chega um pouco para o lado ou encolhe. */
  private famoso(f: (typeof FAMOSOS)[number]) {
    const g = [f.frente].flat().map((a) => (a * Math.PI) / 180), yaw = this.paraRua(f.x, f.z, g), s = Math.sin(yaw), c = Math.cos(yaw);
    const cantos = (x: number, z: number, k: number) => { const r: [number, number][] = [], w = f.w * k, d = f.d * k, n = Math.ceil(w / 9), m = Math.ceil(d / 9); for (let i = 0; i <= n; i++) for (let j = 0; j <= m; j++) if (!i || !j || i === n || j === m || (i + j) % 3 === 0) { const l = (i / n - 0.5) * w, q = (j / m - 0.5) * d; r.push([x + l * c + q * s, z - l * s + q * c]); } return r; };
    for (const k of [1, 0.88, 0.76, 0.65]) for (let r = 0; r <= 48; r += 6) for (let a = 0; a < 6.2; a += r ? 0.52 : 9) {
      const x = f.x + Math.sin(a) * r, z = f.z + Math.cos(a) * r, P = cantos(x, z, k), H = P.map((p) => this.terreno(p[0], p[1])), lo = Math.min(...H), hi = Math.max(...H);
      if (f.mar ? r + hi > 0 && r > 0 : lo < 0.6 || P.some((p) => this.reservado(p[0], p[1]) || !this.livre(p[0], p[1], 5))) continue;
      const y = f.mar ? 0 : hi + 0.05 - Math.min(1.3, (hi - lo) * 0.45); this.modelos.push({ m: f.m, nome: f.nome, x, y, z, yaw, sx: k, sy: k, sz: k, base: f.mar ? 0 : lo - 1, w: f.w * k, d: f.d * k, famoso: true });
      this.caixa(x, z, yaw, f.w * k, f.d * k, Math.min(y, lo) - 2, y + f.h * k);
      // Reserva o terreno com uma fila de círculos ao longo do lado maior.
      const [L, M, ux, uz] = f.w > f.d ? [f.w * k, f.d * k, c, -s] : [f.d * k, f.w * k, s, c]; for (let q = -(L - M) / 2; q <= (L - M) / 2 + 0.1; q += Math.max(6, M / 2)) this.reserva(x + ux * q, z + uz * q, M * 0.62 + 2);
      this.clareiras.push([x, z, s, c, f.w * k * 0.5 + 8, f.d * k * 0.5 + 62]);
      return;
    }
  }
  /** Igreja, escola, posto...: o modelo inteiro no lugar do prédio, ou só a frente colada na parede que dá para a rua. Devolve se o prédio comum some. */
  private especial(b: Predio, tipo: Especial, nome: string, lo: number, hi: number) {
    const T = MOLDES[tipo], fr = this.paraRua(b.x, b.z, [0, 1, 2, 3].map((i) => b.yaw + (i * Math.PI) / 2)), giro = Math.abs(Math.sin(fr - b.yaw)) > 0.7, W = giro ? b.d : b.w, D = giro ? b.w : b.d;
    if (T.inteiro) {
      const e = tipo === 'posto' ? 1 : 1.5; let sx = clamp(W / T.w, 0.55, e), sz = clamp(D / T.d, 0.55, e), sy = clamp(Math.sqrt(sx * sz), 0.7, 1.35); const anda = Math.max(0, (D - T.d * sz) / 2), sn = Math.sin(fr), co = Math.cos(fr), x0 = b.x + sn * anda, z0 = b.z + co * anda;
      // Não cabe rente à rua? Recua, depois encolhe; em último caso fica o prédio comum.
      let k = 1, r = 0; const cabe = () => { const l = (T.w * sx * k) / 2, f = (T.d * sz * k) / 2; for (const [a, e] of [[-1, 1], [-0.5, 1], [0, 1], [0.5, 1], [1, 1], [1, 0], [-1, 0], [1, -1], [0, -1], [-1, -1]]) { const px = x0 - sn * r + a * l * co + e * f * sn, pz = z0 - co * r - a * l * sn + e * f * co; if (!this.livre(px, pz, 4.6) || this.reservado(px, pz)) return false; } return true; };
      while (!cabe()) { if (r < 6) r += 1.5; else if (k > 0.7) { k -= 0.1; r = 0; } else return false; }
      sx *= k; sz *= k; sy *= Math.sqrt(k); const w = T.w * sx, d = T.d * sz, x = x0 - sn * r, z = z0 - co * r, y = hi + 0.05 - Math.min(0.9, (hi - lo) * 0.4);
      this.modelos.push({ m: tipo, nome, x, y, z, yaw: fr, sx, sy, sz, base: lo - 0.6, w, d, placa: nome ? T.placa : undefined });
      if (tipo === 'posto') { const s = Math.sin(fr), c = Math.cos(fr); this.caixa(x - s * 5.4 * sz, z - c * 5.4 * sz, fr, 14 * sx, 4.6 * sz, y - 2, y + 4 * sy); for (const l of [-4.6, 4.6]) this.caixa(x + c * l * sx + s * 2.6 * sz, z - s * l * sx + c * 2.6 * sz, fr, 1.2, 5.4 * sz, y - 2, y + 2.2); } else this.caixa(x, z, fr, w, d, lo - 2, y + T.h * sy);
      return true;
    }
    // A parede mais comprida que olha para a rua.
    const F = b.forma ?? [[-1, -1], [1, -1], [1, 1], [-1, 1]].flatMap(([l, f]) => { const s = Math.sin(b.yaw), c = Math.cos(b.yaw), p = (l * b.w) / 2, q = (f * b.d) / 2; return [p * c + q * s, -p * s + q * c]; }), n = F.length / 2, q = this.viaPerto(b.x, b.z, lo, 160); if (!q) return false;
    const rua = this.ponto(q.via, q.s); let m: { x: number; z: number; nx: number; nz: number; l: number } | null = null, nota = 0;
    for (let i = 0; i < n; i++) { const ax = F[i * 2], az = F[i * 2 + 1], bx = F[((i + 1) % n) * 2], bz = F[((i + 1) % n) * 2 + 1], l = Math.hypot(bx - ax, bz - az); if (l < 9) continue; const nx = (bz - az) / l, nz = -(bx - ax) / l, x = b.x + (ax + bx) / 2, z = b.z + (az + bz) / 2, dx = rua.x - x, dz = rua.z - z, k = Math.hypot(dx, dz) || 1, v = ((nx * dx + nz * dz) / k) * Math.min(l, T.w * 1.2) - k * 0.25; if (v > nota || !m) { nota = v; m = { x, z, nx, nz, l }; } }
    if (!m) return false;
    const s = clamp((m.l * 0.86) / T.w, 0.5, 1.2), yaw = Math.atan2(m.nx, m.nz), fora = 0.7 - (T.d / 2) * s, y = Math.max(this.terreno(m.x + m.nx * 2, m.z + m.nz * 2), lo) + 0.05;
    this.modelos.push({ m: tipo, nome, x: m.x + m.nx * fora, y, z: m.z + m.nz * fora, yaw, sx: s, sy: s, sz: s, base: lo - 0.5, w: T.w * s, d: T.d * s, placa: nome ? T.placa : undefined });
    b.h = Math.max(b.h, y - b.y + T.h * s - 0.4); b.tipo = tipo; b.casa = undefined; return false;
  }
  /** Pés dos Arcos da Lapa, um a cada 9 m, menos onde há pista. */
  pesDosArcos(x: number, y: number, z: number, yaw: number) {
    const r: [number, number][] = [];
    for (let i = -8; i <= 8; i++) { const l = i * 9 + (i < 0 ? 4.5 : -4.5); if (!i) continue; const a = x - Math.cos(yaw) * -l, b = z - Math.sin(yaw) * l; if (this.livre(a, b, 1.8, -1, y)) r.push([a, b]); }
    return r;
  }
  zonaSul(x: number, z: number) { return x < RIO && z > SUL; }
  /** Que tipo de bairro é: torres, prédios médios ou casas. */
  bairro(x: number, z: number): 'torre' | 'medio' | 'casa' {
    if (this.zonaSul(x, z)) return (x < -6950 && z < 5000) || (x > -5720 && z > 6400 && z < 7950) ? 'casa' : 'torre'; // casas em Santa Teresa e na Urca; o resto é paredão de apartamentos
    if (x < RIO) return z > 3180 && x < -6950 ? 'casa' : x > -7750 && z > 1500 ? 'torre' : 'medio'; // Centro de torres; Porto, Saúde e Cidade Nova mais baixos; Santa Teresa de casas
    if (z > 5000 || x > 3000 || (x > 1500 && z < 1300)) return 'casa';
    if (x < 1500 && z > 60 && z < 3300) return 'torre';
    return 'medio';
  }
  private favela: Uint8Array | null = null;
  ehFavela(x: number, z: number) { const i = Math.floor((x - this.tx0) / CEL), j = Math.floor((z - this.tz0) / CEL); return !!this.favela && i >= 0 && j >= 0 && i < this.tnx && j < this.tnz && ((this.favela[j * Math.ceil(this.tnx / 8) + (i >> 3)] >> (i & 7)) & 1) === 1; }
  /** Que fachada combina com o bairro, a altura e a época do lugar. `g`: sorteio de 0 a 1, sempre o mesmo para o mesmo prédio. */
  fachada(x: number, z: number, h: number, casa: boolean, g: number) {
    const de = (...l: [number, number][]) => { let s = g; for (const [e, p] of l) if ((s -= p) < 0) return e; return l[0][0]; };
    if (casa) return x < RIO && (x > -9000 && z > 1200 && z < 3900) ? de([SOBRADO, 0.7], [GRADE, 0.3]) : de([GRADE, 0.72], [SOBRADO, 0.28]);
    if (this.zonaSul(x, z)) return h < 11 ? de([GRADE, 0.5], [SOBRADO, 0.3], [REPARTICAO, 0.2]) : z > 8300 ? de([PASTILHA, 0.44], [DECO, 0.32], [VARANDA, 0.2], [COBOGO, 0.04]) : de([PASTILHA, 0.44], [VARANDA, 0.26], [DECO, 0.2], [REPARTICAO, 0.06], [FUME, 0.04]);
    if (x < RIO) return h < 15 ? de([SOBRADO, 0.58], [REPARTICAO, 0.27], [GRADE, 0.15]) : h > 48 ? de([FUME, 0.34], [REPARTICAO, 0.3], [PASTILHA, 0.18], [DECO, 0.1], [VIDRO, 0.08]) : de([REPARTICAO, 0.36], [DECO, 0.26], [PASTILHA, 0.3], [FUME, 0.08]);
    const centro = z < 1500 && x < 600; // Centro de Niterói, com repartições; Icaraí e Santa Rosa, com apartamentos
    if (h < 11) return de([GRADE, 0.5], [SOBRADO, 0.25], [REPARTICAO, 0.25]);
    return centro ? de([REPARTICAO, 0.38], [PASTILHA, 0.3], [DECO, 0.14], [VARANDA, 0.12], [FUME, 0.06]) : de([PASTILHA, 0.4], [VARANDA, 0.4], [COBOGO, 0.08], [DECO, 0.08], [FUME, 0.04]);
  }
  /** Casas de favela, uma a uma. Longe das ruas elas só aparecem: ninguém chega lá para bater. */
  private montaFavelas(r: Planta) {
    if (!r.epoca) return;
    const D = new Uint16Array(bytes(r.epoca.casas).buffer), B = new Uint8Array(D.buffer);
    for (let i = 0; i < D.length; i += 4) {
      const x = this.tx0 + D[i] * 0.3, z = this.tz0 + D[i + 1] * 0.3, w = B[i * 2 + 4] / 10, d = B[i * 2 + 5] / 10, yaw = (B[i * 2 + 6] / 255) * Math.PI, h = B[i * 2 + 7] / 10, s = Math.sin(yaw), c = Math.cos(yaw);
      if (this.reservado(x, z)) continue;
      let lo = Infinity, hi = -Infinity; for (const [l, f] of [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]) { const t = this.terreno(x + l * w * c + f * d * s, z - l * w * s + f * d * c); lo = Math.min(lo, t); hi = Math.max(hi, t); }
      if (lo < 1.5 || hi - lo > 9) continue;
      const b: Predio = { x, z, w, d, h: h + (hi - lo) * 0.7 + 0.4, yaw, y: lo - 0.4, estilo: FAVELA, cor: (D[i] * 31 + D[i + 1] * 17) % 1000, casa: true }, raio = Math.hypot(w, d) / 2;
      this.novosP.push(b); this.ocup.add(x - raio, z - raio, x + raio, z + raio, b);
      if (!this.livre(x, z, 45)) this.caixa(x, z, yaw, w, d, b.y - 2, b.y + b.h, false);
    }
  }
  /** Deste lado da rua, até 260 m, o mar chega antes de outra pista ou de um morro? */
  vaiAoMar(v: Via, s: number, lado: number) {
    for (let l = v.meia + 14; l < 260; l += 12) { const q = this.ponto(v, s, lado * l), t = this.terreno(q.x, q.z); if (t < 1.5) return true; if (t > 14 || !this.livre(q.x, q.z, 1, v.i)) return false; }
    return false;
  }
  /** Areia de praia: a de Copacabana inteira ou a faixa de até 70 m do mar. */
  ehAreia(x: number, z: number) {
    if (this.areia(x, z)) return true; const i = Math.floor((x - this.tx0) / CEL), j = Math.floor((z - this.tz0) / CEL);
    for (let b = -5; b <= 5; b++) for (let a = -5; a <= 5; a++) { const u = i + a, w = j + b; if (u >= 0 && w >= 0 && u <= this.tnx && w < this.tnz && u < this.tnx && this.alturas[w * (this.tnx + 1) + u] < 0 && this.aguas()[w * this.tnx + u] !== 2) return !this.ehVerde(i, j) && this.terreno(x, z) < 4.6; } return false;
  }
  /** Praias largas, de areia até a avenida: Copacabana, Piratininga, Icaraí e São Francisco. */
  areia(x: number, z: number) {
    if (!((z > 8500 && x < -5000 && x > -8000) || (this.mapa.bairros && x > 1560 && x < 4260 && z > 7420 && z < 8300) || this.orlaIcarai(x, z) || this.orlaFrancisco(x, z))) return false;
    if (!this.beira) { this.beira = []; for (const v of this.vias) if (v.nome === 'Avenida Atlântica' || (this.mapa.bairros && v.tipo !== 'local' && v.px[0] > 1500 && v.px[0] < 4300 && v.pz[0] > 7300 && v.pz[0] < 8300) || (v.tipo !== 'local' && [this.orlaIcarai, this.orlaFrancisco].some((f) => f.call(this, v.px[v.px.length >> 1], v.pz[v.pz.length >> 1])))) for (let s = 0; s < v.len; s += 12) for (const l of [-1, 1]) if (this.vaiAoMar(v, s, l) && this.daNoMar(v, s, l)) { const q = this.ponto(v, s); this.beira.push([q.x, q.z, -q.dz * l, q.dx * l, v.meia + 4]); } }
    let d = 230 * 230, m: number[] | null = null; for (const q of this.beira) { const k = (x - q[0]) ** 2 + (z - q[1]) ** 2; if (k < d) { d = k; m = q; } }
    return !!m && (x - m[0]) * m[2] + (z - m[1]) * m[3] > m[4];
  }
  orlaIcarai(x: number, z: number) { return !!this.mapa.bairros && x > -300 && x < 440 && z > 2140 && z < 3060 && z > 2100 + (x + 300) * 0.98; }
  orlaFrancisco(x: number, z: number) { return !!this.mapa.bairros && x > 1500 && x < 2005 && z > 3400 && z < 4420; }
  private beira: number[][] | null = null;
  /** A água daquele lado é mar, e não lagoa? */
  private daNoMar(v: Via, s: number, lado: number) { for (let l = v.meia + 14; l < 280; l += 12) { const q = this.ponto(v, s, lado * l), a = this.queAgua(q.x, q.z); if (a) return a === 1; } return false; }
  private ocup = new Grid<Predio>(40);
  /** Os prédios do OpenStreetMap, já cortados rente às ruas do jogo por scripts/prepara_predios.py. */
  private montaPrediosReais(r: Planta) {
    const R = new Rng(99);
    for (const q of r.predios) {
      const [x, z, w, d, yaw, h0] = q as number[], cont = q[6] as number[], g = R.next(), cor = R.int(1000), sn = Math.sin(yaw), c = Math.cos(yaw), tipo = this.bairro(x, z), centro = tipo === 'torre', area = w * d;
      // Na areia de Copacabana só há quiosque e posto: nada de prédio alto tapando o mar.
      const areia = this.areia(x, z); if (areia && area > 230) continue;
      const forma = cont?.length ? cont.map((v) => v / 10) : undefined, P: number[][] = [[x, z]];
      if (forma) for (let i = 0; i < forma.length; i += 2) P.push([x + forma[i], z + forma[i + 1]]); else for (const [l, f] of [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]) P.push([x + l * w * c + f * d * sn, z - l * w * sn + f * d * c]);
      let lo = Infinity, hi = -Infinity, ok = true; for (const [a, b] of P) { if (this.reservado(a, b) || this.noAtalho(a, b, 6)) { ok = false; break; } const t = this.terreno(a, b); lo = Math.min(lo, t); hi = Math.max(hi, t); }
      if (!ok || lo < 1.2 || hi - lo > 14) continue;
      const casa = areia || (h0 ? h0 < 8.6 && area < 380 : area < 230 || (tipo === 'casa' && area < 700)), raio = Math.hypot(w, d) / 2;
      const h = areia ? 3.4 : h0 ? Math.max(3.4, h0) : casa ? 3.4 + 3.2 * Math.floor(g * 2.2) : area > 1500 ? 9.6 + 3.2 * Math.floor(g * 3) : this.zonaSul(x, z) && centro ? 25.6 + 3.2 * Math.floor(g * 4.6) : centro ? 12.8 + 3.2 * Math.floor(g ** 1.6 * 14) : tipo === 'medio' ? 9.6 + 3.2 * Math.floor(g * 5) : 7.6;
      const b: Predio = { x, z, w, d, h: h + (hi - lo) + 0.5, yaw, y: lo - 0.5, estilo: this.ehFavela(x, z) && area < 420 && h < 24 ? FAVELA : (R.int(4), this.fachada(x, z, h, casa, ((cor * 7919) % 997) / 997)), cor, casa, forma }, esp = q[7] as Especial | undefined;
      if (esp && this.especial(b, esp, (q[8] as string) ?? '', lo, hi)) { this.ocup.add(x - raio, z - raio, x + raio, z + raio, b); continue; }
      this.novosP.push(b); this.ocup.add(x - raio, z - raio, x + raio, z + raio, b);
      if (forma) for (let i = 1, n = P.length - 1; i <= n; i++) { const a = P[i], e = P[(i % n) + 1]; this.parede(a[0], a[1], e[0], e[1], b.y - 2, b.y + b.h, false); } else this.caixa(x, z, yaw, w, d, b.y - 2, b.y + b.h, false);
    }
  }

  // ------------------------------------------------------------ ruas
  private registra(v: Via) {
    const { px } = v;
    this.vias.push(v);
    for (let k = 0; k < px.length - 1; k++) {
      const g = trecho(v, k), m = v.meia + 6.5; // folga da grade: `livre` conta com ela
      (this.gradeSeg as Grid<Segmento>).add(Math.min(g.ax, g.bx) - m, Math.min(g.az, g.bz) - m, Math.max(g.ax, g.bx) + m, Math.max(g.az, g.bz) + m, g);
    }
    this.ligacoes[v.a].push({ via: v.i, outro: v.b }); this.ligacoes[v.b].push({ via: v.i, outro: v.a });
    for (const n of [v.a, v.b]) this.raioNo[n] = Math.max(this.raioNo[n], v.meia * 1.12);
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
  /** Tira do terreno os quadrados que tapariam a entrada dos túneis. */
  private abreBocas() {
    for (const v of this.vias) if (v.tipo === 'tunel') for (const ini of [true, false]) for (let q0 = this.boca(v, ini ? v.a : v.b), s = q0; s < q0 + 40; s += 4) for (let l = -v.meia - 6; l <= v.meia + 6; l += 5) {
      const p = this.ponto(v, ini ? s : v.len - s, l);
      const i = Math.floor((p.x - this.tx0) / CEL), j = Math.floor((p.z - this.tz0) / CEL), k = j * (this.tnx + 1) + i, A = this.alturas;
      const q = [A[k], A[k + 1], A[k + this.tnx + 1], A[k + this.tnx + 2]];
      if (Math.max(...q) - Math.min(...q) > 3.5 || (s < q0 + 26 && Math.max(...q) > p.y + 1 && Math.min(...q) < p.y + 7)) this.buracos.add(j * this.tnx + i);
    }
  }

  /** Distância do cruzamento até a entrada do túnel. */
  boca(_v: Via, no: string) {
    return this.ligacoes[no].length > 2 ? this.raioNo[no] + 12 : 4;
  }

  terreno(x: number, z: number) {
    const u = clamp((x - this.tx0) / CEL, 0, this.tnx - 0.001), v = clamp((z - this.tz0) / CEL, 0, this.tnz - 0.001);
    const i = Math.floor(u), j = Math.floor(v), fx = u - i, fz = v - j, k = j * (this.tnx + 1) + i, A = this.alturas;
    const a = A[k], b = A[k + 1], c = A[k + this.tnx + 1], d = A[k + this.tnx + 2];
    return fx + fz <= 1 ? a + (b - a) * fx + (c - a) * fz : d + (c - d) * (1 - fx) + (b - d) * (1 - fz);
  }

  private passeios = new Map<number, Calcada[]>();
  /** Pedaços de calçada de uma rua. É a mesma lista para desenhar e para andar em cima. Ela afina, ou some, onde invadiria a pista vizinha. */
  calcadas(v: Via): Calcada[] {
    let r = this.passeios.get(v.i); if (r) return r;
    if (this.passeios.size > 150) this.passeios.clear(); // depende só das ruas: refazer dá sempre o mesmo
    this.passeios.set(v.i, (r = [])); if (v.alto || (v.tipo !== 'avenida' && v.tipo !== 'rua' && v.tipo !== 'expressa' && v.tipo !== 'local')) return r;
    // Perto das esquinas os pedaços são curtos, para a calçada chegar rente à outra rua.
    const ini = this.raioNo[v.a] + 18, fim = v.len - this.raioNo[v.b] - 18;
    for (const lado of [-1, 1]) for (let s = 0; s < v.len - 0.2;) {
      const e = Math.min(v.len, s + (s >= ini && s + 8 <= fim ? 8 : 2)), q = [s, (s + e) / 2, e];
      for (const larg of v.tipo === 'local' ? [1.8, 0.9] : [LARG_CALCADA, 3, 1.8, 0.9]) if (q.every((k) => { const p = this.ponto(v, k, lado * (v.meia + larg - Math.min(0.8, larg / 2))); return this.livre(p.x, p.z, 0.3, v.i, p.y); })) { r.push({ s, e, lado, larg }); break; }
      const u = r[r.length - 1]; if ((u?.lado !== lado || u.s !== s) && (s < ini || e > fim)) {
        // Só onde a rua vizinha não passa mais baixo: senão a calçada apareceria por cima dela.
        const cobre = q.every((k) => [0.4, 2.2, LARG_CALCADA].every((o) => { const p = this.ponto(v, k, lado * (v.meia + o)); for (const g of this.gradeSeg.at(p.x, p.z)) { if (g.via === v.i) continue; const f = clamp((p.x - g.ax) * g.dx + (p.z - g.az) * g.dz, 0, g.len); if (Math.hypot(p.x - g.ax - g.dx * f, p.z - g.az - g.dz * f) < g.meia + 0.6 && lerp(g.ay, g.by, f / g.len) < p.y - 0.03) return false; } return true; }));
        if (cobre && v.tipo !== 'local') r.push({ s, e, lado, larg: LARG_CALCADA, quina: true });
      }
      s = e;
    }
    return r;
  }
  /** Largura da calçada num ponto da rua; negativa nas quinas, zero onde não há. Uma tabela por rua, de metro em metro. */
  largCalcada(via: number, s: number, l: number) {
    let t = this.largs.get(via); if (!t) { const v = this.vias[via], n = Math.ceil(v.len) + 1; this.largs.set(via, (t = new Float32Array(n * 2))); for (const c of this.calcadas(v)) for (let k = Math.round(c.s); k < Math.max(c.e, Math.round(c.s) + 1) && k < n; k++) t[k * 2 + (c.lado > 0 ? 1 : 0)] = c.quina ? -c.larg : c.larg; }
    return t[Math.floor(s) * 2 + (l > 0 ? 1 : 0)];
  }
  private largs = new Map<number, Float32Array>();

  /** O que há debaixo de um ponto na altura y. Reaproveita `out` para não criar lixo. */
  chao(x: number, z: number, y: number, out: Chao = { y: 0, tipo: 'terra', via: -1, salto: -1 }): Chao {
    let melhor = -Infinity, beira = 0;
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
      if (h <= y + 2.6 && h > melhor) { melhor = h; beira = g.meia - Math.abs((x - g.ax) * -g.dz + (z - g.az) * g.dx); out.tipo = 'pista'; out.via = g.via; out.salto = -1; }
    }
    // Calçada, na altura em que é desenhada. Vale também ao lado de uma pista paralela mais baixa.
    for (const g of this.gradeSeg.at(x, z)) {
      const l = (x - g.ax) * -g.dz + (z - g.az) * g.dx, a = Math.abs(l) - g.meia; if (a <= 0.6 || a > LARG_CALCADA + BEIRA) continue;
      const f = (x - g.ax) * g.dx + (z - g.az) * g.dz; if (f < 0 || f > g.len) continue;
      let h = lerp(g.ay, g.by, f / g.len) + ALT_CALCADA; if (h > y + 1.3 || h <= melhor) continue;
      const w = this.largCalcada(g.via, g.s + f, l), k = (a - Math.abs(w)) / BEIRA; if (!w || (out.via >= 0 && (w < 0 || (beira > 0.7 && this.vias[out.via].tipo !== 'tunel'))) || k > (Math.abs(w) < 4 ? 0 : 1)) continue;
      if (k > 0) h = lerp(h, Math.min(h, this.terreno(x, z)), k);
      if (h > melhor + (out.via >= 0 ? 0.35 : 0)) { melhor = h; out.tipo = 'terra'; out.via = -1; out.salto = -1; }
    }
    if (melhor > -Infinity) {
      // Por cima de um túnel o chão é o do terreno, e não a pista lá embaixo.
      const v = out.via >= 0 ? this.vias[out.via] : null, h = this.terreno(x, z), t = v?.tipo !== 'tunel' || (h > melhor + 7 && !this.buracos.has(Math.floor((z - this.tz0) / CEL) * this.tnx + Math.floor((x - this.tx0) / CEL))) ? h : -99;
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
    for (const id in this.nos) { const n = this.nos[id], q = (n.x - x) ** 2 + (n.z - z) ** 2; if (q < d) { d = q; m = id; } }
    return m;
  }

  /** Caminho mais curto entre cruzamentos. `evita` encarece vias já usadas, para variar rotas. */
  rota(de: string, para: string, evita?: Set<number>): { via: number; direto: boolean }[] {
    const custo: Record<string, number> = { [de]: 0 }, veio: Record<string, { via: number; de: string }> = {}, feito = new Set<string>(), N = this.nos, B = N[para];
    // Fila em árvore: com centenas de cruzamentos, procurar o menor um a um pesaria no jogo.
    const fila: { c: number; n: string }[] = [], reta = (n: string) => Math.hypot(N[n].x - B.x, N[n].z - B.z) * 0.9;
    const poe = (c: number, n: string) => { let i = fila.push({ c, n }) - 1; while (i > 0) { const p = (i - 1) >> 1; if (fila[p].c <= fila[i].c) break; [fila[p], fila[i]] = [fila[i], fila[p]]; i = p; } };
    const tira = () => { const t = fila[0], u = fila.pop()!; if (fila.length) { fila[0] = u; for (let i = 0; ;) { const l = 2 * i + 1, r = l + 1; let m = i; if (l < fila.length && fila[l].c < fila[m].c) m = l; if (r < fila.length && fila[r].c < fila[m].c) m = r; if (m === i) break; [fila[m], fila[i]] = [fila[i], fila[m]]; i = m; } } return t; };
    poe(reta(de), de);
    for (;;) {
      if (!fila.length) return [];
      const m = tira().n;
      if (feito.has(m)) continue;
      if (m === para) break;
      feito.add(m);
      for (const l of this.ligacoes[m]) {
        const v = this.vias[l.via], c = custo[m] + v.len * (v.tipo === 'rua' ? 1.15 : v.tipo === 'servico' ? 1.5 : v.tipo === 'local' ? 1.9 : 1) * (evita?.has(l.via) ? 1.7 : 1) * (v.mao && v.a !== m ? 5 : 1);
        if (c < (custo[l.outro] ?? Infinity)) { custo[l.outro] = c; veio[l.outro] = { via: l.via, de: m }; poe(c + reta(l.outro), l.outro); }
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
    if (!this.soDesenho) this.gradePar.poe(ax, az, bx, bz, y0, y1, quebra);
  }
  caixa(x: number, z: number, yaw: number, w: number, d: number, y0: number, y1: number, quebra = false) {
    const s = Math.sin(yaw), c = Math.cos(yaw), q = [[-w / 2, -d / 2], [w / 2, -d / 2], [w / 2, d / 2], [-w / 2, d / 2]].map(([l, f]) => [x + l * c + f * s, z - l * s + f * c]);
    for (let i = 0; i < 4; i++) this.parede(q[i][0], q[i][1], q[(i + 1) % 4][0], q[(i + 1) % 4][1], y0, y1, quebra);
  }
  /** Pilares dos viadutos, fora das pistas de baixo. */
  pilares: { via: number; x: number; z: number; y0: number; y1: number; yaw: number }[] = [];
  private montaParedes() {
    for (const v of this.vias) if (v.alto) for (let s = 12, ult = -99; s < v.len - 8; s += 3) {
      if (s - ult < (v.regiao === 'ponte' ? 62 : 26)) continue;
      const p = this.ponto(v, s), t = this.terreno(p.x, p.z), y1 = p.y - 2.1;
      if (y1 - t < 2.2 || !this.livre(p.x, p.z, 1.7, v.i)) continue;
      const yaw = Math.atan2(p.dx, p.dz); ult = s;
      this.pilares.push({ via: v.i, x: p.x, z: p.z, y0: Math.max(-7, t - 1), y1, yaw }); if (t > 0) this.caixa(p.x, p.z, yaw, 1.9, 1.9, t - 1, y1);
    }
    for (const v of this.vias) {
      const folga = (n: string) => (v.alto ? 0.5 : v.tipo === 'tunel' ? this.boca(v, n) : v.tipo === 'ponte' ? 4 : this.raioNo[n] + 5);
      const solida = v.tipo === 'tunel', sempre = solida || v.tipo === 'ponte' || v.tipo === 'servico' || v.alto;
      const ini = folga(v.a), fim = v.len - folga(v.b);
      for (const l of [-1, 1]) for (let s = ini; s < fim - 1; s += PASSO) {
        const e = Math.min(fim, s + PASSO), p = this.ponto(v, s, l * (v.meia + 0.3)), q = this.ponto(v, e, l * (v.meia + 0.3));
        if (!sempre) {
          const f = this.ponto(v, s, l * (v.meia + 20));
          const queda = p.y - this.terreno(f.x, f.z);
          if (queda < 2.2) continue;
        }
        if (!solida && (!this.livre(p.x, p.z, 0.4, v.i, p.y) || !this.livre(q.x, q.z, 0.4, v.i, q.y))) continue;
        if (!solida && !this.livre((p.x + q.x) / 2, (p.z + q.z) / 2, 1, v.i, (p.y + q.y) / 2)) continue;
        // Numa alça bem fechada, a mureta de um lado cairia no meio da própria pista.
        if (!solida && this.gradeSeg.at((p.x + q.x) / 2, (p.z + q.z) / 2).some((g) => { if (g.via !== v.i) return false; const mx = (p.x + q.x) / 2, mz = (p.z + q.z) / 2, t = clamp((mx - g.ax) * g.dx + (mz - g.az) * g.dz, 0, g.len); return Math.hypot(mx - g.ax - g.dx * t, mz - g.az - g.dz * t) < g.meia - 0.6; })) continue;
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
    const o: Objeto = { id: this.novosO.length, tipo, x, y: y ?? this.chao(x, z, 200).y, z, yaw, r, alt, n };
    this.novosO.push(o);
    (this.gradeObj as Grid<Objeto>).add(x - r - 1, z - r - 1, x + r + 1, z + r + 1, o);
    return o;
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

  /** O ponto está a mais de `folga` de qualquer pista que passe por ali na mesma altura? */
  livre(x: number, z: number, folga: number, semVia = -1, y = NaN) {
    const barra = (g: Segmento) => {
      if (g.via === semVia || (g.tipo === 'tunel' && Math.min(g.s, this.vias[g.via].len - g.s) > 40)) return false;
      const t = clamp((x - g.ax) * g.dx + (z - g.az) * g.dz, 0, g.len);
      return !(Math.abs(lerp(g.ay, g.by, t / g.len) - y) > 5) && (x - g.ax - g.dx * t) ** 2 + (z - g.az - g.dz * t) ** 2 < (g.meia + folga) ** 2;
    };
    // Folga pequena: o quadrado da grade já traz todas as pistas que interessam. É o caso de quase todas as perguntas.
    if (folga <= 6) { for (const g of this.gradeSeg.at(x, z)) if (barra(g)) return false; return true; }
    let ok = true; this.gradeSeg.near(x, z, folga + 18, (g) => { if (ok && barra(g)) ok = false; });
    return ok;
  }

  // ------------------------------------------------------------ prédios
  private montaPredios() {
    const ocup = this.ocup;
    for (const v of this.vias) {
      const R = new Rng(2026 + v.i * 7919); // cada rua com o seu sorteio: mexer numa não muda as casas das outras
      if (v.tipo === 'local' || v.alto || v.tipo === 'rodovia' || v.tipo === 'alca' || v.tipo === 'ponte' || v.tipo === 'servico' || v.tipo === 'tunel' || v.tipo === 'serra') continue;
      for (const lado of [-1, 1]) {
        let s = this.raioNo[v.a] + 7;
        while (s < v.len - this.raioNo[v.b] - 12) {
          const meio = this.ponto(v, s), bairro = this.bairro(meio.x, meio.z), casa = bairro === 'casa';
          const w = casa ? R.range(9, 15) : R.range(13, 27), d = casa ? R.range(9, 13) : R.range(12, 20), p = this.ponto(v, s + w / 2, lado * (v.meia + (casa ? 7.5 : 5.5) + d / 2));
          // Bairro de casas é mais solto: tem jardim, terreno vazio e mata entre uma e outra.
          s += w + (casa ? (R.next() < 0.3 ? R.range(18, 60) : R.range(3, 9)) : R.next() < 0.22 ? R.range(5, 9) : R.range(0.6, 2));
          const yaw = Math.atan2(p.dx, p.dz), sn = Math.sin(yaw), c = Math.cos(yaw);
          // Onde os dados são completos, só se inventa no lugar de um prédio que a rua larga comeu.
          if (this.noBairro(p.x, p.z) || !this.podeInventar(p.x, p.z) || this.clareiras.some(([x, z, a, b, l, q]) => { const f = (p.x - x) * a + (p.z - z) * b; return f > 0 && f < q && Math.abs((p.x - x) * b - (p.z - z) * a) < l + 9; })) continue;
          // Do lado do mar não se constrói: a orla fica aberta para a praia.
          const vista = this.ponto(v, s - w / 2, lado * (v.meia + 46)), beira = this.ponto(v, s - w / 2, lado * (v.meia + 40));
          if (this.terreno(vista.x, vista.z) < 1.5 || this.terreno(beira.x, beira.z) < 1.5) continue;
          // Na Zona Sul a areia é larga e o Aterro é parque: nada se constrói entre a última pista e o mar, nem no gramado.
          if (this.areia(p.x, p.z)) continue;
          if (this.zonaSul(p.x, p.z) && (this.ehVerde(Math.floor((p.x - this.tx0) / CEL), Math.floor((p.z - this.tz0) / CEL)) || this.vaiAoMar(v, s - w / 2, lado))) continue;
          let ok = true, lo = Infinity, hi = -Infinity;
          // Lado longo ao longo da rua: w vai no eixo da frente do prédio (f), d no lateral (l).
          for (const [l, f] of [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5], [0, 0], [0.5, 0], [-0.5, 0]]) {
            const x = p.x + l * d * c + f * w * sn, z = p.z - l * d * sn + f * w * c, h = this.terreno(x, z);
            lo = Math.min(lo, h); hi = Math.max(hi, h);
            if (this.reservado(x, z) || this.noAtalho(x, z, 7) || !this.livre(x, z, 3.2, l * lado < 0 ? v.i : -1)) { ok = false; break; }
          }
          if (!ok || lo < 2 || hi - lo > 6) continue;
          const raio = Math.hypot(w, d) / 2;
          ocup.near(p.x, p.z, raio, (o) => { if (ok && toca(p.x, p.z, yaw, d, w, o.x, o.z, o.yaw, o.w, o.d)) ok = false; });
          if (!ok) continue;
          const [a0, a1] = bairro === 'medio' ? [9, 24] : this.zonaSul(p.x, p.z) ? [23, 38] : [12, 46], nobre = v.tipo === 'expressa' || v.tipo === 'avenida' ? 1.15 : 0.8;
          const h = casa ? 3.4 + 3.2 * R.int(2) : Math.round((a0 + (a1 - a0) * R.next() ** 1.7) * nobre / 3.2) * 3.2;
          const e = casa ? 0 : R.int(4), cor = R.int(1000), b: Predio = { x: p.x, z: p.z, w: d, d: w, h: h + (hi - lo), yaw, y: lo - 0.5, estilo: this.ehFavela(p.x, p.z) && h < 24 ? FAVELA : this.fachada(p.x, p.z, h, casa, ((cor * 7919 + e * 251) % 997) / 997), cor, casa: casa || undefined };
          this.novosP.push(b);
          ocup.add(p.x - raio, p.z - raio, p.x + raio, p.z + raio, b);
          this.caixa(b.x, b.z, yaw, b.w, b.d, b.y - 2, b.y + b.h, false);
        }
      }
    }
  }

  // ------------------------------------------------------------ objetos quebráveis
  private montaObjetos() {
    let R = new Rng(515); const reais = new Grid<[number, number, number, number]>(60), temReal = (x: number, z: number, d: number) => { let t = false; reais.near(x, z, d, (a) => { if (!t && (a[0] - x) ** 2 + (a[1] - z) ** 2 < d * d) t = true; }); return t; };
    if (this.mapa.epoca) { const A = new Int16Array(bytes(this.mapa.epoca.arvores).buffer); for (let i = 0; i < A.length; i += 3) { const x = A[i] / 2, z = A[i + 1] / 2; reais.add(x, z, x, z, [x, z, A[i + 2] & 255, ((A[i + 2] >> 8) & 255) / 10]); } }
    const naPraia = new Set(['Avenida Quintino Bocaiúva', 'Avenida Visconde do Rio Branco', 'Avenida Jornalista Alberto Francisco Torres', 'Avenida Almirante Tamandaré', 'Avenida Prefeito Sylvio Picanço', 'Avenida Milton Tavares de Souza', 'Avenida Professor Florestan Fernandes', 'Avenida Rodrigues Alves', 'Avenida Alfred Agache', 'Avenida Beira-Mar', 'Avenida Presidente Vargas', 'Avenida Atlântica', 'Praia de Botafogo', 'Praia do Flamengo', 'Avenida Infante Dom Henrique', 'Avenida das Nações Unidas']);
    const cabe = (x: number, z: number, y: number, via: number) => {
      if (!this.livre(x, z, 1.2, via) || Math.abs(this.terreno(x, z) - y) > 3 || this.noAtalho(x, z, 3.6)) return false;
      for (const r of this.rampas) if (Math.hypot(x - r.x, z - r.z) < 26) return false;
      for (const s of this.servicos) if (Math.hypot(x - s.x, z - s.z) < 15) return false;
      if (this.noAtalho(x, z, 5.4)) return false;
      return true;
    };
    for (const v of this.vias) {
      R = new Rng(515 + v.i * 6151);
      if (v.tipo === 'tunel' || v.tipo === 'servico') continue;
      if (v.alto || v.tipo === 'rodovia' || v.tipo === 'alca') {
        const fora = v.alto ? -0.4 : 1.6;
        for (let s = 14; s < v.len - 10; s += 40) { const p = this.ponto(v, s, v.meia + fora); if (this.livre(p.x, p.z, 0.2, v.i, p.y) && (v.alto || Math.abs(this.terreno(p.x, p.z) - p.y) < 2)) this.objeto('poste', p.x, p.z, Math.atan2(p.dx, p.dz), 0.3, 9, p.y - 0.1).var = EXPRESSA; }
        continue;
      }
      const ini = this.raioNo[v.a] + 6, fim = v.len - this.raioNo[v.b] - 6, praia = naPraia.has(v.nome);
      if (v.tipo === 'ponte') {
        for (let s = 20; s < v.len - 20; s += 44) for (const l of [-1, 1]) { const p = this.ponto(v, s, l * (v.meia - 0.5)); this.objeto('poste', p.x, p.z, Math.atan2(p.dx, p.dz) + (l > 0 ? 0 : Math.PI), 0.3, 9, p.y).var = EXPRESSA; }
        continue;
      }
      let k = 0; const ult: Record<number, [number, Objeto]> = {};
      for (let s = ini; s < fim; s += 13, k++) for (const l of [-1, 1]) {
        const p = this.ponto(v, s + (l > 0 ? 6 : 0), l * (v.meia + (v.tipo === 'local' ? 1.1 : 2))), yaw = Math.atan2(p.dx, p.dz);
        if (!cabe(p.x, p.z, p.y, v.i)) continue;
        if (k % 3 === 0) {
          const o = this.objeto('poste', p.x, p.z, yaw + (l > 0 ? 0 : Math.PI), 0.3, 8.5, p.y - 0.2), a = ult[l]; ult[l] = [k, o];
          if ((v.tipo === 'rua' || v.tipo === 'local') && l === (v.i % 2 ? 1 : -1) && a?.[0] === k - 3) this.fios.push([a[1].x, a[1].y + 7.6, a[1].z, o.x, o.y + 7.6, o.z]);
        }
        else if (v.tipo === 'serra') { if (k % 3 === 1) this.objeto('arvore', p.x - p.dz * l * 5, p.z + p.dx * l * 5, R.range(0, 6), 0.6, 7); }
        else if (praia && k % 6 === 4 && l === -1) this.objeto('quiosque', p.x - p.dz * l * 3, p.z + p.dx * l * 3, yaw, 1.9, 3);
        // Onde há cadastro de árvores, valem as de verdade.
        else if (k % 3 === 1) { const g = R.range(0, 6); if (!temReal(p.x, p.z, 75) && (v.tipo !== 'local' || this.livre(p.x, p.z, 0.9))) this.objeto(praia ? 'palmeira' : k % 2 ? 'arvore' : 'sombreiro', p.x, p.z, g, 0.5, praia ? 9 : 6, p.y - 0.2); }
        else if (R.next() < 0.25) this.objeto('lixeira', p.x, p.z, yaw, 0.6, 1.2, p.y);
      }
    }
    // O que a rua tem de verdade: pontos de ônibus, bancas, orelhões e árvores.
    const vago = (x: number, z: number, d: number) => { let ok = true; this.gradeObj.near(x, z, d + 2, (o) => { if (ok && (o.x - x) ** 2 + (o.z - z) ** 2 < d * d) ok = false; }); return ok; };
    const naCalcada = (x: number, z: number) => this.chao(x, z, this.terreno(x, z) + 1.5).y;
    for (const t of ['ponto', 'banca'] as const) for (const [x, z, yaw] of this.mapa.epoca?.[t] ?? []) { const y = naCalcada(x, z); if (cabe(x, z, y, -1) && vago(x, z, 5)) this.objeto(t, x, z, yaw, t === 'ponto' ? 1.5 : 1.7, 2.6, y); }
    if (this.mapa.epoca) for (const v of this.vias) {
      if (v.alto || (v.tipo !== 'avenida' && v.tipo !== 'rua')) continue;
      for (let s = this.raioNo[v.a] + 11 + ((v.i * 13) % 40); s < v.len - this.raioNo[v.b] - 9; s += 150) { const l = v.i % 2 ? 1 : -1, p = this.ponto(v, s, l * (v.meia + 2.9)); if (cabe(p.x, p.z, p.y, v.i) && vago(p.x, p.z, 3)) this.objeto('orelhao', p.x, p.z, Math.atan2(p.dx, p.dz) + (l > 0 ? 0 : Math.PI), 0.5, 2.1, p.y + ALT_CALCADA, -1).var = Math.floor(s) % 5 === 0 ? 1 : 0; }
    }
    const TIPO = ['arvore', 'sombreiro', 'palmeira', 'ipe', 'ipe', 'ipe'] as const, ALTO = { arvore: 6.4, sombreiro: 6.6, palmeira: 8.5, ipe: 6.2 };
    if (this.mapa.epoca) { const A = new Int16Array(bytes(this.mapa.epoca.arvores).buffer); for (let i = 0; i < A.length; i += 3) {
      const x = A[i] / 2, z = A[i + 1] / 2, e = A[i + 2] & 255, h = ((A[i + 2] >> 8) & 255) / 10, y = naCalcada(x, z), t = TIPO[e]; if (!cabe(x, z, y, -1) || !vago(x, z, 3.2) || this.reservado(x, z)) continue;
      this.objeto(t, x, z, (i * 2.39) % 6.28, 0.5, Math.min(h, 7), y - 0.15); const o = this.novosO[this.novosO.length - 1]; o.esc = clamp(h / ALTO[t], 0.55, 1.7); o.var = e === 3 ? 0 : e === 4 ? 1 : e === 5 ? 2 : i % 5;
    } }
    // Quintais, e a mata de beira de lagoa onde há bairro.
    for (const [x, z, k] of this.quintais) { const y = this.terreno(x, z); if (!vago(x, z, 2.6)) continue; const t = k > 0.75 ? 'sombreiro' : k > 0.68 ? 'palmeira' : 'arvore', o = this.objeto(t, x, z, k * 40, 0.4, 5, y - 0.15); o.esc = k; }
    for (const [x0, x1, z0, z1, tipo] of this.mapa.bairros ?? []) if (!tipo) for (let z = z0; z < z1; z += 9) for (let x = x0; x < x1; x += 9) {
      const a = hash(x, z, 3), X = x + a * 8, Z = z + hash(x, z, 4) * 8, y = this.terreno(X, Z); if (y < 0.7 || y > 4.6 || a > 0.62 || !this.livre(X, Z, 3.4) || this.reservado(X, Z) || this.noAtalho(X, Z, 6)) continue;
      let beira = false; for (const [e, f] of [[14, 0], [-14, 0], [0, 14], [0, -14]]) if (this.queAgua(X + e, Z + f) === 2) beira = true; if (!beira || !vago(X, Z, 5)) continue;
      let casa = false; this.ocup.near(X, Z, 3, (o) => { if (toca(X, Z, 0, 4, 4, o.x, o.z, o.yaw, o.w, o.d)) casa = true; }); if (casa) continue;
      const o = this.objeto(a < 0.4 ? 'arvore' : 'sombreiro', X, Z, a * 9, 0.4, 5, y - 0.2); o.esc = 0.5 + a * 0.7; o.var = 3;
    }
    // Praças e parques de bairro com prédios, como o Campo de São Bento: arborizados.
    for (const [x0, x1, z0, z1, tipo] of this.mapa.bairros ?? []) if (tipo) for (let z = z0; z < z1; z += 11) for (let x = x0; x < x1; x += 11) {
      const a = hash(x, z, 13); if (a > 0.6) continue; const X = x + a * 14, Z = z + hash(x, z, 14) * 9, y = this.terreno(X, Z);
      if (y < 2.4 || y > 16 || !this.ehVerde(Math.floor((X - this.tx0) / CEL), Math.floor((Z - this.tz0) / CEL)) || !this.livre(X, Z, 3.4) || this.reservado(X, Z) || this.noAtalho(X, Z, 6) || this.ehAreia(X, Z) || !vago(X, Z, 5)) continue;
      let casa = false; this.ocup.near(X, Z, 4, (o) => { if (toca(X, Z, 0, 6, 6, o.x, o.z, o.yaw, o.w, o.d)) casa = true; }); if (casa) continue;
      const o = this.objeto(a < 0.36 ? 'sombreiro' : 'arvore', X, Z, a * 9, 0.5, 6, y - 0.2); o.esc = 0.8 + a * 0.8; o.var = Math.floor(a * 30) % 5;
    }
    // Barracas de praia: fileiras coloridas na areia, longe do calçadão.
    if (this.mapa.epoca) for (const v of this.vias) if (naPraia.has(v.nome) && !v.alto) for (let s = 20; s < v.len - 20; s += 17) for (const l of [-1, 1]) {
      const k = Math.floor(s * 7 + v.i * 31) % 97, p = this.ponto(v, s + (k % 9), l * (v.meia + 26 + (k % 30))), t = this.terreno(p.x, p.z);
      if (k % 4 === 0 || t < 1.7 || t > 5 || !this.livre(p.x, p.z, 12) || this.reservado(p.x, p.z) || this.noAtalho(p.x, p.z, 7) || !this.ehAreia(p.x, p.z) || !vago(p.x, p.z, 4)) continue;
      this.objeto('barraca', p.x, p.z, k, 0.9, 2.2, t).var = k % 5;
    }
    // Portões amarelos e placas: por enquanto só para quebrar. O número -1 diz que não contam para o progresso.
    R = new Rng(516); const cand = this.vias.filter((v) => v.len > 90 && !v.corte && v.tipo !== 'local' && v.tipo !== 'tunel' && v.tipo !== 'ponte' && v.tipo !== 'servico' && v.tipo !== 'rodovia' && v.tipo !== 'alca' && !v.alto);
    for (let t = 0; this.portoes < 80 && t < 4000; t++) {
      const v = cand[t % cand.length], l = R.next() < 0.5 ? -1 : 1, p = this.ponto(v, R.range(ini0(v, this), v.len - ini0(v, this)), l * (v.meia + 2.9));
      if (!this.livre(p.x, p.z, 2, v.i) || Math.abs(this.terreno(p.x, p.z) - p.y) > 2.2) continue;
      let ok = true;
      this.gradeObj.near(p.x, p.z, 16, (o) => { if ((o.tipo === 'portao' && Math.hypot(o.x - p.x, o.z - p.z) < 60) || Math.hypot(o.x - p.x, o.z - p.z) < 3.4) ok = false; });
      for (const r of this.rampas) if (Math.hypot(p.x - r.x, p.z - r.z) < 26) ok = false;
      if (ok) this.portoes++, this.objeto('portao', p.x, p.z, Math.atan2(p.dx, p.dz), 1.9, 1.7, p.y - 0.1, -1);
    }
    for (let t = 0; this.placas < 28 && t < 4000; t++) {
      const v = cand[(t * 7) % cand.length], l = R.next() < 0.5 ? -1 : 1, p = this.ponto(v, R.range(0.3, 0.7) * v.len, l * (v.meia + 3));
      let ok = this.livre(p.x, p.z, 2, v.i) && Math.abs(this.terreno(p.x, p.z) - p.y) < 2 && !this.noAtalho(p.x, p.z, 5);
      this.gradeObj.near(p.x, p.z, 200, (o) => { if (o.tipo === 'placa' && Math.hypot(o.x - p.x, o.z - p.z) < 170) ok = false; });
      if (ok) this.placas++, this.objeto('placa', p.x, p.z, Math.atan2(p.dx, p.dz), 2.6, 3.6, p.y, -1);
    }
  }

  /** Está num bairro em que todas as ruas entraram? Ali os lotes são ocupados um a um. */
  noBairro(x: number, z: number) { return this.qualBairro(x, z) === 0 && this.denso(x, z); }
  /** -1 fora dos bairros completos, 0 bairro de casas, 1 bairro com prédios: ali as avenidas seguem como eram, e só as ruas pequenas ganham lotes. */
  qualBairro(x: number, z: number) { const q = this.mapa.bairros?.find(([a, b, c, d]) => x > a && x < b && z > c && z < d); return q ? (q[4] ?? 0) : -1; }
  /** O que se constrói nas ruas pequenas de um bairro com prédios: parte de casas (0 a 1), menor número de andares e quantos a mais no máximo. Morro acima, só casa; zero andares, nada. */
  private lote(x: number, z: number): [number, number, number] {
    if (this.terreno(x, z) > 24) return [1, 2, 0];
    if (x < -1190 && z > 190 && z < 1000) return [1, 0, 0]; // aterro ao lado das barcas: terreno aberto, sem lotes
    if (x < -10 && z < 1230) return x < -880 && z < 150 ? [0.8, 2, 2] : [0.15, 2, 7]; // Ponta d'Areia de casas; Centro de sobrados e prédios comerciais
    if (x < -330) return [0.25, 4, 8]; // Ingá e Boa Viagem
    return x > 1500 ? [0.78, 3, 4] : (x - 150) * 1.09 - (z - 1600) * 1.08 > 60 ? [0.5, 3, 4] : [0.1, 4, 9]; // Vital Brazil, Santa Rosa e Icaraí
  }
  private densos: Uint8Array | null = null;
  /** O ponto fica a menos de 45 m de uma rua de bairro? */
  denso(x: number, z: number) {
    const n = this.tnx, em = (a: number, b: number) => Math.floor((b - this.tz0) / CEL) * n + Math.floor((a - this.tx0) / CEL);
    if (!this.densos) { this.densos = new Uint8Array(n * this.tnz); for (const v of this.vias) if (v.tipo === 'local') for (let k = 0; k < v.px.length; k++) for (let b = -48; b <= 48; b += CEL) for (let a = -48; a <= 48; a += CEL) if (a * a + b * b < 2300) this.densos[em(v.px[k] + a, v.pz[k] + b)] = 1; }
    return this.densos[em(x, z)] === 1;
  }
  private agua: Uint8Array | null = null;
  /** Água de cada quadrado do terreno: 0 terra, 1 mar, 2 lagoa. O mar é o que se alcança da borda do mapa sem passar por canal estreito. */
  aguas() {
    if (this.agua) return this.agua; const n = this.tnx, m = this.tnz, A = this.alturas, W = new Uint8Array(n * m), r = (this.agua = new Uint8Array(n * m)), f: number[] = [];
    for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) { const k = j * (n + 1) + i; if ((A[k] + A[k + 1] + A[k + n + 1] + A[k + n + 2]) / 4 < 0.4) W[j * n + i] = 1; }
    const larga = (i: number, j: number) => { for (let b = -2; b <= 2; b++) for (let a = -2; a <= 2; a++) { const u = i + a, w = j + b; if (u >= 0 && w >= 0 && u < n && w < m && !W[w * n + u]) return false; } return true; };
    const poe = (i: number, j: number) => { const k = j * n + i; if (W[k] && !r[k] && larga(i, j)) { r[k] = 1; f.push(k); } };
    for (let i = 0; i < n; i++) { poe(i, 0); poe(i, m - 1); } for (let j = 0; j < m; j++) { poe(0, j); poe(n - 1, j); }
    while (f.length) { const k = f.pop()!, i = k % n, j = (k / n) | 0; if (i) poe(i - 1, j); if (i < n - 1) poe(i + 1, j); if (j) poe(i, j - 1); if (j < m - 1) poe(i, j + 1); }
    // A beira do mar, que a conta larga deixou de fora, e depois o que sobrou: lagoa.
    for (let v = 0; v < 3; v++) { const q: number[] = []; for (let j = 1; j < m - 1; j++) for (let i = 1; i < n - 1; i++) { const k = j * n + i; if (W[k] && !r[k] && (r[k - 1] === 1 || r[k + 1] === 1 || r[k - n] === 1 || r[k + n] === 1)) q.push(k); } for (const k of q) r[k] = 1; }
    for (let k = 0; k < r.length; k++) if (W[k] && !r[k]) r[k] = 2; return r;
  }
  /** 0 terra, 1 mar, 2 lagoa. */
  queAgua(x: number, z: number) { const i = Math.floor((x - this.tx0) / CEL), j = Math.floor((z - this.tz0) / CEL); return i < 0 || j < 0 || i >= this.tnx || j >= this.tnz ? 1 : this.aguas()[j * this.tnx + i]; }

  muros: Muro[] = [];
  /** Piscinas nos quintais: x, z e giro. */
  piscinas: [number, number, number, number][] = [];
  /** Árvores de quintal: x, z e tamanho. Entram com os outros objetos. */
  private quintais: [number, number, number][] = [];
  /**
   * Bairro com todas as ruas: cada rua é repartida em lotes de 10 a 14 m, dos dois lados, como nas fotos aéreas. Casa recuada, muro na frente,
   * e às vezes árvore ou piscina no fundo. O mapa aberto não traz essas casas: a posição é estimada, a rua é a de verdade.
   */
  private montaLotes() {
    if (!this.mapa.bairros) return;
    const COR = [0xf3ecdd, 0xe9dcc2, 0xd9c9ae, 0xf7f4ea, 0xd8d4c8, 0xc9a98a, 0xe6cfae];
    // As ruas de bairro primeiro: a avenida ocupa o que sobrar na frente dela.
    for (const v of [...this.vias].sort((a, b) => Number(b.tipo === 'local') - Number(a.tipo === 'local') || a.i - b.i)) {
      const misto = this.qualBairro(v.px[v.px.length >> 1], v.pz[v.pz.length >> 1]) === 1;
      if (v.alto || !(v.tipo === 'local' || v.tipo === 'rua' || v.tipo === 'avenida' || v.tipo === 'expressa') || !(misto ? v.tipo === 'local' : this.noBairro(v.px[v.px.length >> 1], v.pz[v.pz.length >> 1]))) continue;
      const R = new Rng(9100 + v.i * 4001), passeio = v.tipo === 'local' ? 1.9 : 4.5;
      for (const lado of [-1, 1]) for (let s = this.raioNo[v.a] + 2; s < v.len - this.raioNo[v.b] - 9;) {
        const lugar = this.ponto(v, s + 7), [casas, menor, mais] = this.lote(lugar.x, lugar.z), torre = misto && R.next() >= casas, vazio = (misto && !menor) || (v.tipo !== 'local' && this.vaiAoMar(v, s + 7, lado) && this.daNoMar(v, s + 7, lado)), frente = Math.min(torre ? R.range(17, 26) : R.range(10, 14.5), v.len - this.raioNo[v.b] - 2 - s), recuo = torre ? R.range(2.4, 4) : R.range(2.6, 5.6), w = frente - R.range(1.2, 2.8), meio = s + frente / 2, cor = R.int(1000), g = R.next(), piso = R.next(), extra = R.next(), alto = torre ? 1.15 : R.range(1.8, 2.5);
        let fundo = torre ? R.range(15, 22) : R.range(12, 18.5), feito = false;
        // Entre a avenida e o mar, nada. Sem espaço para a casa inteira, uma mais rasa.
        for (let t = 0; t < 3 && !feito && w > 5 && !vazio; t++, fundo *= 0.72) {
          const p = this.ponto(v, meio, lado * (v.meia + passeio + recuo + fundo / 2)), yaw = Math.atan2(p.dx, p.dz), sn = Math.sin(yaw), c = Math.cos(yaw); let ok = true, lo = Infinity, hi = -Infinity;
          for (const [l, f] of [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5], [0, 0], [-0.5, 0], [0.5, 0]]) {
            const x = p.x + l * fundo * c + f * w * sn, z = p.z - l * fundo * sn + f * w * c, h = this.terreno(x, z); lo = Math.min(lo, h); hi = Math.max(hi, h);
            if (h < 2.2 || this.queAgua(x + (x - p.x) * 1.1, z + (z - p.z) * 1.1) || this.reservado(x, z) || this.noAtalho(x, z, 6) || !this.livre(x, z, 2.1) || this.ehVerde(Math.floor((x - this.tx0) / CEL), Math.floor((z - this.tz0) / CEL)) || this.ehAreia(x, z)) { ok = false; break; }
          }
          if (!ok || hi - lo > 5) continue; const raio = Math.hypot(w, fundo) / 2;
          this.ocup.near(p.x, p.z, raio, (o) => { if (ok && toca(p.x, p.z, yaw, fundo + 1.2, w + 0.6, o.x, o.z, o.yaw, o.w, o.d)) ok = false; }); if (!ok) continue;
          const predio = torre || (v.tipo !== 'local' && g < 0.16), h = torre ? 3.2 * Math.round(menor + mais * (casas < 0.12 ? g : g * g)) : predio ? 12.8 : g < 0.6 ? 3.6 : 6.6, b: Predio = { x: p.x, z: p.z, w: fundo, d: w, h: h + (hi - lo), yaw, y: lo - 0.4, estilo: this.fachada(p.x, p.z, h, !predio, piso), cor, casa: !predio || undefined };
          this.novosP.push(b); this.ocup.add(p.x - raio, p.z - raio, p.x + raio, p.z + raio, b); this.caixa(b.x, b.z, yaw, b.w, b.d, b.y - 2, b.y + b.h, false); feito = true;
          // Fundo do lote: árvore, piscina ou nada.
          const q = this.ponto(v, meio + (extra - 0.5) * 5, lado * (v.meia + passeio + recuo + fundo + 3.4)), livre = this.livre(q.x, q.z, 6) && this.terreno(q.x, q.z) > 2.4 && !this.reservado(q.x, q.z); let vago = livre;
          if (livre) this.ocup.near(q.x, q.z, 3, (o) => { if (toca(q.x, q.z, yaw, 5.4, 6.6, o.x, o.z, o.yaw, o.w, o.d)) vago = false; });
          // Edícula: o puxadinho no fundo do terreno.
          if (vago && extra > 0.62) { const D = 6.2, W = Math.min(w, 5 + g * 5), k = this.ponto(v, meio + (g - 0.5) * 2, lado * (v.meia + passeio + recuo + fundo + 1 + D / 2)); let cabe = this.livre(k.x, k.z, 6) && !this.noAtalho(k.x, k.z, 8) && this.terreno(k.x, k.z) > 2.6; this.ocup.near(k.x, k.z, 6, (o) => { if (toca(k.x, k.z, yaw, D + 0.6, W + 0.4, o.x, o.z, o.yaw, o.w, o.d)) cabe = false; });
            if (cabe) { const e: Predio = { x: k.x, z: k.z, w: D, d: W, h: 3.1, yaw, y: this.terreno(k.x, k.z) - 0.3, estilo: b.estilo, cor: (cor * 13 + 7) % 1000, casa: true }; this.novosP.push(e); this.ocup.add(k.x - 5, k.z - 5, k.x + 5, k.z + 5, e); this.caixa(k.x, k.z, yaw, D, W, e.y - 2, e.y + e.h, false); } }
          else if (vago) { if (extra < 0.13) this.piscinas.push([q.x, this.terreno(q.x, q.z), q.z, yaw]); else if (extra < 0.62) this.quintais.push([q.x, q.z, 0.55 + extra * 0.6]); }
          else if (recuo > 4.4) { const j = this.ponto(v, meio + (extra > 0.5 ? 1 : -1) * w * 0.3, lado * (v.meia + passeio + recuo * 0.55)); if (this.livre(j.x, j.z, 1.2)) this.quintais.push([j.x, j.z, 0.42 + extra * 0.15]); }
        }
        // O muro acompanha o lote, com casa ou terreno vazio, menos onde ele cairia noutra rua ou na água.
        const a = this.ponto(v, s, lado * (v.meia + passeio + 0.2)), e = this.ponto(v, s + frente, lado * (v.meia + passeio + 0.2)), y = Math.min(this.terreno(a.x, a.z), this.terreno(e.x, e.z), a.y, e.y);
        if (!vazio && (feito || extra < 0.45) && y > 2.4 && Math.abs(a.y - this.terreno(a.x, a.z)) < 2 && [0, 0.25, 0.5, 0.75, 1].every((f) => this.livre(a.x + (e.x - a.x) * f, a.z + (e.z - a.z) * f, 1.4)) && [a, e].every((k) => !this.reservado(k.x, k.z) && !this.noAtalho(k.x, k.z, 5) && !this.ehAreia(k.x, k.z) && !this.queAgua(k.x + (k.x - this.ponto(v, meio).x), k.z + (k.z - this.ponto(v, meio).z)))) {
          this.muros.push({ ax: a.x, az: a.z, bx: e.x, bz: e.z, y: y - 0.3, h: Math.max(a.y, e.y) - y + 0.3 + alto, cor: COR[cor % COR.length], vao: feito ? 0.12 + g * 0.5 : -1 }); this.parede(a.x, a.z, e.x, e.z, y - 1, Math.max(a.y, e.y) + alto, false);
        }
        s += frente;
      }
    }
  }

  /** Miolo dos quarteirões de Niterói: fundos de casas e prédios que o mapa aberto não traz. Viram paredes simples, sem loja. */
  private montaMiolos() {
    const P = 21;
    for (let j = 0; j * P < this.tnz * CEL; j++) for (let i = 0; i * P < this.tnx * CEL; i++) {
      const g = (k: number) => hash(i, j, k), x = this.tx0 + (i + 0.3 + g(1) * 0.4) * P, z = this.tz0 + (j + 0.3 + g(2) * 0.4) * P; if (x < RIO || g(3) > 0.72) continue;
      const t = this.terreno(x, z); if (t < 2.4 || t > 30 || this.ehVerde(Math.floor((x - this.tx0) / CEL), Math.floor((z - this.tz0) / CEL)) || !this.livre(x, z, 17) || this.livre(x, z, 75) || (this.qualBairro(x, z) === 1 && !this.lote(x, z)[1])) continue;
      const q = this.viaPerto(x, z, t, 110), bairro = this.bairro(x, z), casa = bairro === 'casa' || g(4) < 0.55; if (!q || (bairro === 'casa' && g(5) < 0.5) || this.noBairro(x, z) || this.vaiAoMar(q.via, q.s, 1) || this.vaiAoMar(q.via, q.s, -1)) continue;
      const w = casa ? 8 + g(6) * 5 : 12 + g(6) * 5, d = casa ? 8 + g(7) * 6 : 12 + g(7) * 6, raio = Math.hypot(w, d) / 2, p = this.ponto(q.via, q.s), yaw = Math.atan2(p.dx, p.dz), sn = Math.sin(yaw), c = Math.cos(yaw);
      let ok = !this.reservado(x, z), lo = Infinity, hi = -Infinity;
      for (const [l, f] of [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]) { const X = x + l * w * c + f * d * sn, Z = z - l * w * sn + f * d * c, y = this.terreno(X, Z); lo = Math.min(lo, y); hi = Math.max(hi, y); if (this.reservado(X, Z) || this.noAtalho(X, Z, 7)) ok = false; }
      if (!ok || hi - lo > 5) continue;
      this.ocup.near(x, z, raio, (o) => { if (ok && toca(x, z, yaw, w + 1, d + 1, o.x, o.z, o.yaw, o.w, o.d)) ok = false; }); if (!ok) continue;
      const h = casa ? 3.4 + 3.2 * Math.floor(g(8) * 2.2) : bairro === 'torre' ? 12.8 + 3.2 * Math.floor(g(8) ** 1.4 * 9) : 9.6 + 3.2 * Math.floor(g(8) * 3), cor = Math.floor(g(9) * 1000), b: Predio = { x, z, w, d, h: h + (hi - lo), yaw, y: lo - 0.5, estilo: this.ehFavela(x, z) ? FAVELA : this.fachada(x, z, h, casa, g(10)), cor, casa: casa || undefined };
      this.novosP.push(b); this.ocup.add(x - raio, z - raio, x + raio, z + raio, b); this.caixa(x, z, yaw, w, d, b.y - 2, b.y + b.h, false);
    }
  }

  /** Está no caminho de algum atalho? */
  private gradeAtalho: Grid<number[]> | null = null;
  /** `folga` até 8 m. É perguntado centenas de milhares de vezes na montagem: a grade evita olhar os que estão longe. */
  private noAtalho(x: number, z: number, folga: number) {
    if (!this.gradeAtalho) { this.gradeAtalho = new Grid(48); for (const a of this.mapa.atalhos ?? []) this.gradeAtalho.add(Math.min(a[0], a[2]) - 8, Math.min(a[1], a[3]) - 8, Math.max(a[0], a[2]) + 8, Math.max(a[1], a[3]) + 8, a); }
    for (const [ax, az, bx, bz] of this.gradeAtalho.at(x, z)) { const ex = bx - ax, ez = bz - az, t = clamp(((x - ax) * ex + (z - az) * ez) / (ex * ex + ez * ez), 0, 1); if (Math.hypot(x - ax - ex * t, z - az - ez * t) < folga) return true; }
    return false;
  }
  /** Atalhos: portões para romper e setas amarelas. Rampas: losangos azuis na entrada e 70 m antes. */
  private montaSinais() {
    for (const [ax, az, bx, bz] of this.mapa.atalhos ?? []) {
      const d = Math.hypot(bx - ax, bz - az), sx = (bx - ax) / d, sz = (bz - az) / d, yaw = Math.atan2(sx, sz);
      for (const [x, z, k] of [[ax, az, 1], [bx, bz, -1]]) {
        for (const l of [-1.95, 1.95]) { const px = x + sx * k * 7 + sz * l, pz = z + sz * k * 7 - sx * l; this.objeto('portao', px, pz, yaw, 1.9, 1.7, this.chao(px, pz, 200).y - 0.1, ATALHO); }
        const q = this.viaPerto(x, z, this.chao(x, z, 200).y, 40); if (!q) continue;
        const a = this.ponto(q.via, q.s), lado = Math.sign((x + sx * k * 9 - a.x) * -a.dz + (z + sz * k * 9 - a.z) * a.dx) || 1;
        for (const f of [-6.4, 6.4]) { const p = this.ponto(q.via, q.s + f, lado * (q.via.meia + 1.3)); if (this.livre(p.x, p.z, 0.4, q.via.i, p.y)) this.objeto('seta', p.x, p.z, Math.atan2(p.dx, p.dz) + (lado > 0 ? Math.PI : 0), 0.5, 3.4, p.y); }
      }
    }
    for (const r of this.rampas) {
      const s = Math.sin(r.yaw), c = Math.cos(r.yaw), w = r.larg / 2 + 0.5;
      for (const l of [-w, w]) this.objeto('salto', r.x + l * c + s * 0.4, r.z - l * s + c * 0.4, r.yaw, 0.3, 3.6, r.y0);
      const q = this.viaPerto(r.x, r.z, r.y0, 30); if (!q) continue;
      const a = this.ponto(q.via, q.s), f = a.dx * s + a.dz * c > 0 ? 1 : -1, p = this.ponto(q.via, q.s - f * 70, f * (q.via.meia + 1.3));
      if (q.s - f * 70 > 10 && q.s - f * 70 < q.via.len - 10 && this.livre(p.x, p.z, 0.4, q.via.i, p.y)) this.objeto('salto', p.x, p.z, Math.atan2(p.dx, p.dz), 0.3, 3.6, p.y);
    }
  }

  regiao(x: number, z: number): Regiao { if (this.terreno(x, z) < 0) return 'ponte'; return x < RIO ? 'rio' : 'niteroi'; }
}

const trecho = ({ px, py, pz, s, meia, i, tipo }: Via, k: number): Segmento => { const len = s[k + 1] - s[k]; return { ax: px[k], ay: py[k], az: pz[k], bx: px[k + 1], by: py[k + 1], bz: pz[k + 1], dx: (px[k + 1] - px[k]) / len, dz: (pz[k + 1] - pz[k]) / len, len, s: s[k], meia, via: i, tipo, k }; };
/** Prédios só são desenhados: bastam números curtos. Os contornos ficam em fila, num vetor só. */
function fichasPredio(l: Predio[]) {
  const tipos = [...new Set(l.map((p) => p.tipo))], F = new Float32Array(l.reduce((n, p) => n + (p.forma?.length ?? 0), 0)), I = new Uint32Array(l.length + 1); let f = 0;
  l.forEach((p, i) => { if (p.forma) { F.set(p.forma, f); f += p.forma.length; } I[i + 1] = f; });
  return new Fichas<Predio>(l, new Float32Array(l.length * 11), 11, (p, d, o) => d.set([p.x, p.z, p.w, p.d, p.h, p.yaw, p.y, p.estilo, p.cor, p.casa ? 1 : 0, tipos.indexOf(p.tipo)], o),
    (d, o, i) => ({ x: d[o], z: d[o + 1], w: d[o + 2], d: d[o + 3], h: d[o + 4], yaw: d[o + 5], y: d[o + 6], estilo: d[o + 7], cor: d[o + 8], casa: d[o + 9] ? true : undefined, tipo: tipos[d[o + 10]], forma: I[i] < I[i + 1] ? Array.from(F.subarray(I[i], I[i + 1])) : undefined }));
}
/** Nos objetos o carro bate: números inteiros, sem arredondar. */
function fichasObjeto(l: Objeto[]) {
  const tipos = [...new Set(l.map((o) => o.tipo))], ou = (v: number) => (Number.isNaN(v) ? undefined : v);
  return new Fichas<Objeto>(l, new Float64Array(l.length * 10), 10, (v, d, o) => d.set([v.x, v.z, v.y, v.yaw, v.r, v.alt, v.n, v.esc ?? NaN, v.var ?? NaN, tipos.indexOf(v.tipo)], o),
    (d, o, id) => ({ id, tipo: tipos[d[o + 9]], x: d[o], y: d[o + 2], z: d[o + 1], yaw: d[o + 3], r: d[o + 4], alt: d[o + 5], n: d[o + 6], esc: ou(d[o + 7]), var: ou(d[o + 8]) }));
}

const ini0 = (v: Via, c: Cidade) => Math.min(v.len * 0.4, Math.max(c.raioNo[v.a], c.raioNo[v.b]) + 12);

/** Dois retângulos girados se tocam? */
function toca(ax: number, az: number, ay: number, aw: number, ad: number, bx: number, bz: number, by: number, bw: number, bd: number) {
  const dx = bx - ax, dz = bz - az; if (dx * dx + dz * dz > (Math.hypot(aw, ad) / 2 + Math.hypot(bw, bd) / 2) ** 2) return false;
  // Nos eixos de cada um: as metades projetadas têm de alcançar a distância entre os centros.
  const ca = Math.cos(ay), sa = Math.sin(ay), cb = Math.cos(by), sb = Math.sin(by), k = Math.abs(ca * cb + sa * sb), q = Math.abs(ca * sb - sa * cb);
  return Math.abs(dx * ca - dz * sa) <= (aw + bw * k + bd * q) / 2 && Math.abs(dx * sa + dz * ca) <= (ad + bw * q + bd * k) / 2 && Math.abs(dx * cb - dz * sb) <= (bw + aw * k + ad * q) / 2 && Math.abs(dx * sb + dz * cb) <= (bd + aw * q + ad * k) / 2;
}
