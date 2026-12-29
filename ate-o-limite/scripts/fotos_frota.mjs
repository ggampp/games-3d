// Fotografa a frota na garagem e junta tudo numa folha. L=960 A=540 node scripts/olha.mjs scripts/fotos_frota.mjs   (ANG=graus, SO=ids; PERTO=1 recorta só o carro, em duas colunas)
const perto = !!process.env.PERTO, L = Number(process.env.L ?? 1920), A = Number(process.env.A ?? 1080), col = Number(process.env.COL ?? (perto ? 2 : 3)), lc = 1560 / col, ac = perto ? Math.round(lc * (A * 0.68) / (L * 0.52)) : 293;
export default async ({ page }) => {
  const ids = (process.env.SO ?? 'fubica,relampago,garoa,cometa,marreta,jamanta,touro,britadeira,pipa,moleque,capoeira,bodoque,limite,cinquentinha,trovoada,t_gol,t_chevette,t_uno,t_opala,t_santana,t_taxi,t_kombi,t_fusca,t_147,t_passat,t_brasilia,t_corcel,t_belina,t_monza,t_escort,t_voyage,t_parati,t_delrey,t_kadett,t_mille,t_gol2,t_palio,t_corsa,t_vectra,t_fiesta,t_ka,t_weekend,t_caravan,t_quantum,t_verona,t_tempra,t_tipo,t_omega,t_maverick,t_landau,t_saveiro,t_pampa,t_chevy,t_fiorino,t_d20,t_f1000,t_patrulha,t_ambulancia,t_lotacao,t_1113,t_bombeiros,t_onibus,t_onibus2,t_onibus3,t_caminhao,t_tanque').split(','), partes = [];
  await page.locator('.menu button:has-text("Garagem")').waitFor({ timeout: 30000 });
  await page.evaluate(() => { __JOGO__.garagem(); document.querySelectorAll('.pagina,.garagem').forEach((e) => (e.style.display = 'none')); });
  await page.waitForTimeout(400); await page.waitForFunction(() => !document.querySelector('.carregando'), null, { timeout: 30000 });
  for (const [i, id] of ids.entries()) {
    await page.evaluate(([id, i, ang]) => { const j = __JOGO__, f = j.ficha(id); j.mostraCarro(id, f.cores[(i) % f.cores.length], true); const D = j.desenhaGaragem; j.t0 = (ang * Math.PI / 180 - 0.7) / 0.35; j.desenhaGaragem = function (r) { this.t = this.t0; D.call(this, r); }; }, [id, i, Number(process.env.ANG ?? 215)]);
    if (process.env.BATE) await page.evaluate(() => { const d = __JOGO__.vitrine.dano, m = d.m; d.aplica({ x: m.w * 0.7, y: 0.6, z: m.l, dx: -0.15, dy: 0, dz: -1, f: 30, sem: 3 }); d.aplica({ x: m.w, y: 0.7, z: -0.2, dx: -1, dy: 0, dz: 0, f: 17, sem: 9 }); });
    await page.waitForTimeout(110); partes.push((await page.screenshot({ type: 'jpeg', quality: 85, ...(perto && { clip: { x: L * 0.3, y: A * 0.22, width: L * 0.52, height: A * 0.68 } }) })).toString('base64'));
    await page.evaluate(() => { delete __JOGO__.desenhaGaragem; });
  }
  const p = await page.context().browser().newPage(); await p.setViewportSize({ width: 1560, height: Math.ceil(ids.length / col) * ac });
  await p.setContent(`<body style="margin:0;display:grid;grid-template-columns:repeat(${col},${lc}px)">${partes.map((s) => `<img width=${lc} src="data:image/jpeg;base64,${s}">`).join('')}</body>`);
  await p.waitForTimeout(300); await p.screenshot({ path: `artifacts/${process.env.NOME ?? 'frota'}.jpg`, type: 'jpeg', quality: 85 }); await p.close();
};
