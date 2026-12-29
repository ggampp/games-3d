// Quanto custa a luz de ilustração: na mesma página, alterna o desenho com e sem ela e compara par a par. Resiste a máquina ocupada. node scripts/olha.mjs scripts/mede_estilo.mjs
export default async ({ page }) => {
  // PARTE=rim tira só o brilho de borda. CONTROLE=1 compara com uma cópia idêntica: tem de dar perto de zero.
  console.log(await page.evaluate(async ([CONTROLE, PARTE]) => {
    const j = __JOGO__, P = j.pal, C = P.cidade, espera = (n) => new Promise((o) => setTimeout(o, n)), g = P.r.getContext(), px = new Uint8Array(4), saida = []; j.livre(); P.define('alta');
    const NADA = CONTROLE, sem = (m) => { const c = m.clone(), f = m.onBeforeCompile; c.onBeforeCompile = (s, r) => { f(s, r); const a = s.fragmentShader; if (NADA) return; if (PARTE === 'rim') { s.fragmentShader = a.replace(/reflectedLight\.directDiffuse \+= corRim[^;]*;/, ''); return; } const x = a.indexOf('#include <lights_fragment_end>') + 30, y = a.indexOf('0.65 * k)', x), z = a.indexOf('}', y) + 1; s.fragmentShader = x > 30 && y > 0 ? a.slice(0, x) + a.slice(z) : a; if (a === s.fragmentShader) throw new Error('trecho não achado'); }; c.customProgramCacheKey = () => 'sem' + m.uuid; return c; };
    const pares = new Map([[C.mat, sem(C.mat)], [C.matPredio, sem(C.matPredio)]]), volta = new Map([...pares].map(([a, b]) => [b, a])), troca = (mapa) => C.raiz.traverse((o) => { const n = mapa.get(o.material); if (n) o.material = n; });
    const lugares = [['Centro', -7700, 2700], ['Botafogo', -7060, 6700]]; const Q = j.quadro; 
    for (const [n, x, z] of lugares) {
      j.quadro = Q; const w = j.w, q = w.cid.viaPerto(x, z, 5, 1500), p = w.cid.ponto(q.via, q.s); w.jogador.v.coloca(p.x, p.y, p.z, 0, 0); w.jogador.protegido = 1e9; await espera(4000); while (document.querySelector('.carregando')) await espera(100);
      j.quadro = () => {}; await espera(100); const mede = () => { const l = []; for (let i = 0; i < 9; i++) { const t = performance.now(); P.r.render(P.cena, P.cam); g.readPixels(0, 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px); if (i > 1) l.push(performance.now() - t); } return l.sort((a, b) => a - b)[3]; };
      troca(pares); mede(); troca(volta); mede(); const d = [], com = [];
      for (let i = 0; i < 24; i++) { const inv = i % 2; if (inv) troca(pares); const a = mede(); troca(inv ? volta : pares); const b = mede(); if (!inv) troca(volta); const c = inv ? b : a, s = inv ? a : b; d.push(c - s); com.push(c); await espera(0); }
      d.sort((a, b) => a - b); com.sort((a, b) => a - b); saida.push(`${n.padEnd(11)} desenho ${com[12].toFixed(1)} ms; luz nova ${d[12] >= 0 ? '+' : ''}${d[12].toFixed(2)} ms (metade das medidas entre ${d[6].toFixed(2)} e ${d[18].toFixed(2)})`);
    }
    j.quadro = Q; return saida.join('\n');
  }, [!!process.env.CONTROLE, process.env.PARTE ?? '']));
};
