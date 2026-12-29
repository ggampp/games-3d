// Fotografa cada marco do mapa de fora, e o horizonte visto da ponte. node scripts/olha.mjs scripts/fotos_marcos.mjs   (SO=roda,arcos)
export default async ({ page }) => {
  await page.locator('.menu button:has-text("Garagem")').waitFor({ timeout: 40000 }); const partes = [];
  await page.evaluate(() => { const j = __JOGO__; j.livre(); j.pal.define('alta'); j.hud.mostra(false); j.w.traf.maximo = 0; j.w.jogador.protegido = 1e9; });
  const l = await page.evaluate(() => { const c = __JOGO__.w.cid, D = { igreja: 75, relogio: 130, amanha: 110, roda: 120, catedral: 120, apoteose: 60, arcos: 95, guindaste: 90, navio: 150, barca: 70, disco: 60, pracinhas: 75, mam: 115, outeiro: 48, palace: 100, forte: 75, posto: 26, bondinho: 120 }; const r = [], ja = new Set(); for (const m of c.marcos) { if (ja.has(m.tipo)) continue; ja.add(m.tipo); r.push([m.tipo, m.x, m.y, m.z, m.yaw, D[m.tipo]]); }
    r.push(['ponte', -4300, 62, -1770, 0, 0], ['ponte de lado', -4300, 30, -1500, 0, 300], ['cristo do centro', -7700, 60, 2700, 0, 0]);
    // Vistas: de onde e para onde.
    for (const [n, C, A] of [['copacabana', [-5500, 130, 9250], [-7300, 0, 9750]], ['praia', [-7560, 9, 10380], [-6500, 12, 9180]], ['enseada', [-7050, 60, 6500], [-4236, 170, 7198]], ['pao de acucar', [-5350, 40, 7950], [-4400, 190, 7300]], ['aterro do alto', [-5700, 120, 3500], [-6150, 0, 5000]], ['boca do tunel novo', [-6560, 24, 8110], [-6480, 14, 8300]]]) r.push([n, C[0], C[1], C[2], A, -1]); return r; });
  for (const [n, x, y, z, yaw, d] of l.filter((q) => !process.env.SO || process.env.SO.split(',').includes(q[0]))) {
    await page.evaluate(([n, x, y, z, yaw, d]) => { const j = __JOGO__, w = j.w, q = w.cid.viaPerto(x, z, y, 1200), p = w.cid.ponto(q.via, q.s); w.jogador.v.coloca(p.x, p.y, p.z, 0, 0); let C, A;
      if (d === -1) { C = [x, y, z]; A = yaw; } else
      if (n === 'ponte') { C = [x, y + 6, z]; A = [-9970 + 0, 420, 7486]; } else if (n === 'cristo do centro') { C = [x, y, z]; A = [-9970, 500, 7486]; } else if (n === 'ponte de lado') { C = [x + 250, 24, z + 260]; A = [x, 42, z - 250]; } else { let a = yaw + (n === 'arcos' ? 0.25 : 0.7), k = 0; while (k < 8 && w.cid.alcance(x + Math.sin(a) * d, z + Math.cos(a) * d, x, z, y + 25) < 0.5) { a += 0.8; k++; } C = [x + Math.sin(a) * d, y + d * 0.28, z + Math.cos(a) * d]; A = [x, y + d * 0.2, z]; }
      j.pal.camera = () => j.pal.fixa(C, A, n === 'ponte' || n === 'cristo do centro' ? 38 : n === 'enseada' ? 45 : 62); }, [n, x, y, z, yaw, d]);
    await page.waitForTimeout(500); await page.waitForFunction(() => !document.querySelector('.carregando') && __JOGO__.pal.cidade.pedidos.size === 0, null, { timeout: 30000 }).catch(() => {}); await page.waitForTimeout(500); partes.push([n, (await page.screenshot({ type: 'jpeg', quality: 82 })).toString('base64')]);
  }
  const p = await page.context().browser().newPage(), L = Math.ceil(partes.length / 3); await p.setViewportSize({ width: 1920, height: L * 360 });
  await p.setContent(`<body style="margin:0;display:grid;grid-template-columns:repeat(3,640px);font:700 18px sans-serif">${partes.map(([n, s]) => `<div style="position:relative;height:360px"><img width=640 src="data:image/jpeg;base64,${s}"><span style="position:absolute;left:8px;top:6px;color:#fff;background:#000a;padding:2px 6px">${n}</span></div>`).join('')}</body>`);
  await p.waitForTimeout(300); await p.screenshot({ path: 'artifacts/marcos.jpg', type: 'jpeg', quality: 84 }); await p.close();
};
