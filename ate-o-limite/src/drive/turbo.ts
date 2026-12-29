import { clamp } from '../core/util.ts';
import type { Classe } from './carros.ts';

/** Barra de turbo. Cada classe usa de um jeito: ver a seção 4 do plano. */
export class Turbo {
  barra = 30;
  /** Quantas barras cabem (cresce com derrubadas, até 4). */
  tamanho = 1;
  ligado = false;
  combustoes = 0;
  /** Quanto foi ganho durante o uso atual: é o que rende a Combustão. */
  private durante = 0;
  private cheia = false;
  classe: Classe;
  constructor(classe: Classe) { this.classe = classe; }

  get max() { return this.tamanho * 100; }
  get pronto() { return this.classe === 'velocidade' ? this.ligado || this.barra >= 99.5 : this.barra > 4; }

  ganha(q: number, origem: 'risco' | 'manobra' | 'agressao') {
    const k = this.classe === 'velocidade' ? (origem === 'risco' ? 1.35 : 1) : this.classe === 'agressao' ? (origem === 'agressao' ? 1.6 : 0.9) : origem === 'manobra' ? 1.6 : 0.9;
    if (this.ligado) this.durante += q * k;
    this.barra = clamp(this.barra + q * k, 0, this.max);
  }
  derrubada() { this.tamanho = Math.min(4, this.tamanho + 1); this.barra = this.max; if (this.ligado) this.durante += 60; }
  bateu() { this.tamanho = Math.max(1, this.tamanho - 1); this.barra = Math.min(this.barra, this.max) * 0.5; this.ligado = false; this.combustoes = 0; }

  /** Devolve 'combustao' quando a barra inteira foi gasta de uma vez, arriscando. */
  passo(dt: number, quer: boolean): 'liga' | 'combustao' | null {
    if (!quer) { this.ligado = false; this.combustoes = 0; return null; }
    if (!this.ligado) {
      if (!this.pronto) return null;
      this.ligado = true; this.durante = 0; this.cheia = this.barra >= 99;
      return 'liga';
    }
    this.barra -= (this.classe === 'velocidade' ? 24 : 21) * dt;
    if (this.barra > 0) return null;
    if (this.classe === 'velocidade' && this.cheia && this.durante >= 22) { this.barra = 100; this.durante = 0; this.combustoes++; return 'combustao'; }
    this.barra = 0; this.ligado = false; this.combustoes = 0;
    return null;
  }
}
