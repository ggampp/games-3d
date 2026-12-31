/** As duas rádios do carro. Cada uma toca as suas músicas, com o locutor falando entre elas e, no passeio, dizendo onde há missão. */
export type Estacao = 'rock' | 'samba';
export const ESTACOES: Record<Estacao, { nome: string; toca: string; locutor: string; musicas: string[] }> = {
  rock: { nome: 'Limite Rock', toca: 'rock', locutor: 'Beto Contramão', musicas: ['limite', 'ponte', 'contramao', 'cafuba', 'barca', 'lataria'] },
  samba: { nome: 'Travessia', toca: 'samba e MPB', locutor: 'Nanda Maré', musicas: ['icarai', 'retrovisor', 'ladodeca', 'arariboia', 'lua', 'fubica'] },
};
/** Ordem do botão de trocar de rádio; `null` é desligada. */
export const SEGUINTE = (e: Estacao | null): Estacao | null => (e === 'rock' ? 'samba' : e === 'samba' ? null : 'rock');

/** O que a rádio pede ao resto do jogo. Tempos em segundos. */
export interface Estudio {
  /** Dados da música: duração, quando a voz entra e o nome. */
  musica(nome: string): { segundos: number; entra: number; texto: string } | null;
  /** Põe a música no ar a partir de um ponto. */
  poe(nome: string, de: number): void;
  tira(): void;
  /** Onde a música está de verdade, quando dá para saber. */
  onde(): number | null;
  /** O locutor fala; devolve quanto dura, ou 0 se não falou. */
  fala(id: string): number;
  /** O locutor chama uma missão; devolve quanto dura, ou 0 se não há qual. */
  missao(): number;
  /** Uma música começou. */
  tocando(nome: string, e: Estacao): void;
}

interface Dial { ordem: string[]; i: number; t: number; /** Já chamou missão no meio desta música? */ chamou: boolean; abriu: boolean }

/** A programação. Regra pura: o tempo vem de fora, e nada aqui toca som. */
export class Radio {
  estacao: Estacao | null = null;
  private dial = new Map<Estacao, Dial>(); private e: Estudio; private sorte: () => number;
  /** Fila do intervalo: o que o locutor ainda vai dizer, e quanto falta para ele acabar o que está dizendo. */
  private fila: string[] = []; private falta = 0; private noAr = false;
  constructor(e: Estudio, sorte: () => number = Math.random) { this.e = e; this.sorte = sorte; }

  private embaralha(m: string[], menos = '') { const l = [...m]; for (let i = l.length - 1; i > 0; i--) { const k = Math.floor(this.sorte() * (i + 1)); [l[i], l[k]] = [l[k], l[i]]; } if (l[0] === menos) l.push(l.shift()!); return l; }
  private get d() { return this.dial.get(this.estacao!)!; }
  private get nome() { return `musica_${this.estacao}_${this.d.ordem[this.d.i]}`; }

  /** Muda de estação. Voltar a uma continua a música de onde estava. */
  liga(e: Estacao | null) {
    if (e === this.estacao) return; this.fila = []; this.falta = 0; this.noAr = false; this.e.tira(); this.estacao = e; if (!e) return;
    const v = this.dial.get(e); if (!v) { this.dial.set(e, { ordem: this.embaralha(ESTACOES[e].musicas), i: 0, t: 0, chamou: false, abriu: false }); this.intervalo(false); return; }
    if (v.t > 0) { this.noAr = true; this.e.poe(this.nome, v.t); this.e.tocando(this.nome, e); } else this.intervalo(false);
  }

  /** Entre uma música e outra: uma chamada, uma vinheta falada ou nada, e o nome da próxima. */
  private intervalo(livre: boolean) {
    const d = this.d; this.noAr = false; d.t = 0; d.chamou = false; this.fila = [];
    if (!d.abriu) { d.abriu = true; this.fila.push('abertura_1'); } else if (livre) this.fila.push(this.sorte() < 0.7 ? 'missao' : this.sorte() < 0.5 ? 'volta_1' : 'volta_2');
    this.fila.push(`vem_${d.ordem[d.i]}`); this.anuncia();
  }
  private anuncia() {
    const q = this.fila.shift()!, s = q === 'missao' ? this.e.missao() : this.e.fala(q);
    if (this.fila.length) { this.falta = s && s + 0.35; return; }
    // O locutor fala em cima da introdução e termina quando a voz da música entra.
    const m = this.e.musica(this.nome); this.falta = m ? Math.max(0, s + 0.2 - m.entra) : 0; if (!this.falta) this.comeca();
  }
  private comeca() { this.noAr = true; if (!this.e.musica(this.nome)) return; this.e.poe(this.nome, 0); this.e.tocando(this.nome, this.estacao!); }

  /** `livre`: passeando, sem batida nem missão. É quando o locutor chama as missões; numa corrida ele só apresenta a música. */
  passo(dt: number, livre: boolean) {
    if (!this.estacao) return; const d = this.d;
    if (!this.noAr) { if ((this.falta -= dt) > 0) return; if (this.fila.length) this.anuncia(); else this.comeca(); return; }
    const m = this.e.musica(this.nome); if (!m) return; // sem a lista de sons não há o que tocar
    d.t = this.e.onde() ?? d.t + dt; const fim = m.segundos;
    if (d.t >= fim - 0.15) { this.e.tira(); const antes = d.ordem[d.i]; if (++d.i >= d.ordem.length) { d.i = 0; d.ordem = this.embaralha(ESTACOES[this.estacao].musicas, antes); } this.intervalo(livre); return; }
    if (livre && !d.chamou && d.t > fim * 0.45 && d.t < fim - 20) d.chamou = this.e.missao() > 0;
  }
}
