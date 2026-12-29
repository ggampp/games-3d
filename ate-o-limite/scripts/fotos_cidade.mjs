// Fotos de lugares fixos da cidade, com trânsito, e quanto custa cada quadro. node scripts/olha.mjs scripts/fotos_cidade.mjs   (CLIMA=noite SO=copa,centro NOME=x)
const LUGARES = {
  copa: ['Avenida Atlântica', 'leme', 0.4, 5], centro: ['Avenida Presidente Vargas', 'vargas1', 0.4, 5], ponte: ['Ponte Rio–Niterói', 'ponteO', 0.35, 5],
  ipanema: ['Avenida Vieira Souto', 'arpoador', 0.4, 5], icarai: ['Praia de Icaraí', 'praia', 0.3, 5], laranjeiras: ['Rua das Laranjeiras', 'flamengo', 0.4, 5],
  lagoa: ['Avenida Epitácio Pessoa', 'lagoaL', 0.3, 5], barata: ['Rua Barata Ribeiro', 'copa', 0.35, 3], itacoatiara: ['Praia de Itacoatiara', 'itacoatiara', 0.4, 5],
};
export default async ({ page }) => {
  const so = (process.env.SO ?? Object.keys(LUGARES).join(',')).split(','), partes = [];
  await page.waitForTimeout(600);
  await page.evaluate((c) => { __JOGO__.livre(); __JOGO__.w.traf.maximo = 60; __JOGO__.pal.define('alta'); if (c) __JOGO__.pal.muda(c); }, process.env.CLIMA ?? '');
  for (const n of so) {
    const r = await page.evaluate(async ([rua, de, k, lado]) => {
      const j = __JOGO__, w = j.w, a = w.cid.via(rua, de), p = w.cid.ponto(a, a.len * k, lado); w.traf.limpa(); w.jogador.v.coloca(p.x, p.y, p.z, Math.atan2(p.dx, p.dz), 20); w.jogador.protegido = 9; j.pal.corta(); j.pal.frota.raiz.visible = true;
      for (let i = 0; i < 60; i++) { w.passo(1 / 60, { acel: 0.4, freio: 0, vira: 0, mao: false, turbo: false, gira: 0, tomba: 0 }); w.ev.length = 0; }
      // Desenha e espera a placa terminar: é o custo do quadro, sem depender do ritmo da tela.
      await new Promise((ok) => requestAnimationFrame(() => requestAnimationFrame(ok))); const P = j.pal, g = P.r.getContext(), px = new Uint8Array(4), ts = [];
      for (let i = 0; i < 48; i++) { const t0 = performance.now(); P.r.render(P.cena, P.cam); g.readPixels(0, 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px); if (i > 7) ts.push(performance.now() - t0); }
      ts.sort((x, y) => x - y); const f = j.pal.r.info.render; return `${ts[20].toFixed(1)} ms (5% piores ${ts[37].toFixed(1)}), ${f.calls} chamadas, ${(f.triangles / 1000).toFixed(0)} mil triângulos, ${w.traf.unidades.length} no trânsito`;
    }, LUGARES[n]);
    console.log(n.padEnd(12), r); partes.push((await page.screenshot({ type: 'jpeg', quality: 85 })).toString('base64'));
  }
  const p = await page.context().browser().newPage(); await p.setViewportSize({ width: 1600, height: Math.ceil(partes.length / 2) * 450 });
  await p.setContent(`<body style="margin:0;display:grid;grid-template-columns:repeat(2,800px)">${partes.map((s) => `<img width=800 src="data:image/jpeg;base64,${s}">`).join('')}</body>`);
  await p.waitForTimeout(300); await p.screenshot({ path: `artifacts/${process.env.NOME ?? 'cidade'}.jpg`, type: 'jpeg', quality: 85 }); await p.close();
};
