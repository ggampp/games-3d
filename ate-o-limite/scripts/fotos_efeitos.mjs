// Fotografa derrapagem, batida, explosão e água com o tempo parado no instante certo. node scripts/olha.mjs scripts/fotos_efeitos.mjs   (CLIMA=noite)
export default async ({ page }) => {
  await page.waitForTimeout(700); const partes = [];
  await page.evaluate((clima) => { const j = __JOGO__; j.quadro = () => {}; window.cmd = {}; const P = { acel: 0, freio: 0, vira: 0, mao: false, turbo: false, gira: 0, tomba: 0 }; j.ent.comando = () => ({ ...P, ...cmd }); window.anda = (s) => { for (let t = 0; t < s; t += 1 / 60) j.passo(1 / 60); };
    window.poe = (rua, s, lado, v, y = 0) => { const w = j.w; j.livre(); if (clima) j.pal.muda(clima); w.traf.limpa(); w.traf.maximo = 0; const a = w.cid.vias.filter((q) => q.nome === rua).sort((x, y) => y.len - x.len)[0], p = w.cid.ponto(a, s, lado); w.jogador.v.coloca(p.x, p.y, p.z, Math.atan2(p.dx, p.dz) + y, v); j.pal.corta(); w.jogador.protegido = 0; window.a = a; window.w = w; cmd = {}; anda(0.05); }; }, process.env.CLIMA ?? '');
  await page.waitForTimeout(100);
  const V = 'Alameda São Boaventura', faz = async (f, ...x) => { await page.evaluate(f, x); await page.waitForTimeout(60); await page.evaluate(() => __JOGO__.pal.desenha(0, __JOGO__.t, 0)); partes.push((await page.screenshot({ type: 'jpeg', quality: 88 })).toString('base64')); };
  await faz(([V]) => { poe(V, 30, -6, 45); cmd = { acel: 1, vira: 1, mao: true }; anda(0.25); cmd = { acel: 1, vira: 0.4 }; anda(0.35); }, V);
  await faz(() => anda(0.4));
  await faz(([V]) => { poe(V, 20, -2, 58); for (let i = 0; i < 5; i++) w.traf.poe(a, a.len - 70 - i * 14, false, 0); cmd = { acel: 1 }; for (let i = 0; i < 200 && !w.jogador.batido; i++) anda(0.01); anda(0.12); }, V);
  await faz(() => anda(0.7));
  await faz(([V]) => { poe(V, 30, 5, 0); const q = w.cid.ponto(a, 58, 0); __JOGO__.pal.fx.explosao([q.x, q.y + 1, q.z], 24); anda(0.1); }, V);
  await faz(() => anda(0.35)); await faz(() => anda(0.8));
  await faz(() => { poe('Avenida Jornalista Alberto Francisco Torres', 60, 5, 0); const q = w.cid.ponto(a, 82, -3); __JOGO__.pal.fx.agua([q.x, q.y, q.z]); for (const t of __JOGO__.pal.fx.fumo.l) { t.y += q.y; t.chao = q.y; } anda(0.45); });
  const p = await page.context().browser().newPage(); await p.setViewportSize({ width: 1600, height: Math.ceil(partes.length / 2) * 450 }); await p.setContent(`<body style="margin:0;display:grid;grid-template-columns:repeat(2,800px)">${partes.map((s) => `<img width=800 src="data:image/jpeg;base64,${s}">`).join('')}</body>`); await p.waitForTimeout(300); await p.screenshot({ path: `artifacts/${process.env.NOME ?? 'efeitos'}.jpg`, type: 'jpeg', quality: 88 }); await p.close();
};
