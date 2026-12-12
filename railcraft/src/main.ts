import { Game } from './game/game';

const game = new Game();
// Gancho de depuração e de testes automatizados no navegador.
(window as unknown as { __LINHA__: Game }).__LINHA__ = game;

game.boot().then(
  () => {
    game.ui.map.onTrackClick = (pos) => game.addStopAt(pos);
    game.ui.map.onSwitchClick = (id) => game.sim.command({ type: 'switch', node: id });
    game.ui.map.onStationClick = (id) => game.stationClicked(id);
    game.ui.map.onStopClick = (id) => {
      const stop = game.project.stops.find((s) => s.id === id);
      if (stop?.kind === 'parada') {
        game.project.stops = game.project.stops.filter((s) => s.id !== id);
        game.sim.setStops(game.project.stops);
        game.railChanged();
        game.ui.toast(`${stop.name} removida.`, 'ok');
      }
    };
  },
  (error: unknown) => {
    console.error(error);
    const text = document.getElementById('loading-text');
    if (text) text.textContent = 'Não foi possível montar a maquete. Recarregue a página; se persistir, o navegador pode não ter WebGL 2.';
  },
);
