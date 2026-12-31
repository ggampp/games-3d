import { clamp, damp, quatYPR, rotate, Rng, unrotate, wrap, type Quat, type V3 } from '../core/util.ts';
import { type Cidade, type Objeto, type Servico } from '../city/cidade.ts';
import { Dano, ARRANCADA, type Choque } from '../crash/dano.ts';
import { Destrocos } from '../crash/destrocos.ts';
import { molde } from '../crash/forma.ts';
import { TODOS, valor, type Ficha } from '../drive/carros.ts';
import { Turbo } from '../drive/turbo.ts';
import { PARADO, quebradas, Veiculo, type Comando } from '../drive/veiculo.ts';
import { redondo } from '../rede/pose.ts';
import { Caminho, Piloto } from '../rivals/rival.ts';
import { Trafego, type Unidade } from '../traffic/trafego.ts';

export type TipoDerrubada = 'parede' | 'trafego' | 'vertical' | 'lateral' | 'susto' | 'destrocos' | 'explosao' | 'baia';
export type Evento =
  | { t: 'choque'; id: number; c: Choque; p: V3 }
  | { t: 'peca'; id: number; de: number; peca: number; p: V3 }
  | { t: 'vidro'; p: V3 }
  | { t: 'faisca'; p: V3; n: number; id: number }
  | { t: 'batida'; id: number; f: number; p: V3; causa: string }
  | { t: 'voltou'; id: number }
  | { t: 'derrubada'; por: number; alvo: number; tipo: TipoDerrubada; vinganca: boolean; p: V3 }
  | { t: 'derrubado'; por: number }
  | { t: 'empurrao'; id: number; valor: number; p: V3 }
  | { t: 'prejuizo'; valor: number; p: V3 }
  | { t: 'explosao'; p: V3; r: number }
  | { t: 'agua'; p: V3; id: number }
  | { t: 'objeto'; o: Objeto; p: V3; v: V3 }
  | { t: 'mureta'; p: V3; id: number }
  | { t: 'fina' } | { t: 'turbo' } | { t: 'combustao'; n: number } | { t: 'contramao' }
  | { t: 'salto'; n: number; dist: number } | { t: 'pouso'; ar: number; giro: number; tombo: number; f: number }
  | { t: 'servico'; s: Servico }
  | { t: 'quique'; p: V3 }
  /** Tranco no carro de outra pessoa, para avisar a ela. O ponto é relativo ao carro dela; `perde`: ela devia perder o controle. */
  | ({ t: 'trombada'; com: number } & Tranco)
  | { t: 'carga'; p: V3; v: V3; q: number };

export interface Tranco { f: number; ex: number; ez: number; nx: number; nz: number; l: V3; perde: boolean; causa: string }
/** O carro de outra pessoa (src/rede/turma.ts). A posição vem de fora: aqui ele só bate e é batido. `fora`: não se encosta nele. */
export interface Visita { id: number; fi: number; f: Ficha; cor: number; v: Veiculo; vel: V3; dano: Dano; batido: boolean; fora: boolean; avisou: number }
export type Risco = 'contramao' | 'vacuo' | 'derrapagem' | 'ar' | 'fina';
export interface Carro {
  id: number; fi: number; f: Ficha; cor: number; v: Veiculo; dano: Dano;
  batido: boolean; tBatido: number; protegido: number; toque: { por: number; t: number };
  piloto: Piloto | null; fora: boolean; vida: number; vidaMax: number; folga: number; nome: string;
}
export interface Destroco { id: number; fi: number; f: Ficha; cor: number; dano: Dano; dono: Carro | null; pavio: number; p: V3; q: Quat; peca: -1 }
export interface Peca { id: number; fi: number; cor: number; peca: number; p: V3; q: Quat; nasceu: number }

const LIMITE = 13, MAX_DESTROCOS = 40, MAX_PECAS = 50;

export class Mundo {
  cid: Cidade;
  traf: Trafego;
  dest: Destrocos;
  jogador: Carro;
  turbo: Turbo;
  rivais: Carro[] = []; visitas: Visita[] = [];
  /** O que chegou pela rede entre dois passos espera aqui, para acontecer dentro do próximo. */
  readonly chegou: (() => void)[] = [];
  destrocos = new Map<number, Destroco>();
  pecas = new Map<number, Peca>();
  ev: Evento[] = [];
  t = 0;
  /** Tempo real desde a batida do jogador, para a câmera lenta. */
  tReal = 0;
  escala = 1;
  private parada = 0;
  /** Prejuízo causado na batida atual e a carga da Explosão. */
  prejuizo = 0; carga = 0; atingidos = 0;
  marcado = -1;
  /** 'normal': volta sozinho. 'cruzamento': fica até tudo parar. 'show': quica pela rua. */
  modo: 'normal' | 'cruzamento' | 'show' = 'normal';
  energia = 0;
  quebrados = new Set<number>();
  /** Zerar a cada partida; na Fúria na Pista o estrago se acumula. */
  acumula = false;
  destino: string | null = null;
  contramao = 0; vacuo = false; noRisco = '';
  /** Quanto já rendeu cada risco em curso (metros; nas finas, quantas) e quando rendeu por último. */
  trilha: Record<Risco, { v: number; t: number }> = { contramao: { v: 0, t: -9 }, vacuo: { v: 0, t: -9 }, derrapagem: { v: 0, t: -9 }, ar: { v: 0, t: -9 }, fina: { v: 0, t: -9 } };
  /** Uma falha curta não zera a conta: a contramão continua depois do cruzamento. */
  private rende(r: Risco, q: number, folga = 0.9) { const a = this.trilha[r]; if (this.t - a.t > folga) a.v = 0; a.v += q; a.t = this.t; }
  /** Segundos (reais) de cena em câmera lenta que ainda faltam, com o carro do jogador rodando. */
  cena = 0;
  vento = 0;
  /** Velocidade real do encontro na última batida do jogador (m/s), para o placar do replay. */
  encontro = 0;
  private seq = 1;
  private R = new Rng(7);
  private saltoAtual = -1; private saltoDe: V3 = [0, 0, 0];
  private servicoT = new Map<number, number>();
  private pulos = 0;
  novoId = () => this.seq++;

  /** Troca o sorteio de tudo: trânsito, destroços e peças. O mesmo número repete a mesma partida. */
  semeia(n: number) { this.R = new Rng(7 + n * 977); this.traf.semeia(n); }

  constructor(cid: Cidade, ficha: Ficha, cor: number) {
    this.cid = cid;
    this.traf = new Trafego(cid, this.novoId);
    this.dest = new Destrocos(cid);
    this.jogador = this.novoCarro(ficha, cor, 'Você');
    this.turbo = new Turbo(ficha.classe);
  }

  novoCarro(f: Ficha, cor: number, nome: string): Carro {
    return { id: this.novoId(), fi: TODOS.indexOf(f), f, cor, v: new Veiculo(f), dano: new Dano(molde(f)), batido: false, tBatido: 0, protegido: 0, toque: { por: -1, t: -9 }, piloto: null, fora: false, vida: 1, vidaMax: 1, folga: 0, nome };
  }
  trocaCarro(f: Ficha, cor: number) {
    const v = this.jogador.v, n = this.novoCarro(f, cor, 'Você');
    n.v.coloca(v.x, v.y, v.z, v.yaw, 0);
    this.dest.tira(this.jogador.id); this.destrocos.delete(this.jogador.id);
    this.jogador = n;
    this.turbo = new Turbo(f.classe);
  }

  // ------------------------------------------------------------ início de partida
  limpa() {
    for (const id of [...this.destrocos.keys()]) this.dest.tira(id);
    for (const id of [...this.pecas.keys()]) this.dest.tira(id);
    this.destrocos.clear(); this.pecas.clear(); this.rivais.length = 0;
    quebradas.clear(); this.quebrados.clear();
    this.traf.limpa(); this.traf.so = null; this.traf.distraidos = false; this.traf.densidade = 1;
    Object.assign(this, { prejuizo: 0, carga: 0, atingidos: 0, marcado: -1, modo: 'normal', acumula: false, escala: 1, parada: 0, tReal: 0, destino: null, vento: 0, cena: 0 }); for (const r of Object.values(this.trilha)) { r.v = 0; r.t = -9; }
    Object.assign(this.jogador, { batido: false, protegido: 2 });
    this.jogador.dano.limpa();
  }
  /** Põe o carro num cruzamento, apontado para uma rua. */
  largada(c: Carro, no: string, para: { via: number; direto: boolean } | null, vaga = 0, vel = 0) {
    const l = para ?? (() => { const q = this.cid.ligacoes[no][0]; return { via: q.via, direto: this.cid.vias[q.via].a === no }; })();
    const v = this.cid.vias[l.via], s = Math.max(this.cid.raioNo[no] * 0.4, 30 - Math.floor(vaga / 2) * 9), lado = (vaga % 2 ? -1 : 1) * Math.min(3.4, v.meia * 0.45);
    const p = this.cid.ponto(v, l.direto ? s : v.len - s, l.direto ? lado : -lado), d = l.direto ? 1 : -1;
    c.v.coloca(p.x, p.y, p.z, Math.atan2(p.dx * d, p.dz * d), vel);
  }
  abasteceTudo() { const v = this.jogador.v; this.traf.abastece(v.x, v.z, 0, 0, true, [v, ...this.rivais.map((r) => r.v)]); }

  rival(f: Ficha, cor: number, nome: string, no: string, rota: { via: number; direto: boolean }[] | null, agressao: number, habilidade: number, vidas = 1) {
    const c = this.novoCarro(f, cor, nome), cam = new Caminho(this.cid, no);
    if (rota) cam.segue(rota); else { cam.vaga(this.R); cam.vaga(this.R); }
    c.piloto = new Piloto(cam, this.R.int(1e9), agressao, habilidade);
    c.piloto.vagando = !rota;
    c.vida = c.vidaMax = vidas;
    this.rivais.push(c);
    return c;
  }
  /** Coloca o rival no próprio caminho, a certa distância do jogador (negativa: atrás). */
  poePerto(r: Carro, dist: number) {
    const j = this.jogador.v, q = this.cid.viaPerto(j.x, j.z, j.y);
    if (!q || !r.piloto) return;
    const s = Math.sin(j.rumo), c = Math.cos(j.rumo), a = this.cid.ponto(q.via, q.s), direto = a.dx * s + a.dz * c >= 0;
    // Monta um caminho que passa pelo jogador, vindo de trás.
    const tras = direto ? q.via.a : q.via.b, cam = new Caminho(this.cid, tras);
    cam.segue([{ via: q.via.i, direto }]);
    for (let i = 0; i < 3; i++) cam.vaga(this.R, { x: j.x + s * 400, z: j.z + c * 400 });
    const i0 = cam.perto(j.x, j.z, 0, 999);
    let i = i0;
    while (i > 0 && i < cam.x.length - 2 && Math.abs(cam.s[i] - cam.s[i0]) < Math.abs(dist)) i += Math.sign(dist);
    r.piloto.cam = cam; r.piloto.i = i;
    const k = Math.min(cam.x.length - 1, i + 1), h = Math.atan2(cam.x[k] - cam.x[Math.max(0, k - 1)], cam.z[k] - cam.z[Math.max(0, k - 1)]);
    r.v.coloca(cam.x[i], cam.y[i], cam.z[i], h, Math.max(24, Math.abs(j.v) + (dist < 0 ? 9 : -4)));
    r.protegido = 0.8;
  }

  // ------------------------------------------------------------ passo fixo
  /** Avança o relógio da câmera lenta. Devolve quanto tempo de jogo passou. */
  tempo(real: number) {
    const j = this.jogador;
    let alvo = 1;
    if (this.parada > 0) { this.parada -= real; this.escala = 0.04; if (j.batido) this.tReal += real; return real * this.escala; }
    if (j.batido) {
      this.tReal += real;
      alvo = this.modo === 'show' ? 0.8 : this.modo === 'cruzamento' ? (this.tReal < 1.6 ? 0.25 : 0.62) : this.tReal < 1.3 ? 0.2 : 0.7;
    }
    if (this.cena > 0) { this.cena -= real; if (!j.batido) { alvo = 0.3; j.protegido = Math.max(j.protegido, 0.9); } }
    this.escala = damp(this.escala, alvo, alvo < this.escala ? 22 : 5, real);
    return real * this.escala;
  }

  passo(dt: number, cmd: Comando) {
    this.t += dt; for (const f of this.chegou.splice(0)) f();
    const j = this.jogador;
    // Nas batidas de espetáculo ninguém freia a tempo.
    this.traf.distraidos = this.modo !== 'normal'; this.traf.colado = this.modo === 'show'; this.traf.densidade = this.modo === 'show' ? Math.max(1.3, this.traf.densidade) : this.traf.densidade;
    // Rivais
    const perigos = [...this.traf.unidades.map((u) => ({ x: u.x, y: u.y, z: u.z, vx: Math.sin(u.yaw) * u.v, vz: Math.cos(u.yaw) * u.v })), ...[...this.destrocos.values()].map((d) => ({ x: d.p[0], y: d.p[1], z: d.p[2], vx: 0, vz: 0 }))];
    for (const r of this.rivais) if (!r.fora) this.passoRival(r, dt, perigos);
    // Jogador
    if (j.batido) this.passoBatido(dt, cmd);
    else {
      const u = this.turbo.passo(dt, cmd.turbo && j.v.v > 2);
      if (u === 'liga') this.ev.push({ t: 'turbo' });
      if (u === 'combustao') this.ev.push({ t: 'combustao', n: this.turbo.combustoes });
      const eraChao = j.v.noChao, antes = j.v.chao.salto, ar = j.v.tempoAr;
      if (this.vento && !j.batido) { j.v.ex += this.vento * dt; }
      j.v.puxa = (j.dano.tortas[1] - j.dano.tortas[0]) * 0.07;
      j.v.passo(dt, { ...cmd, turbo: this.turbo.ligado }, this.cid);
      if (eraChao && !j.v.noChao) { this.saltoAtual = antes; this.saltoDe = [j.v.x, j.v.y, j.v.z]; }
      const giro = j.v.giro, tombo = j.v.tombo;
      this.toques(j);
      if (!eraChao && j.v.noChao && !j.batido) {
        const f = j.v.toques.find((q) => q.tipo === 'solo')?.forca ?? 0;
        if (ar > 0.35) this.ev.push({ t: 'pouso', ar, giro, tombo, f });
        if (this.saltoAtual >= 0 && ar > 0.6) this.ev.push({ t: 'salto', n: this.saltoAtual, dist: Math.hypot(j.v.x - this.saltoDe[0], j.v.z - this.saltoDe[2]) });
        this.saltoAtual = -1;
      }
      j.protegido -= dt;
      if (!j.batido) { this.riscos(dt); this.objetos(j); this.servicos(); }
    }
    // Trânsito
    const v = j.v, foco = j.batido ? this.destrocos.get(j.id)?.p ?? [v.x, v.y, v.z] : [v.x, v.y, v.z], vel = v.velocidade();
    this.traf.abastece(foco[0], foco[2], j.batido ? 0 : vel[0], j.batido ? 0 : vel[2], false);
    this.traf.passo(dt, [...[...this.destrocos.values()].map((d) => ({ x: d.p[0], y: d.p[1], z: d.p[2] })), ...(j.batido ? [] : [v]), ...this.rivais.filter((r) => !r.fora && !r.batido).map((r) => r.v), ...this.visitas.filter((o) => !o.fora).map((o) => o.v)]);
    this.colisoes(); this.comVisitas();
    this.passoFisica(dt);
  }

  private passoRival(r: Carro, dt: number, perigos: { x: number; y: number; z: number; vx: number; vz: number }[]) {
    const j = this.jogador, p = r.piloto!;
    r.protegido -= dt;
    if (r.batido) {
      r.tBatido += dt;
      if (r.tBatido > 2.6 && r.vida > 0) this.voltaRival(r);
      return;
    }
    const perto = perigos.filter((q) => Math.abs(q.x - r.v.x) + Math.abs(q.z - r.v.z) < 95);
    const alvo = j.batido ? null : { x: j.v.x, z: j.v.z, v: j.v };
    const c = p.comando(r.v, dt, perto, alvo, r.folga);
    const f = r.v.f, k = 1 + clamp(r.folga, -0.95, 0.5) * (r.folga < 0 ? 0.32 : 0.16);
    r.v.f = { ...f, vmax: f.vmax * k, vturbo: Math.min(f.vturbo * k, f.vturbo * 1.04) };
    r.v.passo(dt, c, this.cid);
    r.v.f = f;
    this.toques(r);
    if (!r.batido && p.pediuVolta) { p.pediuVolta = false; this.voltaRival(r); }
    if (p.vagando && !r.batido) {
      const d = Math.hypot(r.v.x - j.v.x, r.v.z - j.v.z);
      if (d > 260 && !j.batido) this.poePerto(r, -this.R.range(55, 90));
      r.folga = clamp(((r.v.x - j.v.x) * Math.sin(j.v.rumo) + (r.v.z - j.v.z) * Math.cos(j.v.rumo)) * -0.02, -0.6, 0.6);
    }
  }
  voltaRival(r: Carro) {
    this.dest.tira(r.id); this.destrocos.delete(r.id);
    r.batido = false; r.dano.limpa(); r.protegido = 1.5; r.toque.por = -1;
    const p = r.piloto!;
    if (p.vagando) { this.poePerto(r, -this.R.range(50, 80)); this.ev.push({ t: 'voltou', id: r.id }); return; }
    const c = p.cam, i = Math.min(c.x.length - 2, p.i + 2);
    r.v.coloca(c.x[i], c.y[i], c.z[i], Math.atan2(c.x[i + 1] - c.x[i], c.z[i + 1] - c.z[i]), 24);
    p.i = i;
    this.ev.push({ t: 'voltou', id: r.id });
  }

  /** Resultado do contato com paredes, chão e água. */
  private toques(c: Carro) {
    const v = c.v;
    for (const q of v.toques) {
      const p: V3 = [q.x, q.y, q.z], recente = this.t - c.toque.t < 2.4;
      if (q.parede?.quebra && quebradas.has(q.parede.id)) this.ev.push({ t: 'mureta', p, id: q.parede.id });
      const lim = c === this.jogador ? LIMITE : recente ? 7.5 : 15;
      if (q.forca >= lim && c.protegido <= 0 && !(q.parede && quebradas.has(q.parede.id) && q.forca < 32)) { this.bate(c, q.forca, p, [q.nx, 0.12, q.nz], q.tipo === 'solo' ? 'solo' : 'parede'); return; }
      if (q.tipo === 'parede') {
        if (q.forca > 4) this.amassa(c, p, [q.nx, 0, q.nz], Math.min(q.forca, 12));
        if (Math.abs(v.v) > 8) this.ev.push({ t: 'faisca', p, n: q.forca > 3 ? 8 : 2, id: c.id });
      }
    }
    if (v.chao.tipo === 'agua' && v.y < -0.2) {
      this.ev.push({ t: 'agua', p: [v.x, 0, v.z], id: c.id });
      this.bate(c, 18, [v.x, v.y, v.z], [0, 1, 0], 'baia');
    }
  }

  /** Amassa a lataria a partir de um ponto e um empurrão no mundo. */
  amassa(c: { id: number; dano: Dano; v?: Veiculo; p?: V3; q?: Quat }, ponto: V3, dir: V3, f: number) {
    const pos: V3 = c.v && !('p' in c) ? [c.v.x, c.v.y, c.v.z] : c.p!, q = c.v && !('p' in c) ? c.v.quat() : c.q!;
    const l = unrotate(q, [ponto[0] - pos[0], ponto[1] - pos[1], ponto[2] - pos[2]]), d = unrotate(q, dir), n = Math.hypot(...d) || 1, m = c.dano.m;
    // O ponto é levado para a superfície do carro, do lado de onde vem a força.
    const cru: Choque = { x: clamp(l[0], -m.w, m.w), y: clamp(l[1], m.soleira, m.alt), z: clamp(l[2], -m.l, m.l), dx: d[0] / n, dy: d[1] / n, dz: d[2] / n, f, sem: this.R.int(1e6) }, h = this.visitas.length ? redondo(cru) : cru;
    const mudou = c.dano.aplica(h);
    this.ev.push({ t: 'choque', id: c.id, c: h, p: ponto });
    const s = 'p' in c ? c as Destroco : null, carro = c as unknown as Carro;
    const fi = s ? s.fi : carro.fi, cor = s ? s.cor : carro.cor, vel: V3 = s ? this.velDe(s.id) : carro.v.velocidade();
    for (const w of mudou) {
      if (w.estado !== ARRANCADA) continue;
      if (w.peca >= 12 && w.peca < 20) { const [x, y, z] = c.dano.centroZona(w.peca === 12 ? 4 : w.peca === 13 ? 10 : w.peca === 14 ? 6 : w.peca === 15 ? 8 : w.peca === 16 ? 0 : w.peca === 17 ? 2 : w.peca === 18 ? 9 : 11), g = rotate(q, [x, y + 0.3, z]); this.ev.push({ t: 'vidro', p: [pos[0] + g[0], pos[1] + g[1], pos[2] + g[2]] }); continue; }
      this.soltaPeca(c.id, fi, cor, w.peca, pos, q, vel, dir);
    }
  }
  private velDe(id: number): V3 { const v = this.dest.corpos.get(id)?.rb.linvel(); return v ? [v.x, v.y, v.z] : [0, 0, 0]; }

  private soltaPeca(de: number, fi: number, cor: number, peca: number, pos: V3, q: Quat, vel: V3, dir: V3) {
    const m = molde(TODOS[fi]);
    let a: V3, h: V3;
    if (peca >= 100) { a = [...m.rodas[peca - 100]] as V3; const r = TODOS[fi].roda; h = [0.12, r, r]; }
    else {
      const lo = [9, 9, 9], hi = [-9, -9, -9];
      for (let i = 0; i < m.peca.length; i++) if (m.peca[i] === peca) for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], m.pos[i * 3 + k]); hi[k] = Math.max(hi[k], m.pos[i * 3 + k]); }
      if (lo[0] > hi[0]) return;
      a = [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2]; h = [(hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2, (hi[2] - lo[2]) / 2];
    }
    if (this.pecas.size >= MAX_PECAS) { const v = this.pecas.keys().next().value!; this.dest.tira(v); this.pecas.delete(v); }
    const w = rotate(q, a), id = this.novoId(), p: V3 = [pos[0] + w[0], pos[1] + w[1] + 0.15, pos[2] + w[2]], R = this.R;
    this.dest.peca(id, p, q, [vel[0] * 0.8 + dir[0] * 3 + R.range(-3, 3), Math.max(2, vel[1]) + R.range(2, 6), vel[2] * 0.8 + dir[2] * 3 + R.range(-3, 3)], [R.range(-9, 9), R.range(-9, 9), R.range(-9, 9)], h);
    this.pecas.set(id, { id, fi, cor, peca, p, q: [...q] as Quat, nasceu: this.t });
    this.ev.push({ t: 'peca', id, de, peca, p });
  }

  private destroca(id: number, fi: number, cor: number, dano: Dano, p: V3, q: Quat, v: V3, giro: V3, dono: Carro | null): Destroco {
    if (this.destrocos.size >= MAX_DESTROCOS) {
      const j = this.jogador.v;
      let m: Destroco | null = null, d = 0;
      for (const w of this.destrocos.values()) if (!w.dono) { const k = Math.hypot(w.p[0] - j.x, w.p[2] - j.z) + (this.dest.corpos.get(w.id)?.parado ?? 0) * 10; if (k > d) { d = k; m = w; } }
      if (m) { this.dest.tira(m.id); this.destrocos.delete(m.id); }
    }
    const f = TODOS[fi];
    this.dest.carro(id, [p[0], p[1] + 0.08, p[2]], q, v, giro, dano.m, f.massa);
    const w: Destroco = { id, fi, f, cor, dano, dono, pavio: 0, p, q, peca: -1 };
    this.destrocos.set(id, w);
    return w;
  }

  /** O carro perde o controle e vira destroço. */
  bate(c: Carro, f: number, p: V3, dir: V3, causa: string) {
    if (c.batido || c.fora) return;
    const v = c.v, vel = v.velocidade(), q = v.quat(), R = this.R, ej = c === this.jogador;
    this.amassa(c, p, dir, Math.min(60, f * 1.1));
    c.batido = true; c.tBatido = 0;
    const k = causa === 'baia' ? 0.45 : 0.72, lado = -Math.cos(v.yaw) * dir[0] + Math.sin(v.yaw) * dir[2];
    this.destroca(c.id, c.fi, c.cor, c.dano, [v.x, v.y, v.z], [...q] as Quat, [vel[0] * k + dir[0] * f * 0.25, causa === 'baia' ? -3 : clamp(vel[1], -4, 6) + 2 + Math.min(6, f * 0.12), vel[2] * k + dir[2] * f * 0.25],
      [R.range(-1, 1) * f * 0.06, clamp(lado, -1, 1) * f * 0.1 + R.range(-1, 1), R.range(-1, 1) * f * 0.09], c);
    this.ev.push({ t: 'batida', id: c.id, f, p, causa });
    if (ej) {
      this.encontro = f; this.tReal = 0; this.parada = 0.08; this.prejuizo = this.modo === 'normal' ? 0 : this.prejuizo; this.carga = this.modo === 'cruzamento' ? 40 : 25; this.atingidos = 0; this.pulos = 0;
      this.turbo.bateu();
      if (this.t - c.toque.t < 2.6 && c.toque.por >= 0) { this.marcado = c.toque.por; this.ev.push({ t: 'derrubado', por: c.toque.por }); }
      return;
    }
    // Rival: foi o jogador?
    c.vida--;
    const j = this.jogador, d = Math.hypot(v.x - j.v.x, v.z - j.v.z);
    let tipo: TipoDerrubada | null = null;
    if (this.t - c.toque.t < 2.6 && c.toque.por === j.id) tipo = tipoDe(causa);
    else if (d < 16 && !j.batido && j.v.v > 30) tipo = 'susto';
    if (tipo) this.derrubou(c, tipo, [v.x, v.y, v.z]);
  }
  private derrubou(r: { id: number }, tipo: TipoDerrubada, p: V3) {
    const j = this.jogador, vinganca = this.marcado === r.id;
    if (vinganca) this.marcado = -1;
    this.ev.push({ t: 'derrubada', por: j.id, alvo: r.id, tipo, vinganca, p });
    this.turbo.derrubada();
    if (j.batido && this.modo === 'normal') this.volta(true);
    else if (!j.batido) this.parada = 0.07;
  }

  // ------------------------------------------------------------ batida do jogador
  private passoBatido(dt: number, cmd: Comando) {
    const j = this.jogador, d = this.destrocos.get(j.id), c = this.dest.corpos.get(j.id);
    if (!d || !c) { this.volta(false); return; }
    j.tBatido += dt;
    // Conduz os destroços: empurra na direção da câmera, que segue o rumo de antes da batida.
    const s = Math.sin(j.v.rumo), co = Math.cos(j.v.rumo), fr = cmd.acel - cmd.freio, la = cmd.vira;
    const forca = (this.modo === 'show' ? 17 : 24) * dt;
    if (fr || la) this.dest.impulso(j.id, [(s * fr - co * la) * forca, 0, (co * fr + s * la) * forca]);
    if (this.modo === 'show') {
      this.energia -= dt * (5.5 + j.tBatido * 0.4); // cansa com o tempo: ninguém quica para sempre
      const chao = this.cid.chao(d.p[0], d.p[2], d.p[1] + 1).y;
      if (cmd.turbo && this.energia > 0 && d.p[1] - chao < 1.6 && this.t - this.pulos > 0.55) {
        this.pulos = this.t; this.energia -= 5;
        const v = c.rb.linvel(), h = Math.hypot(v.x, v.z), k = h < 30 ? 11 : 2;
        this.dest.impulso(j.id, [(s * (fr || 0.6) - co * la) * k, 8.5 - Math.min(0, v.y) * 0.5, (co * (fr || 0.6) + s * la) * k]);
        this.ev.push({ t: 'quique', p: [...d.p] as V3 });
      }
    }
  }
  /** Detona o carro destruído. */
  explode() {
    const j = this.jogador, d = this.destrocos.get(j.id);
    if (!j.batido || !d || this.carga < 100) return false;
    this.carga = 0;
    this.estoura([...d.p] as V3, 19, 1);
    this.dest.impulso(j.id, [0, 11, 0]);
    this.parada = 0.05;
    return true;
  }
  private estoura(p: V3, r: number, k: number) {
    this.ev.push({ t: 'explosao', p, r });
    const j = this.jogador;
    for (const u of [...this.traf.unidades]) { const d = Math.hypot(u.x - p[0], u.z - p[2]); if (d < r && Math.abs(u.y - p[1]) < 8) this.atropela(u, [(u.x - p[0]) / d * 14 * k * (1.3 - d / r), 7, (u.z - p[2]) / d * 14 * k * (1.3 - d / r)], [u.x - (u.x - p[0]) / d, u.y + 0.6, u.z - (u.z - p[2]) / d], 22); }
    for (const w of [...this.destrocos.values()]) { const dx = w.p[0] - p[0], dz = w.p[2] - p[2], d = Math.hypot(dx, dz); if (d < r && d > 0.5) { const f = 12 * k * (1.2 - d / r) * Math.min(1, 1600 / w.f.massa + 0.25); this.dest.impulso(w.id, [dx / d * f, 5 + f * 0.4, dz / d * f]); if (w.f.forma === 'tanque' && !w.pavio) w.pavio = 0.25; } }
    for (const q of [...this.rivais, j]) { const d = Math.hypot(q.v.x - p[0], q.v.z - p[2]); if (!q.batido && !q.fora && q.protegido <= 0 && d < r * 0.75) { if (j.batido) q.toque = { por: j.id, t: this.t }; this.bate(q, 24, [p[0], p[1] + 0.5, p[2]], [(q.v.x - p[0]) / (d || 1), 0.4, (q.v.z - p[2]) / (d || 1)], 'explosao'); } }
    if (j.batido) for (const o of this.visitas) { const dx = o.v.x - p[0], dz = o.v.z - p[2], d = Math.hypot(dx, dz) || 1; if (!o.batido && !o.fora && d < r * 0.75) this.avisa(o, { f: 24, ex: 0, ez: 0, nx: dx / d, nz: dz / d, l: [0, 0.6, 0], perde: true, causa: 'explosao' }, 0); }
  }

  // ------------------------------------------------------------ carros de outras pessoas
  /** O último tranco de cada pessoa que a nossa própria tela mostrou, e a força dele. */
  private senti = { id: -1, t: -9, f: 0 };
  private avisa(o: Visita, q: Tranco, espera = 0.25) { if (this.t - o.avisou < espera) return; o.avisou = this.t; this.ev.push({ t: 'trombada', com: o.id, ...q }); }
  /**
   * Cada aparelho cuida só do próprio carro: aqui o nosso sente o tranco, e a outra pessoa é avisada do dela. Quem perde o controle
   * decide na própria tela, onde viu a batida acontecer.
   */
  private comVisitas() {
    const j = this.jogador; if (j.fora) return;
    for (const o of this.visitas) {
      if (o.fora) continue; const dx = o.v.x - (j.batido ? this.destrocos.get(j.id)?.p[0] ?? j.v.x : j.v.x), dz = o.v.z - (j.batido ? this.destrocos.get(j.id)?.p[2] ?? j.v.z : j.v.z); if (dx * dx + dz * dz > 100) continue;
      const local = (p: V3): V3 => unrotate(o.v.quat(), [p[0] - o.v.x, p[1] - o.v.y, p[2] - o.v.z]);
      if (j.batido) { // os nossos destroços, conduzidos, derrubam quem estiver no caminho
        const d = this.destrocos.get(j.id); if (!d || o.batido || Math.abs(d.p[1] - o.v.y) > 2) continue;
        const f = rotate(d.q, [0, 0, 1]), h = caixas(d.p[0], d.p[2], Math.atan2(f[0], f[2]), j.f.larg / 2, j.f.comp / 2, o.v.x, o.v.z, o.v.yaw, o.f.larg / 2, o.f.comp / 2); if (!h) continue;
        const a = this.velDe(j.id), vn = (a[0] - o.vel[0]) * h.nx + (a[2] - o.vel[2]) * h.nz; if (vn < 4) continue;
        this.dest.impulso(j.id, [-h.nx * vn * 0.5, 1, -h.nz * vn * 0.5]); this.avisa(o, { f: Math.max(14, vn), ex: 0, ez: 0, nx: h.nx, nz: h.nz, l: local([h.px, o.v.y + 0.6, h.pz]), perde: true, causa: 'destrocos' }, 0.8); continue;
      }
      const h = caixas(j.v.x, j.v.z, j.v.yaw, j.f.larg / 2, j.f.comp / 2, o.v.x, o.v.z, o.v.yaw, o.f.larg / 2, o.f.comp / 2);
      if (!h || j.v.y > o.v.y + o.f.alt || o.v.y > j.v.y + j.f.alt) continue;
      if (j.v.y - o.v.y > 0.45 * o.f.alt && j.v.vy < -1 && !o.batido) { j.v.vy = 6; j.v.y += 0.3; j.toque = { por: o.id, t: this.t }; this.avisa(o, { f: 26, ex: 0, ez: 0, nx: 0, nz: 0, l: [0, o.f.alt, 0], perde: true, causa: 'vertical' }); continue; }
      const va = j.v.velocidade(), vn = (va[0] - o.vel[0]) * h.nx + (va[2] - o.vel[2]) * h.nz, m = j.f.massa * j.f.forca, n = o.f.massa * o.f.forca, ka = n / (m + n), p: V3 = [h.px, j.v.y + 0.6, h.pz], sai = Math.max(ka, 0.5);
      j.v.x -= h.nx * h.d * sai; j.v.z -= h.nz * h.d * sai; if (vn <= 0) continue;
      if (o.batido) { if (vn > 1) { this.amassa(j, p, [-h.nx, 0, -h.nz], clamp(vn * 0.35, 1.5, 9)); j.v.v *= 0.97; } continue; }
      const lat = Math.abs(h.nx * -Math.cos(j.v.yaw) + h.nz * Math.sin(j.v.yaw)) > 0.7 ? 2.1 : 1.1, I = vn * lat + (lat > 2 ? 2.2 : 0), kb = 1 - ka;
      j.v.empurra(-h.nx * I * ka * 0.6, -h.nz * I * ka * 0.6); j.toque = { por: o.id, t: this.t }; this.ev.push({ t: 'faisca', p, n: 10, id: j.id });
      if (this.senti.id !== o.id || this.t - this.senti.t > 0.4 || vn > this.senti.f) this.senti = { id: o.id, t: this.t, f: vn };
      if (vn > 2) this.amassa(j, p, [-h.nx, 0, -h.nz], clamp(vn * 0.9, 2, 11));
      let perde = false;
      if (vn > 17) { const pa = va[0] * h.nx + va[2] * h.nz, pb = -(o.vel[0] * h.nx + o.vel[2] * h.nz); perde = Math.abs(pa - pb) > 5 ? pa > pb : kb > ka; }
      if (vn > 1) this.avisa(o, { f: vn, ex: h.nx * I * kb * 0.9, ez: h.nz * I * kb * 0.9, nx: h.nx, nz: h.nz, l: local(p), perde, causa: 'lateral' }, perde ? 0.1 : 0.25);
      if (vn > 17 && !perde && j.protegido <= 0) this.bate(j, vn, p, [-h.nx, 0.15, -h.nz], 'lateral');
    }
  }
  /** Outra pessoa avisou que nos acertou. Se a nossa tela já mostrou esse tranco, com força parecida, ele não vale de novo. */
  trombado(o: Visita, q: Tranco) {
    const j = this.jogador; if (j.batido || j.fora || Math.hypot(o.v.x - j.v.x, o.v.z - j.v.z) > (q.causa === 'explosao' ? 40 : 26) + (Math.abs(o.v.v) + Math.abs(j.v.v)) * 0.25 || Math.abs(o.v.y - j.v.y) > 9) return;
    const forte = q.causa !== 'lateral', sentiu = !forte && this.senti.id === o.id && this.t - this.senti.t < 0.45 && this.senti.f > q.f * 0.5; j.toque = { por: o.id, t: this.t }; if (sentiu || j.protegido > 0) return;
    const l = rotate(j.v.quat(), [clamp(q.l[0], -3, 3), clamp(q.l[1], 0, 3), clamp(q.l[2], -6, 6)]), p: V3 = [j.v.x + l[0], j.v.y + l[1], j.v.z + l[2]];
    if (q.perde) { this.bate(j, clamp(q.f, 14, 45), p, q.causa === 'vertical' ? [0, -1, 0] : [q.nx, 0.15, q.nz], q.causa); return; }
    j.v.empurra(clamp(q.ex, -22, 22), clamp(q.ez, -22, 22)); this.ev.push({ t: 'faisca', p, n: 10, id: j.id }); if (q.f > 2) this.amassa(j, p, [q.nx, 0, q.nz], clamp(q.f * 0.9, 2, 11));
  }
  /** Outra pessoa bateu e disse que fomos nós. */
  creditou(o: Visita, causa: string) { this.derrubou(o, tipoDe(causa), [o.v.x, o.v.y, o.v.z]); }
  /** Amassado que aconteceu na tela da outra pessoa. `mostra`: com peça voando e barulho; quem acabou de chegar só vê o resultado. */
  amassaVisita(o: Visita, c: Choque, mostra: boolean) {
    const mudou = o.dano.aplica(c); if (!mostra) return; const q = o.v.quat(), g = rotate(q, [c.x, c.y, c.z]), d = rotate(q, [c.dx, c.dy, c.dz]), pos: V3 = [o.v.x, o.v.y, o.v.z];
    this.ev.push({ t: 'choque', id: o.id, c, p: [pos[0] + g[0], pos[1] + g[1], pos[2] + g[2]] });
    for (const w of mudou) if (w.estado === ARRANCADA && !(w.peca >= 12 && w.peca < 20)) this.soltaPeca(o.id, o.fi, o.cor, w.peca, pos, q, o.vel, d);
  }

  volta(premio: boolean) {
    const j = this.jogador, d = this.destrocos.get(j.id), p = d ? d.p : [j.v.x, j.v.y, j.v.z], q = this.cid.viaPerto(p[0], p[2], Math.max(p[1], 1), 400);
    // Os destroços ficam na rua, rolando, com o número antigo: é o que o replay continua mostrando.
    const velho = j.dano, casca = j.id;
    if (d) d.dono = null;
    j.id = this.novoId(); j.dano = new Dano(velho.m);
    if (this.acumula) for (const c of velho.choques) j.dano.aplica(c);
    j.batido = false; j.protegido = 2; j.toque.por = -1; this.tReal = 0;
    if (q) {
      const a = this.cid.ponto(q.via, q.s), s = Math.sin(j.v.rumo), c = Math.cos(j.v.rumo), soma = (de: string) => this.cid.rota(de, this.destino!).reduce((k, t) => k + this.cid.vias[t.via].len, 0);
      // Com destino marcado, volta já apontado para ele.
      const dir = q.via.mao ? 1 : this.destino ? (q.via.len - q.s + soma(q.via.b) <= q.s + soma(q.via.a) ? 1 : -1) : a.dx * s + a.dz * c >= 0 ? 1 : -1;
      const ss = clamp(q.s + dir * 30, 12, q.via.len - 12), y = this.cid.ponto(q.via, ss, dir * this.traf.lado(q.via, 0));
      j.v.coloca(y.x, y.y, y.z, Math.atan2(y.dx * dir, y.dz * dir), premio ? 46 : 24);
      this.traf.unidades = this.traf.unidades.filter((u) => Math.hypot(u.x - y.x, u.z - y.z) > 26);
      for (const w of [...this.destrocos.values()]) if (!w.dono && w.id !== casca && Math.hypot(w.p[0] - y.x, w.p[2] - y.z) < 16) { this.dest.tira(w.id); this.destrocos.delete(w.id); }
    }
    this.ev.push({ t: 'voltou', id: j.id });
  }
  /** A batida já pode acabar? */
  get acabouBatida() {
    const j = this.jogador;
    if (!j.batido) return false;
    if (this.modo === 'normal') return this.tReal > 2.9;
    const p = this.dest.corpos.get(j.id)?.parado ?? 9;
    if (this.modo === 'show') return (this.energia <= 0 && (p > 0.3 || this.energia < -30)) || p > 2.2;
    return this.tReal > 15 || (this.tReal > 6 && p > 1 && [...this.destrocos.values()].every((d) => !d.pavio));
  }

  // ------------------------------------------------------------ colisões entre carros
  private atropela(u: Unidade, v: V3, ponto: V3, f: number) {
    this.traf.tira(u.id);
    const g = TODOS[u.f], q = quatYPR(u.yaw, u.pitch, 0, [0, 0, 0, 1]), d = new Dano(molde(g)), R = this.R, l = Math.hypot(v[0], v[2]) || 1;
    const w = this.destroca(u.id, u.f, u.cor, d, [u.x, u.y, u.z], q, [Math.sin(u.yaw) * u.v * 0.5 + v[0], v[1], Math.cos(u.yaw) * u.v * 0.5 + v[2]], [R.range(-1.5, 1.5) + v[2] * 0.06, R.range(-2.5, 2.5), R.range(-1.5, 1.5) - v[0] * 0.06], null);
    this.amassa(w, ponto, [v[0] / l, 0.1, v[2] / l], Math.min(55, f));
    if (g.forma === 'tanque' && f > 9) w.pavio = 0.45;
    if (g.forma === 'caminhao' && f > 8) this.ev.push({ t: 'carga', p: [u.x, u.y + 2, u.z], v: [v[0], 4, v[2]], q: R.int(3) });
    this.causou(valor(g), [u.x, u.y, u.z]);
    return w;
  }
  private causou(v: number, p: V3) {
    this.prejuizo += v; this.atingidos++;
    this.carga = Math.min(100, this.carga + 14 + v / 9000);
    if (this.modo === 'show') this.energia = Math.min(100, this.energia + 16 / (1 + this.atingidos * 0.07));
    this.ev.push({ t: 'prejuizo', valor: v, p });
  }

  private colisoes() {
    const j = this.jogador, vivos = [j, ...this.rivais].filter((c) => !c.batido && !c.fora);
    for (const a of vivos) for (const u of [...this.traf.unidades]) {
      const dx = u.x - a.v.x, dz = u.z - a.v.z;
      if (dx * dx + dz * dz > 120 || a.batido) continue;
      const g = TODOS[u.f], h = caixas(a.v.x, a.v.z, a.v.yaw, a.f.larg / 2, a.f.comp / 2, u.x, u.z, u.yaw, g.larg / 2, g.comp / 2);
      if (!h || a.v.y > u.y + g.alt || u.y > a.v.y + a.f.alt) continue;
      const va = a.v.velocidade(), ub = [Math.sin(u.yaw) * u.v, Math.cos(u.yaw) * u.v], vn = (va[0] - ub[0]) * h.nx + (va[2] - ub[1]) * h.nz;
      if (vn <= 0.2) { a.v.x -= h.nx * h.d; a.v.z -= h.nz * h.d; continue; }
      const p: V3 = [h.px, a.v.y + 0.6, h.pz], mesma = Math.cos(a.v.rumo - u.yaw) > 0.35, leve = g.massa < 3300, prot = a.protegido > 0;
      const mf = clamp((2 * g.massa) / (g.massa + a.f.massa), 0.35, 1.55) / Math.sqrt(a.f.forca), fa = vn * mf;
      if ((mesma && leve) || prot || fa < LIMITE) {
        // Empurrão: o carro da frente voa e quem bateu segue.
        const k = clamp(1.15 * a.f.forca, 1, 1.7), rx = this.R.range(-0.35, 0.35);
        if (vn > 4.5 || prot) {
          const w = this.atropela(u, [h.nx * vn * k + -h.nz * vn * rx, 2.5 + vn * 0.17, h.nz * vn * k + h.nx * vn * rx], p, vn * 1.2);
          this.ultimoEmpurrao = { id: w.id, t: this.t };
          if (a === j) { this.ev.push({ t: 'empurrao', id: u.id, valor: valor(g), p }); this.turbo.ganha(5, 'agressao'); }
        } else { u.v = Math.max(u.v, va[0] * Math.sin(u.yaw) + va[2] * Math.cos(u.yaw)); }
        if (!prot) { this.amassa(a, p, [-h.nx, 0, -h.nz], clamp(vn * 0.45, 2, 11)); a.v.v *= 1 - clamp(vn * 0.004, 0.01, 0.12); }
      } else {
        this.bate(a, fa, p, [-h.nx, 0.15, -h.nz], 'trafego'); // antes do atropelo: a conta do prejuízo começa aqui
        this.atropela(u, [h.nx * vn * 0.75, 3 + vn * 0.1, h.nz * vn * 0.75], p, vn);
        if (a === j) this.encontro = vn;
      }
    }
    // Carro contra destroço
    for (const a of vivos) for (const w of this.destrocos.values()) {
      if (a.batido || w.id === a.id) continue;
      const dx = w.p[0] - a.v.x, dz = w.p[2] - a.v.z;
      if (dx * dx + dz * dz > 120 || Math.abs(w.p[1] - a.v.y) > 1.7) continue;
      const f = rotate(w.q, [0, 0, 1]), h = caixas(a.v.x, a.v.z, a.v.yaw, a.f.larg / 2, a.f.comp / 2, w.p[0], w.p[2], Math.atan2(f[0], f[2]), w.f.larg / 2, w.f.comp / 2);
      if (!h) continue;
      const va = a.v.velocidade(), vb = this.velDe(w.id), vn = (va[0] - vb[0]) * h.nx + (va[2] - vb[2]) * h.nz;
      if (vn <= 0.3) continue;
      const mf = clamp((2 * w.f.massa) / (w.f.massa + a.f.massa), 0.3, 1.5) / a.f.forca, p: V3 = [h.px, a.v.y + 0.6, h.pz];
      this.dest.impulso(w.id, [h.nx * vn * 0.9, 1.5 + vn * 0.08, h.nz * vn * 0.9]);
      const doJogador = w.dono === j && a !== j;
      if (doJogador) a.toque = { por: j.id, t: this.t };
      if (a.protegido <= 0 && (doJogador || (vn * mf > LIMITE * 1.35 && w.f.massa > 3000))) this.bate(a, Math.max(14, vn * mf), p, [-h.nx, 0.15, -h.nz], doJogador ? 'destrocos' : 'trafego');
      else if (a.protegido <= 0 && this.ultimoEmpurrao.id !== w.id) { this.amassa(a, p, [-h.nx, 0, -h.nz], clamp(vn * 0.35, 1.5, 9)); a.v.v *= 0.97; }
    }
    // Carro contra carro
    for (let i = 0; i < vivos.length; i++) for (let k = i + 1; k < vivos.length; k++) {
      const a = vivos[i], b = vivos[k];
      if (a.batido || b.batido) continue;
      const dx = b.v.x - a.v.x, dz = b.v.z - a.v.z;
      if (dx * dx + dz * dz > 49) continue;
      const h = caixas(a.v.x, a.v.z, a.v.yaw, a.f.larg / 2, a.f.comp / 2, b.v.x, b.v.z, b.v.yaw, b.f.larg / 2, b.f.comp / 2);
      if (!h || a.v.y > b.v.y + b.f.alt || b.v.y > a.v.y + a.f.alt) continue;
      // Cair em cima do outro.
      const cima = a.v.y - b.v.y > 0.45 * b.f.alt && a.v.vy < -1 ? [a, b] : b.v.y - a.v.y > 0.45 * a.f.alt && b.v.vy < -1 ? [b, a] : null;
      if (cima && cima[1].protegido <= 0) {
        const [s, t] = cima;
        t.toque = { por: s.id, t: this.t };
        s.v.vy = 6; s.v.y += 0.3;
        this.bate(t, 26, [t.v.x, t.v.y + t.f.alt, t.v.z], [0, -1, 0], 'vertical');
        continue;
      }
      const va = a.v.velocidade(), vb = b.v.velocidade(), vn = (va[0] - vb[0]) * h.nx + (va[2] - vb[2]) * h.nz, m = a.f.massa * a.f.forca, n = b.f.massa * b.f.forca, ka = n / (m + n), kb = m / (m + n);
      a.v.x -= h.nx * h.d * ka; a.v.z -= h.nz * h.d * ka; b.v.x += h.nx * h.d * kb; b.v.z += h.nz * h.d * kb;
      if (vn <= 0) continue;
      const p: V3 = [h.px, a.v.y + 0.6, h.pz], ej = a === j;
      // Trombada lateral rende mais para o lado: é assim que se joga alguém no muro.
      const lat = Math.abs(h.nx * -Math.cos(a.v.yaw) + h.nz * Math.sin(a.v.yaw)) > 0.7 ? 2.1 : 1.1, I = vn * lat + (lat > 2 ? 2.2 : 0);
      a.v.empurra(-h.nx * I * ka * (ej ? 0.6 : 1), -h.nz * I * ka * (ej ? 0.6 : 1)); b.v.empurra(h.nx * I * kb * (b === j ? 0.6 : 1.25), h.nz * I * kb * (b === j ? 0.6 : 1.25));
      a.toque = { por: b.id, t: this.t }; b.toque = { por: a.id, t: this.t };
      this.ev.push({ t: 'faisca', p, n: 10, id: a.id });
      if (vn > 2) { this.amassa(a, p, [-h.nx, 0, -h.nz], clamp(vn * 0.9, 2, 11)); this.amassa(b, p, [h.nx, 0, h.nz], clamp(vn * 0.9, 2, 11)); }
      // Pancada forte de frente na lateral ou de encontro: o mais leve perde.
      if (vn > 17) { const pa = va[0] * h.nx + va[2] * h.nz, pb = -(vb[0] * h.nx + vb[2] * h.nz), perde = Math.abs(pa - pb) > 5 ? (pa > pb ? b : a) : kb > ka ? b : a; if (perde.protegido <= 0) this.bate(perde, vn, p, perde === b ? [h.nx, 0.15, h.nz] : [-h.nx, 0.15, -h.nz], 'lateral'); }
    }
  }
  private ultimoEmpurrao = { id: -1, t: 0 };

  private passoFisica(dt: number) {
    this.dest.passo();
    for (const w of this.destrocos.values()) {
      const c = this.dest.corpos.get(w.id);
      if (!c) continue;
      const p = c.rb.translation(), q = c.rb.rotation();
      w.p = [p.x, p.y, p.z]; w.q = [q.x, q.y, q.z, q.w];
      if (w.pavio > 0 && (w.pavio -= dt) <= 0) { w.pavio = 0; this.estoura([...w.p] as V3, 24, 1.4); this.dest.impulso(w.id, [0, 9, 0]); this.causou(40000, w.p); }
    }
    for (const w of this.pecas.values()) {
      const c = this.dest.corpos.get(w.id);
      if (!c) continue;
      const p = c.rb.translation(), q = c.rb.rotation();
      w.p = [p.x, p.y, p.z]; w.q = [q.x, q.y, q.z, q.w];
      if (this.t - w.nasceu > 14) { this.dest.tira(w.id); this.pecas.delete(w.id); }
    }
    for (const k of this.dest.contatos) {
      const w = this.destrocos.get(k.id);
      if (!w) continue;
      if (k.f > 3.2) this.amassa(w, k.p, k.n, Math.min(k.f * 1.5, 40)); else this.ev.push({ t: 'faisca', p: k.p, n: 3, id: k.id });
      if (w.f.forma === 'tanque' && k.f > 7 && !w.pavio) w.pavio = 0.3;
    }
    // Destroços contra o trânsito que ainda anda
    for (const w of [...this.destrocos.values()]) {
      const v = this.velDe(w.id), vel = Math.hypot(v[0], v[2]);
      for (const u of [...this.traf.unidades]) {
        const dx = u.x - w.p[0], dz = u.z - w.p[2];
        if (dx * dx + dz * dz > 130 || Math.abs(w.p[1] - u.y) > 2.6) continue;
        const f = rotate(w.q, [0, 0, 1]), g = TODOS[u.f], h = caixas(w.p[0], w.p[2], Math.atan2(f[0], f[2]), w.f.larg / 2, w.f.comp / 2, u.x, u.z, u.yaw, g.larg / 2, g.comp / 2);
        if (!h) continue;
        const vn = (v[0] - Math.sin(u.yaw) * u.v) * h.nx + (v[2] - Math.cos(u.yaw) * u.v) * h.nz;
        if (vn < 3) { u.v = Math.min(u.v, vel); continue; }
        const k = clamp((1.7 * w.f.massa) / (w.f.massa + g.massa), 0.3, 1.3);
        this.atropela(u, [h.nx * vn * k * 0.8, 1.5 + vn * 0.1, h.nz * vn * k * 0.8], [h.px, u.y + 0.7, h.pz], vn * 1.2);
        this.amassa(w, [h.px, w.p[1] + 0.6, h.pz], [-h.nx, 0, -h.nz], Math.min(40, vn));
        this.dest.impulso(w.id, [-h.nx * vn * 0.45, 0, -h.nz * vn * 0.45]);
      }
    }
    const j = this.jogador.v;
    for (const w of [...this.destrocos.values()]) if (!w.dono && Math.hypot(w.p[0] - j.x, w.p[2] - j.z) > 330) { this.dest.tira(w.id); this.destrocos.delete(w.id); }
  }

  // ------------------------------------------------------------ riscos, objetos e serviços
  private riscos(dt: number) {
    const v = this.jogador.v, T = this.turbo;
    this.noRisco = ''; const m = Math.abs(v.v) * dt;
    if (v.derrapando) { this.rende('derrapagem', m); T.ganha(8 * dt, 'manobra'); this.noRisco = 'Derrapagem'; }
    if (!v.noChao && v.tempoAr > 0.3) { this.rende('ar', m); T.ganha(10 * dt, 'manobra'); this.noRisco = 'No ar'; }
    const via = v.chao.via >= 0 ? this.cid.vias[v.chao.via] : null;
    let contra = false;
    if (via && via.tipo !== 'servico' && v.v > 22) {
      const q = this.cid.viaPerto(v.x, v.z, v.y, 24);
      if (q && q.via === via) { const p = this.cid.ponto(via, q.s), al = p.dx * Math.sin(v.rumo) + p.dz * Math.cos(v.rumo); contra = via.mao ? al < -0.7 : Math.abs(al) > 0.7 && q.lado * Math.sign(al) < -1.2; }
    }
    if (contra) { if (this.contramao === 0) this.ev.push({ t: 'contramao' }); this.contramao += dt; this.rende('contramao', m); T.ganha(6 * dt, 'risco'); this.noRisco = 'Contramão'; } else this.contramao = 0;
    this.vacuo = false;
    for (const r of [...this.rivais, ...this.visitas]) if (!r.batido && !r.fora) { const dx = r.v.x - v.x, dz = r.v.z - v.z, s = Math.sin(v.rumo), c = Math.cos(v.rumo), f = dx * s + dz * c; if (f > 4 && f < 26 && Math.abs(dx * c - dz * s) < 1.8 && v.v > 30) this.vacuo = true; }
    if (this.vacuo) { this.rende('vacuo', m); T.ganha(4 * dt, 'risco'); this.noRisco = 'Vácuo'; if (v.v < v.f.vturbo) v.v += 3 * dt; }
    for (const u of this.traf.unidades) {
      const dx = u.x - v.x, dz = u.z - v.z;
      if (Math.abs(dx) + Math.abs(dz) > 14) { if (u.fina && Math.abs(dx) + Math.abs(dz) > 60) u.fina = false; continue; }
      if (u.fina || Math.abs(u.y - v.y) > 2) continue;
      const s = Math.sin(v.rumo), c = Math.cos(v.rumo), f = dx * s + dz * c, l = Math.abs(dx * c - dz * s), g = TODOS[u.f], rel = Math.abs(v.v - u.v * Math.cos(u.yaw - v.rumo));
      if (Math.abs(f) < 2.5 + g.comp / 2 && l < (v.f.larg + g.larg) / 2 + 1.2 && rel > 12) { u.fina = true; T.ganha(5, 'risco'); this.rende('fina', 1, 4); this.ev.push({ t: 'fina' }); }
    }
  }

  private objetos(c: Carro) {
    const v = c.v, vel = v.velocidade();
    for (const o of this.cid.gradeObj.at(v.x, v.z)) {
      if (this.quebrados.has(o.id)) continue;
      const dx = o.x - v.x, dz = o.z - v.z, s = Math.sin(v.yaw), co = Math.cos(v.yaw), f = Math.abs(dx * s + dz * co), l = Math.abs(dx * co - dz * s);
      if (f > v.f.comp / 2 + Math.min(o.r, 0.8) || l > v.f.larg / 2 + o.r || v.y > o.y + o.alt || v.y + v.f.alt < o.y) continue;
      if (Math.abs(v.v) < 5 && o.tipo !== 'portao') { v.v *= 0.5; continue; }
      if (o.tipo === 'conteiner' && Math.abs(v.v) > 22 && c.protegido <= 0) { this.quebrados.add(o.id); this.ev.push({ t: 'objeto', o, p: [o.x, o.y, o.z], v: vel }); this.bate(c, Math.abs(v.v) * 0.7, [o.x - dx * 0.5, v.y + 0.7, o.z - dz * 0.5], [-dx / (Math.hypot(dx, dz) || 1), 0.1, -dz / (Math.hypot(dx, dz) || 1)], 'parede'); return; }
      this.quebrados.add(o.id);
      this.ev.push({ t: 'objeto', o, p: [o.x, o.y, o.z], v: vel });
      const pesa = PESADOS.has(o.tipo);
      if (pesa) { v.v *= 0.965; this.amassa(c, [v.x + s * v.f.comp / 2 + (dx * 0.4), v.y + 0.6, v.z + co * v.f.comp / 2 + dz * 0.4], [-s, 0, -co], 5.5); }
    }
  }
  private servicos() {
    const v = this.jogador.v;
    for (const s of this.cid.servicos) if (Math.abs(s.x - v.x) + Math.abs(s.z - v.z) < 9 && Math.hypot(s.x - v.x, s.z - v.z) < 5.5 && this.t - (this.servicoT.get(s.id) ?? -99) > 6) {
      this.servicoT.set(s.id, this.t);
      if (s.tipo === 'oficina') this.jogador.dano.limpa();
      if (s.tipo === 'posto') this.turbo.barra = this.turbo.max;
      this.ev.push({ t: 'servico', s });
    }
  }

  /** Distância pelas ruas até um cruzamento. */
  distancia(v: Veiculo, no: string) {
    const q = this.cid.viaPerto(v.x, v.z, v.y, 300), B = this.cid.nos[no];
    if (!q) return Math.hypot(v.x - B.x, v.z - B.z);
    const soma = (de: string) => this.cid.rota(de, no).reduce((s, t) => s + this.cid.vias[t.via].len, 0);
    return Math.min(q.s + soma(q.via.a), q.via.len - q.s + soma(q.via.b));
  }
}

const tipoDe = (causa: string): TipoDerrubada => (['baia', 'trafego', 'vertical', 'lateral', 'destrocos', 'explosao'].includes(causa) ? (causa as TipoDerrubada) : 'parede');
/** O que faz o carro perder embalo e amassar ao ser derrubado. */
const PESADOS = new Set<string>(['arvore', 'sombreiro', 'ipe', 'quiosque', 'cabine', 'poste', 'banca', 'ponto']);
export const comandoParado = PARADO;
export const paraFrente = (yaw: number) => [Math.sin(yaw), Math.cos(yaw)];
export { wrap };

/** Dois retângulos girados: normal de a para b, profundidade e ponto de contato. */
export function caixas(ax: number, az: number, ay: number, aw: number, al: number, bx: number, bz: number, by: number, bw: number, bl: number) {
  const sa = Math.sin(ay), ca = Math.cos(ay), sb = Math.sin(by), cb = Math.cos(by), dx = bx - ax, dz = bz - az;
  const E = [[ca, -sa], [sa, ca], [cb, -sb], [sb, cb]];
  let d = Infinity, nx = 0, nz = 0;
  for (const [ex, ez] of E) {
    const ra = aw * Math.abs(ca * ex - sa * ez) + al * Math.abs(sa * ex + ca * ez), rb = bw * Math.abs(cb * ex - sb * ez) + bl * Math.abs(sb * ex + cb * ez);
    const c = dx * ex + dz * ez, s = ra + rb - Math.abs(c);
    if (s <= 0) return null;
    if (s < d) { d = s; const k = c < 0 ? -1 : 1; nx = ex * k; nz = ez * k; }
  }
  // Ponto: média dos cantos de um dentro do outro.
  let px = 0, pz = 0, n = 0;
  const cantos = (x: number, z: number, s: number, c: number, w: number, l: number, X: number, Z: number, S: number, C: number, W: number, L: number) => {
    for (const [i, k] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) { const qx = x + i * w * c + k * l * s, qz = z - i * w * s + k * l * c, ex = qx - X, ez = qz - Z; if (Math.abs(ex * C - ez * S) <= W + 0.02 && Math.abs(ex * S + ez * C) <= L + 0.02) { px += qx; pz += qz; n++; } }
  };
  cantos(ax, az, sa, ca, aw, al, bx, bz, sb, cb, bw, bl); cantos(bx, bz, sb, cb, bw, bl, ax, az, sa, ca, aw, al);
  if (n) { px /= n; pz /= n; } else { px = ax + dx / 2; pz = az + dz / 2; }
  return { nx, nz, d, px, pz };
}
