import { TODOS } from '../drive/carros.ts';
import { ligaSala } from './conta.ts';
import type { Choque } from '../crash/dano.ts';
import type { Tranco } from '../sim/mundo.ts';
import { escreve, escreveChoques, ESTRAGO, le, leChoques, MAX_CHOQUES, Vizinho, type Pose } from './pose.ts';

export const LETRAS = 'BCDFGHJKLMNPRSTVXZ';
/** Sinais prontos, na ordem do número que vai pela rede. O zero é a buzina. */
export const SINAIS = ['', 'Vamos!', 'Espera aí!', 'Boa!', 'Foi mal!'] as const;
/** Cor de cada pessoa no mapa e no nome, pelo número dela na sala. */
export const CORES = ['#fdfbf3', '#ffc400', '#4aa3ff', '#ff5fa2', '#9be564', '#ff8a1f', '#c58bff', '#12c2a9', '#ff6a5c'];
const ERROS: Record<string, string> = { nao_existe: 'Não há sala com esse código.', cheia: 'Essa sala já está com 8 pessoas.', muitas: 'Todas as salas estão ocupadas. Tente daqui a pouco.', espera: 'Muitas tentativas. Espere um minuto.', rede: 'Não deu para falar com o servidor.', demais: 'Há gente demais jogando agora, ou você já está em três aparelhos.' };

export interface Pessoa { id: number; nome: string; fi: number; cor: number; viz: Vizinho; sinal: { txt: string; ate: number } | null }
/** Carro que esta versão não conhece vira o primeiro da lista. */
const qual = (id: string) => Math.max(0, TODOS.findIndex((f) => f.id === id));
interface Cartao { id: number; nome: string; carro: string; cor: number }
type Recado = { t: 'sala'; cod: string; eu: number; chave: string; gente: Cartao[]; dono: number } | { t: 'chegou'; p: Cartao } | { t: 'saiu'; id: number } | { t: 'carro'; id: number; carro: string; cor: number } | { t: 'sinal'; id: number; n: number } | { t: 'erro'; m: string } | { t: 'eco'; n: number } | { t: 'dono'; id: number } | ({ t: 'trombada'; id: number } & Tranco) | { t: 'bati'; id: number; por: number; causa: string } | { t: 'inteiro'; id: number }
  | { t: 'corrida'; n: number; semente: number; gente: number[] } | { t: 'larga'; em: number; gente: number[] } | { t: 'placar'; l: Placar; fim: boolean } | { t: 'resta'; ms: number };
/** Número da pessoa e tempo em ms; 0 ainda corre, -1 não chegou. */
export type Placar = [number, number][];
export interface Ouvinte { entrou(criou: boolean, denovo: boolean): void; chegou(p: Pessoa): void; saiu(p: Pessoa): void; sinal(p: Pessoa, n: number): void; caiu(): void; acabou(porque: string): void; mudou(): void;
  tranco(p: Pessoa, q: Tranco): void; bateu(p: Pessoa, por: number, causa: string): void; estrago(p: Pessoa, l: Choque[] | null): void;
  corrida(n: number, semente: number, gente: number[]): void; larga(em: number, gente: number[]): void; placar(l: Placar, fim: boolean): void; resta(ms: number): void }

const ENVIO = 50, PARADO = 1000;
/** A conversa com o servidor das salas: entra, manda a posição do carro, guarda a dos outros e volta sozinha se a conexão cair. */
export class Sala {
  cod = ''; eu = 0; dono = 0; readonly gente = new Map<number, Pessoa>();
  /** 'fora', 'abrindo' (primeira conexão), 'dentro' ou 'caida' (tentando voltar). */
  estado: 'fora' | 'abrindo' | 'dentro' | 'caida' = 'fora';
  private ws: WebSocket | null = null; private chave = ''; private carro: { carro: string; cor: number } = { carro: '', cor: 0 };
  private pede: { cod: string; ok: () => void; erro: (e: Error) => void } | null = null; private tenta = 0; private relogio = 0; private desde = 0; private enviou = -1e9; private ultima = ''; private ecos: number[] = []; private pulso = 0;
  /** Quanto uma mensagem nossa leva até o servidor, em ms: metade da melhor ida e volta das últimas. */
  get eco() { return this.ecos.length ? Math.min(...this.ecos) / 2 : 40; }
  private o: Ouvinte;
  constructor(o: Ouvinte) { this.o = o; }
  get ehDono() { return this.eu === this.dono; }
  get dentro() { return this.estado === 'dentro' || this.estado === 'caida'; }

  /** Sem código, cria uma sala. A promessa falha com a frase para mostrar. */
  entra(cod: string, carro: string, cor: number) {
    this.larga(); this.estado = 'abrindo'; this.carro = { carro, cor }; this.chave = '';
    return new Promise<void>((ok, erro) => { this.pede = { cod, ok, erro }; this.conecta(); });
  }
  sai() { this.larga(); this.o.mudou(); }
  private larga() { clearTimeout(this.relogio); clearInterval(this.pulso); this.ecos.length = 0; const w = this.ws; this.ws = null; w?.close(); this.estado = 'fora'; this.cod = ''; this.gente.clear(); this.pede = null; this.tenta = 0; }

  private conecta() {
    const w = (this.ws = ligaSala()); w.binaryType = 'arraybuffer'; clearTimeout(this.relogio);
    // Rede que engole a conexão sem responder: desiste e trata como queda.
    this.relogio = window.setTimeout(() => { if (this.ws === w && this.estado !== 'dentro') w.close(); }, 8000);
    w.onopen = () => { const p = this.pede; w.send(JSON.stringify(p && !p.cod ? { t: 'cria', ...this.carro } : { t: 'entra', cod: p?.cod ?? this.cod, ...this.carro, ...(p ? {} : { chave: this.chave, volta: true }) })); };
    w.onmessage = (e) => { if (this.ws !== w) return; if (typeof e.data === 'string') this.recado(JSON.parse(e.data) as Recado); else this.bytes(e.data as ArrayBuffer); };
    w.onclose = (e) => {
      if (this.ws !== w) return; this.ws = null; clearTimeout(this.relogio); clearInterval(this.pulso);
      if (this.pede) { const p = this.pede; this.larga(); p.erro(new Error(ERROS.rede)); return; }
      if (e.code === 4001) { this.larga(); this.o.acabou('Sua sessão acabou. Entre de novo para voltar à sala.'); return; }
      if (this.estado === 'dentro') { this.estado = 'caida'; this.desde = Date.now(); this.tenta = 0; this.o.caiu(); }
      if (Date.now() - this.desde > 90000) { this.larga(); this.o.acabou('A conexão caiu e não voltou.'); return; }
      this.relogio = window.setTimeout(() => this.conecta(), Math.min(8000, 700 * 2 ** this.tenta++) * (0.8 + Math.random() * 0.4));
    };
  }
  private pessoa(c: Cartao): Pessoa { return { id: c.id, nome: c.nome, fi: qual(c.carro), cor: c.cor, viz: this.gente.get(c.id)?.viz ?? new Vizinho(), sinal: null }; }
  private bytes(b: ArrayBuffer) {
    const id = b.byteLength ? new Uint8Array(b)[0] : 0; if (id & ESTRAGO) { const p = this.gente.get(id & 127); if (p) this.o.estrago(p, leChoques(b)); return; }
    const t = performance.now(); for (const [n, a] of le(b)) this.gente.get(n)?.viz.recebe(a, t);
  }
  private recado(m: Recado) {
    if (m.t === 'eco') { this.ecos.push(performance.now() - m.n); if (this.ecos.length > 6) this.ecos.shift(); return; }
    if (m.t === 'trombada') { const p = this.gente.get(m.id); if (p) this.o.tranco(p, m); return; }
    if (m.t === 'bati') { const p = this.gente.get(m.id); if (p) this.o.bateu(p, m.por, m.causa); return; }
    if (m.t === 'inteiro') { const p = this.gente.get(m.id); if (p) this.o.estrago(p, null); return; }
    if (m.t === 'corrida') { this.o.corrida(m.n, m.semente, m.gente); return; }
    if (m.t === 'larga') { this.o.larga(m.em - this.eco, m.gente); return; }
    if (m.t === 'placar') { this.o.placar(m.l, m.fim); return; }
    if (m.t === 'resta') { this.o.resta(m.ms); return; }
    if (m.t === 'dono') this.dono = m.id;
    if (m.t === 'erro') {
      if (this.pede) { const p = this.pede; this.larga(); p.erro(new Error(ERROS[m.m] ?? ERROS.rede)); } else { this.larga(); this.o.acabou(ERROS[m.m] ?? ERROS.rede); }
    } else if (m.t === 'sala') {
      const p = this.pede, l = m.gente.map((c) => this.pessoa(c)), novos = l.filter((q) => !this.gente.has(q.id)), foram = [...this.gente.values()].filter((q) => !l.some((k) => k.id === q.id)), caiu = this.estado === 'caida';
      clearTimeout(this.relogio); this.pede = null; this.estado = 'dentro'; this.tenta = 0; this.cod = m.cod; this.eu = m.eu; this.dono = m.dono; this.chave = m.chave; clearInterval(this.pulso); const eco = () => this.diz({ t: 'eco', n: performance.now() }); eco(); setTimeout(eco, 250); this.pulso = window.setInterval(eco, 2500); this.gente.clear(); for (const q of l) this.gente.set(q.id, q); this.enviou = -1e9; this.ultima = '';
      this.o.entrou(!!p && !p.cod, caiu); if (caiu) { for (const q of novos) this.o.chegou(q); for (const q of foram) this.o.saiu(q); } p?.ok();
    } else if (m.t === 'chegou') { const q = this.pessoa(m.p); q.viz = new Vizinho(); this.gente.set(q.id, q); this.o.chegou(q); }
    else if (m.t === 'saiu') { const q = this.gente.get(m.id); if (q && this.gente.delete(m.id)) this.o.saiu(q); }
    else if (m.t === 'carro') { const q = this.gente.get(m.id); if (q) Object.assign(q, { fi: qual(m.carro), cor: m.cor }); }
    else if (m.t === 'sinal') { const q = this.gente.get(m.id); if (q) { if (m.n) q.sinal = { txt: SINAIS[m.n], ate: performance.now() + 3500 }; this.o.sinal(q, m.n); } }
    this.o.mudou();
  }
  diz(m: object) { if (this.estado === 'dentro' && this.ws?.readyState === 1) this.ws.send(JSON.stringify(m)); }
  troca(carro: string, cor: number) { if (this.carro.carro === carro && this.carro.cor === cor) return; this.carro = { carro, cor }; this.diz({ t: 'carro', carro, cor }); }
  manda(n: number) { this.diz({ t: 'sinal', n }); }
  /** Os amassados novos, em ordem. */
  estrago(l: readonly Choque[]) { if (this.estado === 'dentro' && this.ws?.readyState === 1) for (let i = 0; i < l.length; i += MAX_CHOQUES) this.ws.send(escreveChoques(l.slice(i, i + MAX_CHOQUES))); }
  /** Chamado a cada quadro. Sai no máximo 20 vezes por segundo; parado, uma. Com a rede entupida, espera. */
  posicao(faz: () => Pose, ja = false) {
    const w = this.ws, t = performance.now(); if (this.estado !== 'dentro' || w?.readyState !== 1 || (!ja && t - this.enviou < ENVIO - 4) || w.bufferedAmount > 4096) return;
    const a = faz(), k = `${a.p.map((v) => v.toFixed(2)).join()},${a.onde},${a.batido},${a.freio},${a.q.map((v) => v.toFixed(3)).join()}`;
    if (!ja && k === this.ultima && t - this.enviou < PARADO) return;
    // Sem atraso acumulado: a hora de enviar anda de 50 em 50, e não a partir do quadro que calhou.
    this.enviou = t - this.enviou > ENVIO * 2 ? t : this.enviou + ENVIO; this.ultima = k; w.send(escreve(a));
  }
}
/** Duas pessoas com o mesmo nome, ou a mesma em dois aparelhos: a segunda ganha um número. */
export function nomes(l: readonly { id: number; nome: string }[]) { const n = new Map<string, number>(), r = new Map<number, string>(); for (const p of [...l].sort((a, b) => a.id - b.id)) { const k = (n.get(p.nome) ?? 0) + 1; n.set(p.nome, k); r.set(p.id, k > 1 ? `${p.nome} ${k}` : p.nome); } return r; }
