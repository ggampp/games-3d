import type { Cidade, Via } from './cidade.ts';

/** Um ponto qualquer de uma rua, escolhido no mapa ou por uma missão. */
export interface Destino { x: number; y: number; z: number; via: number; s: number; nome: string }
export interface Lugar { x: number; y: number; z: number; rumo: number }
export type Virada = 'direita' | 'esquerda' | 'manterD' | 'manterE' | 'retorno';
export interface Caminho {
  /** x, y, z já na faixa certa, com as esquinas arredondadas. */
  p: number[][]; s: number[]; comp: number;
  viradas: { s: number; tipo: Virada; rua: string }[];
  /** O caminho sai para o lado contrário ao do carro. */
  volta: boolean; trechos: { via: number; direto: boolean }[];
}

/** A rua mais perto de um ponto visto de cima; nada, se a mais perto ficar além de `raio`. */
export function destinoEm(cid: Cidade, x: number, z: number, raio = Infinity): Destino | null {
  let d = raio * raio, m: { v: Via; s: number } | null = null;
  for (const v of cid.vias) for (let k = 0; k < v.px.length - 1; k++) {
    const ax = v.px[k], az = v.pz[k], bx = v.px[k + 1] - ax, bz = v.pz[k + 1] - az, l = bx * bx + bz * bz || 1, t = Math.max(0, Math.min(1, ((x - ax) * bx + (z - az) * bz) / l)), q = (ax + bx * t - x) ** 2 + (az + bz * t - z) ** 2;
    if (q < d) { d = q; m = { v, s: v.s[k] + t * (v.s[k + 1] - v.s[k]) }; }
  }
  if (!m) return null;
  const a = cid.ponto(m.v, m.s);
  return { x: a.x, y: a.y, z: a.z, via: m.v.i, s: m.s, nome: m.v.nome };
}
/** O ponto clicado no mapa. Numa via de pistas separadas, como a ponte, vale a pista a que se chega antes: no mapa elas parecem uma só. */
export function destinoClicado(cid: Cidade, de: Lugar, x: number, z: number, raio = Infinity): Destino | null {
  const perto = destinoEm(cid, x, z, raio); if (!perto || !cid.vias[perto.via].mao) return perto;
  let melhor = perto, menor = caminho(cid, de, perto)?.comp ?? Infinity;
  for (const v of cid.vias) {
    if (!v.mao || v.i === perto.via || v.nome !== perto.nome) continue;
    let d = 45, s = -1; for (let k = 0; k < v.px.length; k++) { const q = Math.hypot(v.px[k] - perto.x, v.pz[k] - perto.z); if (q < d) { d = q; s = v.s[k]; } }
    if (s < 0) continue;
    const p = cid.ponto(v, s), o = { x: p.x, y: p.y, z: p.z, via: v.i, s, nome: v.nome }, c = caminho(cid, de, o)?.comp ?? Infinity; if (c < menor) { menor = c; melhor = o; }
  }
  return melhor;
}
/** Um cruzamento como destino. Leva o nome da rua mais larga que passa por ele. */
export function destinoNo(cid: Cidade, no: string): Destino {
  const n = cid.nos[no], v = cid.ligacoes[no].map((l) => cid.vias[l.via]).reduce((a, b) => (b.meia > a.meia ? b : a));
  return { x: n.x, y: n.y, z: n.z, via: v.i, s: v.a === no ? 0 : v.len, nome: v.nome };
}

const PESO = (v: Via, direto: boolean) => (v.tipo === 'rua' ? 1.15 : v.tipo === 'servico' ? 1.5 : v.tipo === 'local' ? 1.6 : 1) * (v.mao && !direto ? 40 : 1);
/** Virar o carro no meio da rua custa tempo: só compensa quando a volta pela frente é maior que isto. */
const MEIA_VOLTA = 200;
export const giro = (a: number, b: number) => { let d = b - a; while (d > Math.PI) d -= 2 * Math.PI; while (d < -Math.PI) d += 2 * Math.PI; return d; };
/** Direção de quem percorre a via, medida a `s` metros do começo. */
const rumoEm = (cid: Cidade, v: Via, s: number, direto: boolean) => { const p = cid.ponto(v, s); return direto ? Math.atan2(p.dx, p.dz) : Math.atan2(-p.dx, -p.dz); };
/** Direções logo depois de entrar e logo antes de sair de uma via. */
export const entrada = (cid: Cidade, v: Via, direto: boolean) => { const q = Math.min(18, v.len / 2); return rumoEm(cid, v, direto ? q : v.len - q, direto); };
export const saida = (cid: Cidade, v: Via, direto: boolean) => { const q = Math.min(18, v.len / 2); return rumoEm(cid, v, direto ? v.len - q : q, direto); };

/** Melhor caminho pelas ruas, na mão certa. A busca anda por (via, sentido), e não por cruzamento, para saber quanto custa cada virada. */
export function caminho(cid: Cidade, de: Lugar, para: Destino): Caminho | null {
  const q = cid.viaPerto(de.x, de.z, de.y, 300) ?? destinoEm(cid, de.x, de.z);
  if (!q) return null;
  const v0 = typeof q.via === 'number' ? cid.vias[q.via] : q.via, s0 = q.s, alvo = cid.vias[para.via], custo = new Map<number, number>(), veio = new Map<number, number>(), feito = new Set<number>(), fila: [number, number][] = [];
  const poe = (c: number, e: number) => { let i = fila.push([c, e]) - 1; while (i > 0) { const p = (i - 1) >> 1; if (fila[p][0] <= fila[i][0]) break; [fila[p], fila[i]] = [fila[i], fila[p]]; i = p; } };
  const tira = () => { const t = fila[0], u = fila.pop()!; if (fila.length) { fila[0] = u; for (let i = 0; ;) { const l = 2 * i + 1, r = l + 1; let m = i; if (l < fila.length && fila[l][0] < fila[m][0]) m = l; if (r < fila.length && fila[r][0] < fila[m][0]) m = r; if (m === i) break; [fila[m], fila[i]] = [fila[i], fila[m]]; i = m; } } return t; };
  // Um estado é uma via percorrida até o fim, num sentido: via * 2, mais 1 se for de b para a.
  let melhor = Infinity, fim = { pai: -1, direto: true };
  const vira = [true, false].map((d) => (Math.abs(giro(de.rumo, rumoEm(cid, v0, s0, d))) > 1.9 ? MEIA_VOLTA : 0));
  for (const d of [true, false]) {
    const c0 = vira[d ? 0 : 1], w = PESO(v0, d);
    if (alvo === v0 && (d ? para.s >= s0 : para.s <= s0)) { const c = c0 + Math.abs(para.s - s0) * w; if (c < melhor) { melhor = c; fim = { pai: -1, direto: d }; } }
    const e = v0.i * 2 + (d ? 0 : 1), c = c0 + (d ? v0.len - s0 : s0) * w;
    custo.set(e, c); poe(c, e);
  }
  while (fila.length) {
    const [c, e] = tira();
    if (c >= melhor) break;
    if (feito.has(e)) continue;
    feito.add(e);
    const v = cid.vias[e >> 1], d = !(e & 1), no = d ? v.b : v.a, sai = saida(cid, v, d);
    for (const l of cid.ligacoes[no]) {
      const n = cid.vias[l.via];
      for (const dn of n.a === n.b ? [true, false] : [n.a === no]) {
        const g = Math.abs(giro(sai, entrada(cid, n, dn))), base = c + (n === v || g > 2.6 ? 260 : g > 0.6 ? 22 : 0), w = PESO(n, dn), f = n.i * 2 + (dn ? 0 : 1);
        if (n === alvo) { const t = base + (dn ? para.s : n.len - para.s) * w; if (t < melhor) { melhor = t; fim = { pai: e, direto: dn }; } }
        const t = base + n.len * w;
        if (t < (custo.get(f) ?? Infinity)) { custo.set(f, t); veio.set(f, e); poe(t, f); }
      }
    }
  }
  if (melhor === Infinity) return null;
  const trechos = [{ via: para.via, direto: fim.direto }];
  for (let e = fim.pai; e >= 0; e = veio.get(e) ?? -1) trechos.unshift({ via: e >> 1, direto: !(e & 1) });
  return desenha(cid, trechos, s0, para, vira[trechos[0].direto ? 0 : 1] > 0);
}

/** Transforma a lista de vias em linha na faixa da direita e em avisos de virada. */
function desenha(cid: Cidade, trechos: Caminho['trechos'], s0: number, para: Destino, volta: boolean): Caminho {
  const p: number[][] = [], juntas: { i: number; k: number }[] = [], N = trechos.length;
  let fimAnt: { x: number; y: number; z: number; r: number } | null = null;
  trechos.forEach((t, k) => {
    const v = cid.vias[t.via], d = t.direto ? 1 : -1, lado = v.mao ? 0 : d * v.meia * 0.46, raio = (no: string) => Math.min(cid.raioNo[no] * 1.1, v.len * 0.4);
    let a = k ? (d > 0 ? raio(v.a) : v.len - raio(v.b)) : s0, b = k < N - 1 ? (d > 0 ? v.len - raio(v.b) : raio(v.a)) : para.s;
    if ((b - a) * d < 0) { if (k === N - 1) a = b; else b = a; }
    if (k) { // esquina: curva entre as duas faixas, passando perto de onde elas se cruzam
      const e = cid.ponto(v, a, lado), r = rumoEm(cid, v, a, t.direto), f = fimAnt!, g = Math.sin(giro(f.r, r)), ax = Math.sin(f.r), az = Math.cos(f.r), bx = Math.sin(r), bz = Math.cos(r), D = Math.hypot(e.x - f.x, e.z - f.z);
      let cx = (f.x + e.x) / 2, cz = (f.z + e.z) / 2;
      if (Math.abs(g) > 0.25) { const u = ((e.x - f.x) * bz - (e.z - f.z) * bx) / (ax * bz - az * bx); if (u > 0 && u < D * 1.5) { cx = f.x + ax * u; cz = f.z + az * u; } }
      juntas.push({ i: p.length + 2, k });
      for (let i = 1; i < 6; i++) { const u = i / 6, w = 1 - u; p.push([w * w * f.x + 2 * w * u * cx + u * u * e.x, f.y + (e.y - f.y) * u, w * w * f.z + 2 * w * u * cz + u * u * e.z]); }
    }
    const n = Math.max(1, Math.ceil(Math.abs(b - a) / 8));
    for (let i = 0; i <= n; i++) { const q = cid.ponto(v, a + ((b - a) * i) / n, lado); p.push([q.x, q.y, q.z]); }
    const u = cid.ponto(v, b, lado); fimAnt = { x: u.x, y: u.y, z: u.z, r: rumoEm(cid, v, b, t.direto) };
  });
  const s = [0]; for (let i = 1; i < p.length; i++) s.push(s[i - 1] + Math.hypot(p[i][0] - p[i - 1][0], p[i][2] - p[i - 1][2]));
  const comp = s[s.length - 1], viradas: Caminho['viradas'] = [];
  for (const { i, k } of juntas) {
    if (comp - s[i] < 25) continue; // o destino é a própria esquina
    const A = trechos[k - 1], B = trechos[k], va = cid.vias[A.via], vb = cid.vias[B.via], no = A.direto ? va.b : va.a, sai = saida(cid, va, A.direto), g = giro(sai, entrada(cid, vb, B.direto));
    const outras = cid.ligacoes[no].filter((l) => l.via !== A.via && l.via !== B.via).map((l) => ({ v: cid.vias[l.via], d: cid.vias[l.via].a === no })).filter((l) => !l.v.mao || l.d).map((l) => giro(sai, entrada(cid, l.v, l.d)));
    // Guinada crescente é para a esquerda.
    const abs = Math.abs(g); let tipo: Virada | null = null;
    if (va === vb || abs > 2.6) tipo = 'retorno';
    else if (!outras.length) continue; // só uma curva da mesma rua
    else if (abs > 0.7) tipo = g > 0 ? 'esquerda' : 'direita';
    else { const o = outras.filter((q) => Math.abs(q - g) < 0.9 && Math.abs(q) < 0.7).sort((x, y) => Math.abs(x - g) - Math.abs(y - g))[0]; if (o !== undefined && (abs > Math.abs(o) || abs > 0.14)) tipo = g > o ? 'manterE' : 'manterD'; else if (abs > 0.45) tipo = g > 0 ? 'esquerda' : 'direita'; }
    if (tipo) viradas.push({ s: s[i], tipo, rua: vb.nome });
  }
  return { p, s, comp, viradas, volta, trechos };
}

/** Acompanha o carro pelo caminho e traça outro quando ele sai. */
export class Guia {
  destino: Destino | null = null; rota: Caminho | null = null;
  /** Metros já percorridos da rota atual. */
  s = 0; refeitas = 0;
  private i = 0; private espera = 0; private contra = 0; private cid: Cidade;
  constructor(cid: Cidade) { this.cid = cid; }
  marca(d: Destino | null) { this.destino = d; this.rota = null; this.s = this.i = this.espera = this.contra = 0; }
  get falta() { return this.rota ? Math.max(0, this.rota.comp - this.s) : 0; }
  get chegou() { return !!this.rota && this.falta < 14; }
  get prox() { return this.rota?.viradas.find((v) => v.s > this.s - 4) ?? null; }
  /** Dar meia-volta só enquanto o carro ainda aponta para o lado errado. */
  volta = false;

  passo(c: Lugar, vel: number, dt: number) {
    if (!this.destino) return;
    this.espera -= dt;
    if (!this.rota) { if (this.espera <= 0) this.refaz(c); return; }
    const { p, s } = this.rota;
    let d = Infinity, m = this.i, mt = 0;
    for (let k = Math.max(0, this.i - 3); k < p.length - 1 && s[k] < this.s + 160; k++) {
      const ax = p[k][0], az = p[k][2], bx = p[k + 1][0] - ax, bz = p[k + 1][2] - az, l = bx * bx + bz * bz || 1, t = Math.max(0, Math.min(1, ((c.x - ax) * bx + (c.z - az) * bz) / l)), q = Math.hypot(ax + bx * t - c.x, az + bz * t - c.z) + Math.max(0, Math.abs(p[k][1] - c.y) - 3) * 1.2;
      if (q < d) { d = q; m = k; mt = t; }
    }
    this.i = m; this.s = s[m] + (s[m + 1] - s[m]) * mt;
    const ax = p[m + 1][0] - p[m][0], az = p[m + 1][2] - p[m][2], frente = (ax * Math.sin(c.rumo) + az * Math.cos(c.rumo)) / (Math.hypot(ax, az) || 1);
    this.volta = frente < -0.35;
    this.contra = this.volta && vel > 4 ? this.contra + dt : 0;
    if ((d > 30 || this.contra > 1.2) && this.espera <= 0) this.refaz(c);
  }
  private refaz(c: Lugar) { this.rota = caminho(this.cid, c, this.destino!); this.s = this.i = this.contra = 0; this.espera = 0.7; this.refeitas++; this.volta = !!this.rota?.volta; }

  /** O que ainda falta percorrer, para o mapa. */
  linha(c: Lugar): number[][] | null { return this.rota ? [[c.x, c.z], ...this.rota.p.slice(this.i + 1).map((q) => [q[0], q[2]])] : null; }
  /** Ponto da rota a `s` metros do começo dela. */
  em(s: number, de = this.i) {
    const R = this.rota!; let k = de; while (k < R.s.length - 2 && R.s[k + 1] < s) k++;
    const a = R.p[k], b = R.p[k + 1] ?? a, l = (R.s[k + 1] ?? s) - R.s[k] || 1, t = Math.max(0, Math.min(1, (s - R.s[k]) / l));
    return { x: a[0] + (b[0] - a[0]) * t, y: a[1] + (b[1] - a[1]) * t, z: a[2] + (b[2] - a[2]) * t, yaw: Math.atan2(b[0] - a[0], b[2] - a[2]), sobe: Math.atan2(b[1] - a[1], l), k };
  }
}
