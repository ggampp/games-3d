import { Vector3 } from 'three';
import { noApp } from '../core/aparelho.ts';
import { clamp, type V3 } from '../core/util.ts';
import { Dano } from '../crash/dano.ts';
import { molde } from '../crash/forma.ts';
import { TODOS } from '../drive/carros.ts';
import { Veiculo } from '../drive/veiculo.ts';
import type { Acao } from '../input/entrada.ts';
import type { Jogo } from '../jogo.ts';
import type { VistaCarro } from '../render/carros.ts';
import type { Evento, Visita } from '../sim/mundo.ts';
import { el, metros } from '../ui/tela.ts';
import { SITE } from './conta.ts';
import { classifica, daTurma, PERCURSOS, type Colocado } from './corrida.ts';
import type { Pose } from './pose.ts';
import { CORES, nomes, Sala, SINAIS, type Pessoa, type Placar } from './sala.ts';

export interface Outro extends VistaCarro { turbo: boolean; derrapa: boolean; batido: boolean }
const TECLAS: Acao[] = ['buzina', 'sinal1', 'sinal2', 'sinal3', 'sinal4'];
const ONDE = { rua: '', pausa: 'parou um pouco', missao: 'em missão', fora: 'na garagem ou no menu', corrida: 'na corrida' } as const;
/** Soma do número da pessoa: assim nunca se confunde com os números dos outros carros. */
const SOMA = 70000, r2 = (v: number) => Math.round(v * 100) / 100;

/** A corrida da sala em curso. `go`: quando é o verde, no nosso relógio; 0 enquanto se espera a turma carregar. */
interface Corrida { nome: string; gente: Map<number, string>; pronto: boolean; go: number; placar: Placar; resta: number; chegou: boolean; fim: boolean }

/** O passeio junto: põe os carros, os nomes e os avisos dos outros no jogo, e manda para eles como está o nosso. */
export class Turma {
  readonly sala: Sala; private j: Jogo; private visitas = new Map<number, Visita>();
  /** Até onde os nossos amassados já foram contados aos outros. */
  private contado: { d: Dano; n: number; k: number } | null = null; private agora = new Map<number, Pose>(); private nome = new Map<number, string>();
  private raiz = el('div', 'nomes'); private rotulos = new Map<number, { e: HTMLElement; n: HTMLElement; d: HTMLElement; s: HTMLElement }>(); private lista = el('div', 'turma some'); private antes = ''; private t = 0;
  /** Entrou pelo código: assim que souber onde a turma está, vai para perto. */
  private vaiPerto = 0; private P = new Vector3();
  /** A tela da sala, quando aberta, se refaz quando alguém entra ou sai. */
  aoMudar: (() => void) | null = null;

  corr: Corrida | null = null;

  constructor(j: Jogo) {
    this.j = j; j.ui.prepend(this.raiz); j.hud.raiz.append(this.lista);
    const H = j.hud, diz = (p: Pessoa) => this.nomeDe(p.id) || p.nome;
    this.sala = new Sala({
      entrou: (criou, denovo) => { this.contado = null; this.renova(); if (denovo) H.aviso('De volta à sala', 'bom'); else if (!criou) this.vaiPerto = performance.now() + 4000; },
      chegou: (p) => { this.renova(); H.aviso(`${diz(p)} entrou`, 'bom'); j.som.um('radio_sintoniza', { vol: 0.25 }); },
      saiu: (p) => { H.aviso(`${diz(p)} saiu`); this.renova(); },
      sinal: (p, n) => { const a = this.agora.get(p.id), v = j.w.jogador.v, d = a ? Math.hypot(a.p[0] - v.x, a.p[2] - v.z) : 999; if (!n) { if (d < 400) j.som.um('buzina_carro', { dist: d * 0.4, espera: 0.12 }); } else { j.som.um('menu_passa', { vol: 0.5 }); if (d > 60 || a?.onde !== 'rua') H.aviso(`${diz(p)}: ${SINAIS[n]}`, 'bom'); } },
      tranco: (p, q) => { const o = this.visitas.get(p.id); if (o && !this.sozinho) j.w.chegou.push(() => j.w.trombado(o, q)); },
      bateu: (p, por, causa) => {
        const o = this.visitas.get(p.id); if (!o || this.sozinho) return; const c = j.w.jogador.v, perto = Math.hypot(o.v.x - c.x, o.v.z - c.z) < 260;
        if (perto) j.w.chegou.push(() => { j.w.ev.push({ t: 'batida', id: o.id, f: 22, p: [o.v.x, o.v.y + 0.6, o.v.z], causa }); }); if (por === this.sala.eu) j.w.chegou.push(() => j.w.creditou(o, causa)); else if (por) H.aviso(`${this.nomeDe(por)} derrubou ${diz(p)}`);
      },
      estrago: (p, l) => { const o = this.visita(p); if (!l) { o.dano.limpa(); return; } const c = j.w.jogador.v, perto = !this.sozinho && !!this.agora.get(p.id) && l.length < 7 && Math.hypot(o.v.x - c.x, o.v.z - c.z) < 200; if (perto) j.w.chegou.push(() => { for (const q of l) j.w.amassaVisita(o, q, true); }); else for (const q of l) j.w.amassaVisita(o, q, false); },
      corrida: (n, semente, gente) => {
        const m = PERCURSOS.find((q) => q.n === n), eu = this.sala.eu; if (!gente.includes(eu)) return;
        if (!m || this.sozinho) { this.sala.diz({ t: 'desisti' }); if (m) H.aviso(`A sala começou uma corrida: ${m.nome}`); return; }
        this.aoMudar = null; if (j.estado === 'pausa') j.som.pausa(false); this.larguei(); j.w.semeia(semente);
        j.comeca(daTurma(m, { gente: gente.length, vaga: gente.indexOf(eu), rivais: () => this.rivais() }), true);
        this.corr = { nome: m.nome, gente: new Map(gente.map((id) => [id, id === eu ? 'Você' : this.nomeDe(id)])), pronto: false, go: 0, placar: gente.map((id) => [id, 0]), resta: 0, chegou: false, fim: false };
      },
      larga: (em, gente) => { const c = this.corr; if (!c) return; if (!gente.includes(this.sala.eu)) { this.corr = null; j.livre(true); H.aviso(gente.length ? 'A corrida saiu sem você' : 'A corrida não saiu'); return; } for (const id of [...c.gente.keys()]) if (!gente.includes(id)) c.gente.delete(id); c.placar = gente.map((id) => [id, 0]); c.go = performance.now() + em; },
      placar: (l, fim) => {
        const c = this.corr; if (!c) return; for (const [id, t] of l) if (t > 0 && id !== this.sala.eu && !(c.placar.find((q) => q[0] === id)?.[1])) H.aviso(`${c.gente.get(id) ?? ''} chegou`, 'bom');
        c.placar = l; c.fim = fim; if (fim && j.estado !== 'resultado' && !c.chegou) { c.chegou = true; j.encerraCorrida(); } this.aoMudar?.();
      },
      resta: (ms) => { if (this.corr) this.corr.resta = performance.now() + ms; },
      caiu: () => { if (this.corr && !this.corr.fim) { this.corr = null; j.livre(true); H.aviso('A conexão caiu: você saiu da corrida'); return; } H.aviso('A conexão caiu. Tentando voltar…'); },
      acabou: (porque) => { this.renova(); H.aviso(porque); },
      mudou: () => { this.renova(); this.aoMudar?.(); },
    });
  }
  /** Só com login: é o servidor do site que junta as pessoas. No aplicativo, a própria tela pede a conta. Nesta máquina, com ?nome= no endereço. */
  get pode() { return noApp ? !!SITE : (!!this.j.pessoa || (import.meta.env.DEV && location.search.includes('nome='))); }
  get dentro() { return this.sala.dentro; }
  nomeDe(id: number) { return this.nome.get(id) ?? ''; }
  /** Nome pelo número do carro no mundo do jogo. */
  nomeDoCarro(id: number) { return id > SOMA ? this.nomeDe(id - SOMA) : ''; }
  /** Em missão sozinho, ninguém da sala está na nossa rua. */
  private get sozinho() { return !!this.j.partida && !this.j.partida.m.turma; }
  private get correndo() { return !!this.j.partida?.m.turma; }
  /** Os outros da corrida: quanto falta a cada um. Quem já chegou está na frente de todos. */
  private rivais() { const c = this.corr, eu = this.sala.eu; if (!c) return []; return [...c.gente.keys()].filter((id) => id !== eu).map((id) => { const t = c.placar.find((q) => q[0] === id)?.[1] ?? -1, z = this.sala.gente.get(id)?.viz, a = z?.ultima;
      // A notícia chega velha: desconta o que a pessoa já andou desde então. No empate, vale o número na sala, igual para todos.
      return { id: SOMA + id, falta: t > 0 ? -1 : a?.onde === 'corrida' ? Math.max(0, a.falta - a.v * z!.idade(performance.now(), this.sala.eco)) + (id < eu ? -0.3 : 0.3) : 1e6, fora: t < 0 }; }); }
  colocados(): (Colocado & { nome: string })[] { const c = this.corr; return c ? classifica(c.placar, (id) => (id === this.sala.eu ? this.j.partida?.faltam : this.sala.gente.get(id)?.viz.ultima?.falta) ?? 0).map((q) => ({ ...q, nome: c.gente.get(q.id) ?? '' })) : []; }
  /** Segundos até o verde; Infinity enquanto alguém ainda carrega; null fora de corrida da sala. */
  verde() { return this.corr && this.correndo ? (this.corr.go ? (this.corr.go - performance.now()) / 1000 : Infinity) : null; }
  /** Segundos que restam depois que o primeiro chegou. */
  get resta() { const c = this.corr; return c?.resta ? Math.max(0, (c.resta - performance.now()) / 1000) : null; }
  cheguei() { const c = this.corr; if (!c || c.chegou) return; c.chegou = true; this.sala.diz({ t: 'cheguei', ms: Math.max(1, Math.round(performance.now() - c.go)) }); }
  /** Saiu da corrida, por desistência ou porque ela acabou. */
  larguei() { const c = this.corr; if (!c) return; if (!c.chegou) this.sala.diz({ t: 'desisti' }); this.corr = null; this.aoMudar = null; }
  private visita(p: Pessoa): Visita {
    let o = this.visitas.get(p.id); if (o && o.fi === p.fi) { o.cor = p.cor; return o; }
    const f = TODOS[p.fi]; this.visitas.set(p.id, (o = { id: SOMA + p.id, fi: p.fi, f, cor: p.cor, v: new Veiculo(f), vel: [0, 0, 0], dano: new Dano(molde(f)), batido: false, fora: true, avisou: -9 })); return o;
  }
  onde(p: Pessoa) { const a = p.viz.ultima; if (!a) return 'chegando'; if (a.onde !== 'rua') return ONDE[a.onde]; const v = this.j.w.jogador.v; return `a ${metros(Math.hypot(a.p[0] - v.x, a.p[2] - v.z))}`; }
  private renova() {
    const S = this.sala, l = [...S.gente.values()]; this.nome = nomes(l); this.antes = '';
    for (const id of [...this.visitas.keys()]) if (!S.gente.has(id)) { this.visitas.delete(id); this.agora.delete(id); }
    for (const [id, r] of this.rotulos) if (!S.gente.has(id)) { r.e.remove(); this.rotulos.delete(id); }
  }
  convite() { return `${noApp ? `${SITE}/` : location.origin + location.pathname}?sala=${this.sala.cod}`; }

  private minha = (): Pose => {
    const { w, estado } = this.j, c = w.jogador, v = c.v, d = c.batido ? w.destrocos.get(c.id) : null, onde = this.correndo ? (estado === 'resultado' ? 'fora' : 'corrida') : estado === 'livre' ? 'rua' : estado === 'pausa' ? (this.j.partida ? 'missao' : 'pausa') : estado === 'missao' || estado === 'resultado' ? 'missao' : 'fora';
    return { t: performance.now() - this.j.sobra, p: d ? [...d.p] : [v.x, v.y, v.z], q: d ? [...d.q] : v.quat(), v: d ? 0 : v.v, vira: v.volante, freio: this.j.freando, turbo: !d && v.turboLigado, batido: !!d, derrapa: !d && v.derrapando && v.noChao, onde, eco: this.sala.eco, falta: this.corr?.chegou ? 0 : this.j.partida?.faltam ?? 0 };
  };
  /** Manda já como estamos, sem esperar o próximo quadro: a página vai parar. */
  avisa() { this.sala.posicao(this.minha, true); }

  /** A cada quadro, em qualquer tela. */
  passo() {
    const S = this.sala, w = this.j.w; if (!S.dentro) { w.visitas = []; if (!this.lista.classList.contains('some')) this.lista.classList.add('some'); this.raiz.classList.add('some'); return; }
    const c = this.j.w.jogador, t = performance.now(); S.troca(c.f.id, c.cor); S.posicao(this.minha);
    this.conta(); w.visitas = [];
    for (const p of S.gente.values()) {
      const a = p.viz.em(t, S.eco); if (!a) continue; this.agora.set(p.id, a); const o = this.visita(p), v = o.v, junto = this.vejo(a) && this.j.estado !== 'resultado'; // depois da chegada quem dirige é o piloto automático
      // O palpite não sabe das ladeiras: no chão, a altura é a da pista.
      if (junto && !a.batido) { const y = w.cid.chao(a.p[0], a.p[2], a.p[1] + 0.6).y; if (Math.abs(y - a.p[1]) < 0.7) a.p[1] = y; }
      v.x = a.p[0]; v.y = a.p[1]; v.z = a.p[2]; v.rumo = Math.atan2(2 * (a.q[0] * a.q[2] + a.q[3] * a.q[1]), 1 - 2 * (a.q[0] ** 2 + a.q[1] ** 2)); v.v = a.v; o.vel = [...p.viz.vel] as V3; o.batido = a.batido; o.fora = !junto || a.onde === 'pausa'; if (junto) w.visitas.push(o);
    }
    const cr = this.corr; if (cr && !cr.pronto && this.correndo && this.j.carregado) { cr.pronto = true; S.diz({ t: 'pronto' }); }
    if (cr && !cr.go && this.correndo && t - this.tEspera > 1500) { this.tEspera = t; this.j.hud.fala(cr.pronto ? 'Esperando a turma carregar…' : 'Preparando a largada…', 1.4, 'Sala'); }
    if (this.vaiPerto) { const p = [...S.gente.values()].find((q) => q.viz.ultima && q.viz.ultima.onde !== 'fora'); if (p) { this.vaiPerto = 0; this.vaiAte(p.id); } else if (t > this.vaiPerto) this.vaiPerto = 0; }
  }
  /** Está na mesma rua que nós, e não noutra missão ou na garagem? */
  private vejo(a: Pose) { return this.correndo ? a.onde === 'corrida' : !this.sozinho && (a.onde === 'rua' || a.onde === 'pausa'); }
  /** Conta aos outros os amassados novos. Carro consertado, trocado ou de volta à pista começa do zero. */
  private conta() {
    if (this.sala.estado !== 'dentro') return; const d = this.j.w.jogador.dano; let c = this.contado;
    if (!c || c.d !== d || d.consertos !== c.k) { c = this.contado = { d, n: 0, k: d.consertos }; this.sala.diz({ t: 'inteiro' }); }
    if (d.choques.length > c.n && performance.now() - this.tConta > 90) { this.tConta = performance.now(); this.sala.estrago(d.choques.slice(Math.max(c.n, d.choques.length - 40))); c.n = d.choques.length; }
  }
  private tConta = 0; private tEspera = 0;
  /** O que aconteceu neste passo e interessa aos outros. */
  trata(ev: readonly Evento[]) {
    if (!this.dentro) return; const w = this.j.w;
    for (const e of ev) {
      if (e.t === 'trombada') this.sala.diz({ t: 'trombada', a: e.com - SOMA, f: r2(Math.min(e.f, 80)), ex: r2(e.ex), ez: r2(e.ez), nx: r2(e.nx), nz: r2(e.nz), l: e.l.map((v) => r2(clamp(v, -20, 20))), perde: e.perde, causa: e.causa });
      if (e.t === 'batida' && e.id === w.jogador.id && !this.sozinho) this.sala.diz({ t: 'bati', por: w.t - w.jogador.toque.t < 2.6 && w.jogador.toque.por > SOMA ? w.jogador.toque.por - SOMA : 0, causa: e.causa });
    }
  }
  vaiAte(id: number) { const a = this.sala.gente.get(id)?.viz.ultima; if (a) this.j.vaiAte(a.p, a.q, this.sala.eu); }
  manda(n: number) { if (n === 0) this.j.som.um('buzina_carro', { vol: 0.8, espera: 0.12 }); else if (this.dentro) this.j.hud.aviso(SINAIS[n], 'bom'); this.sala.manda(n); }
  /** Buzina e sinais pelo teclado, pelo controle e pela tela. A buzina toca mesmo sem sala. */
  comandos() { TECLAS.forEach((a, n) => { if (this.j.ent.apertou(a) && (n === 0 || this.dentro)) this.manda(n); }); }

  /** Os carros dos outros, para desenhar junto com os nossos. Em missão, cada um está na sua. */
  carros(): Outro[] {
    const r: Outro[] = []; if (!this.dentro) return r; const C = this.j.pal.cam.position;
    for (const p of this.sala.gente.values()) {
      const a = this.agora.get(p.id); if (!a || !this.vejo(a) || Math.hypot(a.p[0] - C.x, a.p[2] - C.z) > 900) continue;
      r.push({ id: SOMA + p.id, fi: p.fi, cor: p.cor, p: [...a.p] as V3, q: a.q, dano: this.visita(p).dano, vira: a.vira, giro: p.viz.giro, v: a.v, freio: a.freio, turbo: a.turbo, derrapa: a.derrapa, batido: a.batido });
    }
    return r;
  }
  /** Pontos no mapa. Quem está longe fica na beirada do mapinha. */
  pontos() { return this.sozinho ? [] : [...this.sala.gente.values()].flatMap((p) => { const a = this.agora.get(p.id); return a && (this.correndo ? a.onde === 'corrida' : a.onde !== 'fora') ? [{ x: a.p[0], z: a.p[2], cor: CORES[p.id], r: 7, beira: true, nome: this.nomeDe(p.id) }] : []; }); }

  /** Nomes em cima dos carros e a lista no canto. Depois de a câmera ser posta. */
  painel(real: number) {
    const J = this.j, vale = this.dentro && !this.sozinho && !J.pal.filmando; this.raiz.classList.toggle('some', !vale); if (!vale) { this.lista.classList.add('some'); return; }
    const W = J.ui.clientWidth, H = J.ui.clientHeight, cam = J.pal.cam, t = performance.now(), longe = (p: Pessoa) => { const a = this.agora.get(p.id); return a ? Math.hypot(a.p[0] - cam.position.x, a.p[1] - cam.position.y, a.p[2] - cam.position.z) : 9999; }, postos: number[][] = []; cam.updateMatrixWorld();
    // Do mais perto para o mais longe: numa fila de carros, o nome de quem está atrás sobe para não cobrir o da frente.
    for (const p of [...this.sala.gente.values()].sort((a, b) => longe(a) - longe(b))) {
      let r = this.rotulos.get(p.id); if (!r) { const n = el('b'), d = el('small'), s = el('span', 'sinal some'), e = el('div', 'nome-carro', s, n, d); e.style.setProperty('--cor', CORES[p.id]); this.raiz.append(e); this.rotulos.set(p.id, (r = { e, n, d, s })); }
      const a = this.agora.get(p.id), dist = longe(p), v = a && this.vejo(a) && dist < 600 ? this.P.set(a.p[0], a.p[1] + TODOS[p.fi].alt + 0.55, a.p[2]).project(cam) : null, ve = !!v && v.z < 1 && Math.abs(v.x) < 1.1 && Math.abs(v.y) < 1.1;
      r.e.classList.toggle('some', !ve); if (!ve) continue;
      const k = clamp(26 / dist, 0.62, 1.15), d = dist > 45 ? metros(dist) : a!.onde === 'pausa' ? 'parou um pouco' : '', s = p.sinal && p.sinal.ate > t ? p.sinal.txt : '', nome = this.nomeDe(p.id);
      const em = H * 0.02 * k, x = (v!.x * 0.5 + 0.5) * W, larg = em * (1.6 + 0.62 * Math.max(nome.length * 1.1, d.length * 0.8, s.length * 1.4)), alto = em * (2 + (d ? 1.1 : 0) + (s ? 2.6 : 0)); let y = (0.5 - v!.y * 0.5) * H;
      for (let i = 0; i < 8; i++) { const q = postos.find((c) => Math.abs(c[0] - x) < (c[2] + larg) / 2 && y > c[1] - c[3] && y - alto < c[1]); if (!q) break; y = q[1] - q[3] - 2; } postos.push([x, y, larg, alto]);
      r.e.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px) translate(-50%, -100%) scale(${k.toFixed(2)})`; if (r.n.textContent !== nome) r.n.textContent = nome; if (r.d.textContent !== d) r.d.textContent = d; if (r.s.textContent !== s) { r.s.textContent = s; r.s.classList.toggle('some', !s); }
    }
    if (this.correndo) { this.lista.classList.add('some'); return; } // na corrida, o canto é da colocação
    if ((this.t -= real) > 0 && this.antes) return; this.t = 0.5;
    const l = [...this.sala.gente.values()], chave = [this.sala.estado, this.sala.cod, ...l.map((p) => `${p.id}${this.nomeDe(p.id)}${this.onde(p)}`)].join('|'); this.lista.classList.remove('some'); if (chave === this.antes) return; this.antes = chave;
    this.lista.replaceChildren(el('span', 'tipo', this.sala.estado === 'caida' ? 'Tentando voltar…' : `Sala ${this.sala.cod}`), ...(l.length ? l.map((p) => { const e = el('div', '', el('b', '', this.nomeDe(p.id)), el('small', '', this.onde(p))); e.style.setProperty('--cor', CORES[p.id]); return e; }) : [el('small', '', 'Só você por enquanto')]));
  }
}
