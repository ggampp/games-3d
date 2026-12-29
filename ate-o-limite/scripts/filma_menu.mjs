// Filma a cena do menu, sem textos, quadro a quadro, para o fundo da tela de login. node scripts/olha.mjs scripts/filma_menu.mjs  -> artifacts/menu/*.jpg
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
export default async ({ page }) => {
  rmSync('artifacts/menu', { recursive: true, force: true }); mkdirSync('artifacts/menu', { recursive: true });
  await page.locator('.menu button:has-text("Garagem")').waitFor({ timeout: 30000 }); await page.waitForTimeout(800);
  await page.evaluate(() => { const j = __JOGO__; j.quadro = () => {}; j.ui.style.display = 'none'; j.pal.define('alta'); j.menu(); j.w.semeia(Number(new URLSearchParams(location.search).get('s') ?? 3)); });
  // As ruas são montadas em outro processo: dá tempo a ele antes de filmar e entre os trechos.
  for (let i = 0; i < 80; i++) { await page.evaluate(() => __JOGO__.passo(0)); await page.waitForTimeout(40); }
  const N = Number(process.env.N ?? 690); let batidas = 0;
  // Vários quadros por ida ao navegador; o canvas é lido logo depois de desenhado.
  for (let i = 0; i < N; i += 15) { const r = await page.evaluate((n) => { const j = __JOGO__, l = []; let b = 0; for (let k = 0; k < n; k++) { j.passo(1 / 60); j.passo(1 / 60); b += j.w.jogador.batido ? 1 : 0; l.push(j.pal.r.domElement.toDataURL('image/jpeg', 0.92).slice(23)); } return { l, b }; }, Math.min(15, N - i)); await page.waitForTimeout(30); batidas += r.b; r.l.forEach((q, k) => writeFileSync(`artifacts/menu/${String(i + k).padStart(4, '0')}.jpg`, Buffer.from(q, 'base64'))); }
  console.log(N, 'quadros, batido em', batidas);
};
