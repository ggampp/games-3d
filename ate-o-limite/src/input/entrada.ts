import { aparelho } from '../core/aparelho.ts';
import { clamp } from '../core/util.ts';
import type { Comando } from '../drive/veiculo.ts';

export type Acao = 'acelera' | 'freia' | 'esquerda' | 'direita' | 'turbo' | 'mao' | 'atras' | 'giraE' | 'giraD' | 'explode' | 'show' | 'replay' | 'mapa' | 'gps' | 'pausa' | 'camera' | 'ok' | 'volta';
export const PADRAO: Record<Acao, string> = { acelera: 'KeyW', freia: 'KeyS', esquerda: 'KeyA', direita: 'KeyD', turbo: 'ShiftLeft', mao: 'Space', atras: 'KeyC', giraE: 'KeyQ', giraD: 'KeyE', explode: 'KeyF', show: 'KeyT', replay: 'KeyR', mapa: 'KeyM', gps: 'KeyG', pausa: 'Escape', camera: 'KeyV', ok: 'Enter', volta: 'Backspace' };
export const NOME_ACAO: Record<Acao, string> = { acelera: 'Acelerar', freia: 'Frear e ré', esquerda: 'Virar à esquerda', direita: 'Virar à direita', turbo: 'Turbo', mao: 'Freio de mão', atras: 'Olhar para trás', giraE: 'Girar no ar (esq.)', giraD: 'Girar no ar (dir.)', explode: 'Explosão', show: 'Show de Batidas', replay: 'Rever batida', mapa: 'Mapa', gps: 'Marcar o da rádio ou apagar caminho', pausa: 'Pausa', camera: 'Trocar câmera', ok: 'Confirmar', volta: 'Voltar' };
const EXTRA: Record<string, Acao> = { ArrowUp: 'acelera', ArrowDown: 'freia', ArrowLeft: 'esquerda', ArrowRight: 'direita', ShiftRight: 'turbo' };
const BOTAO: Partial<Record<Acao, number>> = { turbo: 0, explode: 1, mao: 2, camera: 3, giraE: 4, atras: 5, mapa: 8, pausa: 9, replay: 12, gps: 13, ok: 0, volta: 1 };
/** Controle remoto de TV: cinco botões que todos têm, e os de vídeo para quem tiver. O carro acelera sozinho. */
const REMOTO: Record<string, Acao[]> = { ArrowUp: ['turbo', 'explode'], ArrowDown: ['freia'], ArrowLeft: ['esquerda'], ArrowRight: ['direita'], Enter: ['mao', 'ok'], MediaPlayPause: ['pausa'], ContextMenu: ['pausa'], MediaRewind: ['replay'], MediaFastForward: ['camera'] };

export const nomeTecla = (c: string) => ({ Space: 'Espaço', ShiftLeft: 'Shift', ShiftRight: 'Shift dir.', Escape: 'Esc', Enter: 'Enter', Backspace: 'Apagar', ControlLeft: 'Ctrl' })[c] ?? c.replace(/^Key|^Digit/, '').replace('Arrow', 'Seta ');
/** Controle remoto não diz a posição da tecla, só o nome dela. */
export const codigo = (e: KeyboardEvent) => (/^(Enter|Arrow|Media|ContextMenu)/.test(e.key) ? e.key : e.code);

export type Modo = 'teclado' | 'pad' | 'toque' | 'remoto';

export class Entrada {
  private baixas = new Set<string>(); readonly novas = new Set<Acao>();
  private mapa = new Map<string, Acao>(); private pad: Gamepad | null = null; private antes: boolean[] = [];
  /** Com o que a pessoa está jogando agora. Muda sozinho, conforme o que ela usa. */
  modo: Modo = aparelho === 'tv' ? 'remoto' : aparelho === 'celular' ? 'toque' : 'teclado';
  get usandoPad() { return this.modo === 'pad'; }
  /** Botões da tela apertados e o volante da tela, de -1 a 1. */
  readonly dedos = new Set<Acao>(); viraDedo = 0;
  /** Opção de quem joga na tela; no controle remoto é sempre assim, porque ele só manda uma tecla por vez. */
  acelSozinho = true;
  get sozinho() { return this.modo === 'remoto' || (this.modo === 'toque' && this.acelSozinho); }
  /** No controle remoto, um toque liga o turbo até acabar e outro segura o freio de mão por um instante: dá para virar ao mesmo tempo. */
  private trava: { viu: boolean; n: number } | null = null; private maoAte = 0;
  /** Para onde andar no menu, pedido pelo controle neste quadro. */
  menu: [number, number] | null = null; private dir = ''; private repete = 0;
  gesto: (() => void) | null = null;
  captura: ((c: string) => void) | null = null;

  constructor() {
    this.teclas({});
    addEventListener('keydown', (e) => {
      const c = codigo(e);
      if (this.captura) { e.preventDefault(); const f = this.captura; this.captura = null; f(c); return; }
      this.gesto?.();
      if ((e.target as HTMLElement).tagName === 'INPUT' && aparelho !== 'tv') return;
      if (aparelho !== 'tv' || /^(Key|Space|Shift|Digit)/.test(c)) this.modo = 'teclado'; else if (this.modo !== 'teclado') this.modo = 'remoto';
      const l = this.acoes(c);
      if (l.length || c === 'Tab') e.preventDefault();
      if (!e.repeat) for (const a of l) this.novas.add(a);
      if (!e.repeat && this.modo === 'remoto') { if (l.includes('turbo')) this.trava = { viu: false, n: 0 }; if (l.includes('freia')) this.trava = null; if (l.includes('mao')) this.maoAte = performance.now() + 550; }
      this.baixas.add(c);
    });
    addEventListener('keyup', (e) => { this.baixas.delete(codigo(e)); this.baixas.delete(e.code); });
    addEventListener('blur', () => { this.baixas.clear(); this.solta(); });
    addEventListener('pointerdown', (e) => { if (e.pointerType === 'touch') this.modo = 'toque'; this.gesto?.(); }, true);
    // O iPhone só libera o som quando o dedo sai da tela.
    addEventListener('pointerup', () => this.gesto?.(), true);
  }
  teclas(t: Partial<Record<Acao, string>>) { this.mapa.clear(); for (const [a, c] of Object.entries({ ...PADRAO, ...t })) this.mapa.set(c, a as Acao); }
  tecla(a: Acao, t: Partial<Record<Acao, string>>) { return nomeTecla(t[a] ?? PADRAO[a]); }
  private acoes(c: string): Acao[] { if (this.modo === 'remoto' && REMOTO[c]) return REMOTO[c]; const a = this.mapa.get(c) ?? EXTRA[c]; return a ? [a] : []; }

  private tem(a: Acao) {
    if (this.dedos.has(a)) return true;
    for (const c of this.baixas) if (this.acoes(c).includes(a)) return true;
    const b = BOTAO[a];
    return b !== undefined && !!this.pad?.buttons[b]?.pressed;
  }
  segura(a: Acao) { return this.tem(a); }
  /** Apertou agora? Cada aperto vale uma vez. */
  apertou(a: Acao) { return this.novas.delete(a); }
  limpa() { this.novas.clear(); this.trava = null; this.maoAte = 0; }
  /** Botão da tela. */
  toca(a: Acao, baixo: boolean) { if (baixo) { this.dedos.add(a); this.novas.add(a); } else this.dedos.delete(a); }
  /** Tira os dedos de tudo: a tela mudou debaixo deles. */
  solta() { this.dedos.clear(); this.viraDedo = 0; }

  le() {
    // Alguns controles de TV não são reconhecidos pelo nome, mas chegam com os botões na ordem de sempre.
    const l = [...(navigator.getGamepads?.() ?? [])].filter((p): p is Gamepad => !!p);
    this.pad = l.find((p) => p.mapping === 'standard') ?? l.find((p) => p.buttons.length >= 10 && p.axes.length >= 2) ?? null; this.menu = null;
    if (!this.pad) return;
    const agora = this.pad.buttons.map((b) => b.pressed), [x = 0, y = 0] = this.pad.axes;
    if (agora.some((b, i) => b && !this.antes[i]) || Math.hypot(x, y) > 0.5) this.modo = 'pad';
    for (const [a, b] of Object.entries(BOTAO)) if (agora[b] && !this.antes[b]) this.novas.add(a as Acao);
    if (agora[4] && agora[5] && !(this.antes[4] && this.antes[5])) this.novas.add('show');
    this.antes = agora;
    const mx = agora[15] || x > 0.6 ? 1 : agora[14] || x < -0.6 ? -1 : 0, my = agora[13] || y > 0.6 ? 1 : agora[12] || y < -0.6 ? -1 : 0, d = `${mx},${my}`, t = performance.now();
    if (d !== this.dir) { this.dir = d; this.repete = t + 420; if (mx || my) this.menu = [mx, my]; } else if ((mx || my) && t > this.repete) { this.repete = t + 110; this.menu = [mx, my]; }
  }
  /** Conta ao comando se o turbo pegou: no controle remoto ele fica ligado até a barra acabar. */
  segueTurbo(ligado: boolean) { const q = this.trava; if (!q) return; if (ligado) q.viu = true; else if (q.viu || ++q.n > 20) this.trava = null; }
  comando(): Comando {
    const p = this.pad, x = p ? (Math.abs(p.axes[0]) > 0.12 ? p.axes[0] : 0) : 0, y = p ? p.axes[1] : 0, n = (a: Acao) => (this.tem(a) ? 1 : 0);
    const vira = clamp(n('direita') - n('esquerda') + Math.sign(x) * Math.abs(x) ** 1.4 + this.viraDedo, -1, 1), freio = Math.max(n('freia'), p?.buttons[6]?.value ?? 0), mao = this.tem('mao') || performance.now() < this.maoAte;
    return { acel: Math.max(n('acelera'), p?.buttons[7]?.value ?? 0, this.sozinho && freio < 0.1 ? 1 : 0), freio, vira, mao, turbo: this.tem('turbo') || !!this.trava, gira: n('giraD') - n('giraE') || (Math.abs(x) > 0.5 && Math.abs(y) < 0.5 ? x : 0) || (Math.abs(this.viraDedo) > 0.5 ? this.viraDedo : 0), tomba: mao ? vira : 0 };
  }
  vibra(forca: number, ms: number) {
    if (this.modo === 'toque') { navigator.vibrate?.(Math.round(ms * clamp(forca, 0, 1) * 0.5)); return; }
    const v = (this.pad as unknown as { vibrationActuator?: { playEffect(t: string, o: object): Promise<unknown> } })?.vibrationActuator; if (v && this.usandoPad) void v.playEffect('dual-rumble', { duration: ms, strongMagnitude: clamp(forca, 0, 1), weakMagnitude: clamp(forca * 0.7, 0, 1) }).catch(() => {});
  }
}
