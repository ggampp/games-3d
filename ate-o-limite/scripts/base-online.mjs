// O que as provas do online têm em comum: o servidor das salas, um cano que atrasa a rede, o jogo e os navegadores.
import { createServer } from 'vite'; import { chromium } from '@playwright/test'; import { createServer as tcp, connect } from 'node:net'; import { abre } from '../site/servidor/sala.mjs';
export const dorme = (ms) => new Promise((r) => setTimeout(r, ms));
/** `ida` e `varia`: atraso de cada lado, em ms. A página procura a sala na porta 8020, e o cano a leva até lá. */
export async function monta({ ida = 60, varia = 40, corrida } = {}) {
  const liga = () => abre({ porta: 8021, host: '127.0.0.1', quem: async (q) => new URL(q.url, 'http://x').searchParams.get('nome') || 'visita', origem: false, ...(corrida ? { corrida } : {}) }); const E = { S: await liga(), ruim: 0 };
  const vivos = new Set(), atrasa = (de, para) => { let u = 0; de.on('data', (d) => { const t = Math.max(u, Date.now() + ida + Math.random() * varia); u = t; setTimeout(() => para.destroyed || para.write(d), t - Date.now()); }); de.on('close', () => setTimeout(() => para.destroy(), 120)); de.on('error', () => {}); };
  const cano = tcp((c) => { const s = connect(8021, '127.0.0.1'); vivos.add(c); c.on('close', () => vivos.delete(c)); atrasa(c, s); atrasa(s, c); }).listen(8020, '127.0.0.1');
  const V = await createServer({ server: { port: 5881, strictPort: true, host: '127.0.0.1', hmr: false, watch: null }, logLevel: 'silent', cacheDir: './artifacts/.vite' }); await V.listen();
  const b = await chromium.launch({ channel: 'chrome', headless: true, args: ['--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio'] });
  const ok = (n, v, x = '') => { if (!v) E.ruim++; console.log(v ? 'ok  ' : 'RUIM', n, x); return v; };
  const abreP = async (n, extra = '', w = 800) => { const p = await (await b.newContext({ viewport: { width: w, height: (w * 9) / 16 } })).newPage(); p.on('pageerror', (e) => { E.ruim++; console.log('ERRO', n, e.message); }); await p.goto(`http://127.0.0.1:5881/?mudo&nome=${n}${extra}`); await p.waitForFunction(() => window.__JOGO__ && !document.querySelector('.carregando') && document.querySelector('.menu, .sala'), null, { timeout: 60000 }); await p.evaluate(() => { __JOGO__.pal.define('baixa'); __JOGO__.w.traf.maximo = 0; }); return p; };
  const ate = (p, f, a, ms = 15000) => p.waitForFunction(f, a, { timeout: ms }).then(() => true, () => false), rua = (p) => ate(p, () => __JOGO__.estado === 'livre' && !__JOGO__.cortina && !document.querySelector('.carregando'), null, 30000);
  /** Põe a turma toda na mesma sala, já na rua. O primeiro cria. */
  const turma = async (...n) => { const l = await Promise.all(n.map((q) => abreP(q))); await l[0].evaluate(async () => { const j = __JOGO__, c = j.w.jogador; await j.turma.sala.entra('', c.f.id, c.cor); j.livre(); }); const cod = await l[0].evaluate(() => __JOGO__.turma.sala.cod); for (const p of l.slice(1)) await p.evaluate(async (k) => { const j = __JOGO__, c = j.w.jogador; await j.turma.sala.entra(k, c.f.id, c.cor); j.livre(); }, cod); for (const p of l) await rua(p); await Promise.all(l.map((p) => ate(p, (k) => __JOGO__.w.visitas.length === k, l.length - 1))); return l; };
  const derruba = async () => { await E.S.fecha(); for (const v of vivos) v.destroy(); }, volta = async () => { E.S = await liga(); };
  const fim = async () => { await b.close(); await V.close(); cano.close(); await E.S.fecha().catch(() => {}); console.log(E.ruim ? `${E.ruim} falhas` : 'tudo certo'); process.exit(E.ruim ? 1 : 0); };
  return { E, ok, abreP, ate, rua, turma, derruba, volta, fim };
}
