import type { Acao, Entrada } from '../input/entrada.ts';
import { clamp } from '../core/util.ts';
import { el } from './tela.ts';

const DESENHO: Partial<Record<Acao, string>> = {
  turbo: '<path d="M13 2L5 14h5l-1 8 9-13h-6z" fill="currentColor"/>', acelera: '<path d="M8 3h8l2 18H6zM8 8h8M7.500 13h9M7 17.500h10"/>', freia: '<path d="M3 7h18v10H3zM8 7v10M12 7v10M16 7v10"/>',
  mao: '<path d="M4 19c5-1 6-3 7-6s3-6 9-7M4 13c3-.5 4-2 5-4"/>', pausa: '<path d="M7 4v16M17 4v16" stroke-width="4"/>', mapa: '<path d="M3 6l6-2.500L15 6l6-2.500V18l-6 2.500L9 18l-6 2.500zM9 3.500V18M15 6v14.500"/>',
  camera: '<path d="M3 7.500h4.300L9 5h6l1.700 2.500H21V19H3z"/><circle cx="12" cy="13" r="3.600"/>', explode: '<path d="M12 1l2.500 6L21 4l-3 6.500 5 2.500-6 1.500 1.500 7-6-4.500L6 21l1-7-6-1.500 5.500-2L4 4l6 3z" fill="currentColor"/>', ok: '<path d="M4 12a8 8 0 1 0 3-6.200M7 2v4.500h4.500"/>',
  buzina: '<path d="M3 9.500v5h3.500L14 19V5L6.500 9.500zM17 9q2.200 3 0 6M19.700 6.500q4.300 5.500 0 11"/>', show: '<path d="M2 15h4l2-5h5l3 5h2M20 5l-2 5 4 1-3 6"/><circle cx="7" cy="17" r="2"/><circle cx="14" cy="17" r="2"/>', replay: '<path d="M11 6L4 12l7 6zM20 6l-7 6 7 6z" fill="currentColor"/>', atras: '<path d="M20 19V9H6M10 4L5 9l5 5"/>',
};
const NOME: Partial<Record<Acao, string>> = { turbo: 'Turbo', acelera: 'Acelera', freia: 'Freio', mao: 'Derrapa', explode: 'Explode', ok: 'Pista', show: 'Show', replay: 'Rever' };
export interface Vista { batido: boolean; explode: boolean; livre: boolean; sozinho: boolean; inclina: boolean; fita: boolean; show: boolean; turma: boolean }

/** Os comandos na tela: volante do lado esquerdo, onde o dedo cair, e pedais do lado direito. */
export class Toque {
  raiz = el('div', 'toque some'); private aro = el('div', 'aro'); private b = {} as Partial<Record<Acao, HTMLElement>>; private e: Entrada; private antes = '';
  constructor(pai: HTMLElement, e: Entrada) {
    this.e = e; const area = el('div', 'volante', this.aro); this.aro.innerHTML = '<svg viewBox="0 0 100 100" aria-hidden="true"><circle cx="50" cy="50" r="42"/><circle cx="50" cy="50" r="11"/><path d="M9 45h30M61 45h30M50 61v30"/></svg><i>◀</i><i>▶</i>';
    let dedo = -1, x0 = 0;
    const vira = (x: number) => { const raio = Math.max(48, innerHeight * 0.16), q = clamp((x - x0) / raio, -1, 1); if (Math.abs(x - x0) > raio) x0 = x - Math.sign(q) * raio; e.viraDedo = Math.abs(q) < 0.06 ? 0 : Math.sign(q) * Math.abs(q) ** 1.35; this.gira(q); };
    area.onpointerdown = (v) => { if (dedo >= 0) return; dedo = v.pointerId; area.setPointerCapture(dedo); const r = this.aro.getBoundingClientRect(), c = r.left + r.width / 2; x0 = Math.abs(v.clientX - c) < r.width * 0.62 ? c : v.clientX; vira(v.clientX); };
    area.onpointermove = (v) => { if (v.pointerId === dedo) vira(v.clientX); };
    area.onpointerup = area.onpointercancel = area.onlostpointercapture = (v) => { if (v.pointerId !== dedo) return; dedo = -1; e.viraDedo = 0; this.gira(0); };
    this.raiz.append(area, el('div', 'pedais', ...(['mao', 'freia', 'acelera', 'turbo', 'ok', 'explode'] as Acao[]).map((a) => this.botao(a))), el('div', 'cima', ...(['buzina', 'show', 'replay', 'camera', 'mapa', 'pausa'] as Acao[]).map((a) => this.botao(a))));
    pai.append(this.raiz);
  }
  private gira(q: number) { this.aro.style.setProperty('--gira', `${Math.round(q * 95)}deg`); }
  private botao(a: Acao) {
    const d = el('div', `tecla t-${a}`); d.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true">${DESENHO[a]}</svg>`; if (NOME[a]) d.append(el('span', '', NOME[a]!)); d.setAttribute('role', 'button'); d.setAttribute('aria-label', NOME[a] ?? a);
    const solta = () => { d.classList.remove('on'); this.e.toca(a, false); };
    d.onpointerdown = (v) => { v.preventDefault(); d.setPointerCapture(v.pointerId); d.classList.add('on'); this.e.toca(a, true); };
    d.onpointerup = d.onpointercancel = d.onlostpointercapture = solta; this.b[a] = d; return d;
  }
  /** `null` esconde tudo. */
  mostra(v: Vista | null) {
    if (v?.inclina) this.gira(this.e.viraTela); // o volante pequeno só mostra quanto está virando
    const k = v ? JSON.stringify(v) : ''; if (k === this.antes) return; this.antes = k; this.raiz.classList.toggle('some', !v); if (!v) { this.e.solta(); this.gira(0); for (const d of Object.values(this.b)) d.classList.remove('on'); return; }
    if (this.raiz.classList.toggle('inclina', v.inclina)) this.e.viraDedo = 0; else this.gira(this.e.viraDedo);
    const ve = (a: Acao, sim: boolean) => { const d = this.b[a]!; if (!sim && this.e.dedos.has(a)) { this.e.toca(a, false); d.classList.remove('on'); } d.classList.toggle('some', !sim); };
    ve('acelera', !v.sozinho && !v.batido); ve('freia', !v.batido || !v.show); ve('mao', !v.batido); ve('turbo', !v.batido || v.show); ve('ok', v.batido && !v.show); ve('explode', v.batido && v.explode && !v.show); ve('show', v.livre && !v.batido); ve('replay', v.livre && v.fita && !v.batido); ve('mapa', v.livre && !v.batido); ve('camera', !v.batido); ve('buzina', v.turma);
  }
}
