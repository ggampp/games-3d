// Prova do caminho marcado: clica no mapa com o mouse, confere mapa, minimapa, placa e setas, e dirige seguindo as setas até chegar.
// node scripts/olha.mjs scripts/prova-guia.mjs
export default async ({ page, foto }) => {
  let ruim = 0; const ok = (n, v, x = '') => { if (!v) ruim++; console.log(v ? 'ok  ' : 'RUIM', n, x); }, J = (f, a) => page.evaluate(f, a), T = (ms) => page.waitForTimeout(ms), ate = (f, ms = 15000) => page.waitForFunction(f, null, { timeout: ms }).then(() => true, () => false);
  /** Clica no ponto (x, z) do mundo, em cima do mapa grande. */
  const clica = async (x, z) => { const p = await J(([x, z]) => { const c = document.querySelector('.mapao canvas'), r = c.getBoundingClientRect(), [vx, vz, vk] = c.dataset.vista.split(',').map(Number), k = Math.min(c.clientWidth / c.width, c.clientHeight / c.height) * vk; return [r.left + r.width / 2 + (x - vx) * k, r.top + r.height / 2 + (z - vz) * k]; }, [x, z]); await page.mouse.click(...p); await T(120); };
  const meio = (nome) => J((n) => { const c = __JOGO__.w.cid, v = c.vias.filter((q) => q.nome === n).sort((a, b) => b.len - a.len)[0], p = c.ponto(v, v.len * 0.5); return [p.x, p.z]; }, nome);
  await ate(() => __JOGO__.estado === 'menu' && !document.querySelector('.carregando'), 30000);
  await T(900); await ate(() => !document.querySelector('.carregando')); ok('menu sem outro mapa', (await page.locator('button:has-text("baía"), button:has-text("Niterói real")').count()) === 0); ok('festa no menu', await page.locator('button:has-text("Festa")').isVisible()); await foto('g-menu');
  // Do menu
  await page.click('button:has-text("Mapa e missões")'); await T(200); ok('mapa ensina a clicar', (await page.locator('.mapao .destino').innerText()).includes('Clique em qualquer rua'));
  await clica(-3400, 5200); ok('clique no mar avisa', (await page.locator('.mapao .destino').innerText()).includes('Não há rua'));
  const vk = () => J(() => document.querySelector('.mapao canvas').dataset.vista.split(',').map(Number)); const v0 = await vk(); await page.mouse.move(700, 400); await page.mouse.wheel(0, -600); await T(80); const v1 = await vk(); ok('a roda aproxima', v1[2] > v0[2] * 1.5); await page.mouse.down(); await page.mouse.move(820, 460, { steps: 4 }); await page.mouse.up(); await T(80); const v2 = await vk(); ok('arrastar move sem marcar', Math.abs(v2[0] - v1[0]) > 50 && !(await page.locator('.mapao .destino b').count())); await page.click('.vistas button:has-text("Centro")'); await T(100); await foto('g-mapa-rio'); await page.click('.vistas button:has-text("Niterói")'); await T(100);
  await clica(...(await meio('Alameda São Boaventura'))); const t = await page.locator('.mapao .destino').innerText(); ok('clique marca a rua', /Alameda São Boaventura/.test(t) && /km|m pelo/.test(t), t.replace(/\n/g, ' | ')); await foto('g-mapa-menu');
  await page.click('.mapao .destino button:has-text("Dirigir até lá")'); await ate(() => __JOGO__.estado === 'livre' && !document.querySelector('.carregando')); await T(500);
  ok('placa com a próxima virada', await page.locator('.guia:not(.some)').isVisible(), (await page.locator('.guia').innerText()).replace(/\n/g, ' | ')); ok('setas na pista', await J(() => __JOGO__.pal.setas.visible && __JOGO__.pal.setas.count > 6)); await foto('g-dirige');
  // Dirige olhando só para as setas
  const segue = (seg) => J(async (seg) => {
    const j = __JOGO__, w = j.w, G = j.guia, P = { acel: 0, freio: 0, vira: 0, mao: false, turbo: false, gira: 0, tomba: 0 }; w.traf.limpa(); w.traf.maximo = 0; w.jogador.protegido = 1e9; let volta = 0; const viu = new Set();
    j.ent.comando = () => {
      if (!G.rota || w.jogador.batido) return P; const v = w.jogador.v, a = G.em(G.s + 9 + v.v * 0.42), e = Math.atan2(a.x - v.x, a.z - v.z) - v.rumo, d = Math.atan2(Math.sin(e), Math.cos(e)), n = G.prox, dist = n ? n.s - G.s : G.falta, lim = Math.min(46, 11 + dist * 0.32) * (Math.abs(d) > 0.5 ? 0.5 : 1);
      viu.add(document.querySelector('.guia b').textContent.replace(/\d.*/, '')); if (G.volta) volta++;
      return { ...P, vira: Math.max(-1, Math.min(1, -d * 3)), acel: v.v < lim ? 1 : 0, freio: v.v > lim + 6 ? 1 : 0 };
    };
    const t0 = performance.now(), d0 = G.falta, q0 = G.refeitas; let min = 1e9; while (G.destino && performance.now() - t0 < seg * 1000) { min = Math.min(min, G.falta || 1e9); await new Promise((r) => setTimeout(r, 60)); }
    delete j.ent.comando; return { chegou: !G.destino, km: +(d0 / 1000).toFixed(2), seg: Math.round((performance.now() - t0) / 1000), min: Math.round(min), refeitas: G.refeitas - q0, volta, viu: [...viu], onde: [w.jogador.v.x | 0, w.jogador.v.z | 0] };
  }, seg);
  // Um destino mais perto, marcado com o jogo andando
  await page.keyboard.press('m'); await T(200); ok('M abre o mapa com o destino marcado', (await page.locator('.mapao .destino').innerText()).includes('Alameda'));
  await clica(...(await J(() => { const n = __JOGO__.w.cid.nos.centro; return [n.x, n.z]; }))); ok('clicar numa missão marca e escolhe', await page.locator('.mapao button:has-text("Jogar “Hora do Almoço”")').isVisible() && await page.locator('.mapao .destino b').isVisible()); await foto('g-mapa');
  await page.click('.mapao .destino button:has-text("Dirigir até lá")'); const f1 = segue(75); await T(13500); await foto('g-virada'); await T(9000); await foto('g-virada2'); await T(9000); await foto('g-virada3'); const r = await f1; ok('seguindo as setas, chega', r.chegou, JSON.stringify(r)); await T(150); await foto('g-chegou'); ok('placa e setas somem', await J(() => document.querySelector('.guia').classList.contains('some') && !__JOGO__.pal.setas.visible));
  // Apagar e batida
  await J(() => { __JOGO__.marca('barcas'); }); await T(200); await page.keyboard.press('g'); await T(150); ok('G apaga o caminho', await J(() => !__JOGO__.guia.destino && document.querySelector('.guia').classList.contains('some')));
  await J(() => __JOGO__.menu()); await page.click('button:has-text("Mapa e missões")'); await page.click('.item:has-text("Boas-Vindas")'); await page.click('button:has-text("Jogar “Boas-Vindas”")'); await T(600); await page.keyboard.press('Enter'); await page.waitForFunction(() => __JOGO__.contagem <= 0 && __JOGO__.guia.rota, null, { timeout: 20000 }).catch(() => {}); await T(300); ok('na missão, sem placa nem setas', await J(() => __JOGO__.estado === 'missao' && document.querySelector('.guia').classList.contains('some') && !__JOGO__.pal.setas.visible && __JOGO__.guia.rota.p.length > 5)); await foto('g-missao');
  await page.keyboard.press('Escape'); await T(150); await page.locator('.resultado button', { hasText: /^Mapa$/ }).click(); await T(150); ok('mapa durante a missão explica', (await page.locator('.mapao .destino').innerText()).includes('Durante a missão')); const antes = await J(() => __JOGO__.guia.destino.x); await clica(...(await meio('Alameda São Boaventura'))); ok('e não troca o caminho dela', (await J(() => __JOGO__.guia.destino.x)) === antes);
  console.log(ruim ? `${ruim} falhas` : 'tudo certo');
};
