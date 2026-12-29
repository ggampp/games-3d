// Fotos das cenas: abertura, semáforo, derrubada, batida, chegada, resultado, placas, rampas e atalhos.
// node scripts/olha.mjs scripts/fotos_cenas.mjs   (SO=missao,batida,sinais NOME=x)
export default async ({ page }) => {
  await page.waitForFunction(() => __JOGO__.estado, null, { timeout: 10000 }); const so = (process.env.SO ?? 'missao,batida,sinais').split(','), partes = [];
  await page.evaluate(async () => { const j = __JOGO__; window.Robo = (await import('/src/sim/robo.ts')).Robo; window.M = (await import('/src/missions/dados.ts')).MISSOES; j.pal.define('alta'); j.quadro = () => {}; });
  const tira = async (n) => { await page.waitForTimeout(50); partes.push([n, (await page.screenshot({ type: 'jpeg', quality: 80 })).toString('base64')]); };
  /** Avança `s` segundos, ou até a condição (texto de função com o jogo em j). */
  const anda = (s, cond = '') => page.evaluate(async ([s, cond]) => { const j = __JOGO__, f = cond && new Function('j', 'return ' + cond); for (let i = 0; i < s * 60; i++) { j.passo(1 / 60); if (i % 15 === 0) await new Promise((o) => setTimeout(o)); if (f && f(j)) return true; } return false; }, [s, cond]);
  const espera = async () => { for (let i = 0; i < 60 && !(await page.evaluate(() => { const j = __JOGO__, v = j.w.jogador.v; j.pal.cidade.atualiza(j.pal.cam.position.clone().set(v.x, v.y, v.z), 1, true); return j.pal.cidade.pronto(v.x, v.z, 640); })); i++) await page.waitForTimeout(50); };
  if (so.includes('missao')) {
    await page.evaluate(() => { const j = __JOGO__; j.comeca(M.find((m) => m.tipo === 'corrida')); }); await anda(0.9); await tira('abertura'); await anda(1.5); await tira('abertura, caminho'); await espera(); await page.evaluate(() => { __JOGO__.abre && (__JOGO__.abre.pula = true); });
    await anda(0.5); await tira('semáforo'); await anda(1.7); await tira('contagem'); await anda(1.2); await tira('largada');
    await page.evaluate(() => { const j = __JOGO__; j.comeca(M.find((m) => m.tipo === 'furia'), true); j.contagem = 0; window.r = new Robo(j.w, j.partida); j.ent.comando = () => r.comando(1 / 60); }); await espera(); await anda(5); await tira('dirigindo');
    for (let k = 0; k < 3; k++) if (await anda(25, 'j.corte')) { await anda(0.25); await tira('derrubada'); await anda(0.65); await tira('derrubada'); await anda(0.6); await tira('derrubada'); await anda(1); if (!k) await tira('de volta'); }
    await page.evaluate(() => { __JOGO__.partida.motor.valor = 5; __JOGO__.partida.motor.resta = 0.02; __JOGO__.w.volta(false); }); await anda(0.6); await tira('chegada'); await anda(1.4); await tira('chegada'); await anda(2, 'j.estado === "resultado"'); await anda(0.2); await page.waitForTimeout(2200); await tira('resultado');
  }
  if (so.includes('batida')) for (const rua of ['Alameda São Boaventura', 'Avenida Nossa Senhora de Copacabana']) {
    await page.evaluate((rua) => { const j = __JOGO__; j.livre(); const w = j.w, a = w.cid.vias.filter((q) => q.nome === rua).sort((x, y) => y.len - x.len)[0], p = w.cid.ponto(a, a.len * 0.4, 0); w.traf.limpa(); w.traf.maximo = 0; w.jogador.v.coloca(p.x, p.y, p.z, Math.atan2(p.dx, p.dz), 50); j.pal.corta(); j.ent.comando = () => ({ acel: 1, freio: 0, vira: 0, mao: false, turbo: false, gira: 0, tomba: 0 }); }, rua);
    await espera(); await anda(0.2); await page.evaluate(() => { const w = __JOGO__.w, v = w.jogador.v, s = Math.sin(v.rumo), c = Math.cos(v.rumo); w.jogador.protegido = 0; w.bate(w.jogador, 30, [v.x + s * 2, v.y + 0.7, v.z + c * 2], [-s * 0.6 + c * 0.5, 0.2, -c * 0.6 - s * 0.5], 'parede'); });
    for (const t of [0.15, 0.5, 0.5, 0.5, 0.6, 0.5]) { await anda(t); await tira('batida'); }
  }
  if (so.includes('sinais')) {
    await page.evaluate(() => { const j = __JOGO__; j.livre(); j.ent.comando = () => ({ acel: 0, freio: 0, vira: 0, mao: false, turbo: false, gira: 0, tomba: 0 }); j.p.opcoes.radio = false; });
    for (const [n, i, d] of [['rampa', 2, 80], ['rampa', 5, 34], ['atalho', 1, 34], ['atalho', 6, 34], ['atalho', 6, 12], ['atalho', 16, 30], ['placas', 'barataribeiro', 0], ['placas', 'icarai', 0], ['placas', 'candelaria', 0]]) {
      await page.evaluate(([n, i, d]) => {
        const j = __JOGO__, w = j.w, c = w.cid; let x, y, z, r; w.traf.limpa(); w.traf.maximo = 6;
        if (n === 'rampa') { const q = c.rampas[i]; r = q.yaw; x = q.x - Math.sin(r) * d - Math.cos(r) * -1; z = q.z - Math.cos(r) * d; y = c.chao(x, z, q.y0 + 2).y; }
        else if (n === 'atalho') { const [ax, az, bx, bz] = c.mapa.atalhos[i], q = c.viaPerto(ax, az, c.chao(ax, az, 200).y, 40), a = c.ponto(q.via, q.s), lado = Math.sign((bx - a.x) * -a.dz + (bz - a.z) * a.dx), p = d < 20 ? { x: ax, z: az, y: a.y } : c.ponto(q.via, Math.max(3, q.s - d), lado * q.via.meia * 0.3); x = p.x; z = p.z; y = p.y; r = d < 20 ? Math.atan2(bx - ax, bz - az) : Math.atan2(p.dx, p.dz); }
        else { const no = c.nos[i] ? i : 'centro', l = c.ligacoes[no].map((q) => c.vias[q.via]).filter((v) => !v.mao || v.b === no).sort((a, b) => b.meia - a.meia)[0], ida = l.b === no, p = c.ponto(l, ida ? Math.max(4, l.len - 60) : Math.min(60, l.len - 4), (ida ? 1 : -1) * l.meia * 0.4); x = p.x; y = p.y; z = p.z; r = Math.atan2(p.dx, p.dz) + (ida ? 0 : Math.PI); }
        w.jogador.v.coloca(x, y, z, r, 0); w.jogador.batido = false; j.pal.corta(); j.placaT = 0;
      }, [n, i, d]);
      await espera(); await anda(0.35); await tira(`${n} ${i}`);
    }
  }
  const L = Math.ceil(partes.length / 4); await page.setViewportSize({ width: 1920, height: L * 294 });
  await page.setContent('<body style="margin:0;display:grid;grid-template-columns:repeat(4,1fr);gap:4px;background:#000;color:#ff0;font:16px sans-serif">' + partes.map(([n, b]) => `<div>${n}<img style="width:100%;display:block" src="data:image/jpeg;base64,${b}"></div>`).join(''));
  await page.waitForTimeout(300); await page.screenshot({ path: `artifacts/${process.env.NOME ?? 'cenas'}.jpg`, type: 'jpeg', quality: 82 });
};
