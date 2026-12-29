// Fotos de lugares fixos da cidade, com trânsito, e quanto custa cada quadro. node scripts/olha.mjs scripts/fotos_cidade.mjs   (CLIMA=noite SO=icarai,centro NOME=x)
const LUGARES = {
  centro: ['Avenida Ernani do Amaral Peixoto', 0.4, 5], icarai: ['Avenida Jornalista Alberto Francisco Torres', 0.4, 5], alameda: ['Alameda São Boaventura', 0.35, 5], gragoata: ['Avenida Visconde do Rio Branco', 0.4, 5],
  sfrancisco: ['Avenida Quintino Bocaiúva', 0.4, 5], charitas: ['Avenida Prefeito Sylvio Picanço', 0.4, 5], oceanica: ['Estrada Francisco da Cruz Nunes', 0.4, 5], piratininga: ['Avenida Almirante Tamandaré', 0.4, 3],
  presvargas: ['Avenida Presidente Vargas', 0.4, 5], riobranco: ['Avenida Rio Branco', 0.4, 5], atlantica: ['Avenida Atlântica', 0.4, 5], copa: ['Avenida Nossa Senhora de Copacabana', 0.4, 3], botafogo: ['Praia de Botafogo', 0.4, 5], ponte: ['Ponte Rio-Niterói', 0.35, 0],
};
export default async ({ page }) => {
  const so = (process.env.SO ?? Object.keys(LUGARES).join(',')).split(','), partes = [];
  await page.waitForTimeout(600);
  await page.evaluate((c) => { __JOGO__.livre(); __JOGO__.w.traf.maximo = 60; __JOGO__.pal.define('alta'); if (c) __JOGO__.pal.muda(c); }, process.env.CLIMA ?? '');
  for (const n of so) {
    await page.evaluate(([rua, k, lado]) => {
      const j = __JOGO__, w = j.w, a = w.cid.vias.filter((q) => q.nome === rua).sort((x, y) => y.len - x.len)[0], p = w.cid.ponto(a, a.len * k, lado); w.traf.limpa(); w.jogador.v.coloca(p.x, p.y, p.z, Math.atan2(p.dx, p.dz), 20); w.jogador.protegido = 9; j.pal.corta(); j.pal.frota.raiz.visible = true;
    }, LUGARES[n]);
    await page.waitForTimeout(300); await page.waitForFunction(() => { const j = __JOGO__, v = j.w.jogador.v; return !document.querySelector('.carregando') && j.pal.cidade.pronto(v.x, v.z, 500) && !j.pal.cidade.pedidos.size; }, null, { timeout: 20000 }).catch(() => {});
    const t = await page.evaluate(async () => {
      const j = __JOGO__, w = j.w;
      // Desenha e espera a placa terminar: é o custo do quadro, sem depender do ritmo da tela.
      await new Promise((ok) => requestAnimationFrame(() => requestAnimationFrame(ok))); const P = j.pal, g = P.r.getContext(), px = new Uint8Array(4), ts = [];
      for (let i = 0; i < 48; i++) { const t0 = performance.now(); P.desenha(0.016, 1, 0); g.readPixels(0, 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px); if (i > 7) ts.push(performance.now() - t0); }
      ts.sort((x, y) => x - y); const f = j.pal.r.info.render; return `${ts[20].toFixed(1)} ms (5% piores ${ts[37].toFixed(1)}), ${f.calls} chamadas, ${(f.triangles / 1000).toFixed(0)} mil triângulos, ${w.traf.unidades.length} no trânsito`;
    });
    console.log(n.padEnd(12), t); partes.push((await page.screenshot({ type: 'jpeg', quality: 85 })).toString('base64'));
  }
  const p = await page.context().browser().newPage(); await p.setViewportSize({ width: 1600, height: Math.ceil(partes.length / 2) * 450 });
  await p.setContent(`<body style="margin:0;display:grid;grid-template-columns:repeat(2,800px)">${partes.map((s) => `<img width=800 src="data:image/jpeg;base64,${s}">`).join('')}</body>`);
  await p.waitForTimeout(300); await p.screenshot({ path: `artifacts/${process.env.NOME ?? 'cidade'}.jpg`, type: 'jpeg', quality: 85 }); await p.close();
};
