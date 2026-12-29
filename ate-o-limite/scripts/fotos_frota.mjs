// Fotografa a frota na garagem e junta tudo numa folha. L=960 A=540 node scripts/olha.mjs scripts/fotos_frota.mjs   (ANG=graus, SO=ids)
export default async ({ page }) => {
  const ids = (process.env.SO ?? 'fubica,relampago,garoa,cometa,marreta,jamanta,touro,britadeira,pipa,moleque,capoeira,bodoque,limite,cinquentinha,trovoada,t_hatch,t_sedan,t_van').split(','), partes = [];
  await page.evaluate(() => { __JOGO__.garagem(); document.querySelectorAll('.pagina,.garagem').forEach((e) => (e.style.display = 'none')); });
  for (const [i, id] of ids.entries()) {
    await page.evaluate(([id, i, ang]) => { const j = __JOGO__, f = j.ficha(id); j.mostraCarro(id, f.cores[i % f.cores.length], true); const D = j.desenhaGaragem; j.t0 = (ang * Math.PI / 180 - 0.7) / 0.35; j.desenhaGaragem = function (r) { this.t = this.t0; D.call(this, r); }; }, [id, i, Number(process.env.ANG ?? 215)]);
    if (process.env.BATE) await page.evaluate(() => { const d = __JOGO__.vitrine.dano, m = d.m; d.aplica({ x: m.w * 0.7, y: 0.6, z: m.l, dx: -0.15, dy: 0, dz: -1, f: 30, sem: 3 }); d.aplica({ x: m.w, y: 0.7, z: -0.2, dx: -1, dy: 0, dz: 0, f: 17, sem: 9 }); });
    await page.waitForTimeout(110); partes.push((await page.screenshot({ type: 'jpeg', quality: 85 })).toString('base64'));
    await page.evaluate(() => { delete __JOGO__.desenhaGaragem; });
  }
  const p = await page.context().browser().newPage(); await p.setViewportSize({ width: 1560, height: Math.ceil(ids.length / 3) * 293 });
  await p.setContent(`<body style="margin:0;display:grid;grid-template-columns:repeat(3,520px)">${partes.map((s) => `<img width=520 src="data:image/jpeg;base64,${s}">`).join('')}</body>`);
  await p.waitForTimeout(300); await p.screenshot({ path: `artifacts/${process.env.NOME ?? 'frota'}.jpg`, type: 'jpeg', quality: 85 }); await p.close();
};
