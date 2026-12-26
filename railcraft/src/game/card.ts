// Cartão de operação opcional. Cada etapa se completa por eventos da simulação
// e o cartão pode ser repetido sem tocar na maquete.

import type { Sim } from '../sim/sim';
import type { Train } from '../sim/train';
import type { CardInfo } from '../ui/types';

const STEPS = [
  'Estacione no armazém: alinhe o ramal e pare antes do batente.',
  'Volte de ré para a linha principal.',
  'Pare numa plataforma de estação.',
];

export class OperationCard {
  step = 0;
  /** Chamado quando uma etapa (ou o cartão inteiro) é concluída. */
  onProgress: (step: number, done: boolean) => void = () => {};

  private delivery = false;
  private trainId = '';
  private baseline = 0;

  reset(delivery = this.delivery): void {
    this.delivery = delivery;
    this.trainId = '';
    this.step = 0;
  }

  get done(): boolean {
    return this.step >= STEPS.length;
  }

  update(sim: Sim, tr: Train | undefined): void {
    if (!tr || this.done || tr.path.length === 0) return;
    if (this.trainId && tr.id !== this.trainId) return;
    if (this.delivery) {
      if (this.step === 0) {
        if (!tr.route || !tr.def.cars.includes('passageiros')) return;
        this.trainId = tr.id;
        this.baseline = tr.delivered;
      } else if (this.step === 1 && !tr.riders.length) return;
      else if (this.step === 2 && tr.delivered <= this.baseline) return;
      this.step++;
      this.onProgress(this.step, this.done);
      return;
    }
    const net = sim.net;
    const stopped = Math.abs(tr.v) < 0.05;
    const onSpur = tr.path.some((d) => net.segments.get(d.seg)?.kind === 'ramal');
    let ok = false;
    if (this.step === 0) {
      const last = tr.path[tr.path.length - 1];
      const seg = net.segments.get(last.seg);
      ok = stopped && !!seg && seg.kind === 'ramal' && (tr.atBuffer || tr.headS > seg.length * 0.6);
    } else if (this.step === 1) {
      ok = !onSpur;
    } else {
      if (stopped && !onSpur) {
        const last = tr.path[tr.path.length - 1];
        const seg = net.segments.get(last.seg)!;
        const s = last.dir > 0 ? tr.headS : seg.length - tr.headS;
        ok = sim.stops.some((st) => st.kind === 'estacao' && st.pos.seg === last.seg && Math.abs(st.pos.s - s) < 16);
      }
    }
    if (ok) {
      this.trainId = tr.id;
      this.step += 1;
      this.onProgress(this.step, this.done);
    }
  }

  info(hasSpur: boolean): CardInfo {
    if (this.delivery) return {
      title: 'Serviço de passageiros',
      steps: ['Escolha uma rota com um trem de passageiros.', 'Embarque passageiros na plataforma.', 'Leve o grupo até a próxima estação.'].map(
        (text, i) => ({ text, state: i < this.step ? 'feito' : i === this.step ? 'atual' : 'pendente' })
      ),
      done: this.done,
    };
    return {
      title: 'Cartão 1 · Manobra no armazém',
      steps: hasSpur
        ? STEPS.map((text, i) => ({ text, state: i < this.step ? 'feito' : i === this.step ? 'atual' : 'pendente' }))
        : [{ text: 'Esta maquete não tem ramal. Crie um na Oficina para jogar este cartão.', state: 'atual' }],
      done: this.done,
    };
  }
}
