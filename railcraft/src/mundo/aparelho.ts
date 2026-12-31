// Onde o jogo está rodando (navegador, programa de Windows ou aplicativo de Android) e o que muda em cada lugar.

export type Onde = 'web' | 'windows' | 'android';

/** O programa de Windows e o aplicativo de Android assinam o nome no agente do navegador. */
export function ondeRoda(agente: string): Onde {
  const m = /LinhaDaSerra\/[\w.]+ (windows|android)/.exec(agente);
  return m ? (m[1] as Onde) : 'web';
}

interface PontePC {
  sair(): void;
  telaCheia(liga: boolean): Promise<boolean>;
  cheia(): Promise<boolean>;
  aoFechar(guarda: () => Promise<void>): void;
}
interface PonteApp {
  guarda(nome: string, texto: string): void;
}
const janela = globalThis as unknown as { LinhaPC?: PontePC; LinhaApp?: PonteApp };

export const onde: Onde = typeof navigator === 'undefined' ? 'web' : ondeRoda(navigator.userAgent);
export const pc = onde === 'windows' ? janela.LinhaPC : undefined;
export const app = onde === 'android' ? janela.LinhaApp : undefined;

/** Troca as palavras de mouse pelas de dedo. */
export function deDedo(texto: string): string {
  return texto
    .replace(/\bClique\b/g, 'Toque')
    .replace(/\bclique\b/g, 'toque')
    .replace(/\bclicando\b/g, 'tocando')
    .replace('R gira a plataforma.', 'Girar vira a plataforma.')
    .replace('W acelera, S freia.', 'A alavanca acelera e freia.');
}

export const temTelaCheia = (): boolean => !!pc || (onde === 'web' && !!document.fullscreenEnabled);
export async function telaCheia(liga: boolean): Promise<void> {
  if (pc) {
    await pc.telaCheia(liga);
    return;
  }
  try {
    if (liga) await document.documentElement.requestFullscreen({ navigationUI: 'hide' });
    else if (document.fullscreenElement) await document.exitFullscreen();
  } catch {
    // O navegador pode recusar; o jogo segue em janela.
  }
}
export const estaCheia = async (): Promise<boolean> => (pc ? pc.cheia() : !!document.fullscreenElement);

/** Mantém a tela acesa durante a partida, onde o navegador permite. */
let trava: WakeLockSentinel | null = null;
export async function telaAcesa(liga: boolean): Promise<void> {
  if (onde !== 'web' || !('wakeLock' in navigator)) return;
  try {
    if (liga && !document.hidden) trava ??= await navigator.wakeLock.request('screen');
    else if (!liga) {
      await trava?.release();
      trava = null;
    }
    trava?.addEventListener('release', () => (trava = null), { once: true });
  } catch {
    trava = null;
  }
}

/** Na web: guarda os arquivos do jogo, para abrir depressa e jogar sem internet, e pede que os salvos não sejam apagados. */
export function preparaWeb(): void {
  if (onde !== 'web' || !import.meta.env.PROD) return;
  void navigator.storage?.persist?.();
  if (!('serviceWorker' in navigator)) return;
  void navigator.serviceWorker.register('./sw.js').then(() => navigator.serviceWorker.ready).then((r) => {
    // Instalado na tela inicial, baixa tudo de uma vez; no navegador comum, só o que a pessoa usar.
    if (matchMedia('(display-mode: standalone), (display-mode: fullscreen)').matches) r.active?.postMessage('guarda-tudo');
  }).catch(() => {});
}
