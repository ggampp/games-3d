// Prova o APK de testes num aparelho ou emulador ligado: abre, joga com toques do sistema, Voltar, sair da frente, girar e reabrir.
// node scripts/app/prova-android.mjs android/saida/linha-da-serra-X-debug.apk [pasta das fotos]
import { execFileSync } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';
import { chromium } from 'playwright-core';

const PAC = 'com.linhadaserra.jogo';
const fotos = process.argv[3] ?? 'artifacts/app';
mkdirSync(fotos, { recursive: true });
const adb = (...a) => execFileSync('adb', a, { encoding: 'utf8', maxBuffer: 1 << 26 });
const T = (ms) => new Promise((r) => setTimeout(r, ms));
const foto = (n) => writeFileSync(`${fotos}/android-${n}.png`, execFileSync('adb', ['exec-out', 'screencap', '-p'], { maxBuffer: 1 << 26 }));
let ruim = 0;
const ok = (n, v, q = '') => {
  if (!v) ruim += 1;
  console.log(v ? 'ok  ' : 'RUIM', n, q);
};
const vivo = () => {
  try {
    return adb('shell', 'pidof', PAC).trim();
  } catch {
    return '';
  }
};
/** Liga na página de dentro do aplicativo. */
async function liga() {
  for (let i = 0; i < 40; i += 1) {
    try {
      adb('forward', 'tcp:9333', `localabstract:webview_devtools_remote_${vivo()}`);
      const b = await chromium.connectOverCDP('http://127.0.0.1:9333');
      const p = b.contexts()[0]?.pages()[0];
      if (p) return p;
    } catch {
      // O navegador interno ainda está abrindo.
    }
    await T(500);
  }
  throw new Error('o aplicativo não abriu');
}

adb('install', '-r', process.argv[2]);
adb('shell', 'settings', 'put', 'system', 'accelerometer_rotation', '0');
adb('shell', 'settings', 'put', 'system', 'user_rotation', '1');
try {
  adb('shell', 'cmd', 'media_session', 'volume', '--stream', '3', '--set', '0');
} catch {
  // Aparelho sem este comando: segue com o volume dele.
}
adb('shell', 'am', 'start', '-W', '-n', `${PAC}/.Jogo`);
let p = await liga();
await p.waitForSelector('.menu-btn', { timeout: 60000 });
const J = (f, a) => p.evaluate(f, a);
ok('sabe que é o aplicativo', (await J(() => document.documentElement.dataset.onde)) === 'android');
ok('deitado, tela inteira', await J(() => innerWidth > innerHeight), await J(() => `${innerWidth}x${innerHeight} dpr ${devicePixelRatio}`));
await T(1500);
foto('menu');
/** Toque do sistema no meio de um botão. */
const toca = async (sel) => {
  const r = await p.locator(sel).first().boundingBox();
  const d = await J(() => devicePixelRatio);
  adb('shell', 'input', 'tap', String(Math.round((r.x + r.width / 2) * d)), String(Math.round((r.y + r.height / 2) * d)));
};
await toca('[data-act=new]');
await p.waitForSelector('[data-act=start]');
await toca('[data-act=start]');
const t0 = Date.now();
await p.waitForFunction(() => window.__SERRA__.screen === 'jogo', null, { timeout: 150000 });
ok('mundo abriu', true, `${((Date.now() - t0) / 1000).toFixed(0)} s neste aparelho`);
await p.waitForSelector('#modal.fala', { timeout: 30000 });
await T(1500);
foto('fala');
ok('voz e música tocam', await J(() => __SERRA__.sound.started && __SERRA__.sound.music.currentTime > 0 && __SERRA__.sound.talk.currentTime > 0), await J(() => `${__SERRA__.sound.music.currentTime.toFixed(1)} s e ${__SERRA__.sound.talk.currentTime.toFixed(1)} s, ${__SERRA__.sound.buf.size} sons`));
ok('modelos todos', await J(() => ![...__SERRA__.stage.loaded.vehicles.values()].some((v) => v.near.missing)));
await toca('#modal .btn.main');
await T(1200);
foto('jogo');
await toca('#tabs [data-v=construir]');
await T(900);
ok('painel abre no toque', await J(() => __SERRA__.panel === 'construir'));
foto('construir');
const volta = () => adb('shell', 'input', 'keyevent', '4');
volta();
await T(700);
ok('Voltar fecha o painel', await J(() => __SERRA__.panel === null));
volta();
await T(700);
ok('Voltar abre a pausa', await J(() => __SERRA__.ui.modal));
volta();
await T(500);
// Bairro novo com o dedo: tipo, prévia no primeiro toque e Construir.
await toca('#tabs [data-v=construir]');
await T(700);
await p.locator('#panel [data-act=work][data-v=casas]').scrollIntoViewIfNeeded();
await toca('#panel [data-act=work][data-v=casas]');
await T(500);
await J(() => {
  const g = __SERRA__, W = g.sim.world.cities[0];
  for (let a = 0; a < 6.28; a += 0.15) {
    const q = g.sim.planBlock(W.x + Math.sin(a) * W.radius * 1.1, W.z + Math.cos(a) * W.radius * 1.1, 'casas');
    if (q.ok && q.fresh) return g.cam.go(q.x, q.z, 420, 0.9, true);
  }
});
await T(1500);
const [cx, cy] = await J(() => [(innerWidth / 2) * devicePixelRatio, innerHeight * 0.42 * devicePixelRatio]);
adb('shell', 'input', 'tap', String(Math.round(cx)), String(Math.round(cy)));
await T(900);
ok('toque mostra a prévia do bairro', await J(() => !!__SERRA__.blockPlan?.ok && !__SERRA__.sim.works.length));
foto('bairro');
await toca('#bar [data-act=confirm]');
await T(900);
ok('bairro construído', await J(() => __SERRA__.sim.works.length === 1));
await J(() => { __SERRA__.setPanel(null); });
await T(400);
adb('shell', 'settings', 'put', 'system', 'user_rotation', '0');
await T(2500);
ok('gira para em pé', await J(() => innerHeight > innerWidth));
foto('pe');
adb('shell', 'settings', 'put', 'system', 'user_rotation', '1');
await T(2000);
adb('shell', 'input', 'keyevent', '3');
await T(1500);
ok('fora da frente, silêncio', await J(() => __SERRA__.sound.music.paused && __SERRA__.sound.ctx.state === 'suspended'));
adb('shell', 'am', 'start', '-n', `${PAC}/.Jogo`);
await T(2500);
ok('volta ao mesmo jogo', await J(() => __SERRA__.screen === 'jogo' && !__SERRA__.sound.music.paused));
const id = await J(() => __SERRA__.card.id);
await J(() => __SERRA__.save(true));
adb('shell', 'am', 'force-stop', PAC);
await T(800);
adb('shell', 'am', 'start', '-W', '-n', `${PAC}/.Jogo`);
p = await liga();
await p.waitForSelector('.menu-btn', { timeout: 60000 });
ok('o jogo salvo continua lá', (await p.evaluate(async () => (await __SERRA__.saves.list())[0]?.id)) === id);
await T(800);
foto('continuar');
volta();
await T(1500);
ok('Voltar no menu sai', !(adb('shell', 'dumpsys', 'activity', 'activities').match(/topResumedActivity=.*/)?.[0] ?? '').includes(PAC));
console.log(ruim ? `${ruim} falhas` : 'tudo certo');
process.exit(ruim ? 1 : 0);
