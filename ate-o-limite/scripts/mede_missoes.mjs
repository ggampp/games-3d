// Mede o quadro inteiro (simulação + desenho, esperando a placa terminar) com o robô dirigindo. Precisa do npm run dev. node scripts/olha.mjs scripts/mede_missoes.mjs
export default async ({ page }) => {
  await page.waitForFunction(() => __JOGO__.estado, null, { timeout: 10000 });
  await page.evaluate(async () => { window.Robo = (await import('/src/sim/robo.ts')).Robo; window.M = (await import('/src/missions/dados.ts')).MISSOES; const P = __JOGO__.pal, g = P.r.getContext(), px = new Uint8Array(4), D = P.desenha; P.define('alta'); P.desenha = function (...a) { D.apply(this, a); g.readPixels(0, 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px); }; });
  for (const n of (process.env.SO ?? 'Hora do Almoço,Orla Voadora,De Ponta a Ponta,Boca do Túnel').split(',')) console.log(n.padEnd(16), await page.evaluate(async (n) => {
    const j = __JOGO__; j.comeca(M.find((m) => m.nome === n), true); j.contagem = 0; const r = new Robo(j.w, j.partida); j.ent.comando = () => r.comando(1 / 60);
    const ts = []; let a = 0, ch = 0, tr = 0; const fim = performance.now() + 11000;
    while (performance.now() < fim) { const t = await new Promise((ok) => requestAnimationFrame(ok)); if (performance.now() > fim - 9000) { ts.push(t - a); ch = Math.max(ch, j.pal.r.info.render.calls); tr = Math.max(tr, j.pal.r.info.render.triangles); } a = t; }
    ts.sort((x, y) => x - y); const q = (k) => ts[Math.floor(ts.length * k)].toFixed(1); return `${q(0.5)} ms típico, 5% piores ${q(0.95)} ms, ${ch} chamadas, ${(tr / 1000) | 0} mil triângulos, ${(j.w.jogador.v.v * 3.6) | 0} km/h, ${ts.length} quadros, ${j.estado}`;
  }, n));
};
