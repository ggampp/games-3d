import { prova } from './render/texturas.ts';
import '@fontsource/barlow-condensed/600.css';
import '@fontsource/barlow-condensed/800.css';
import '@fontsource/barlow-condensed/800-italic.css';
import './ui/estilo.css';
import { Cidade } from './city/cidade.ts';
import type { Planta } from './city/ruas.ts';
import { iniciaFisica } from './crash/destrocos.ts';
import { Jogo } from './jogo.ts';
import { carrega } from './save/save.ts';
import { el, logo } from './ui/tela.ts';

const ui = document.getElementById('ui')!, canvas = document.getElementById('jogo') as HTMLCanvasElement;
const tela = el('div', 'pagina carregando', el('div', '', logo(), 'Abrindo as ruas…', el('span', 'roda')));
ui.append(tela);

/** No site com login, o servidor diz quem está jogando; em outros lugares não há conta. */
const conta = () => fetch('./quem', { cache: 'no-store' }).then(async (r) => (r.ok && r.headers.get('content-type')?.includes('json') ? ((await r.json()) as { nome: string }).nome : ''), () => '');

async function abre() {
  const [nome, mapa] = await Promise.all([conta(), Promise.all([import('./city/niteroi.json'), import('./city/atalhos.json'), import('./city/predios.json'), import('./city/epoca.json')]).then(([m, a, p, e]) => ({ ...(m.default as unknown as Planta), ...(p.default as unknown as Pick<Planta, 'predios'>), atalhos: a.default, epoca: e.default, credito: `${(m.default as unknown as Planta).credito} ${e.default.credito}` })), iniciaFisica(), document.fonts.load('800 20px "Barlow Condensed"'), document.fonts.load('400 20px Limite')]);
  await new Promise((r) => setTimeout(r, 30));
  const jogo = new Jogo(canvas, ui, new Cidade(mapa), carrega());
  (window as unknown as { __JOGO__: Jogo }).__JOGO__ = jogo; (window as unknown as { __TEX__: unknown }).__TEX__ = prova;
  jogo.pessoa = nome;
  await jogo.inicia();
  tela.remove();
}
abre().catch((e: unknown) => {
  console.error(e);
  tela.replaceChildren(el('div', '', el('h1', 'titulo', 'Não abriu'), el('p', '', 'O jogo precisa de um navegador com WebGL 2 ligado. Atualize o navegador ou ligue a aceleração de vídeo e recarregue a página.')));
});
