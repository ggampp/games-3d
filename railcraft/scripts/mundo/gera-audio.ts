// Vozes, efeitos e músicas do mundo aberto, pela API do ElevenLabs.
// Uso: npm run audio:mundo   (lê ELEVENLABS_API_KEY; pula o que já existe)
import { existsSync, mkdirSync, writeFileSync } from 'node:fs';
import { CAMPAIGN_SEED, World } from '../../src/mundo/gera';
import { MISSIONS, NEWS, Speaker } from '../../src/mundo/missoes';

const key = process.env.ELEVENLABS_API_KEY;
if (!key) throw Error('ELEVENLABS_API_KEY ausente');
const names = new World(CAMPAIGN_SEED).cities.map((c) => c.name);
const VOICE: Record<Speaker, string> = {
  aurelia: 'fs3nd19KF2GO2hLTzkBm', // Lucinda
  anselmo: '362PVGN0qz9gh4Hb4qdA', // Jairo Moraes
  tonico: 'qPfM2laM0pRL4rrZtBGl', // Sandro Dutra
  helena: '0cbJtWrvYRsXFL9VQf9b', // Rebeca
};
const FX: Record<string, [number, boolean, string]> = {
  apito_eletrico: [2.2, false, 'Modern electric passenger train horn, smooth two-tone chord, one confident blast'],
  obra: [1.8, false, 'Railway construction finishing hit: two hammer strikes on a steel rail spike then a short gravel ballast drop'],
  dinheiro: [1.0, false, 'Vintage mechanical cash register bell with small coins, short and pleasant'],
  missao: [3.0, false, 'Short triumphant small brass band fanfare with snare flourish, warm village square feeling'],
  demolir: [1.6, false, 'Rails and wooden sleepers being pulled apart and dropped, short metallic and wood clatter'],
  descarrilho: [3.0, false, 'Train derailing at low speed: metal screech, heavy steel crash, gravel scattering, settling'],
  portas: [1.4, false, 'Passenger train doors sliding closed with a pneumatic hiss'],
  motor_eletrico: [8, true, 'Electric locomotive traction motor hum, smooth steady inverter whine with low rumble, seamless loop'],
  cidade: [16, true, 'Soft distant small city ambience from above, light traffic murmur, faint voices, a far church bell once, seamless loop'],
  agua: [12, true, 'Gentle river water flowing and small waves lapping, calm, seamless loop'],
  chuva: [12, true, 'Steady tropical rain on leaves and ground, no thunder, seamless loop'],
  plataforma: [14, true, 'Railway station platform crowd murmur, footsteps, luggage, warm indoor-outdoor ambience, unintelligible voices, seamless loop'],
};
const MUSIC: Record<string, [number, string]> = {
  musica_viagem: [120, 'Warm Brazilian instrumental for a cozy railway-building game: nylon-string guitar and viola caipira arpeggios, soft accordion melody, light brushed percussion like a gentle train rhythm, upright bass, flute counter-melody. Optimistic, relaxed, 96 bpm. Instrumental only, loop friendly.'],
  musica_serra: [120, 'Calm pastoral Brazilian choro-inspired instrumental: clarinet and seven-string guitar in slow dialogue, cavaquinho sparkles, soft strings, very light pandeiro. Mountain morning, contemplative and hopeful, 84 bpm. Instrumental only.'],
  musica_noite: [120, 'Quiet night-train instrumental: soft Rhodes piano, nylon guitar harmonics, muted trumpet far away, brushed drums imitating rails, warm double bass, bossa nova feel, 74 bpm, intimate and cozy. Instrumental only.'],
};
const post = (path: string, body: unknown): Promise<Response> =>
  fetch(`https://api.elevenlabs.io/v1/${path}`, { method: 'POST', headers: { 'xi-api-key': key, 'Content-Type': 'application/json' }, body: JSON.stringify(body), signal: AbortSignal.timeout(280_000) });

const jobs: { path: string; run: () => Promise<Response> }[] = [];
mkdirSync('public/audio/vozes', { recursive: true });
for (const m of MISSIONS) for (const [part, text] of [['inicio', m.intro], ['fim', m.outro]] as const) {
  const t = text.replace(/\{(\d)\}/g, (_, i) => names[Number(i)]);
  jobs.push({ path: `public/audio/vozes/${m.voice}_${part}.mp3`, run: async () => {
    const u = `text-to-speech/${VOICE[m.who]}?output_format=mp3_44100_96`;
    let r = await post(u, { text: t, model_id: 'eleven_v3', language_code: 'pt' });
    if (!r.ok) r = await post(u, { text: t, model_id: 'eleven_multilingual_v2' });
    return r;
  } });
}
for (const [n, q] of Object.entries(NEWS)) jobs.push({ path: `public/audio/vozes/${n}.mp3`, run: async () => {
  const u = `text-to-speech/${VOICE[q.who]}?output_format=mp3_44100_96`;
  let r = await post(u, { text: q.text, model_id: 'eleven_v3', language_code: 'pt' });
  if (!r.ok) r = await post(u, { text: q.text, model_id: 'eleven_multilingual_v2' });
  return r;
} });
for (const [n, [d, loop, prompt]] of Object.entries(FX)) jobs.push({ path: `public/audio/${n}.mp3`, run: () => post('sound-generation', { text: `${prompt}. Isolated, no music.`, duration_seconds: d, prompt_influence: 0.6, loop, model_id: 'eleven_text_to_sound_v2' }) });
for (const [n, [d, prompt]] of Object.entries(MUSIC)) jobs.push({ path: `public/audio/${n}.mp3`, run: () => post('music?output_format=mp3_44100_128', { prompt, music_length_ms: d * 1000, force_instrumental: true }) });

const only = process.argv[2];
const todo = jobs.filter((j) => !existsSync(j.path) && (!only || j.path.includes(only)));
let failed = 0;
await Promise.all([0, 1, 2].map(async () => {
  for (let j = todo.shift(); j; j = todo.shift()) {
    try {
      const r = await j.run();
      if (!r.ok) throw Error(`HTTP ${r.status} ${(await r.text()).slice(0, 200)}`);
      if (!r.headers.get('content-type')?.startsWith('audio')) throw Error('resposta sem áudio');
      writeFileSync(j.path, new Uint8Array(await r.arrayBuffer()));
      console.log('ok', j.path);
    } catch (e) {
      failed += 1;
      console.log('falhou', j.path, String((e as Error).message));
    }
  }
}));
console.log('falhas:', failed);
