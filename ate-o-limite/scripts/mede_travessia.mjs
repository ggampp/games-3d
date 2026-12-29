// Joga uma missão com o robô em alta velocidade e conta os engasgos da carga por pedaços. VSYNC=1 MISSAO="Sinal Verde" SEG=40 node scripts/olha.mjs scripts/mede_travessia.mjs
export default async ({ page }) => {
  await page.waitForFunction(() => window.__JOGO__?.estado && !document.querySelector('.carregando'), null, { timeout: 30000 });
  console.log(await page.evaluate(async ([seg, nome]) => { const M = (await import('/src/missions/dados.ts')).MISSOES;
    const j = __JOGO__, { Robo } = await import('/src/sim/robo.ts'), m = M.find((q) => q.nome === nome); j.pal.define('alta'); j.comeca(m); j.contagem = 0; const r = new Robo(j.w, j.partida); j.ent.comando = () => r.comando(1 / 60);
    const ts = []; let ult = performance.now(), cortinas = 0, tinha = false, vmax = 0, mb = 0, montados = new Set(), max = 0; const fim = ult + seg * 1000, v0 = { x: j.w.jogador.v.x, z: j.w.jogador.v.z }; let dist = 0, px = v0.x, pz = v0.z;
    await new Promise((ok) => setTimeout(ok, 2500)); ult = performance.now();
    while (performance.now() < fim && j.estado === 'missao') { await new Promise((ok) => requestAnimationFrame(ok)); const t = performance.now(), v = j.w.jogador.v; ts.push(t - ult); ult = t; const c = !!document.querySelector('.carregando'); if (c && !tinha) cortinas++; tinha = c; vmax = Math.max(vmax, v.v * 3.6); dist += Math.min(8, Math.hypot(v.x - px, v.z - pz)); px = v.x; pz = v.z; for (const k of j.pal.cidade.blocos.keys()) montados.add(k); max = Math.max(max, j.pal.cidade.blocos.size); if (performance.memory) mb = Math.max(mb, performance.memory.usedJSHeapSize / 1e6); }
    ts.sort((a, b) => a - b); const q = (k) => ts[Math.floor(ts.length * k)].toFixed(1);
    return `${(dist / 1000).toFixed(1)} km em ${seg} s, até ${vmax | 0} km/h, ${montados.size} quarteirões montados no caminho, no máximo ${max} vivos\nquadro típico ${q(0.5)} ms, 5% piores ${q(0.95)}, 1% piores ${q(0.99)}, pior ${ts[ts.length - 1].toFixed(0)} ms; acima de 34 ms: ${ts.filter((t) => t > 34).length} de ${ts.length}; telas de espera: ${cortinas}; memória ${mb | 0} MB`;
  }, [Number(process.env.SEG ?? 70), process.env.MISSAO ?? 'De Ponta a Ponta']));
};
