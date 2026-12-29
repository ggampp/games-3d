// Abre o jogo no Chromium com a placa de vídeo real, sem som, e tira fotos.
// Uso: node scripts/olha.mjs <arquivo de roteiro .mjs> [url]   O roteiro exporta default async ({ page, foto, J }) => {}
import { chromium } from '@playwright/test';
import { mkdirSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
const [, , roteiro, url = 'http://127.0.0.1:5190/?mudo'] = process.argv;
mkdirSync('artifacts', { recursive: true });
const b = await chromium.launch({ channel: 'chrome', headless: true, args: ['--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist', '--mute-audio', ...(process.env.VSYNC ? [] : ['--disable-frame-rate-limit', '--disable-gpu-vsync'])] });
const page = await b.newPage({ viewport: { width: Number(process.env.L ?? 1920), height: Number(process.env.A ?? 1080) } });
const erros = [];
page.on('console', (m) => { if (m.type() === 'error' || (m.type() === 'warning' && /THREE|WebGL|shader/i.test(m.text()))) erros.push(m.text().slice(0, 400)); });
page.on('pageerror', (e) => erros.push('ERRO ' + (e.stack ?? e.message).slice(0, 600)));
try {
  await page.goto(url);
  if (!process.env.SEM_JOGO) await page.waitForFunction(() => window.__JOGO__?.estado && document.querySelector('.menu') && !document.querySelector('.carregando'), null, { timeout: 40000 }).catch(() => erros.push('não abriu'));
  const placa = await page.evaluate(() => { const g = document.createElement('canvas').getContext('webgl2'), e = g?.getExtension('WEBGL_debug_renderer_info'); return e ? g.getParameter(e.UNMASKED_RENDERER_WEBGL) : 'sem webgl'; });
  console.log('placa:', placa);
  const { default: f } = await import(pathToFileURL(roteiro).href);
  await f({ page, foto: (n) => page.screenshot({ path: `artifacts/${n}.jpg`, type: 'jpeg', quality: 80 }), espera: (ms) => page.waitForTimeout(ms) });
} catch (e) { console.log('FALHA', e.message.slice(0, 800)); }
console.log(erros.length ? 'erros:\n' + [...new Set(erros)].slice(0, 12).join('\n') : 'sem erros');
await b.close();
