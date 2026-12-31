// Guarda os arquivos do jogo no aparelho. Cada um é guardado com o seu resumo, então só o que mudou é baixado de novo.
// A lista ARQUIVOS e o NUCLEO entram na hora de gerar a versão final (vite.config.ts).
const ARQUIVOS = /*ARQUIVOS*/ {};
const NUCLEO = /*NUCLEO*/ [];
const GAVETA = 'linha-da-serra';
const raiz = new URL('./', self.location).href;
const chave = (n) => `${raiz}${n}?v=${ARQUIVOS[n]}`;

async function pega(n) {
  const g = await caches.open(GAVETA);
  const tem = await g.match(chave(n));
  if (tem) return tem;
  let r = await fetch(raiz + n, { cache: 'no-cache' });
  // Uma página que veio por desvio não pode responder à navegação; a cópia pode.
  if (r.redirected) r = new Response(r.body, { status: r.status, headers: r.headers });
  if (r.status === 200) await g.put(chave(n), r.clone()).catch(() => {});
  return r;
}

self.addEventListener('install', (e) => {
  e.waitUntil(Promise.all(NUCLEO.map(pega)).then(() => self.skipWaiting()));
});
self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    const g = await caches.open(GAVETA);
    const vale = new Set(Object.keys(ARQUIVOS).map(chave));
    for (const q of await g.keys()) if (!vale.has(q.url)) await g.delete(q);
    await self.clients.claim();
  })());
});
self.addEventListener('message', (e) => {
  if (e.data !== 'guarda-tudo') return;
  e.waitUntil((async () => {
    for (const n of Object.keys(ARQUIVOS)) await pega(n).catch(() => {});
  })());
});

/** A música pede pedaços do arquivo; corta do que está guardado. */
async function pedaco(r, faixa) {
  const m = /^bytes=(\d*)-(\d*)$/.exec(faixa);
  if (!m || r.status !== 200) return r;
  const b = await r.arrayBuffer();
  const de = m[1] ? Number(m[1]) : Math.max(0, b.byteLength - Number(m[2]));
  const ate = m[1] && m[2] ? Math.min(Number(m[2]), b.byteLength - 1) : b.byteLength - 1;
  const h = { 'Content-Type': r.headers.get('content-type') ?? 'application/octet-stream', 'Accept-Ranges': 'bytes', 'Content-Range': `bytes ${de}-${ate}/${b.byteLength}`, 'Content-Length': String(ate - de + 1) };
  return new Response(b.slice(de, ate + 1), { status: 206, headers: h });
}

self.addEventListener('fetch', (e) => {
  const q = e.request;
  if (q.method !== 'GET' || !q.url.startsWith(raiz)) return;
  let n = decodeURIComponent(q.url.slice(raiz.length).split(/[?#]/)[0]);
  if (n === '') n = 'index.html';
  if (!(n in ARQUIVOS)) return;
  const faixa = q.headers.get('range');
  e.respondWith(pega(n).then((r) => (faixa ? pedaco(r, faixa) : r)));
});
