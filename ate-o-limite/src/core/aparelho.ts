/** Em que aparelho o jogo está rodando, e quanto se pode pedir dele. */
export type Aparelho = 'pc' | 'celular' | 'tv';
export interface Perfil {
  /** Pontos de tela desenhados no máximo; o resto é ampliado. */ pontos: number;
  /** Suaviza as bordas. Em tela de celular não se nota, e custa. */ liso: boolean;
  /** Sombra do sol na qualidade automática. */ sombra: boolean;
  /** Quanto da distância de visão se desenha. */ longe: number;
  /** Quanto do trânsito existe no passeio e nas corridas. */ carros: number;
  /** Lado de cada pintura de fachada, em pontos. */ fachada: number;
  /** Lado do desenho do mapa, em pontos. */ mapa: number;
  /** Mar com ondinhas finas e espuma em duas escalas. */ mar: boolean;
  /** Quadros por segundo que o ajuste automático persegue, e até onde a resolução pode cair. */ qps: number; minimo: number;
}
const PERFIS: Record<Aparelho, Perfil> = {
  pc: { pontos: Infinity, liso: true, sombra: true, longe: 1, carros: 1, fachada: 1024, mapa: 4096, mar: true, qps: 60, minimo: 0.55 },
  celular: { pontos: 1280 * 720, liso: false, sombra: false, longe: 0.75, carros: 0.75, fachada: 512, mapa: 2048, mar: false, qps: 50, minimo: 0.5 },
  tv: { pontos: 1280 * 720, liso: false, sombra: false, longe: 0.6, carros: 0.6, fachada: 512, mapa: 2048, mar: false, qps: 30, minimo: 0.5 },
};

/** Regra pura, testada sem navegador. `dedo`: a tela é o jeito principal de apontar. `toques`: quantos dedos ela sente. */
export function descobre(ua: string, dedo: boolean, toques: number): Aparelho {
  // O nosso aplicativo diz sozinho se está numa TV; no navegador, vale o nome do aparelho. AFT… são os Fire TV.
  if (/AteOLimite\/\S+ tv/.test(ua) || /\bAFT\w+|Android TV|Google ?TV|SMART-?TV|SmartTV|BRAVIA|CrKey|Tizen.*TV|Web0S/i.test(ua)) return 'tv';
  return /AteOLimite\/\S+ celular/.test(ua) || (toques > 0 && (dedo || /Android|iPhone|iPad/i.test(ua))) ? 'celular' : 'pc';
}
// Nos testes e no processo que monta os quarteirões não há página.
const nav = typeof document === 'undefined' ? null : navigator;
const pedido = nav ? new URLSearchParams(location.search).get('aparelho') : null;
/** `?aparelho=tv` ou `celular` força o perfil, para testar no computador. */
export const aparelho: Aparelho = pedido === 'tv' || pedido === 'celular' || pedido === 'pc' ? pedido : nav ? descobre(nav.userAgent, matchMedia('(pointer: coarse)').matches, nav.maxTouchPoints) : 'pc';
/** Dentro do aplicativo de Android, e não no navegador. */
export const noApp = !!nav && /AteOLimite\//.test(nav.userAgent);
export const perfil = PERFIS[aparelho];

/** Antes da versão 123, o Chrome pinta o contorno por cima da letra em vez de por baixo. */
export const contornoVelho = !!nav && Number(/Chrome\/(\d+)/.exec(nav.userAgent)?.[1] ?? 999) < 123;

/** No navegador do celular: tela cheia e deitada. Só pode ser pedido em resposta a um toque. */
export function telaCheia() {
  if (aparelho !== 'celular' || noApp || document.fullscreenElement || !document.documentElement.requestFullscreen) return;
  document.documentElement.requestFullscreen({ navigationUI: 'hide' }).then(() => (screen.orientation as unknown as { lock?: (o: string) => Promise<void> }).lock?.('landscape')).catch(() => { /* iPhone e navegadores sem o recurso seguem com a barra */ });
}
/** Impede a tela de apagar enquanto se joga. O aplicativo já faz isso sozinho. */
export function acordado() { if (aparelho !== 'pc' && !noApp) void nav?.wakeLock?.request('screen').catch(() => { /* bateria fraca ou sem suporte */ }); }
