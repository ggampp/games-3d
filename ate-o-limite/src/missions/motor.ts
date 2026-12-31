import type { Evento } from '../sim/mundo.ts';
import type { Missao } from './dados.ts';

/** O que a missão sabe do mundo a cada passo. Só números: nada de Three.js aqui. */
export interface Foto {
  /** Distância que falta até o próximo ponto e até o fim. */
  faltaPonto: number; falta: number; chegouPonto: boolean;
  batido: boolean; acabouBatida: boolean; prejuizo: number;
  rivais: { id: number; falta: number; fora: boolean }[];
  derrapando: boolean; v: number; noChao: boolean;
}
export type Efeito = { e: 'aviso'; txt: string; som?: string } | { e: 'elimina'; id: number } | { e: 'ponto'; i: number } | { e: 'fim'; estrelas: number; motivo: string };

/** Regras das nove missões. Recebe fotos e acontecimentos, devolve efeitos; nunca mexe no mundo. */
export class Motor {
  m: Missao;
  t = 0; resta = Infinity; ponto = 0; estrelas = 0; fim = false; motivo = '';
  valor = 0; batidas = 0; posicao = 1;
  /** Sequência de manobras. */
  soma = 0; mult = 1; private frio = 0; private vezes: Record<string, number> = {}; private deriva = 0;
  private rodada = 0;
  private avisou = new Set<string>();
  metas: [number, number, number];
  /** `comp`: tamanho do percurso, para virar tempo nas provas contra o relógio. */
  constructor(m: Missao, comp: number) {
    this.m = m;
    this.metas = m.tipo === 'chamas' || m.tipo === 'volta' ? (m.meta.map((v) => Math.ceil(comp / v + 3)) as [number, number, number]) : m.meta;
    if (m.tipo === 'chamas' || m.tipo === 'volta') this.resta = this.metas[0];
    else if (m.tipo !== 'eliminacao' && m.tempo) this.resta = m.tempo;
    if (m.tipo === 'eliminacao') this.rodada = m.tempo!;
    if (m.tipo === 'cruzamento') this.resta = 40;
  }
  private acaba(estrelas: number, motivo: string, out: Efeito[]) { if (this.fim) return; this.fim = true; this.estrelas = estrelas; this.motivo = motivo; out.push({ e: 'fim', estrelas, motivo }); }
  private maior(v: number) { return v >= this.metas[2] ? 3 : v >= this.metas[1] ? 2 : v >= this.metas[0] ? 1 : 0; }
  private menor(v: number) { return v <= this.metas[2] ? 3 : v <= this.metas[1] ? 2 : v <= this.metas[0] ? 1 : 0; }
  private avisa(k: string, txt: string, out: Efeito[], som?: string) { if (this.avisou.has(k)) return; this.avisou.add(k); out.push({ e: 'aviso', txt, som }); }
  get naEliminacao() { return this.rodada; }
  get vidas() { return (this.m.tipo === 'furia' ? 8 : 5) - this.batidas; }

  tick(dt: number, f: Foto, ev: readonly Evento[], eu: number): Efeito[] {
    const out: Efeito[] = [], T = this.m.tipo;
    if (this.fim) return out;
    this.t += dt;
    if (!(T === 'cruzamento' && f.batido)) this.resta -= dt;
    if (this.resta < 10 && this.resta > 0) this.avisa('dez', 'Últimos segundos!', out);
    if (f.chegouPonto && this.ponto < this.m.pontos.length && T !== 'cruzamento') { this.ponto++; out.push({ e: 'ponto', i: this.ponto }); }
    const chegou = this.m.pontos.length > 0 && this.ponto >= this.m.pontos.length && T !== 'cruzamento';
    this.posicao = 1 + f.rivais.filter((r) => !r.fora && r.falta < f.falta).length;

    for (const e of ev) {
      if (e.t === 'batida' && e.id === eu) { this.batidas++; if (T === 'manobras') { if (this.soma) out.push({ e: 'aviso', txt: 'Sequência perdida!' }); this.soma = 0; this.mult = 1; this.deriva = 0; this.vezes = {}; } }
      if (e.t === 'derrubada' && T === 'furia') { const n = this.m.nome === 'Beira do Abismo' && e.p[1] > 20 ? 2 : 1; this.valor += n; this.resta += 5; }
      if ((T === 'ataque' && e.t === 'prejuizo') || (T === 'cruzamento' && e.t === 'prejuizo' && f.batido)) this.valor += e.valor;
      if (T === 'manobras') this.manobra(e, out);
    }
    if (T === 'manobras') {
      if (f.derrapando && f.v > 14) { this.deriva += f.v * dt; this.frio = 3.2; }
      else if (this.deriva > 0 && f.noChao) { if (this.deriva > 18) this.junta(Math.round(this.deriva * 9), 'Derrapagem', out); this.deriva = 0; }
      if (this.soma) { if (f.noChao && !f.derrapando) this.frio -= dt; if (this.frio <= 0) this.fecha(out); }
    }

    if (T === 'corrida' && chegou) this.acaba(this.menor(this.posicao), `${this.posicao}º lugar`, out);
    if (T === 'corrida' && !this.m.turma && f.rivais.filter((r) => r.falta < 12).length >= 3 && !chegou) this.acaba(0, 'Três rivais chegaram antes', out);
    if (T === 'alvo') {
      if (chegou) this.acaba(this.batidas === 0 ? 3 : this.batidas <= 2 ? 2 : 1, this.batidas ? `Chegou com ${this.batidas} batida${this.batidas > 1 ? 's' : ''}` : 'Chegou sem um arranhão', out);
      else if (this.batidas >= 5) this.acaba(0, 'Carro destruído', out);
      else if (this.batidas === 4) this.avisa('crit', 'Dano crítico!', out);
    }
    if (T === 'furia') {
      if (this.batidas >= 8) this.acaba(this.maior(this.valor), 'Carro destruído', out);
      else if (this.batidas === 7) this.avisa('crit', 'Dano crítico!', out);
    }
    if ((T === 'chamas' || T === 'volta') && chegou) this.acaba(Math.max(1, this.menor(this.t)), tempoTxt(this.t), out);
    if (T === 'eliminacao') {
      this.rodada -= dt;
      const vivos = f.rivais.filter((r) => !r.fora);
      if (chegou || !vivos.length) this.acaba(this.menor(this.posicao), `${this.posicao}º lugar`, out);
      else if (this.rodada <= 0) {
        this.rodada = this.m.tempo!;
        const ult = vivos.reduce((a, b) => (b.falta > a.falta ? b : a));
        if (f.falta > ult.falta) this.acaba(vivos.length + 1 <= 3 ? this.menor(vivos.length + 1) : 0, `Eliminado em ${vivos.length + 1}º`, out);
        else { out.push({ e: 'elimina', id: ult.id }); out.push({ e: 'aviso', txt: 'Um a menos!' }); }
      }
    }
    if (T === 'cruzamento') {
      if (f.batido && f.acabouBatida) this.acaba(this.maior(this.valor), reais(this.valor), out);
      else if (!f.batido && this.resta <= 0) this.acaba(0, 'Você não bateu em nada', out);
    }
    if (this.resta <= 0 && !this.fim) {
      if (T === 'manobras') { if (this.deriva > 18) this.junta(Math.round(this.deriva * 9), 'Derrapagem', out); if (f.noChao && !f.derrapando) { this.fecha(out); this.acaba(this.maior(this.valor), `${this.valor.toLocaleString('pt-BR')} pontos`, out); } }
      else if (T === 'furia') this.acaba(this.maior(this.valor), `${this.valor} derrubada${this.valor === 1 ? '' : 's'}`, out);
      else if (T === 'ataque') this.acaba(this.maior(this.valor), reais(this.valor), out);
      else if (T === 'chamas' || T === 'volta') this.acaba(0, 'O tempo acabou', out);
    }
    return out;
  }

  private manobra(e: Evento, out: Efeito[]) {
    if (e.t === 'pouso' && e.ar > 0.45) {
      let p = Math.round(e.ar * 900), n = 'Voo';
      const g = Math.floor((Math.abs(e.giro) + 0.6) / (Math.PI)), r = Math.floor((Math.abs(e.tombo) + 0.8) / (Math.PI * 2));
      if (g) { p += g * 1600; n = `Giro de ${g * 180}°`; }
      if (r) { p += r * 5000; n = r > 1 ? `Parafuso x${r}` : 'Parafuso'; }
      this.junta(p, n, out); if (r) this.mult += r;
    }
    if (e.t === 'salto') { this.junta(6000, 'Super salto', out); this.mult++; }
    if (e.t === 'objeto' && (e.o.tipo === 'placa' || e.o.tipo === 'portao')) { this.junta(e.o.tipo === 'placa' ? 5000 : 1200, e.o.tipo === 'placa' ? 'Placa' : 'Portão', out); if (e.o.tipo === 'placa') this.mult++; }
    if (e.t === 'fina') this.junta(350, 'Fina', out);
    if (e.t === 'combustao') this.junta(3000, 'Combustão', out);
  }
  /** Repetir o mesmo truque rende cada vez menos; variar é o que faz a sequência valer. */
  private junta(p: number, n: string, out: Efeito[]) {
    const k = (this.vezes[n] = (this.vezes[n] ?? 0) + 1);
    p = Math.round(p / (1 + (k - 1) * 0.45)); this.soma += p;
    this.mult = Math.min(12, this.mult + (n === 'Fina' ? 0.1 : k === 1 ? 1 : 0.15)); this.frio = 3.4; if (p >= 900) out.push({ e: 'aviso', txt: `${n} +${p.toLocaleString('pt-BR')}` }); }
  private fecha(out: Efeito[]) { if (!this.soma) return; const t = Math.round(this.soma * Math.floor(this.mult)); this.valor += t; out.push({ e: 'aviso', txt: `Sequência: ${t.toLocaleString('pt-BR')}` }); this.soma = 0; this.mult = 1; this.vezes = {}; }
  /** Segundos que faltam para a sequência fechar. */
  get janela() { return this.soma ? Math.max(0, this.frio / 3.4) : 0; }
}

export const reais = (v: number) => (v >= 1e6 ? `R$ ${(v / 1e6).toLocaleString('pt-BR', { maximumFractionDigits: 2 })} milhões` : `R$ ${Math.round(v).toLocaleString('pt-BR')}`);
export const tempoTxt = (t: number) => { const m = Math.floor(t / 60), s = t - m * 60; return `${m}:${s.toFixed(1).padStart(4, '0').replace('.', ',')}`; };
