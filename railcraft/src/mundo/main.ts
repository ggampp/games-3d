import '@fontsource/bevan/latin-400.css';
import '@fontsource/alegreya-sans/latin-500.css';
import '@fontsource/alegreya-sans/latin-700.css';
import '@fontsource/alegreya-sans/latin-800.css';
import './ui/estilo.css';
import { onde, preparaWeb } from './aparelho';
import { WorldGame } from './jogo';

document.documentElement.dataset.onde = onde;

const canvas = document.getElementById('stage') as HTMLCanvasElement;
try {
  const game = new WorldGame(canvas);
  // Gancho de depuração e dos testes no navegador.
  (window as unknown as { __SERRA__: WorldGame }).__SERRA__ = game;
  void game.boot();
  preparaWeb();
} catch (e) {
  console.error(e);
  document.getElementById('ui')!.innerHTML = '<p style="position:fixed;inset:0;display:grid;place-items:center;color:#f4ead0;font:18px sans-serif;padding:24px;text-align:center">O navegador não abriu o 3D. Ative a aceleração de vídeo ou tente outro navegador.</p>';
}
