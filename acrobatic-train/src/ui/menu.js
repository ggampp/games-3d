import { previewImages } from './hud.js';
export function setupMenu(hud, shop, catalog, cycle) {
  const el = id => document.getElementById(id);
  const manual = el('manual');
  function showManual(open) {
    manual.hidden = !open;
    hud.dialogs.sync();
    if (!open) el('manual-btn').focus();
  }
  el('manual-btn').onclick = () => showManual(true);
  el('manual-close').onclick = () => showManual(false);
  manual.onkeydown = event => {
    if (event.key === 'Escape') {
      event.stopPropagation();
      showManual(false);
    }
  };
  el('prev-train').onclick = () => cycle(-1);
  el('next-train').onclick = () => cycle(1);
  function refresh() {
    const train = catalog[shop.selected];
    el('menu-preview').src = previewImages[train.id];
    el('menu-train').textContent = train.name;
    el('menu-speed').textContent = 'LOCOMOTIVA  /  ' + train.specs.speed;
    el('menu-speed').style.setProperty('--paint', train.accentColor);
    el('menu-best').textContent = shop.best.toLocaleString('pt-BR');
    el('menu-bank').textContent = shop.bank.toLocaleString('pt-BR');
  }
  refresh();
  return refresh;
}
