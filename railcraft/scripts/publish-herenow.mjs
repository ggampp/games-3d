// Publica dist/ no here.now pela API pública (mesmo fluxo do publish.sh do skill
// here-now, sem depender de jq): criar/atualizar → enviar arquivos → finalizar.
//
// Uso: npm run build && node scripts/publish-herenow.mjs [--slug <slug>] [--new] [--overwrite]
// --new publica num endereço novo em vez de atualizar o último (útil quando o site anterior
// foi reivindicado para uma conta e a atualização passa a exigir a chave dela).
// Sem chave (HERENOW_API_KEY ou ~/.herenow/credentials) o site é anônimo e expira em 24 h.
// O estado (slug, link de reivindicação) fica em .herenow/state.json, fora do git.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { extname, join, relative } from 'node:path';

const BASE = 'https://here.now';
const DIR = 'dist';
const STATE_FILE = '.herenow/state.json';
const CLIENT = 'claude-code';

const TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json',
  '.glb': 'model/gltf-binary',
  '.mp3': 'audio/mpeg',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
};

function walk(dir) {
  const out = [];
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    if (statSync(full).isDirectory()) out.push(...walk(full));
    else out.push(full);
  }
  return out;
}

const args = process.argv.slice(2);
const flag = (name) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
};

if (!existsSync(join(DIR, 'index.html'))) throw new Error('dist/index.html não existe: rode "npm run build" antes.');

const state = existsSync(STATE_FILE) ? JSON.parse(readFileSync(STATE_FILE, 'utf8')) : { publishes: {} };
const slug = args.includes('--new') ? undefined : (flag('--slug') ?? state.current);
const prior = slug ? state.publishes[slug] : undefined;

let apiKey = process.env.HERENOW_API_KEY;
const credentials = join(homedir(), '.herenow', 'credentials');
if (!apiKey && existsSync(credentials)) apiKey = readFileSync(credentials, 'utf8').trim();

const local = new Map();
const files = walk(DIR)
  .map((full) => {
    const path = relative(DIR, full).split('\\').join('/');
    const bytes = readFileSync(full);
    local.set(path, bytes);
    return {
      path,
      size: bytes.length,
      contentType: TYPES[extname(full).toLowerCase()] ?? 'application/octet-stream',
      hash: createHash('sha256').update(bytes).digest('hex'),
    };
  })
  .sort((a, b) => a.path.localeCompare(b.path));
const total = files.reduce((sum, f) => sum + f.size, 0);
console.log(`${files.length} arquivos, ${(total / 1e6).toFixed(1)} MB`);

const headers = { 'content-type': 'application/json', 'X-HereNow-Client': `${CLIENT}/publish-mjs` };
if (apiKey) headers.authorization = `Bearer ${apiKey}`;

const body = { files };
if (slug && prior) {
  if (!apiKey && prior.claimToken) body.claimToken = prior.claimToken;
  if (prior.versionId && !args.includes('--overwrite')) body.baseVersionId = prior.versionId;
}
const updating = Boolean(slug && prior);
const created = await fetch(`${BASE}/api/v1/publish${updating ? `/${slug}` : ''}`, {
  method: updating ? 'PUT' : 'POST',
  headers,
  body: JSON.stringify(body),
});
const publish = await created.json().catch(() => ({}));
if (!created.ok || publish.error) {
  const hint =
    created.status === 401 && updating && !apiKey
      ? ' O site provavelmente já foi reivindicado para uma conta: salve a chave dela em ~/.herenow/credentials (ou HERENOW_API_KEY) e rode de novo, ou use --new para publicar num endereço novo.'
      : '';
  throw new Error(`criação recusada (HTTP ${created.status}): ${publish.error ?? ''} ${publish.details ? JSON.stringify(publish.details) : ''}${hint}`);
}
const { versionId, finalizeUrl, uploads = [], skipped = [] } = publish.upload;
console.log(`${updating ? 'atualizando' : 'criado'} ${publish.slug ?? slug}: ${uploads.length} para enviar, ${skipped.length} já no servidor`);

let failed = 0;
let sent = 0;
const queue = [...uploads];
await Promise.all(
  Array.from({ length: 6 }, async () => {
    for (let item = queue.shift(); item; item = queue.shift()) {
      const bytes = local.get(item.path);
      let ok = false;
      for (let attempt = 0; attempt < 3 && !ok; attempt += 1) {
        try {
          const res = await fetch(item.url, { method: item.method ?? 'PUT', headers: item.headers ?? {}, body: bytes });
          ok = res.ok;
          if (!ok && attempt === 2) console.log(`falha no envio de ${item.path}: HTTP ${res.status}`);
        } catch (error) {
          if (attempt === 2) console.log(`falha no envio de ${item.path}: ${error.message}`);
        }
      }
      if (ok) sent += 1;
      else failed += 1;
    }
  }),
);
if (failed) throw new Error(`${failed} arquivo(s) não enviados; o site não foi finalizado.`);
console.log(`${sent} arquivos enviados`);

// A finalização é idempotente: repete enquanto o servidor ainda estiver processando.
let final;
const deadline = Date.now() + 15 * 60 * 1000;
for (;;) {
  const res = await fetch(finalizeUrl, { method: 'POST', headers, body: JSON.stringify({ versionId }) });
  final = await res.json().catch(() => ({}));
  if (res.ok && !final.error) break;
  if (final.code === 'finalize_in_flight' && Date.now() < deadline) {
    await new Promise((r) => setTimeout(r, (final.retryAfter ?? 3) * 1000));
    continue;
  }
  throw new Error(`finalização falhou (HTTP ${res.status}): ${final.error ?? JSON.stringify(final).slice(0, 200)}`);
}

const liveSlug = publish.slug ?? slug;
const entry = { ...(prior ?? {}), siteUrl: publish.siteUrl ?? final.siteUrl ?? prior?.siteUrl };
const liveVersion = final.versionId ?? final.currentVersionId ?? versionId;
if (liveVersion) entry.versionId = liveVersion;
if (publish.claimToken) entry.claimToken = publish.claimToken;
if (publish.claimUrl) entry.claimUrl = publish.claimUrl;
if (publish.expiresAt ?? final.expiresAt) entry.expiresAt = publish.expiresAt ?? final.expiresAt;
state.publishes[liveSlug] = entry;
state.current = liveSlug;
mkdirSync('.herenow', { recursive: true });
writeFileSync(STATE_FILE, JSON.stringify(state, null, 2));

console.log(`publish_result.auth_mode=${apiKey ? 'authenticated' : 'anonymous'}`);
console.log(`publish_result.site_url=${entry.siteUrl}`);
if (final.primaryUrl && final.primaryUrl !== entry.siteUrl) console.log(`publish_result.primary_url=${final.primaryUrl}`);
if (!apiKey && entry.claimUrl) console.log(`publish_result.claim_url=${entry.claimUrl}`);
if (entry.expiresAt) console.log(`publish_result.expires_at=${entry.expiresAt}`);
if (final.unchanged) console.log('publish_result.unchanged=true');
for (const warning of final.warnings ?? []) console.log(`publish_result.warning=${typeof warning === 'string' ? warning : JSON.stringify(warning)}`);
