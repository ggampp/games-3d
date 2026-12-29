// Fotos com a câmera do jogo em pontos do mapa. node scripts/olha.mjs scripts/fotos_lugares.mjs   (SO=lapa,maua CLIMA=dia NOME=x)
// Cada lugar: cruzamento com nome (o carro sai dele), ou x,z,rumo em graus.
const PADRAO = 'ponterio,vao,vaoleste,pontecaju,rodoviaria,maua,candelaria,central,riobranco,cinelandia,lapa,cruzvermelha,sambodromo,pracaxv,gamboa';
export default async ({ page }) => {
  await page.locator('.menu button:has-text("Garagem")').waitFor({ timeout: 40000 }); const so = (process.env.SO ?? PADRAO).split(','), partes = [];
  await page.evaluate((c) => { const j = __JOGO__; j.livre(); if (c) j.pal.muda(c); j.pal.define('alta'); j.hud.mostra(false); j.w.jogador.protegido = 1e9; }, process.env.CLIMA ?? '');
  for (const n of so) {
    await page.evaluate((n) => { const j = __JOGO__, w = j.w, c = w.cid; let x, y, z, r; if (n.includes(':')) { [x, z, r] = n.split(':').map(Number); r *= Math.PI / 180; y = c.chao(x, z, 200).y; } else { const l = c.ligacoes[n].map((q) => c.vias[q.via]).sort((a, b) => b.meia - a.meia || b.len - a.len).find((v) => !v.mao || v.a === n), ida = l.a === n, p = c.ponto(l, ida ? Math.min(30, l.len / 3) : l.len - Math.min(30, l.len / 3), (ida ? 1 : -1) * (l.mao ? 0 : l.meia * 0.46)); x = p.x; y = p.y; z = p.z; r = Math.atan2(p.dx, p.dz) + (ida ? 0 : Math.PI); }
      w.traf.limpa(); w.jogador.v.coloca(x, y, z, r, 0); w.jogador.batido = false; j.pal.corta(); w.abasteceTudo(); }, n);
    await page.waitForTimeout(500); await page.waitForFunction(() => !document.querySelector('.carregando') && __JOGO__.pal.cidade.pedidos.size === 0, null, { timeout: 30000 }).catch(() => {}); await page.waitForTimeout(700);
    partes.push([n, (await page.screenshot({ type: 'jpeg', quality: 82 })).toString('base64')]);
  }
  const p = await page.context().browser().newPage(), L = Math.ceil(partes.length / 3); await p.setViewportSize({ width: 1920, height: L * 360 });
  await p.setContent(`<body style="margin:0;display:grid;grid-template-columns:repeat(3,640px);font:700 18px sans-serif">${partes.map(([n, s]) => `<div style="position:relative;height:360px"><img width=640 src="data:image/jpeg;base64,${s}"><span style="position:absolute;left:8px;top:6px;color:#fff;background:#000a;padding:2px 6px">${n}</span></div>`).join('')}</body>`);
  await p.waitForTimeout(300); await p.screenshot({ path: `artifacts/${process.env.NOME ?? 'lugares'}.jpg`, type: 'jpeg', quality: 84 }); await p.close();
};
