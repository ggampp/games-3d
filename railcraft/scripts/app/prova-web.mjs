// Prova a versão final no navegador como celular (deitado e em pé), com toques de verdade, e depois sem internet.
// node scripts/app/prova-web.mjs deitado|pequeno|pe 1|2, ou semrede     (precisa de `npm run build` antes; abre o próprio servidor, mudo)
import { preview } from 'vite';
import { chromium } from 'playwright-core';
import { mkdirSync } from 'node:fs';

const so = process.argv[2];
const parte = Number(process.argv[3] ?? 1);
const porta = 5890 + ['deitado', 'pequeno', 'pe', 'semrede'].indexOf(so) * 2 + parte;
mkdirSync('artifacts/app', { recursive: true });
const s = await preview({ preview: { port: porta, strictPort: true, host: '127.0.0.1' }, logLevel: 'error' });
const b = await chromium.launch({ channel: 'chrome', headless: true, args: ['--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio'] });
let ruim = 0;
const ok = (n, v, q = '') => {
  if (!v) ruim += 1;
  console.log(v ? 'ok  ' : 'RUIM', n, q);
};

/** `parte` 1: menus, painéis e obra. 2: trem, condução, voltar, som e queda da placa de vídeo. */
async function celular(nome, width, height, parte) {
  const x = await b.newContext({ viewport: { width, height }, deviceScaleFactor: 2.6, isMobile: true, hasTouch: true, locale: 'pt-BR' });
  const p = await x.newPage();
  const c = await x.newCDPSession(p);
  const erros = [];
  p.on('pageerror', (e) => erros.push(e.message));
  p.on('console', (m) => m.type() === 'error' && erros.push(m.text()));
  const J = (f, a) => p.evaluate(f, a);
  const foto = (n) => p.screenshot({ path: `artifacts/app/${nome}-${n}.png` });
  const espera = (ms) => p.waitForTimeout(ms);
  const dedo = (type, l) => c.send('Input.dispatchTouchEvent', { type, touchPoints: l.map((q, id) => ({ x: q[0], y: q[1], id })) });
  /** Elementos visíveis que passam da tela ou ficam por baixo de outro. */
  const cabe = (sel) => J((q) => [...document.querySelectorAll(q)].filter((e) => e.offsetParent !== null).filter((e) => {
    const r = e.getBoundingClientRect();
    if (r.left < -2 || r.top < -2 || r.right > innerWidth + 2 || r.bottom > innerHeight + 2) return true;
    const t = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
    return !(t && (e.contains(t) || t.contains(e)));
  }).map((e) => (e.getAttribute('data-act') ?? e.id) + ':' + (e.dataset.v ?? '') + e.textContent.trim().slice(0, 18)), sel);

  await p.goto(`http://127.0.0.1:${porta}/`);
  await p.waitForSelector('.menu-btn');
  await espera(700);
  await foto('menu');
  ok('menu cabe', !(await cabe('.menu-btn')).length, (await cabe('.menu-btn')).join(' | '));
  await p.tap('[data-act=new]');
  await espera(300);
  if (parte === 1) await foto('novo');
  await p.tap('[data-act=start]');
  await p.waitForFunction(() => window.__SERRA__.screen === 'jogo', null, { timeout: 60000 });
  await p.waitForSelector('#modal.fala', { timeout: 20000 });
  await espera(600);
  if (parte === 1) await foto('fala');
  ok('conversa cabe', !(await cabe('#modal .btn')).length);
  await p.tap('#modal .btn.main');
  await espera(500);
  if (parte === 1) await foto('jogo');
  const fora = await cabe('#tabs .med, #corner .med, #speed button');
  ok('controles visíveis e livres', !fora.length, fora.join(' | '));
  ok('som começou com o toque', await J(() => __SERRA__.sound.started && __SERRA__.sound.ctx.state === 'running'));
  ok('nitidez pelo total de pontos', await J(() => { const d = __SERRA__.stage.renderer.domElement; return d.width * d.height > 0.25e6; }), await J(() => { const d = __SERRA__.stage.renderer.domElement; return `${d.width}x${d.height} ${__SERRA__.options.quality}`; }));
  if (parte === 1) {
  for (const t of ['linhas', 'trens', 'cidades', 'financas', 'missoes', 'construir']) {
    await p.tap(`#tabs [data-v=${t}]`);
    await espera(350);
    ok(`painel ${t}`, await J((v) => __SERRA__.panel === v, t));
    if (['construir', 'cidades'].includes(t)) {
      await foto(`painel-${t}`);
      const q = await cabe('#tabs .med, #panel .x');
      ok(`abas livres com ${t}`, !q.length, q.join(' | '));
    }
  }
  // Estação com o dedo: o primeiro toque mostra, girar depois de mover a vista não troca o lugar, Construir confirma.
  await p.tap('#panel [data-act=size][data-v="0"]');
  await espera(400);
  const alvo = await J(() => {
    const g = __SERRA__, W = g.sim.world.cities[0];
    for (const k of [1.2, 1.35, 1.5]) for (let a = 0; a < 6.28; a += 0.2) {
      const x = W.x + Math.sin(a) * W.radius * k, z = W.z + Math.cos(a) * W.radius * k;
      if (g.sim.planStation(x, z, g.angle, 0, 1).ok) { g.cam.go(x, z, 420, 0.8, true); return [x, z]; }
    }
  });
  await espera(900);
  await p.touchscreen.tap(width / 2, height * 0.45);
  await espera(400);
  const antes = await J(() => { const q = __SERRA__.stationPlan; return q && [q.x, q.z, q.ok]; });
  ok('toque só mostra a prévia', !!antes && (await J(() => __SERRA__.sim.stations.size)) === 0, JSON.stringify(antes));
  await foto('estacao');
  const q1 = await cabe('#bar .btn');
  ok('botões da obra cabem', !q1.length, q1.join(' | '));
  await dedo('touchStart', [[width / 2, height * 0.3]]);
  for (let i = 1; i <= 8; i += 1) await dedo('touchMove', [[width / 2 + i * 9, height * 0.3 + i * 5]]);
  await dedo('touchEnd', []);
  await espera(400);
  await p.tap('#bar [data-act=turn][data-v="1"]');
  await espera(400);
  const depois = await J(() => { const q = __SERRA__.stationPlan; return q && [q.x, q.z]; });
  ok('girar mantém o lugar', !!depois && Math.hypot(depois[0] - antes[0], depois[1] - antes[1]) < 110, JSON.stringify(depois));
  await p.tap('#bar [data-act=turn][data-v="-1"]');
  await espera(400);
  if (await p.locator('#bar [data-act=confirm]').count()) await p.tap('#bar [data-act=confirm]');
  await espera(500);
  ok('Construir confirma', (await J(() => __SERRA__.sim.stations.size)) === 1, String(alvo));
  // Bairro novo com o dedo: escolhe o tipo, toca ao lado da cidade e confirma.
  // No celular o painel sai da frente durante a obra: Sair larga a ferramenta e ele volta.
  await p.tap('#bar [data-act=cancel]');
  await espera(400);
  ok('Sair traz o painel de volta', await p.locator('#panel [data-act=work][data-v=casas]').isVisible());
  await espera(400);
  await p.locator('#panel [data-act=work][data-v=casas]').tap();
  await espera(400);
  await J(() => {
    const g = __SERRA__, W = g.sim.world.cities[0];
    for (let a = 0; a < 6.28; a += 0.15) {
      const q = g.sim.planBlock(W.x + Math.sin(a) * W.radius * 1.1, W.z + Math.cos(a) * W.radius * 1.1, 'casas');
      if (q.ok && q.fresh) { g.cam.go(q.x, q.z, 420, 0.9, true); return; }
    }
  });
  await espera(900);
  await p.touchscreen.tap(width / 2, height * 0.45);
  await espera(400);
  ok('toque mostra a prévia do bairro', await J(() => !!__SERRA__.blockPlan?.ok && __SERRA__.sim.works.length === 0));
  await foto('bairro');
  const q3 = await cabe('#bar button');
  ok('botões da obra de cidade cabem', !q3.length, q3.join(' | '));
  await p.tap('#bar [data-act=confirm]');
  await espera(500);
  ok('bairro construído', await J(() => __SERRA__.sim.works.length === 1));
  // Pinça e giro com dois dedos.
  await J(() => { __SERRA__.setTool('nenhuma'); __SERRA__.setPanel(null); });
  await espera(400);
  const d0 = await J(() => __SERRA__.cam.dist);
  await dedo('touchStart', [[width / 2 - 30, height / 2], [width / 2 + 30, height / 2]]);
  for (let i = 1; i <= 8; i += 1) await dedo('touchMove', [[width / 2 - 30 - i * 8, height / 2], [width / 2 + 30 + i * 8, height / 2]]);
  await dedo('touchEnd', []);
  await espera(300);
  ok('pinça aproxima', (await J(() => __SERRA__.cam.dist)) < d0 * 0.6);
  }
  if (parte === 2) {
  // Rede pronta, para ver um trem e dirigir.
  await J(async () => {
    const g = __SERRA__, s = g.sim;
    s.free = true;
    const [A, B] = s.world.cities;
    const put = (P, Q) => { const q = Math.atan2(Q.x - P.x, Q.z - P.z); for (const k of [1.18, 1.3, 1.45, 1.6]) for (const t of [0, 0.2, -0.2, 0.4, -0.4]) { const p = s.planStation(P.x + Math.sin(q + t) * P.radius * k, P.z + Math.cos(q + t) * P.radius * k, q, 1); if (p.ok) return s.buildStation(p); } };
    const a = put(A, B), z = put(B, A);
    const near = (u, v) => { const e = s.rails.edges.get(u.edge), [p, q] = [s.rails.nodes.get(e.a), s.rails.nodes.get(e.b)]; return Math.hypot(p.x - v.x, p.z - v.z) < Math.hypot(q.x - v.x, q.z - v.z) ? p : q; };
    const n = near(a, z), m = near(z, a);
    for (const k of [1, 2, 3, 4, 5]) {
      const had = new Set(s.rails.edges.keys());
      let f = { x: n.x, z: n.z, node: n.id }, good = true;
      for (let i = 1; i <= k && good; i += 1) { const t = i / k, p = s.planTrack(f, i === k ? { x: m.x, z: m.z, node: m.id } : { x: n.x + (m.x - n.x) * t, z: n.z + (m.z - n.z) * t }, false); if (!p.ok) good = false; else { const e = s.rails.nodes.get(s.buildTrack(p).b); f = { x: e.x, z: e.z, node: e.id }; } }
      if (good) break;
      for (const i of [...s.rails.edges.keys()]) if (!had.has(i)) s.rails.removeEdge(i);
    }
    const l = s.addLine([a.id, z.id]);
    window.T = s.buyTrain('cafeeira', 3, l.id);
    for (let i = 0; i < 200; i += 1) s.step();
  });
  await espera(1200);
  if (await p.locator('#modal .btn.main').count()) await p.tap('#modal .btn.main');
  await p.tap('#tabs [data-v=trens]');
  await espera(400);
  await foto('painel-trens');
  await p.tap('#panel [data-act=train]');
  await espera(400);
  await p.tap('#panel [data-act=drive]');
  await espera(1200);
  await foto('dirigir');
  const q2 = await cabe('#bar .med, #corner .med');
  ok('mesa de condução cabe', !q2.length, q2.join(' | '));
  await J(() => { T.state = 'andando'; });
  const L = await p.locator('.slot input').boundingBox();
  await dedo('touchStart', [[L.x + L.width / 2, L.y + L.height * 0.7]]);
  for (let i = 1; i <= 6; i += 1) await dedo('touchMove', [[L.x + L.width * (0.5 + i * 0.07), L.y + L.height * 0.7]]);
  await dedo('touchEnd', []);
  await espera(300);
  ok('alavanca responde ao dedo', (await J(() => T.lever)) > 0.5, String(await J(() => T.lever)));
  await p.tap('#bar [data-act=camera]');
  await espera(900);
  await foto('cabine');
  ok('câmera troca', (await J(() => __SERRA__.cam.mode)) !== 'seguir');
  // Voltar do celular fecha um passo de cada vez.
  ok('voltar sai da condução', await J(() => __VOLTA__() && !__SERRA__.driven));
  await J(() => { __SERRA__.setPanel(null); __SERRA__.cam.setMode('livre'); });
  await p.goBack().catch(() => {});
  await espera(500);
  ok('gesto de voltar abre a pausa', await J(() => __SERRA__.screen === 'jogo' && __SERRA__.ui.modal));
  await foto('pausa');
  await p.tap('#modal [data-act=options]');
  await espera(300);
  await foto('opcoes');
  await J(() => __VOLTA__());
  await p.tap('#corner [data-act=map]');
  await espera(700);
  await foto('mapa');
  await J(() => __VOLTA__());
  // Fora da frente, silêncio.
  await J(() => { __SERRA__.sound.sleep(true); });
  await espera(300);
  ok('fora da frente, silêncio', await J(() => __SERRA__.sound.ctx.state === 'suspended' && __SERRA__.sound.music.paused));
  await J(() => { __SERRA__.sound.sleep(false); });
  await espera(300);
  ok('volta o som', await J(() => __SERRA__.sound.ctx.state === 'running' && !__SERRA__.sound.music.paused));
  // O aparelho tira a placa de vídeo do jogo: tem de voltar sozinho à mesma partida.
  const dia = await J(() => __SERRA__.card.id);
  await J(() => { const e = __SERRA__.stage.renderer.getContext().getExtension('WEBGL_lose_context'); e.loseContext(); setTimeout(() => e.restoreContext(), 700); });
  await espera(2500);
  await p.waitForFunction(() => window.__SERRA__?.screen === 'jogo', null, { timeout: 60000 });
  ok('perdeu a placa de vídeo e voltou à partida', (await J(() => __SERRA__.card.id)) === dia && (await J(() => __SERRA__.sim.trains.size)) === 1);
  }
  const serios = erros.filter((e) => !/context|CONTEXT/.test(e));
  ok('sem erros', !serios.length, serios.slice(0, 3).join('\n'));
  await x.close();
}

const TELAS = { deitado: [844, 390], pequeno: [667, 360], pe: [390, 844] };
if (TELAS[so]) await celular(so, ...TELAS[so], parte);
if (so === 'semrede') {
  const x = await b.newContext({ viewport: { width: 1280, height: 720 } });
  const p = await x.newPage();
  await p.goto(`http://127.0.0.1:${porta}/`);
  await p.waitForSelector('.menu-btn');
  p.on('console', (m) => m.type() === 'error' && console.log('  >', m.text().slice(0, 160), m.location().url));
  await p.waitForFunction(() => navigator.serviceWorker.controller, null, { timeout: 40000 });
  await p.evaluate(() => navigator.serviceWorker.controller.postMessage('guarda-tudo'));
  const total = await p.evaluate(async () => (await (await fetch('./sw.js')).text()).match(/"[^"]+":"[0-9a-f]{12}"/g).length);
  const guardados = () => p.evaluate(async () => (await (await caches.open('linha-da-serra')).keys()).length);
  for (let i = 0; i < 80 && (await guardados()) < total; i += 1) await p.waitForTimeout(250);
  ok('guardou todos os arquivos', (await guardados()) === total, `${await guardados()} de ${total}`);
  await s.httpServer.close();
  s.httpServer.closeAllConnections?.();
  await x.setOffline(true);
  await p.reload();
  await p.waitForSelector('.menu-btn', { timeout: 15000 });
  await p.click('[data-act=new]');
  await p.click('[data-act=start]');
  await p.waitForFunction(() => window.__SERRA__.screen === 'jogo', null, { timeout: 60000 });
  await p.waitForTimeout(2500);
  ok('joga sem internet', true);
  const falta = await p.evaluate(() => [...__SERRA__.stage.loaded.vehicles].filter(([, v]) => v.near.missing).map(([k]) => k));
  ok('modelos carregaram', !falta.length, falta.join(' '));
  ok('música e sons sem internet', await p.evaluate(() => __SERRA__.sound.music.currentTime > 0.3 && __SERRA__.sound.buf.size > 20), await p.evaluate(() => `${__SERRA__.sound.music.currentTime.toFixed(1)} s, ${__SERRA__.sound.buf.size} sons`));
  await p.screenshot({ path: 'artifacts/app/semrede.png' });
  await x.close();
}
console.log(ruim ? `${ruim} falhas` : 'tudo certo');
await b.close();
process.exit(ruim ? 1 : 0);
