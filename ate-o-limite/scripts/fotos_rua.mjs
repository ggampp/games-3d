// Fotos de perto do que há na calçada: árvores, pontos de ônibus, bancas, orelhões, barracas. node scripts/olha.mjs scripts/fotos_rua.mjs   (SO=ponto,banca N=2 CLIMA=dia NOME=x)
export default async ({ page }) => {
  await page.evaluate((c) => { const j = __JOGO__; j.livre(); j.pal.define('alta'); j.hud.mostra(false); j.quadro = () => {}; j.w.traf.maximo = 0; j.w.traf.limpa(); j.pal.muda(c); }, process.env.CLIMA ?? 'dia'); const partes = [], N = Number(process.env.N ?? 1);
  for (const t of (process.env.SO ?? 'ponto,banca,orelhao,barraca,sombreiro,arvore,ipe,palmeira').split(',')) for (let k = 0; k < N; k++) {
    const ok = await page.evaluate(([t, k, N]) => {
      const j = __JOGO__, c = j.w.cid, l = c.objetos.filter((o) => o.tipo === t), o = l[Math.floor(((k + 0.5) * l.length) / N)]; if (!o) return false;
      const s = Math.sin(o.yaw), e = Math.cos(o.yaw), alto = t === 'orelhao' ? 1 : 1.6, d = o.alt > 4 ? 15 : t === 'orelhao' ? 4 : 8; // de frente para +x, um pouco de lado
      window.q = [o.x, o.z]; j.pal.fixa([o.x + e * d + s * d * 0.6, o.y + alto + 1, o.z - s * d + e * d * 0.6], [o.x, o.y + alto + (o.alt > 4 ? 2 : 0), o.z], 55); return true;
    }, [t, k, N]); if (!ok) continue;
    for (let i = 0; i < 160; i++) { if (await page.evaluate(() => { const j = __JOGO__, c = j.pal.cidade; c.atualiza(j.pal.cam.position.clone().set(q[0], 5, q[1]), 1, true); return c.pronto(q[0], q[1], 420) && !c.pedidos.size; })) break; await page.waitForTimeout(25); }
    await page.evaluate(() => { document.querySelector('.carregando')?.remove(); __JOGO__.pal.desenha(0.016, 1, 0); }); partes.push([t, (await page.screenshot({ type: 'jpeg', quality: 80 })).toString('base64')]);
  }
  const C = 3; await page.setViewportSize({ width: 1920, height: Math.ceil(partes.length / C) * 380 }); await page.setContent(`<body style="margin:0;display:grid;grid-template-columns:repeat(${C},1fr);gap:3px;background:#000;color:#ff0;font:14px sans-serif">` + partes.map(([n, b]) => `<div>${n}<img style="width:100%;display:block" src="data:image/jpeg;base64,${b}"></div>`).join('')); await page.waitForTimeout(300); await page.screenshot({ path: `artifacts/${process.env.NOME ?? 'rua'}.jpg`, type: 'jpeg', quality: 84 });
};
