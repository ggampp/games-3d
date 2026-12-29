import '@fontsource/barlow-condensed/600.css';
import '@fontsource/barlow-condensed/800.css';
import '@fontsource/barlow-condensed/800-italic.css';
import './ui/estilo.css';
import { Cidade } from './city/cidade.ts';
import { iniciaFisica } from './crash/destrocos.ts';
import { Jogo } from './jogo.ts';
import { carrega } from './save/save.ts';
import { el } from './ui/tela.ts';

const ui = document.getElementById('ui')!, canvas = document.getElementById('jogo') as HTMLCanvasElement;
const tela = el('div', 'pagina carregando', el('div', '', el('h1', 'titulo', 'Até o', el('span', '', 'Limite')), 'Abrindo a ponte…'));
ui.append(tela);

async function abre() {
  await Promise.all([iniciaFisica(), document.fonts.load('800 20px "Barlow Condensed"')]);
  await new Promise((r) => setTimeout(r, 30));
  const jogo = new Jogo(canvas, ui, new Cidade(), carrega());
  (window as unknown as { __JOGO__: Jogo }).__JOGO__ = jogo;
  await jogo.inicia();
  tela.remove();
}
abre().catch((e: unknown) => {
  console.error(e);
  tela.replaceChildren(el('div', '', el('h1', 'titulo', 'Não abriu'), el('p', '', 'O jogo precisa de um navegador com WebGL 2 ligado. Atualize o navegador ou ligue a aceleração de vídeo e recarregue a página.')));
});
