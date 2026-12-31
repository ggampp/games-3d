import { Vector3 } from 'three';
import { ESTACOES, Radio, SEGUINTE } from './audio/radio.ts';
import { Som } from './audio/som.ts';
import { acordado, aparelho, perfil, telaCheia } from './core/aparelho.ts';
import { ATALHO, type Cidade } from './city/cidade.ts';
import type { Regiao } from './city/ruas.ts';
import { Rng, clamp, rotate, type Quat, type V3 } from './core/util.ts';
import { Dano } from './crash/dano.ts';
import { aquece } from './crash/destrocos.ts';
import { molde } from './crash/forma.ts';
import { ficha, indice, TODOS } from './drive/carros.ts';
import { PARADO } from './drive/veiculo.ts';
import { Entrada, type Acao, type Modo } from './input/entrada.ts';
import { placas, abrevia } from './city/placas.ts';
import { caminho, destinoNo, Guia, type Destino, type Lugar } from './city/guia.ts';
import { CACADAS, FESTA, LICENCAS, MISSOES, NOME_TIPO, type Missao } from './missions/dados.ts';
import { reais, tempoTxt } from './missions/motor.ts';
import { Partida } from './missions/partida.ts';
import { Turma } from './rede/turma.ts';
import { Palco, type Clima } from './render/palco.ts';
import { CenaMenu } from './render/cenaMenu.ts';
import { Cabine } from './replay/cabine.ts';
import { Gravador, type Fita } from './replay/fita.ts';
import { album, cacadaDisponivel, guarda, licenca, registra, totalEstrelas, type Progresso } from './save/save.ts';
import { Mundo, type Carro, type Evento, type TipoDerrubada } from './sim/mundo.ts';
import { Robo } from './sim/robo.ts';
import { cartaoMissao, metaTxt, Paginas } from './ui/paginas.ts';
import { Toque } from './ui/toque.ts';
import { COR_TIPO, el, Hud, Mapa, metros, ROTA } from './ui/tela.ts';

const DT = 1 / 60;
type Estado = 'menu' | 'livre' | 'missao' | 'resultado' | 'pausa' | 'garagem' | 'replay';
const TXT: Record<TipoDerrubada, [string, string]> = { parede: ['No muro!', 'parede'], trafego: ['No trânsito!', 'trafego'], vertical: ['Caiu em cima!', 'vertical'], lateral: ['De lado!', 'lateral'], susto: ['Foi no susto!', 'susto'], destrocos: ['Levou junto!', 'destrocos'], explosao: ['Explodiu!', 'explosao'], baia: ['Foi pra baía!', 'baia'] };
const REG: Record<Regiao, string> = { ponte: 'Ponte', niteroi: 'Niterói', rio: 'Rio de Janeiro' };
const FAMOSAS: Record<Regiao, [string, TipoDerrubada]> = { ponte: ['Mergulho da Ponte', 'baia'], niteroi: ['Carimbo do Estaleiro', 'parede'], rio: ['Contramão dos Arcos', 'trafego'] };

export class Jogo {
  estado: Estado = 'menu';
  w: Mundo; pal: Palco; som = new Som(); ent = new Entrada(); hud: Hud; mapa: Mapa; pag: Paginas; partida: Partida | null = null; private dedos: Toque;
  grav = new Gravador(); cabine: Cabine | null = null;
  private acc = 0; private ultimo = 0; private t = 0; private R = new Rng(Date.now() & 0xffff); private robo: Robo | null = null;
  private voltaPara: Estado = 'livre'; private freio = false;
  // batida em curso e fitas
  private bat: { n: number; id: number; f: number; pecas: number; voo: number; lugar: string } | null = null; private espera: { ate: number; faz: () => void } | null = null; ultimaFita: Fita | null = null; private melhor: Fita | null = null;
  // missão
  /** Cena da derrubada: enquanto ela passa, o piloto automático dirige. */
  private corte: Robo | null = null;
  /** Tela de abertura da missão. */
  private abre: { t: number; tela: HTMLElement; pinta: (u: number) => void; pula: boolean } | null = null;
  private contagem = 0; private fimEm = 0; private segura = 0; private cartao = 0; private festa: { n: number; vez: number; rodada: number; pontos: number[] } | null = null;
  // passeio
  /** Nome de quem entrou pelo login do site; vazio quando não há login. */
  pessoa = '';
  /** O passeio junto com outras pessoas. */
  readonly turma: Turma; get carregado() { return !this.cortina && this.ensaiado === 'pronto' && this.pal.cidade.pronto(this.w.jogador.v.x, this.w.jogador.v.z, 210); } get freando() { return this.freio; }
  /** Milissegundos que passaram desde o último passo do mundo: a posição do carro é de antes deles. */
  get sobra() { return this.acc * 1000; }
  private radioNo = ''; private radioAte = 0; readonly guia: Guia;
  private caca: { c: Carro; carro: string; t: number } | null = null; private cacaT = 45; private combo = 0; private comboT = 0; private climaT = 0; private climaI = 0; private rajada = 0;
  private rua = { nome: '', t: 0, dist: 0, fora: 0, x: 0, z: 0 }; private tam: Record<string, number> = {}; private showRua = '';
  private quadros: number[] = [];
  readonly p: Progresso; readonly ui: HTMLElement;

  constructor(canvas: HTMLCanvasElement, ui: HTMLElement, cid: Cidade, p: Progresso) {
    this.p = p; this.ui = ui;
    this.pal = new Palco(canvas, cid);
    this.pal.chaoDe = (q) => cid.chao(q[0], q[2], q[1] + 0.8).y;
    this.w = new Mundo(cid, ficha(p.carro), this.cor());
    this.hud = new Hud(ui); this.mapa = new Mapa(cid); this.guia = new Guia(cid); this.pag = new Paginas(this); this.turma = new Turma(this);
    this.dedos = new Toque(ui, this.ent); this.w.traf.peso = perfil.carros;
    this.hud.aoTocar(() => { const m = MISSOES.find((q) => q.n === this.cartao); if (m && m.licenca <= licenca(totalEstrelas(p))) { telaCheia(); this.comeca(m); } }, () => this.ent.novas.add('gps'));
    document.addEventListener('visibilitychange', () => { if (document.hidden) { this.pausa(); this.som.esconde(true); } else if (this.estado !== 'pausa') this.som.esconde(false); if (!document.hidden) acordado(); });
    this.ent.gesto = () => this.som.acorda();
    for (const v of cid.vias) this.tam[v.nome] = (this.tam[v.nome] ?? 0) + v.len;
    this.aplica();
  }
  private cor() { return this.p.cores[this.p.carro] ?? ficha(this.p.carro).cores[0]; }
  salva() { guarda(this.p); }
  aplica() { const o = this.p.opcoes; if (this.estado !== 'menu') this.trilha(this.inst); this.som.volumes(o.som); this.pal.tremor = o.tremor; this.pal.define(o.qualidade); this.ent.teclas(o.teclas); this.ent.acelSozinho = o.sozinho; this.ent.sensivel = o.sensivel; this.ent.usaInclinacao(aparelho === 'celular' && o.inclina); }
  /** Como se chama o comando no que a pessoa tem na mão. Vazio quando não há botão para ele. */
  private tc(a: Acao) {
    const N: Partial<Record<Modo, Partial<Record<Acao, string>>>> = { pad: { turbo: 'A', explode: 'B', mao: 'X', show: 'LB+RB', replay: '↑', gps: '↓', ok: 'A' }, remoto: { turbo: '▲', explode: '▲', mao: 'OK', ok: 'OK' }, toque: { turbo: 'Turbo', explode: 'Explode', ok: 'Pista', gps: 'Toque aqui' } }, n = N[this.ent.modo];
    return n ? n[a] ?? '' : this.ent.tecla(a, this.p.opcoes.teclas);
  }
  /** Botão Voltar do celular ou do controle remoto. Devolve falso só no menu, onde voltar é sair do jogo. */
  volta(): boolean {
    if (this.cortina && !this.pag.aberta) return true;
    if (this.abre) { this.abre.pula = true; return true; }
    if (this.estado === 'replay') { this.cabine?.sai(); return true; }
    if (this.pag.aberta) return this.pag.volta();
    this.pausa(); return true;
  }
  /** Esc: volta uma tela; na rua, abre a pausa; no menu, segue o passeio. */
  private esc() { if (!this.volta() && this.pag.noMenu) this.livre(); }

  async inicia() { await this.som.prepara(); this.menu(); this.ultimo = performance.now(); requestAnimationFrame(this.quadro); }

  // ------------------------------------------------------------ troca de estado
  private limpaTudo() {
    this.pal.cidade.guarda = null;
    this.abre?.tela.remove(); this.abre = null; this.corte = null; this.pal.semaforo(null); this.pal.filma(this.w.cid, null); this.hud.cinema(false);
    this.fechaFita(true); if (this.partida?.m.turma) this.turma.larguei();
    this.cabine?.fecha(); this.cabine = null; this.partida?.acaba(); this.partida = null; this.caca = null; this.bat = null; this.guia.marca(null); this.pal.trilho([]); this.fimEm = 0; this.contagem = 0;
    this.w.limpa(); this.pal.fx.limpa(); this.hud.cartaoMissao(null); this.hud.batida(null, 0, ''); this.hud.vidaRival(null); this.acc = 0; this.pal.corta(); this.grav.conserta(this.w.jogador.id);
  }
  /** Placas e portões já achados continuam quebrados no passeio. */
  private achados(vale: boolean) { const f = new Set<number>(); if (vale) for (const o of this.w.cid.objetos) if ((o.tipo === 'placa' && this.p.placas.includes(o.n)) || (o.tipo === 'portao' && this.p.portoes.includes(o.n))) { f.add(o.id); this.w.quebrados.add(o.id); } this.pal.cidade.refaz(f); }

  menu() {
    this.giroMenu = { ult: null, off: [0, 0, 0], y: null, alto: null };
    this.limpaTudo(); this.festa = null;
    this.w.trocaCarro(ficha(this.p.carro), this.cor()); const v = this.w.cid.inicio();
    this.w.largada(this.w.jogador, v.a, { via: v.i, direto: true }, 0, 20);
    this.w.abasteceTudo(); this.achados(true); this.robo = null; this.w.traf.limpa(); (this.cena ??= new CenaMenu(this.w.cid)).comeca(indice(this.p.carro), this.cor()); this.pal.cidade.guarda = this.saida(); this.estado = 'menu'; this.hud.mostra(false); this.pal.marcos([]); this.pal.muda('tarde'); this.som.silencia(); this.rad.liga(null); this.som.cala(); this.som.toca('passeio'); this.pag.menu();
  }
  /** Passeio livre. Depois de uma missão, continua do mesmo lugar. */
  livre(daqui = false) {
    if (this.festa) { this.menu(); return; }
    const v = this.w.jogador.v, pos: V3 = [v.x, v.y, v.z], h = v.rumo, eraMissao = !!this.partida;
    this.limpaTudo(); this.robo = null; this.pag.fecha();
    this.w.trocaCarro(ficha(this.p.carro), this.cor());
    if (daqui) { const q = this.w.cid.viaPerto(...([pos[0], pos[2], Math.max(1, pos[1])] as [number, number, number]), 400); this.w.jogador.v.coloca(...pos, h, 0); if (q) this.w.volta(false); }
    else { const a = this.saida(); this.w.jogador.v.coloca(a.x, a.y, a.z, a.rumo, 14); }
    this.w.ev.length = 0; this.w.abasteceTudo(); this.achados(true);
    telaCheia(); acordado(); this.w.turbo.barra = 100; this.estado = 'livre'; this.hud.mostra(true); this.fachos(); this.trilha('passeio'); this.ent.limpa(); this.pal.corta();
    if (eraMissao) this.outroClima();
    if (!this.p.visto.includes('inicio')) { this.p.visto.push('inicio'); this.salva(); }
  }
  /** De onde o passeio começa quando se vem do menu. */
  saida(): Lugar { const v = this.w.cid.inicio(), a = this.w.cid.ponto(v, 12, 2); return { x: a.x, y: a.y, z: a.z, rumo: Math.atan2(a.dx, a.dz) }; }
  /** Leva o carro para trás de alguém da sala, na mesma rua e no mesmo sentido. `vaga`: o lugar de cada um na fila, para não cair um em cima do outro. */
  vaiAte(p: V3, q: Quat, vaga: number) {
    if (this.estado === 'pausa') this.som.pausa(false); if (this.estado !== 'livre') this.livre();
    const w = this.w, c = w.cid, f = rotate(q, [0, 0, 1]), r = c.viaPerto(p[0], p[2], p[1], 160), v = w.jogador.v; if (w.jogador.batido) w.volta(false);
    if (r) { const d = this.sentido(r.via, r.s, f), beira = Math.min(4, r.via.len / 2), s = clamp(r.s - d * (9 + 4 * vaga), beira, r.via.len - beira), m = Math.min(1.9, r.via.meia - 2.2), a = c.ponto(r.via, s, vaga % 2 ? m : -m); v.coloca(a.x, a.y, a.z, Math.atan2(a.dx * d, a.dz * d), 0); }
    else v.coloca(p[0] - f[0] * 9, p[1] + 0.3, p[2] - f[2] * 9, Math.atan2(f[0], f[2]), 0);
    w.jogador.protegido = 2; w.ev.length = 0; w.traf.limpa(); w.abasteceTudo(); this.poses(); this.pal.corta(); this.ent.limpa(); this.acc = 0;
  }
  /** Aparece direto num ponto do mapa, parado na mão certa da rua. */
  salta(d: Destino) {
    if (this.estado === 'pausa') this.despausa(); if (this.estado !== 'livre') this.livre();
    const w = this.w, c = w.cid, via = c.vias[d.via], v = w.jogador.v; if (w.jogador.batido) w.volta(false);
    const beira = Math.min(14, via.len / 2), s = clamp(d.s, beira, via.len - beira), k = via.mao || Math.cos(v.rumo) * c.ponto(via, s).dz + Math.sin(v.rumo) * c.ponto(via, s).dx >= 0 ? 1 : -1, a = c.ponto(via, s, k * Math.min(2, via.meia - 2.2));
    v.coloca(a.x, a.y, a.z, Math.atan2(a.dx * k, a.dz * k), 0); this.rua.nome = ''; this.marca(null);
    w.jogador.protegido = 2; w.ev.length = 0; w.traf.limpa(); w.abasteceTudo(); this.poses(); this.pal.corta(); this.ent.limpa(); this.acc = 0;
  }
  private sentido(via: Parameters<Cidade['ponto']>[0], s: number, f: V3) { const a = this.w.cid.ponto(via, s); return a.dx * f[0] + a.dz * f[2] >= 0 ? 1 : -1; }
  private fachos() {
    const l = licenca(totalEstrelas(this.p)), d = this.guia.destino, N = this.w.cid.nos, m = MISSOES.filter((q) => q.licenca <= l).map((q) => ({ ...N[q.no], cor: COR_TIPO[q.tipo] }));
    this.pal.marcos(d && !m.some((q) => Math.hypot(q.x - d.x, q.z - d.z) < 6) ? [...m, { ...d, cor: ROTA }] : m);
  }
  private outroClima() { const c: Clima[] = ['tarde', 'dia', 'noite', 'dia']; this.climaI = (this.climaI + 1) % c.length; this.climaT = 0; this.pal.muda(c[this.climaI]); }
  /** Marca um ponto do mapa (ou um cruzamento) e passa a mostrar o caminho até ele. */
  marca(d: Destino | string | null) { this.guia.marca(typeof d === 'string' ? destinoNo(this.w.cid, d) : d); if (!d) this.pal.trilho([]); if (!this.partida) this.fachos(); }

  /** `rapida`: sem a tela de abertura, para quem está tentando de novo. */
  comeca(m: Missao, rapida = false) {
    this.limpaTudo(); this.robo = null; this.pag.fecha(); this.melhor = null; this.som.cala(); this.hud.semFala();
    this.partida = new Partida(this.w, m, { f: this.p.carro, cor: this.cor() });
    this.w.ev.length = 0; this.achados(false); this.grav.conserta(this.w.jogador.id);
    this.estado = 'missao'; this.contagem = m.tipo === 'cruzamento' ? 1.2 : 3; this.hud.mostra(true); this.ent.limpa(); this.pal.corta(); this.alvoMissao();
    if (m.neblina) this.pal.muda('neblina'); else if (this.pal.clima === 'neblina') this.pal.muda('tarde');
    this.trilha(m.tipo === 'furia' || m.tipo === 'alvo' || m.tipo === 'cruzamento' || m.tipo === 'ataque' ? 'briga' : 'corrida');
    if (m.tipo !== 'cruzamento') { const v = this.w.jogador.v, d = 17 + (['corrida', 'eliminacao'].includes(m.tipo) ? Math.floor((m.rivais ?? 0) / 2) * 9 : 0), x = v.x + Math.sin(v.rumo) * d, z = v.z + Math.cos(v.rumo) * d; this.pal.semaforo([x, this.w.cid.chao(x, z, v.y + 1).y, z], v.rumo); }
    if (!rapida) { const a = this.pag.abertura(m, this.partida.motor.metas, this.percurso(m), () => { if (this.abre) this.abre.pula = true; }); this.abre = { t: 0, ...a, pula: false }; }
    this.poses();
  }
  /** O caminho da missão, para o mapa da abertura. */
  private percurso(m: Missao): number[][] {
    const cid = this.w.cid, v = this.w.jogador.v, l: number[][] = [[v.x, v.z]]; let de: Lugar = { x: v.x, y: v.y, z: v.z, rumo: v.rumo };
    for (const p of m.pontos) { const c = caminho(cid, de, destinoNo(cid, p)); if (!c?.p.length) continue; for (const q of c.p) l.push([q[0], q[2]]); const a = c.p[Math.max(0, c.p.length - 2)], b = c.p[c.p.length - 1]; de = { x: b[0], y: b[1], z: b[2], rumo: c.p.length > 1 ? Math.atan2(b[0] - a[0], b[2] - a[2]) : de.rumo }; }
    return l;
  }
  private abertura(real: number, carregando: boolean) {
    const a = this.abre!; a.t += real; a.pinta(Math.min(1, Math.max(0, a.t - 0.35) / 1.7));
    const pula = a.pula || this.ent.apertou('ok') || this.ent.apertou('mao');
    if (this.contagem > 0 && (carregando || !(pula || a.t > 5))) return true;
    a.tela.remove(); this.abre = null; this.ent.limpa(); this.pal.corta(); this.acc = 0; return false;
  }

  /** A câmera vai atrás do rival derrubado, em câmera lenta. */
  private filmaDerrubada(id: number) {
    const w = this.w, r = w.rivais.find((q) => q.id === id);
    if (!r || !this.p.opcoes.cortes || this.fimEm > 0 || this.contagem > 0 || (this.estado !== 'livre' && this.estado !== 'missao') || w.jogador.batido || w.modo !== 'normal' || (this.corte && w.cena > 1.2)) return;
    w.cena = 1.9; this.pal.filma(w.cid, 'derrubada', id, r.v.rumo); this.corte = new Robo(w, this.partida?.m.pontos.length ? this.partida : null); this.ent.apertou('ok'); this.ent.apertou('volta');
  }
  private fimDoCorte() { if (!this.corte) return; this.corte = null; this.w.cena = 0; this.pal.filma(this.w.cid, null); }
  private poses() { this.pal.poses.guarda(this.w); this.pal.poses.guarda(this.w); }
  private alvoMissao() { const a = this.partida?.alvo; this.guia.marca(a ? destinoNo(this.w.cid, a) : null); this.pal.marcos(a ? [{ ...this.w.cid.nos[a], cor: '#ff5fa2' }] : []); }
  desiste() { this.livre(true); }

  private acabou(est: number, motivo: string) {
    const P = this.partida!, m = P.m, M = P.motor;
    this.fechaFita(true);
    this.w.marcado = -1;
    this.estado = 'resultado'; this.som.silencia(); this.hud.mostra(false);
    if (m.turma) { this.pal.filma(this.w.cid, null); this.w.cena = 0; this.pal.semaforo(null); this.pag.placar(); return; }
    if (this.festa) { const f = this.festa; f.pontos[f.vez] += Math.round((M.valor / M.metas[2]) * 1000); f.vez++; if (f.vez >= f.n) { f.vez = 0; f.rodada++; } if (f.rodada >= 5) this.pag.festaFim(f.pontos); else this.festaProxima(); return; }
    this.pal.filma(this.w.cid, null); this.w.cena = 0; this.pal.semaforo(null);
    const v = m.tipo === 'chamas' || m.tipo === 'volta' ? M.t : m.tipo === 'corrida' || m.tipo === 'eliminacao' ? M.posicao : m.tipo === 'alvo' ? M.batidas : M.valor;
    const antes = totalEstrelas(this.p), r = registra(this.p, m.n, est, v, ['corrida', 'eliminacao', 'chamas', 'volta', 'alvo'].includes(m.tipo)); this.salva();
    const nov = [...(r.subiu !== null ? [`Licença ${LICENCAS[r.subiu].nome}!`] : []), ...r.carros.map((c) => `Carro novo: ${ficha(c).nome}`)];
    this.som.fala(est ? (r.recorde && est === 3 ? 'narrador_recorde' : 'narrador_vitoria') : 'narrador_derrota', true);
    this.pag.resultado(m, est, motivo, M.metas, nov, r.recorde && est > 0, !!this.melhor, r.subiu !== null, antes);
  }

  /** A sala encerrou a corrida antes de chegarmos. */
  encerraCorrida() { if (!this.partida?.m.turma) return; if (this.estado === 'pausa') { this.som.pausa(false); this.pag.fecha(); } this.fimDoCorte(); this.acabou(0, 'Não chegou'); }

  festaComeca(n: number) { this.festa = { n, vez: 0, rodada: 0, pontos: Array(n).fill(0) }; this.festaProxima(); }
  private festaProxima() { const f = this.festa!, m = FESTA[f.rodada]; this.pag.festaVez(f.vez, m, f.rodada + 1, f.pontos, () => this.comeca(m, true)); }

  pausa() { if (this.estado !== 'livre' && this.estado !== 'missao') return; this.voltaPara = this.estado; this.estado = 'pausa'; this.som.pausa(true); this.pag.pausa(); this.turma.avisa(); }
  despausa() { if (this.estado !== 'pausa') return; telaCheia(); this.pag.fecha(); this.estado = this.voltaPara; this.som.pausa(false); this.ent.limpa(); this.ultimo = performance.now(); }

  garagem() {
    const doMenu = this.estado === 'menu'; if (this.estado === 'pausa') this.som.pausa(false);
    this.limpaTudo(); this.robo = null; this.estado = 'garagem'; this.hud.mostra(false); this.pal.marcos([]); this.som.silencia();
    const vaga = (this.cena ??= new CenaMenu(this.w.cid)).vaga(this.w.cid); this.vitrine.pos = vaga.pos; this.vitrine.v = vaga.v; this.w.traf.limpa(); this.pal.muda('tarde');
    this.pag.garagem(() => (doMenu ? this.menu() : this.livre(true)));
  }
  private vitrine = { pos: [0, 0, 0] as V3, v: [0, 1] as [number, number], fi: 0, cor: 0, dano: null as Dano | null, id: 60000, tem: true };
  /** Para os roteiros de teste. */
  ficha(id: string) { return ficha(id); }
  mostraCarro(id: string, cor: number, tem: boolean) { const f = ficha(id); Object.assign(this.vitrine, { fi: indice(id), cor: tem ? cor : 0x2a3138, dano: new Dano(molde(f)), tem, id: this.vitrine.id + 1 }); }

  // ------------------------------------------------------------ replay
  /** Guarda a batida. A gravação segue mais um pouco, para o replay mostrar os destroços até pararem. */
  private fechaFita(ja = false) {
    if (this.espera && ja) { const e = this.espera; this.espera = null; e.faz(); }
    const b = this.bat; if (!b) return; this.bat = null;
    if (this.espera) { const e = this.espera; this.espera = null; e.faz(); }
    const w = this.w, info: Fita['info'] = { quando: Date.now(), lugar: b.lugar, prejuizo: w.prejuizo, forca: w.encontro * 3.6, atingidos: w.atingidos, pecas: b.pecas, voo: b.voo, carro: w.jogador.fi, titulo: w.jogador.f.nome, mapa: w.cid.mapa.nome }, faz = () => this.poeFita(b.n, b.id, info);
    if (ja) faz(); else this.espera = { ate: this.grav.n + 190, faz };
  }
  private poeFita(n: number, foco: number, info: Fita['info']) {
    const f = this.grav.recorta(n - 240, Math.min(this.grav.n, n + 1500), n, foco, info);
    if (f.quadros.length < 30) return;
    this.ultimaFita = f;
    if (!this.melhor || f.info.prejuizo + f.info.forca * 300 > this.melhor.info.prejuizo + this.melhor.info.forca * 300) this.melhor = f;
    this.p.maiorPrejuizo = Math.max(this.p.maiorPrejuizo, info.prejuizo);
    void album.poe(f).then((k) => { f.chave = k; }).catch(() => { /* sem álbum no modo privado: a última batida ainda pode ser vista */ });
  }
  replay(qual: 'ultima' | 'melhor') { this.fechaFita(true); const f = qual === 'melhor' ? this.melhor : this.ultimaFita; if (f) this.assiste(f); else this.hud.aviso('Nenhuma batida para rever ainda'); }
  assiste(f: Fita) {
    const de = this.estado, fecha = () => {
      this.cabine?.fecha(); this.cabine = null; this.achados(de === 'livre'); this.pal.corta();
      if (de === 'livre') { this.estado = 'livre'; this.hud.mostra(true); this.fachos(); this.poses(); } else if (de === 'resultado') { this.estado = 'resultado'; this.livre(true); } else { this.estado = 'menu'; this.hud.mostra(false); void this.pag.album(); }
    };
    this.pag.fecha(); this.som.cala(); this.som.silencia(); this.hud.mostra(false); this.pal.marcos([]); this.pal.trilho([]); this.pal.cidade.refaz(); this.pal.fx.limpa(); this.estado = 'replay';
    this.cabine = new Cabine(this.ui, f, this.pal, this.w.cid, this.som, fecha, () => { f.favorita = !f.favorita; if (f.chave) void album.muda(f); });
  }

  // ------------------------------------------------------------ laço
  private quadro = (agora: number) => {
    requestAnimationFrame(this.quadro);
    const real = Math.min(0.1, (agora - this.ultimo) / 1000); this.ultimo = agora; this.passo(real);
    this.quadros.push(real * 1000); if (this.quadros.length > 240) this.quadros.shift();
  };
  /** Um quadro inteiro. Os testes chamam direto, com tempo fixo. */
  passo(real: number) {
    this.t += real; this.ent.le(); this.turma.passo(); if (this.ent.apertou('pausa')) this.esc();
    if (this.estado !== 'menu' && this.estado !== 'pausa' && this.estado !== 'replay') { if (this.ent.apertou('estacao')) this.trocaRadio(); this.rad.passo(real, this.estado === 'livre' && !this.w.jogador.batido && this.w.modo === 'normal' && !this.cortina && !this.pag.aberta); }
    if (this.ent.usandoPad && (this.pag.aberta || this.estado === 'replay')) { if (this.ent.menu) this.pag.anda(...this.ent.menu); if (this.ent.apertou('ok')) this.pag.aciona(); if (this.ent.apertou('volta')) this.volta(); this.ent.apertou('replay'); this.ent.apertou('gps'); }
    const bt = this.w.jogador.batido; this.dedos.mostra(this.ent.modo === 'toque' && (this.estado === 'livre' || this.estado === 'missao') && !this.pag.aberta && !this.abre && !this.cortina && this.contagem <= 0 && !this.corte && !this.fimEm ? { batido: bt, explode: this.w.carga >= 100, livre: this.estado === 'livre', sozinho: this.ent.sozinho, inclina: this.ent.inclinando, fita: !!this.ultimaFita, turma: this.turma.dentro, show: bt && this.w.modo !== 'normal' } : null);
    if (this.modoAntes !== this.ent.modo) { this.modoAntes = this.ent.modo; this.ui.dataset.modo = this.ent.modo; this.cartao = 0; }
    const carregando = this.abrindoRuas();
    if (this.abre && this.abertura(real, carregando)) { this.som.passo(real, 1); return; }
    if (carregando) return;
    const w = this.w, j = w.jogador;
    let k = 1, vento = 0;
    if (this.estado === 'replay') { this.cabine!.passo(real); this.som.passo(real, this.cabine?.vel ?? 1); this.pal.desenha(real * Math.min(1, this.cabine?.vel ?? 1), this.t, 0); return; }
    if (this.estado === 'garagem') { this.desenhaGaragem(real); return; }
    if (this.estado === 'menu') { this.cena!.passo(real, this.pal); this.som.passo(real, 1); this.pal.mede(real); this.pal.desenha(real, this.t, 0.12); return; }
    if (this.estado === 'pausa') { this.pal.desenha(0, this.t, 0); return; }

    this.ent.segueTurbo(w.turbo.ligado); let cmd = PARADO;
    if (this.estado === 'resultado') { this.robo ??= new Robo(w, null); cmd = this.robo.comando(real); if (j.batido && w.acabouBatida) w.volta(false); }
    else if (this.fimEm > 0) cmd = { ...PARADO, freio: 0.4 };
    else cmd = this.ent.comando();
    if (this.corte) {
      if (w.cena <= 0 || j.batido || this.fimEm > 0 || this.ent.apertou('volta') || (!this.ent.usandoPad && this.ent.apertou('ok'))) this.fimDoCorte();
      else cmd = { ...this.corte.comando(real), acel: 1, freio: 0, turbo: cmd.turbo && w.turbo.pronto };
    }
    // Só o volante conta: quase todo mundo bate com o acelerador apertado.
    if (!j.batido) this.pal.conduz = false; else if (w.tReal > 0.25 && (Math.abs(cmd.vira) > 0.2 || cmd.freio > 0.2)) this.pal.conduz = true;
    this.freio = cmd.freio > 0 && j.v.v > 1;
    if (cmd.turbo && !w.turbo.pronto && !j.batido && (this.estado === 'livre' || this.estado === 'missao') && this.t - this.semTurbo > 6) { this.semTurbo = this.t; this.hud.aviso(w.turbo.classe === 'velocidade' ? 'Encha a barra toda: contramão, finas e derrapagens' : 'Sem turbo: arrisque para encher'); }

    const verde = this.contagem > 0 ? this.turma.verde() : null; if (verde !== null && this.contagem < 3) this.contagem = Math.max(0, verde) + real;
    if (this.contagem > 0) { if (verde === null || verde <= 3) this.conta(real); }
    else {
      const g = w.tempo(real);
      this.acc = Math.min(this.acc + g, DT * 6);
      while (this.acc >= DT) {
        w.ev.length = 0;
        w.passo(DT, cmd);
        this.pal.poses.guarda(w);
        if (this.estado === 'missao' && this.partida && !this.fimEm) for (const e of this.partida.passo(DT)) {
          if (e.e === 'aviso') this.hud.aviso(e.txt, 'bom');
          if (e.e === 'ponto') { this.alvoMissao(); this.som.um('radio_sintoniza', { vol: 0.25 }); }
          if (e.e === 'fim') { this.turma.cheguei(); this.fimDoCorte(); this.fimEm = this.partida.m.tipo === 'cruzamento' ? 0.5 : j.batido ? 1.3 : 2.6; if (this.fimEm > 2) { w.cena = 2.6; this.pal.filma(w.cid, 'chegada', j.id, j.v.rumo); } if (e.estrelas) this.hud.destaque(e.motivo, '★'.repeat(e.estrelas)); }
        }
        this.grav.grava(w);
        if (this.espera && this.grav.n >= this.espera.ate) { const e = this.espera; this.espera = null; e.faz(); }
        this.trata(w.ev);
        this.acc -= DT;
        if ((this.estado as Estado) === 'replay') return;
      }
      k = this.acc / DT;
    }
    if (this.fimEm > 0 && (this.fimEm -= real) <= 0) { this.fimEm = 0; const M = this.partida!.motor; this.acabou(M.estrelas, M.motivo); return; }
    if (this.estado === 'missao' && this.partida && this.contagem <= 0 && this.partida.motor.t > 6) this.pal.semaforo(null);
    if (this.estado !== 'resultado') this.turma.comandos();
    if (this.estado === 'livre') this.passeio(real, cmd);
    if (this.estado === 'livre' || this.estado === 'missao') { this.daBatida(real); this.painel(real); }

    const outros = this.turma.carros(); this.pal.carros(w, k, this.freio, outros);
    this.pal.rastros(w, real * w.escala, [this.pal.cam.position.x, 0, this.pal.cam.position.z]);
    if (this.estado === 'resultado') this.cameraMenu(k, real); else if (this.noSemaforo) this.pal.olhaSemaforo(3 - this.contagem); else this.pal.camera(w, k, real, this.ent.segura('atras'), w.cid);
    if (this.estado !== 'resultado') { this.motores(real); vento = j.batido ? 0 : clamp((j.v.v - 52) / 35, 0, 1) * (j.v.turboLigado ? 1 : 0.5); }
    if (this.estado === 'livre' || this.estado === 'missao') this.hud.cinema(this.pal.filmando || j.batido || this.noSemaforo);
    if (outros.length) this.pal.rastrosDe(outros, real); this.turma.painel(real);
    if (this.pal.filmando) vento = 0;
    this.som.passo(real, w.escala);
    this.pal.mede(real); this.pal.desenha(real * w.escala, this.t, vento);
  }

  /** Na primeira vez, segura a tela de espera até a placa de vídeo estar preparada. Nunca mais que quatro segundos. */
  private ensaio(p: number[]) {
    if (this.ensaiado === 'nada') {
      this.ensaiado = 'indo'; if (this.estado === 'menu') this.cena!.passo(0, this.pal); this.pal.cidade.atualiza(this.foco.set(p[0], p[1], p[2]), this.t);
      const fim = () => { this.ensaiado = 'pronto'; }; setTimeout(fim, 4000); aquece(); void this.pal.ensaia(indice(this.p.carro), this.cor()).then(fim, fim);
    }
    return this.ensaiado === 'pronto';
  }
  private ensaiado: 'nada' | 'indo' | 'pronto' = 'nada';
  /** Espera os quarteirões em volta existirem antes de mostrar. Dirigindo, isso já aconteceu bem antes. */
  private abrindoRuas() {
    const c = this.pal.cidade, v = this.w.jogador.v, q = this.pal.cam.position, p = this.estado === 'garagem' ? this.vitrine.pos : this.estado === 'menu' ? this.cena!.pos : this.estado === 'replay' ? [q.x, q.y, q.z] : [v.x, v.y, v.z];
    if (c.pronto(p[0], p[2], this.cortina || this.abre ? 640 : 210) && this.ensaio(p)) { if (this.cortina) { this.cortina.remove(); this.cortina = null; this.pal.corta(); this.acc = 0; } return false; }
    if (!this.cortina && !this.abre) { this.cortina = el('div', 'pagina carregando', el('div', '', 'Abrindo as ruas…', el('span', 'roda'))); this.ui.append(this.cortina); }
    c.atualiza(this.foco.set(p[0], p[1], p[2]), this.t, true);
    return true;
  }
  private get noSemaforo() { return this.estado === 'missao' && this.contagem > 2 && this.partida?.m.tipo !== 'cruzamento'; }
  private cortina: HTMLElement | null = null; private foco = new Vector3();

  /** Largada: plano fechado no semáforo vermelho e, a dois segundos, a pista. */
  private conta(real: number) {
    const a = Math.ceil(this.contagem), abriu = a === 3 && this.contagem === 3; this.contagem -= real; const b = Math.max(0, Math.ceil(this.contagem)), m = this.partida?.m;
    if (!m || m.tipo === 'cruzamento') { if (m && abriu) this.hud.destaque(m.nome, NOME_TIPO[m.tipo]); return; }
    if (abriu) { this.pal.acende(0); this.hud.destaque(m.nome, NOME_TIPO[m.tipo]); this.som.bip(440); }
    if (b === a) return;
    if (b === 2) this.pal.corta();
    this.pal.acende(b === 2 ? 0 : b === 1 ? 1 : 2); this.som.bip(b ? 440 : 880, b ? 0.14 : 0.45);
    if (b) this.hud.destaque(String(b), '', 'azul'); else this.hud.destaque('Vai!');
  }
  /** Órbita do resultado. Segue a posição desenhada (entre dois passos), não a do último passo: senão o carro treme na tela. */
  private cameraMenu(k: number, real: number) {
    const j = this.w.jogador, s = this.pal.poses.le(j.id, k)?.p, p: V3 = s ? [...s] : [j.v.x, j.v.y, j.v.z], g = this.giroMenu, a = this.t * 0.11;
    // Depois de uma batida o carro volta à pista mais adiante: a câmera desliza até ele em vez de pular.
    if (g.ult && Math.hypot(p[0] - g.ult[0], p[2] - g.ult[2]) > 9) { const d = Math.hypot(p[0] - g.ult[0], p[2] - g.ult[2]) < 120 ? 1 : 0; for (let i = 0; i < 3; i++) g.off[i] = (g.off[i] + g.ult[i] - p[i]) * d; }
    g.ult = p; const f = Math.exp(-2.6 * real); for (let i = 0; i < 3; i++) g.off[i] *= f;
    const o = [p[0] + g.off[0], p[1] + g.off[1], p[2] + g.off[2]], x = o[0] + Math.sin(a) * 9, z = o[2] + Math.cos(a) * 9;
    g.y = g.y === null ? o[1] : o[1] + (g.y - o[1]) * Math.exp(-8 * real);
    const lado = this.estado === 'resultado' ? -2 : 1.4; // o carro fica fora do cartão, que ocupa a esquerda
    // Uma rampa ou pista mais alta ao lado não pode tapar o carro: a câmera sobe por cima dela.
    const alvo = Math.max(g.y + 2.4 + Math.sin(this.t * 0.2) * 1.2, this.w.cid.chao(x, z, o[1] + 3.4).y + 1.6); g.alto = g.alto === null || Math.abs(g.alto - alvo) > 6 ? alvo : alvo + (g.alto - alvo) * Math.exp(-5 * real);
    this.pal.fixa([x, g.alto, z], [o[0] + Math.cos(a) * lado, g.y + 0.9, o[2] - Math.sin(a) * lado], 52);
  }
  private cena: CenaMenu | null = null;
  private giroMenu = { ult: null as V3 | null, off: [0, 0, 0], y: null as number | null, alto: null as number | null };
  private desenhaGaragem(real: number) {
    const F = this.pal.frota, v = this.vitrine, a = 0.7 + this.t * 0.35, [x, y, z] = v.pos;
    F.inicio(); if (v.dano) { F.carro({ id: v.id, fi: v.fi, cor: v.cor, p: v.pos, q: [0, Math.sin(a / 2), 0, Math.cos(a / 2)], dano: v.dano, vira: 0.5, giro: 0, v: 0, freio: false }, 0); F.chao(x, y, z, a, v.fi, 0); } F.fim();
    const d = clamp(TODOS[v.fi].comp / 4.6, 0.62, 1.15); const [vx, vz] = v.v; this.pal.fixa([x - (vx * 5.7 - vz * 1.2) * d, y + 1.3 * d, z - (vz * 5.7 + vx * 1.2) * d], [x + vz * 0.95 * d, y + 0.75, z - vx * 0.95 * d], 46); this.som.passo(real, 1); this.pal.desenha(real, this.t, 0);
  }

  private motores(real: number) {
    const j = this.w.jogador, v = j.v, c = this.ent.comando(), vivo = !j.batido;
    this.som.motor(j.f.classe, vivo ? v.v : 0, v.f.vmax, vivo && (c.acel > 0 || v.turboLigado), vivo && v.turboLigado, v.noChao, real);
    if (!vivo) for (const r of ['lenta', 'media', 'alta']) this.som.laco(`motor_${j.f.classe}_${r}`, 0, 1, 'motor');
    this.som.laco('pneu_derrapa', vivo && v.derrapando && v.noChao ? 0.5 : 0, 0.8 + Math.abs(v.v) / 160);
    this.som.laco('vento', vivo ? clamp((v.v - 30) / 60, 0, 1) * 0.4 : 0, 0.8 + v.v / 200);
    this.som.laco('raspa_lataria', vivo && v.raspando > 0.3 && Math.abs(v.v) > 8 ? 0.5 : 0);
    this.som.laco('arrasta_parachoque', vivo && j.dano.temPendurada && v.v > 6 && v.noChao ? 0.22 : 0);
    let m = 60, tom = 1; for (const u of this.w.traf.unidades) if (u.f > 0 && ficha('t_onibus').massa - 3000 < 1e9) { const d = Math.hypot(u.x - v.x, u.z - v.z); if (d < m) { m = d; tom = 0.9 + u.v / 90; } }
    this.som.laco('motor_caminhao', vivo ? 0.35 * Math.max(0, 1 - m / 26) : 0, tom);
  }

  // ------------------------------------------------------------ acontecimentos
  private trata(ev: Evento[]) {
    this.turma.trata(ev);
    const w = this.w, j = w.jogador, menu = this.estado === 'resultado', C = this.pal.cam.position, dist = (p: V3) => Math.hypot(p[0] - C.x, p[1] - C.y, p[2] - C.z);
    this.pal.acontece(ev, j.id, [j.v.x, j.v.y, j.v.z], (id) => { const d = w.destrocos.get(id), c = id === j.id ? j : w.rivais.find((q) => q.id === id); const o = d || c ? null : w.visitas.find((q) => q.id === id); return d ? { cor: d.cor, v: c ? c.v.velocidade() : [0, 0, 0] } : c ? { cor: c.cor, v: c.v.velocidade() } : o ? { cor: o.cor, v: o.vel } : null; });
    if (menu) return;
    const S = this.som, o = this.p.opcoes;
    for (const e of ev) switch (e.t) {
      case 'batida': {
        const eu = e.id === j.id;
        S.um(e.f > 20 || eu ? 'batida_forte' : 'batida_media', { dist: eu ? 0 : dist(e.p) }); S.um('grave_impacto', { dist: eu ? 0 : dist(e.p), vol: eu ? 1 : 0.6 });
        if (eu) { if (o.clarao) this.hud.clarao(0.75); this.ent.vibra(1, 420); this.ent.apertou('ok'); this.ent.apertou('explode'); setTimeout(() => S.um('tempo_impacto', { vol: 0.6 }), 90); this.bat = { n: this.grav.n - 1, id: j.id, f: e.f, pecas: ev.filter((q) => q.t === 'peca' && q.de === j.id).length, voo: 0, lugar: this.lugar() }; if (e.causa === 'baia') this.radio('radio_ponte_queda', 0.5); }
        break;
      }
      case 'choque': if (e.c.f > 3) S.um(e.c.f > 12 ? 'batida_media' : 'batida_leve', { dist: e.id === j.id ? 0 : dist(e.p), vol: clamp(e.c.f / 16, 0.3, 1), espera: 0.07 }); if (e.id === j.id) this.ent.vibra(e.c.f / 20, 120); break;
      case 'peca': if (this.bat && ev.indexOf(e) > ev.findIndex((q) => q.t === 'batida' && q.id === j.id)) this.bat.pecas++; S.um(e.peca >= 100 ? 'calota_rola' : 'peca_cai', { dist: dist(e.p), espera: 0.18, vol: 0.8 }); break;
      case 'vidro': S.um('vidro_quebra', { dist: dist(e.p), espera: 0.1 }); break;
      case 'explosao': S.um('explosao', { dist: dist(e.p) * 0.4 }); if (o.clarao) this.hud.clarao(0.55); this.ent.vibra(1, 500); break;
      case 'agua': S.um('cai_na_baia', { dist: dist(e.p) * 0.6 }); break;
      case 'mureta': S.um('mureta_quebra', { dist: dist(e.p) }); break;
      case 'objeto': S.um(e.o.tipo === 'placa' || e.o.tipo === 'cabine' || e.o.tipo === 'poste' || e.o.tipo === 'ponto' || e.o.tipo === 'banca' ? 'peca_cai' : 'batida_leve', { vol: 0.6 }); if (e.o.n === ATALHO && this.t - this.semAtalho > 6) { this.semAtalho = this.t; this.hud.aviso('Atalho!', 'bom'); } this.achou(e.o.tipo, e.o.n); break;
      case 'turbo': S.um('turbo_liga', { vol: 0.8 }); break;
      case 'combustao': this.hud.destaque('Combustão!', `x${e.n}`, 'azul'); this.narra('combustao'); break;
      case 'fina': S.um('passa_raspando', { vol: 0.9 }); if (this.R.next() < 0.12) this.narra('fina'); if (this.R.next() < 0.2) S.um('buzina_carro', { vol: 0.5 }); break;
      case 'contramao': if (this.R.next() < 0.35) S.um(this.R.next() < 0.3 ? 'buzina_caminhao' : 'buzina_carro', { vol: 0.35, dist: 12, espera: 2 }); break;
      case 'empurrao': this.hud.aviso(`Empurrão ${reais(e.valor)}`); break;
      case 'salto': { const novo = !this.p.saltos.includes(e.n); if (novo) { this.p.saltos.push(e.n); this.salva(); } this.hud.destaque('Super salto!', novo ? `${this.p.saltos.length} de 20 · ${e.dist.toFixed(0)} m` : `${e.dist.toFixed(0)} m`); this.narra('salto'); break; }
      case 'pouso': if (e.ar > 0.9 && this.estado === 'livre') { const g = Math.round(Math.abs(e.giro) / Math.PI) * 180; this.hud.aviso(`${e.ar.toFixed(1).replace('.', ',')} s no ar${g ? ` · giro de ${g}°` : ''}`); } if (e.f > 1.5) S.um('batida_leve', { vol: 0.5, tom: 0.7 }); break;
      case 'servico': { const n = { oficina: 'Carro consertado', posto: 'Turbo cheio', pintura: 'Pintura nova', ferrovelho: 'Pare aqui para trocar de carro' }[e.s.tipo]; if (e.s.tipo === 'pintura') { const l = j.f.cores, c = l[(l.indexOf(j.cor) + 1) % l.length]; j.cor = c; if (this.p.carro === j.f.id) { this.p.cores[j.f.id] = c; this.salva(); } } if (e.s.tipo === 'oficina') this.grav.conserta(j.id); this.hud.destaque(n, '', 'azul'); S.um('radio_sintoniza', { vol: 0.4 }); break; }
      case 'quique': S.um('capota', { vol: 0.35, espera: 0.6 }); S.um('batida_media', { vol: 0.7 }); break;
      case 'derrubado': { const r = w.rivais.find((q) => q.id === e.por)?.nome ?? this.turma.nomeDoCarro(e.por); if (r) this.hud.aviso(`${r} te derrubou! Vingança vale o dobro`); break; }
      case 'derrubada': this.derrubou(e); break;
      case 'voltou': if (e.id === j.id) { this.fechaFita(); this.pal.corta(); this.grav.conserta(j.id); } this.pal.poses.esquece(e.id); break;
      default:
    }
    if (this.bat && j.batido) { const d = w.destrocos.get(j.id); if (d) this.bat.voo = Math.max(this.bat.voo, d.p[1] - w.cid.chao(d.p[0], d.p[2], d.p[1] + 0.5).y); }
  }
  private narra(id: string, forte = false) { this.som.fala(`narrador_${id}`, forte); }
  private derrubou(e: Extract<Evento, { t: 'derrubada' }>) {
    const r = this.w.rivais.find((q) => q.id === e.alvo), reg = this.w.cid.regiao(e.p[0], e.p[2]), F = FAMOSAS[reg];
    this.p.derrubadas++; this.combo = this.t - this.comboT < 4.5 ? this.combo + 1 : 1; this.comboT = this.t;
    const nome = r?.nome ?? this.turma.nomeDoCarro(e.alvo); let [txt, voz] = TXT[e.tipo], sub = nome ? `${nome} fora` : '';
    if (F[1] === e.tipo && !this.p.visto.includes(`famosa_${reg}`)) { this.p.visto.push(`famosa_${reg}`); txt = F[0]; sub = `Derrubada Famosa: ${REG[reg]}`; voz = 'famosa'; }
    else if (this.combo === 2) { txt = 'Derrubada dupla!'; voz = 'dupla'; } else if (this.combo === 3) { txt = 'Tripla!'; voz = 'tripla'; } else if (this.combo >= 4) { txt = `${this.combo} seguidas!`; voz = 'sequencia'; }
    else if (e.vinganca) { txt = 'Vingança!'; voz = 'vinganca'; } else if (this.R.next() < 0.3) voz = `derrubada_${1 + this.R.int(3)}`;
    this.hud.destaque(txt, sub, 'raiva'); this.narra(voz, true); this.som.um('grave_impacto', { vol: 0.8 });
    if (e.vinganca && this.partida?.m.tipo === 'furia') this.partida.motor.valor++;
    this.filmaDerrubada(e.alvo);
    const c = this.caca;
    if (c && r === c.c) { this.hud.vidaRival(r.nome, r.vida, r.vidaMax); if (r.vida <= 0) { this.p.carros.push(c.carro); this.hud.destaque('Esse carro é seu!', ficha(c.carro).nome); setTimeout(() => this.narra('carro_ganho', true), 1300); this.caca = null; this.cacaT = 90; setTimeout(() => { this.w.rivais = this.w.rivais.filter((q) => q !== r); this.w.dest.tira(r.id); this.w.destrocos.delete(r.id); this.hud.vidaRival(null); }, 2500); } }
    this.salva();
  }
  private achou(t: string, n: number) {
    if (this.estado !== 'livre' || n < 0) return;
    const l = t === 'placa' ? this.p.placas : t === 'portao' ? this.p.portoes : null; if (!l || l.includes(n)) return;
    l.push(n); this.salva(); this.hud.aviso(t === 'placa' ? `Placa ${l.length} de 40` : `Portão ${l.length} de 100`, 'bom');
  }
  /** Nome da rua onde o carro está, para a pausa. */
  ondeEstou() { return this.lugar(); }
  private lugar() { const v = this.w.jogador.v, q = this.w.cid.viaPerto(v.x, v.z, v.y, 90); return q?.via.nome ?? REG[this.w.cid.regiao(v.x, v.z)]; }

  private daBatida(real: number) {
    const w = this.w, j = w.jogador;
    if (!j.batido) { this.hud.batida(null, 0, ''); return; }
    if (this.ent.apertou('explode') && w.explode()) this.narra('explosao', true);
    const livre = w.modo === 'normal';
    this.hud.batida(reais(w.prejuizo), w.modo === 'show' ? w.energia : w.carga, w.modo === 'show' ? `${this.tc('turbo')} quica · ${{ teclado: 'setas conduzem', pad: 'a alavanca conduz', toque: this.ent.inclinando ? 'incline para conduzir' : 'o volante conduz', remoto: '◀ ▶ conduzem' }[this.ent.modo]}` : w.carga >= 100 ? `${this.tc('explode')}: Explosão!` : livre ? `Conduza os destroços · ${this.tc('ok')} volta à pista` : 'Conduza os destroços contra os carros');
    if (livre && (w.acabouBatida || (w.tReal > 0.7 && this.ent.apertou('ok')))) { this.fechaFita(); w.volta(false); this.trata(w.ev.splice(0)); }
    else if (w.modo === 'show' && w.acabouBatida) {
      const v = w.prejuizo, r = this.showRua; this.fechaFita(); w.modo = 'normal'; w.traf.densidade = 1; w.volta(false); w.ev.length = 0; this.pal.corta();
      const q = (this.p.ruas[r] ??= {}); const novo = v > (q.show ?? 0); if (novo) q.show = v; this.salva();
      this.hud.destaque(reais(v), novo ? `Recorde em ${r}` : r); if (v > 1.5e6) this.radio('radio_batida_grande', 1);
    }
    void real;
  }

  // ------------------------------------------------------------ passeio
  private passeio(real: number, cmd: typeof PARADO) {
    const w = this.w, j = w.jogador, v = j.v, E = this.ent;
    if (E.apertou('replay') && !j.batido) { this.replay('ultima'); return; }
    if (E.apertou('mapa')) { this.pausa(); this.pag.mapa(false); return; }
    if (E.apertou('camera')) this.pal.modo = (this.pal.modo + 1) % 3;
    if (E.apertou('gps')) { if (this.radioNo && this.t < this.radioAte) { this.marca(this.radioNo); this.hud.aviso('Caminho marcado', 'bom'); } else if (this.guia.destino) { this.marca(null); this.hud.aviso('Caminho apagado'); } }
    if (E.apertou('show') && !j.batido && !this.caca) { const s = Math.sin(v.yaw), c = Math.cos(v.yaw); this.showRua = this.lugar(); w.modo = 'show'; w.energia = 100; w.prejuizo = 0; j.protegido = 0; this.hud.destaque('Show de Batidas!', this.showRua); w.bate(j, 18, [v.x + s * 2, v.y + 0.5, v.z + c * 2], [-s * 0.2, 0.3, -c * 0.2], 'show'); this.trata(w.ev.splice(0)); }
    if (!j.batido && Math.abs(v.v) < 1.5) for (const s of w.cid.servicos) if (s.tipo === 'ferrovelho' && Math.hypot(s.x - v.x, s.z - v.z) < 6) { this.garagem(); v.coloca(s.x + Math.sin(s.yaw) * 14, s.y, s.z + Math.cos(s.yaw) * 14, s.yaw); return; }
    // Diz o nome do ponto famoso ao passar por ele.
    if ((this.famosoT -= real) <= 0) { this.famosoT = 0.4; for (const m of w.cid.modelos) if (m.famoso && Math.hypot(m.x - v.x, m.z - v.z) < Math.max(m.w, m.d) / 2 + 55 && this.t - (this.vistos.get(m.m) ?? -999) > 150) { this.vistos.set(m.m, this.t); this.hud.aviso(m.nome, 'bom'); break; } }
    this.missaoPerto(real, cmd); this.cacada(real); this.donoDaRua(real);
    this.climaT += real; if (this.climaT > 210 && v.chao.via >= 0 && w.cid.vias[v.chao.via].tipo === 'tunel') this.outroClima();
    // Rajada na ponte
    if (this.rajada > 0) { this.rajada -= real; if (this.rajada <= 0) w.vento = 0; } else if (v.y > 20 && w.cid.regiao(v.x, v.z) === 'ponte' && this.R.next() < real * 0.03) { this.rajada = 3.5; w.vento = this.R.next() < 0.5 ? 9 : -9; this.radio('radio_ponte_vento', 1, true); }
    const d = this.guia.destino; if (d && Math.hypot(d.x - v.x, d.z - v.z) < 26 && Math.abs(d.y - v.y) < 8) { this.marca(null); this.hud.destaque('Chegou!', d.nome, 'azul'); }
  }

  private missaoPerto(real: number, cmd: typeof PARADO) {
    const v = this.w.jogador.v, no = this.w.cid.noPerto(v.x, v.z), n = this.w.cid.nos[no], d = Math.hypot(n.x - v.x, n.z - v.z), m = MISSOES.find((q) => q.no === no);
    const facil = this.ent.sozinho || this.ent.modo === 'toque'; // sem pedal na mão, parar em cima do ponto seria difícil
    if (!m || d > this.w.cid.raioNo[no] + (facil ? 26 : 16) || Math.abs(v.v) > (facil ? 27 : 16) || Math.abs(n.y - v.y) > 6 || this.w.jogador.batido) { if (this.cartao) { this.cartao = 0; this.hud.cartaoMissao(null); } this.segura = 0; return; }
    const pode = m.licenca <= licenca(totalEstrelas(this.p));
    if (this.cartao !== m.n) { this.cartao = m.n; this.ent.apertou('ok'); const metas = new Partida0(this.w, m).metas; this.hud.cartaoMissao(cartaoMissao(m, this.p, metas, pode, { pad: 'Segure RT + LT', toque: 'Toque aqui para jogar', remoto: 'Aperte OK para jogar', teclado: `Segure ${this.ent.tecla('acelera', this.p.opcoes.teclas)} + ${this.ent.tecla('freia', this.p.opcoes.teclas)}` }[this.ent.modo])); }
    if (pode && this.ent.modo === 'remoto' && this.ent.apertou('ok')) { this.comeca(m); return; }
    if (pode && cmd.acel > 0.5 && cmd.freio > 0.5) { v.v *= Math.exp(-6 * real); this.segura += real; const e = v.f.eixo, s = Math.sin(v.yaw), c = Math.cos(v.yaw); this.pal.fx.fumaPneu([v.x - s * e + (this.R.next() - 0.5) * 1.6 * c, v.y, v.z - c * e], false); this.som.laco('pneu_derrapa', 0.7, 1.05); if (this.segura > 0.7) { this.segura = 0; this.comeca(m); } } else this.segura = 0;
  }

  /** Comentário do locutor sobre o que acabou de acontecer. */
  private radio(id: string, chance = 1, forte = false) { if (!this.p.opcoes.radio || this.R.next() > chance) return; this.locutor(id.slice(6), forte); }
  private locutor(id: string, forte = false) { const e = this.p.opcoes.estacao, f = this.som.fala(`${e}_${id}`, forte); if (f) this.hud.fala(f.texto, f.seg, this.quemFala); return f?.seg ?? 0; }
  private get quemFala() { const e = ESTACOES[this.p.opcoes.estacao]; return `${e.locutor} · ${e.nome}`; }
  private ouvidas: number[] = [];
  /** O locutor diz onde há missão: primeiro as liberadas, sem estrela e perto, sem repetir as três últimas. */
  private chamaMissao() {
    if (this.estado !== 'livre' || this.w.jogador.batido) return 0;
    const l = licenca(totalEstrelas(this.p)), v = this.w.jogador.v, longe = (m: Missao) => Math.hypot(this.w.cid.nos[m.no].x - v.x, this.w.cid.nos[m.no].z - v.z), op = MISSOES.filter((m) => m.licenca <= l && !this.ouvidas.includes(m.n)).map((m) => ({ m, k: longe(m) * (0.7 + this.R.next() * 0.6) + (this.p.estrelas[m.n] ? 2500 : 0) })).sort((a, b) => a.k - b.k)[0];
    if (!op) return 0; const f = this.som.fala(`${this.p.opcoes.estacao}_missao_${op.m.n}`); if (!f) return 0; this.ouvidas = [...this.ouvidas.slice(-2), op.m.n];
    this.som.um('radio_sintoniza', { vol: 0.3 }); this.hud.fala(`${f.texto} (a ${metros(longe(op.m))})${this.tc('gps') ? `  [${this.tc('gps')}] marca o caminho` : ''}`, f.seg + 1.5, this.quemFala); this.radioNo = op.m.no; this.radioAte = this.t + f.seg + 22; return f.seg;
  }
  readonly rad = new Radio({
    musica: (n) => this.som.dados(n), poe: (n, de) => this.som.poeRadio(n, de), tira: () => this.som.tiraRadio(), onde: () => this.som.ondeRadio(),
    fala: (id) => this.locutor(id), missao: () => this.chamaMissao(), tocando: (n, e) => this.hud.aviso(`♪ ${this.som.dados(n)?.texto ?? ''} · ${ESTACOES[e].nome}${this.tc('estacao') ? `  [${this.tc('estacao')}] troca` : ''}`, 'musica'),
  });
  private inst = 'passeio';
  /** Música de fundo: a rádio do carro ou, com ela desligada, a trilha sem voz que combina com o momento. */
  private trilha(inst: string) { this.inst = inst; const o = this.p.opcoes; this.rad.liga(o.radio ? o.estacao : null); this.som.toca(o.radio ? '' : inst); }
  /** Rock, samba, desligada. Vale também com o jogo em pausa. */
  trocaRadio() {
    const o = this.p.opcoes, e = SEGUINTE(o.radio ? o.estacao : null); o.radio = !!e; if (e) o.estacao = e; this.salva(); this.som.cala(); this.som.um('radio_sintoniza', { vol: 0.4 }); this.trilha(this.inst);
    this.hud.aviso(e ? `${ESTACOES[e].nome}: ${ESTACOES[e].toca}` : 'Rádio desligada', 'musica');
  }

  private cacada(real: number) {
    const w = this.w, c = this.caca;
    if (!c) {
      this.cacaT -= real; if (this.cacaT > 0 || w.jogador.batido || w.jogador.v.v < 20 || w.modo !== 'normal') return;
      const q = cacadaDisponivel(this.p); this.cacaT = 60; if (!q) return;
      const f = ficha(q.carro), r = w.rival(f, f.cores[1], q.nome, Object.keys(w.cid.nos)[0], null, 0.25, 0.35 + q.licenca * 0.1, q.vidas); w.poePerto(r, 70);
      this.caca = { c: r, carro: q.carro, t: 0 }; this.hud.vidaRival(q.nome, q.vidas, q.vidas); this.radio('radio_rival_solto', 1, true); return;
    }
    c.t += real; if (c.c.vida <= 0) return;
    if (c.t > 170) { w.rivais = w.rivais.filter((r) => r !== c.c); w.dest.tira(c.c.id); w.destrocos.delete(c.c.id); this.caca = null; this.cacaT = 100; this.hud.vidaRival(null); this.hud.aviso(`${c.c.nome} escapou`); return; }
    // Batida que não foi culpa sua não conta.
    const def = CACADAS.find((q) => q.carro === c.carro)!; c.c.vidaMax = def.vidas; this.hud.vidaRival(c.c.nome, c.c.vida, def.vidas);
  }

  private donoDaRua(real: number) {
    const w = this.w, v = w.jogador.v, R = this.rua, nome = v.chao.via >= 0 && !w.jogador.batido ? w.cid.vias[v.chao.via].nome : '';
    if (nome && nome === R.nome) { R.t += real; R.dist += Math.hypot(v.x - R.x, v.z - R.z); R.x = v.x; R.z = v.z; R.fora = 0; }
    else {
      R.fora += real; R.t += real;
      if (R.nome && (R.fora > 0.9 || w.jogador.batido || nome)) { const t = R.t - R.fora, k = this.tam[R.nome] ?? 0; if (!w.jogador.batido && k > 330 && R.dist > k * 0.86 && t > 3) { const q = (this.p.ruas[R.nome] ??= {}); if (!q.tempo || t < q.tempo) { q.tempo = t; this.salva(); this.hud.aviso(`Dono da Rua: ${R.nome} em ${tempoTxt(t)}`, 'bom'); } } R.nome = ''; }
      if (nome && !R.nome) Object.assign(R, { nome, t: 0, dist: 0, fora: 0, x: v.x, z: v.z });
    }
  }

  // ------------------------------------------------------------ placas e riscos
  /** Nome da rua e das transversais. Se o caminho marcado vira numa delas, a placa dela pisca. */
  private pintaPlacas() {
    const v = this.w.jogador.v, p = this.w.jogador.batido ? null : placas(this.w.cid, v.x, v.z, v.y, v.rumo), sem = (n: string) => (/sem nome/.test(n) ? '' : n);
    if (!p) { this.hud.ruas(null); return; }
    const esq = sem(p.esq), dir = sem(p.dir), G = this.guia, n = G.rota && !G.volta ? G.prox : null, vai = n && n.s - G.s < 380 ? n : null;
    this.hud.ruas({ rua: abrevia(sem(p.rua) || REG[this.w.cid.regiao(v.x, v.z)], 32), esq: esq && abrevia(esq, 20), dir: dir && abrevia(dir, 20), perto: p.dist < 150 }, vai && vai.tipo !== 'retorno' ? (vai.rua === esq && /squerda|E$/.test(vai.tipo) ? 'esq' : vai.rua === dir && /ireita|D$/.test(vai.tipo) ? 'dir' : '') : '');
  }
  private riscos() {
    const w = this.w, l: { nome: string; valor: string; vivo: boolean }[] = [];
    if (!w.jogador.batido) for (const [r, nome] of [['contramao', 'Contramão'], ['vacuo', 'Vácuo'], ['derrapagem', 'Derrapagem'], ['ar', 'No ar'], ['fina', 'Finas']] as const) { const q = w.trilha[r], f = r === 'fina', ha = w.t - q.t; if (q.v < (f ? 1 : 6) || ha > (f ? 2.6 : 1.6)) continue; l.push({ nome, valor: f ? `×${q.v}` : `${Math.round(q.v).toLocaleString('pt-BR')} m`, vivo: ha < (f ? 0.8 : 0.15) }); }
    this.hud.riscos(l);
  }

  // ------------------------------------------------------------ painel
  private painel(real: number) {
    const w = this.w, j = w.jogador, v = j.v, H = this.hud, T = w.turbo, P = this.partida;
    H.velocimetro(j.batido ? 0 : v.kmh, T.barra, T.tamanho, T.ligado, T.pronto, T.combustoes); this.riscos();
    if ((this.placaT -= real) <= 0) { this.placaT = 0.2; this.pintaPlacas(); }
    if (P) {
      const M = P.motor, m = P.m, f = M.metas, prox = m.tipo === 'corrida' || m.tipo === 'eliminacao' ? 0 : M.valor < f[0] ? f[0] : M.valor < f[1] ? f[1] : f[2], km = metros(this.guia.falta), n = (m.turma?.rivais() ?? w.rivais).filter((r) => !r.fora).length + 1, resta = m.turma ? this.turma.resta : null;
      const L: Record<string, [string, string]> = {
        corrida: [`${M.posicao}º de ${n}`, `Próximo ponto: ${km}`], eliminacao: [`${M.posicao}º de ${n}`, `Último sai em ${Math.ceil(M.naEliminacao)} s`], furia: [`${M.valor} derrubada${M.valor === 1 ? '' : 's'}`, `Meta ${prox} · aguenta ${M.vidas} batida${M.vidas === 1 ? '' : 's'}`], alvo: [km, `Aguenta mais ${M.vidas} batida${M.vidas === 1 ? '' : 's'}`],
        manobras: [M.valor.toLocaleString('pt-BR'), M.soma ? `${M.soma.toLocaleString('pt-BR')} × ${Math.floor(M.mult)}` : `Meta ${prox.toLocaleString('pt-BR')}`], chamas: [km, `3 ★ em ${tempoTxt(f[2])}`], volta: [km, `3 ★ em ${tempoTxt(f[2])}`], ataque: [reais(M.valor), `Meta ${reais(prox)}`], cruzamento: [j.batido ? reais(M.valor) : 'Acelere e bata!', j.batido ? `Meta ${reais(prox)}` : `Cruzamento a ${km}`],
      };
      H.objetivo(NOME_TIPO[m.tipo], COR_TIPO[m.tipo], ...L[m.tipo]);
      if (resta !== null) H.relogio(resta, resta < 15); else H.relogio(m.tipo === 'chamas' || m.tipo === 'volta' ? M.t : M.resta === Infinity || m.tipo === 'cruzamento' || j.batido ? null : M.resta, M.resta < 10);
    } else { H.objetivo('', '', '', ''); H.relogio(null, false); }
    // Rota no mapa
    const G = this.guia, aqui = { x: v.x, y: v.y, z: v.z, rumo: v.rumo }; if (!j.batido) G.passo(aqui, v.v, real);
    this.mostraCaminho(!P && !j.batido);
    const l = licenca(totalEstrelas(this.p)), pts: Parameters<Mapa['desenha']>[6] = [];
    if (!P) { for (const m of MISSOES) if (m.licenca <= l) pts.push({ ...this.w.cid.nos[m.no], cor: COR_TIPO[m.tipo], forma: 'losango', r: 6, pisca: this.radioNo === m.no && this.t < this.radioAte }); for (const s of w.cid.servicos) pts.push({ x: s.x, z: s.z, cor: { oficina: '#2a9d8f', posto: '#e63946', pintura: '#b77bff', ferrovelho: '#c49a6c' }[s.tipo], r: 5 }); }
    if (!P && G.destino) pts.push({ ...G.destino, cor: ROTA, forma: 'alfinete', r: 9, pisca: true });
    if (P?.alvo) pts.push({ ...this.w.cid.nos[P.alvo], cor: '#ff5fa2', forma: 'losango', r: 9 });
    pts.push(...this.turma.pontos());
    for (const r of w.rivais) if (!r.fora) pts.push({ x: r.v.x, z: r.v.z, cor: r.id === w.marcado ? '#ffc400' : '#ff4d3d', r: 6, pisca: r.id === w.marcado });
    pts.push({ x: v.x, z: v.z, cor: '#fff', forma: 'seta', r: 9 });
    this.mapa.desenha(H.mini, v.x, v.z, v.rumo, 0.42 - clamp(v.v / 90, 0, 1) * 0.14, true, pts, G.linha(aqui), this.t);
    const novato = totalEstrelas(this.p) < 3;
    H.ajuda(j.batido || !novato || this.cartao || this.ent.modo === 'toque' ? [] : this.ent.modo === 'remoto' ? [['▲', 'turbo'], ['▼', 'freia'], ['OK', 'derrapa'], ['Voltar', 'pausa']] : P ? [[this.tc('turbo'), 'turbo'], [this.tc('mao'), 'derrapar']] : [[this.tc('turbo'), 'turbo'], [this.tc('mao'), 'derrapar'], [this.tc('show'), 'Show de Batidas'], ...(this.ultimaFita ? [[this.tc('replay'), 'rever batida'] as [string, string]] : [])]);
  }
  private modoAntes: Modo | null = null; private placaT = 0; private famosoT = 0; private vistos = new Map<string, number>(); private semTurbo = -9; private semAtalho = -9;
  /** Placa com a próxima virada e setas na pista. Só no passeio: nas missões vale qualquer caminho. */
  private mostraCaminho(sim: boolean) {
    const G = this.guia, R = G.rota;
    if (!sim || !R || !G.destino) { this.hud.guia(null); this.pal.trilho([]); return; }
    const n = G.prox, d = n ? Math.max(0, n.s - G.s) : G.falta, resto = `${metros(G.falta)} até o destino${this.tc('gps') && this.ent.modo !== 'toque' ? ` · ${this.tc('gps')} apaga` : ''}`;
    if (G.volta) this.hud.guia('retorno', 'Dê meia-volta', G.destino.nome, resto, true);
    else if (n) this.hud.guia(n.tipo, `${{ direita: 'Direita', esquerda: 'Esquerda', manterD: 'Fique à direita', manterE: 'Fique à esquerda', retorno: 'Retorno' }[n.tipo]} em ${metros(d)}`, n.rua, resto, d < 40 + this.w.jogador.v.v * 2.2);
    else this.hud.guia('reto', `Siga por ${metros(d)}`, G.destino.nome, resto, false);
    const l: Parameters<Palco['trilho']>[0] = []; let k: number | undefined;
    for (let s = Math.ceil((G.s + 9) / 15) * 15; s < Math.min(R.comp, G.s + 200); s += 15) { const p = G.em(s, k); k = p.k; l.push({ ...p, tam: clamp((G.s + 215 - s) / 60, 0.35, 1) * clamp((s - G.s - 4) / 12, 0.4, 1) }); }
    this.pal.trilho(G.volta ? [] : l);
  }

  /** Números para os testes. */
  medidas() { const s = [...this.quadros].sort((a, b) => a - b), i = this.pal.r.info; return { quadro: s[Math.floor(s.length / 2)] ?? 0, p95: s[Math.floor(s.length * 0.95)] ?? 0, chamadas: i.render.calls, triangulos: i.render.triangles, res: this.pal.escalaRes }; }
  zeraMedidas() { this.quadros.length = 0; }
}

/** Só as metas de uma missão, sem mexer no mundo. */
class Partida0 { metas: readonly number[]; constructor(w: Mundo, m: Missao) { const seq = [m.no, ...m.pontos]; let c = 0; for (let i = 1; i < seq.length; i++) c += w.cid.rota(seq[i - 1], seq[i]).reduce((s, t) => s + w.cid.vias[t.via].len, 0); this.metas = m.tipo === 'chamas' || m.tipo === 'volta' ? m.meta.map((v) => Math.ceil(c / v + 3)) : m.meta; } }
export { metaTxt };
