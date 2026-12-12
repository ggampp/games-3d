// Relógio de passo fixo. A simulação avança sempre em fatias de 1/60 s;
// a escala de tempo só muda quantos passos cabem em cada quadro.

export const STEP = 1 / 60;
export const TIME_SCALES = [0.5, 1, 2] as const;

export class FixedClock {
  paused = true;
  scale = 1;
  /** Fração do passo corrente já decorrida, para interpolar a renderização. */
  alpha = 0;
  /** Tempo simulado acumulado, em segundos. */
  simTime = 0;
  steps = 0;
  private acc = 0;
  private maxStepsPerFrame = 12;

  /**
   * Consome o intervalo real `realDt` e devolve quantos passos fixos executar.
   * Intervalos longos (aba oculta, travamento) são descartados para impedir saltos;
   * em máquinas lentas o teto de passos por quadro faz o tempo andar mais devagar.
   */
  advance(realDt: number): number {
    if (this.paused || !(realDt > 0)) return 0;
    if (realDt > 1) {
      this.acc = 0;
      this.alpha = 0;
      return 0;
    }
    this.acc += realDt * this.scale;
    let n = Math.floor(this.acc / STEP + 1e-9);
    if (n > this.maxStepsPerFrame) {
      n = this.maxStepsPerFrame;
      this.acc = n * STEP;
    }
    this.acc -= n * STEP;
    if (this.acc < 0) this.acc = 0;
    this.alpha = this.acc / STEP;
    return n;
  }

  /** Descarta tempo acumulado (troca de aba, entrada no editor). */
  discard(): void {
    this.acc = 0;
    this.alpha = 0;
  }

  tick(): void {
    this.simTime += STEP;
    this.steps += 1;
  }
}
