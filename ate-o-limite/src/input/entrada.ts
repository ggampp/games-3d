import { clamp } from '../core/util.ts';
import type { Comando } from '../drive/veiculo.ts';

export type Acao = 'acelera' | 'freia' | 'esquerda' | 'direita' | 'turbo' | 'mao' | 'atras' | 'giraE' | 'giraD' | 'explode' | 'show' | 'replay' | 'mapa' | 'gps' | 'pausa' | 'camera' | 'ok' | 'volta';
export const PADRAO: Record<Acao, string> = { acelera: 'KeyW', freia: 'KeyS', esquerda: 'KeyA', direita: 'KeyD', turbo: 'ShiftLeft', mao: 'Space', atras: 'KeyC', giraE: 'KeyQ', giraD: 'KeyE', explode: 'KeyF', show: 'KeyT', replay: 'KeyR', mapa: 'KeyM', gps: 'KeyG', pausa: 'Escape', camera: 'KeyV', ok: 'Enter', volta: 'Backspace' };
export const NOME_ACAO: Record<Acao, string> = { acelera: 'Acelerar', freia: 'Frear e ré', esquerda: 'Virar à esquerda', direita: 'Virar à direita', turbo: 'Turbo', mao: 'Freio de mão', atras: 'Olhar para trás', giraE: 'Girar no ar (esq.)', giraD: 'Girar no ar (dir.)', explode: 'Explosão', show: 'Show de Batidas', replay: 'Rever batida', mapa: 'Mapa', gps: 'Marcar o da rádio ou apagar caminho', pausa: 'Pausa', camera: 'Trocar câmera', ok: 'Confirmar', volta: 'Voltar' };
const EXTRA: Record<string, Acao> = { ArrowUp: 'acelera', ArrowDown: 'freia', ArrowLeft: 'esquerda', ArrowRight: 'direita', ShiftRight: 'turbo' };
const BOTAO: Partial<Record<Acao, number>> = { turbo: 0, explode: 1, mao: 2, camera: 3, giraE: 4, atras: 5, mapa: 8, pausa: 9, replay: 12, gps: 13, ok: 0, volta: 1 };

export const nomeTecla = (c: string) => ({ Space: 'Espaço', ShiftLeft: 'Shift', ShiftRight: 'Shift dir.', Escape: 'Esc', Enter: 'Enter', Backspace: 'Apagar', ControlLeft: 'Ctrl' })[c] ?? c.replace(/^Key|^Digit/, '').replace('Arrow', 'Seta ');

export class Entrada {
  private baixas = new Set<string>(); private novas = new Set<Acao>();
  private mapa = new Map<string, Acao>(); private pad: Gamepad | null = null; private antes: boolean[] = [];
  usandoPad = false;
  gesto: (() => void) | null = null;
  captura: ((c: string) => void) | null = null;

  constructor() {
    this.teclas({});
    addEventListener('keydown', (e) => {
      if (this.captura) { e.preventDefault(); const f = this.captura; this.captura = null; f(e.code); return; }
      this.gesto?.();
      if ((e.target as HTMLElement).tagName === 'INPUT') return;
      const a = this.mapa.get(e.code) ?? EXTRA[e.code];
      if (a || e.code === 'Tab') e.preventDefault();
      if (!e.repeat && a) this.novas.add(a);
      this.baixas.add(e.code); this.usandoPad = false;
    });
    addEventListener('keyup', (e) => this.baixas.delete(e.code));
    addEventListener('blur', () => this.baixas.clear());
    addEventListener('pointerdown', () => this.gesto?.());
  }
  teclas(t: Partial<Record<Acao, string>>) { this.mapa.clear(); for (const [a, c] of Object.entries({ ...PADRAO, ...t })) this.mapa.set(c, a as Acao); }
  tecla(a: Acao, t: Partial<Record<Acao, string>>) { return nomeTecla(t[a] ?? PADRAO[a]); }

  private tem(a: Acao) {
    for (const c of this.baixas) if ((this.mapa.get(c) ?? EXTRA[c]) === a) return true;
    const b = BOTAO[a];
    return b !== undefined && !!this.pad?.buttons[b]?.pressed;
  }
  segura(a: Acao) { return this.tem(a); }
  /** Apertou agora? Cada aperto vale uma vez. */
  apertou(a: Acao) { return this.novas.delete(a); }
  limpa() { this.novas.clear(); }

  le() {
    this.pad = [...(navigator.getGamepads?.() ?? [])].find((p) => p?.mapping === 'standard') ?? null;
    if (!this.pad) return;
    const agora = this.pad.buttons.map((b) => b.pressed);
    for (const [a, b] of Object.entries(BOTAO)) if (agora[b] && !this.antes[b]) { this.novas.add(a as Acao); this.usandoPad = true; }
    if (agora[4] && agora[5] && !(this.antes[4] && this.antes[5])) this.novas.add('show');
    this.antes = agora;
  }
  comando(): Comando {
    const p = this.pad, x = p ? (Math.abs(p.axes[0]) > 0.12 ? p.axes[0] : 0) : 0, y = p ? p.axes[1] : 0, n = (a: Acao) => (this.tem(a) ? 1 : 0);
    const vira = clamp(n('direita') - n('esquerda') + Math.sign(x) * Math.abs(x) ** 1.4, -1, 1);
    return { acel: Math.max(n('acelera'), p?.buttons[7]?.value ?? 0), freio: Math.max(n('freia'), p?.buttons[6]?.value ?? 0), vira, mao: this.tem('mao'), turbo: this.tem('turbo'), gira: n('giraD') - n('giraE') || (Math.abs(x) > 0.5 && Math.abs(y) < 0.5 ? x : 0), tomba: this.tem('mao') ? vira : 0 };
  }
  vibra(forca: number, ms: number) { const v = (this.pad as unknown as { vibrationActuator?: { playEffect(t: string, o: object): Promise<unknown> } })?.vibrationActuator; if (v && this.usandoPad) void v.playEffect('dual-rumble', { duration: ms, strongMagnitude: clamp(forca, 0, 1), weakMagnitude: clamp(forca * 0.7, 0, 1) }).catch(() => {}); }
}
