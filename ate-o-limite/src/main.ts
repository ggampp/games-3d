import { prova } from './render/texturas.ts';
import '@fontsource/barlow-condensed/600.css';
import '@fontsource/barlow-condensed/800.css';
import '@fontsource/barlow-condensed/800-italic.css';
import './ui/estilo.css';
import { Cidade } from './city/cidade.ts';
import { gasto, type Planta } from './city/ruas.ts';
import { iniciaFisica } from './crash/destrocos.ts';
import { usaModelos } from './crash/forma.ts';
import uRuas from './city/niteroi.json?url';
import uAtalhos from './city/atalhos.json?url';
import uPredios from './city/predios.json?url';
import uEpoca from './city/epoca.json?url';
import uModelos from './crash/modelos.json?url';
import { Jogo } from './jogo.ts';
import { adianta } from './render/cidadeMalha.ts';
import { conta } from './rede/conta.ts';
import { carrega } from './save/save.ts';
import { aparelho, contornoVelho, noApp } from './core/aparelho.ts';
import { el, logo } from './ui/tela.ts';

document.documentElement.dataset.aparelho = aparelho; document.documentElement.classList.toggle('velho', contornoVelho);
const ui = document.getElementById('ui')!, canvas = document.getElementById('jogo') as HTMLCanvasElement;
const tela = el('div', 'pagina carregando', el('div', '', logo(), 'Abrindo as ruas…', el('span', 'roda')));
const vire = el('div', 'vire', 'Vire o celular de lado'); vire.insertAdjacentHTML('afterbegin', '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="7" y="2.5" width="10" height="19" rx="1.500"/><path d="M11 18.500h2"/></svg>'); ui.append(tela, vire);

/** No site com login, o servidor diz quem está jogando; no aplicativo, a conta guardada; em outros lugares não há. */
const quem = () => noApp ? Promise.resolve(conta.nome) : fetch('./quem', { cache: 'no-store' }).then(async (r) => (r.ok && r.headers.get('content-type')?.includes('json') ? ((await r.json()) as { nome: string }).nome : ''), () => '');

/** Os dados vêm como arquivo, não como código: importados, ficariam na memória três vezes. */
const dados = async <T>(url: string): Promise<T> => { const r = await fetch(url); if (!r.ok) throw new Error(`${r.status} ${url}`); return r.json() as Promise<T>; };

async function abre() {
  const [nome, mapa] = await Promise.all([quem(), Promise.all([dados<Planta>(uRuas), dados<number[][]>(uAtalhos), dados<Pick<Planta, 'predios'>>(uPredios), dados<NonNullable<Planta['epoca']>>(uEpoca)]).then(([m, atalhos, p, epoca]): Planta => ({ ...m, ...p, atalhos, epoca, credito: `${m.credito} ${epoca.credito}` })), dados(uModelos).then(usaModelos), iniciaFisica(), document.fonts.load('800 20px "Barlow Condensed"'), document.fonts.load('400 20px Limite')]);
  await new Promise((r) => setTimeout(r, 30));
  adianta(mapa);
  const jogo = new Jogo(canvas, ui, new Cidade(mapa), carrega());
  gasto(mapa);
  (window as unknown as { __JOGO__: Jogo }).__JOGO__ = jogo; (window as unknown as { __TEX__: unknown }).__TEX__ = prova;
  jogo.pessoa = nome;
  // O aplicativo de Android chama isto quando apertam Voltar; no navegador do celular, o gesto de voltar tiraria do jogo no meio da corrida.
  (window as unknown as { __VOLTA__: () => boolean }).__VOLTA__ = () => jogo.volta();
  if (aparelho !== 'pc' && !noApp) { history.pushState(null, ''); addEventListener('popstate', () => { if (jogo.volta()) history.pushState(null, ''); else history.back(); }); }
  await jogo.inicia();
  tela.remove();
}
abre().catch((e: unknown) => {
  console.error(e);
  tela.replaceChildren(el('div', '', el('h1', 'titulo', 'Não abriu'), el('p', '', 'O jogo precisa de um navegador com WebGL 2 ligado. Atualize o navegador ou ligue a aceleração de vídeo e recarregue a página.')));
});
