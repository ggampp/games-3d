import { existsSync, writeFileSync } from 'node:fs';

// Run locally with node --env-file=.env scripts/generate-rail-sounds.js
const effects = {
  clack: [0.65, 'Two quick rhythmic ka-chunk impacts of steel train wheels passing a track joint, tight dry mechanical clatter'],
  launch: [0.9, 'Energetic upward rushing wind swoosh of a high speed train launching into the air, clean arcade game effect'],
  bigLand: [0.8, 'Heavy railway train wheels slam back onto steel tracks, sharp double impact with suspension compression and low bass'],
  gateBell: [1.45, 'Three bright metallic railway level crossing warning bell dings evenly spaced'],
  wagonAlert: [0.85, 'Industrial maintenance vehicle two distinct short reversing beeps, high then low'],
  crash: [1.6, 'Sudden train derailment crunch, heavy steel metallic impact with brief squealing rail brakes and trailing rattles'],
  point: [0.55, 'One sparkling crystal pickup chime, two quick rising bell tones, pleasant short arcade reward'],
  trophy: [2.3, 'Short upbeat brass and orchestral arcade victory fanfare with sparkling bells and final triumphant chord']
};
const key = process.env.ELEVENLABS_API_KEY;
if (!key) throw Error('ELEVENLABS_API_KEY ausente');
for (const [name, [duration_seconds, prompt]] of Object.entries(effects)) {
  const path = 'assets/audio/' + name + '.mp3';
  if (existsSync(path)) continue;
  const response = await fetch('https://api.elevenlabs.io/v1/sound-generation', {
    method: 'POST', headers: { 'xi-api-key': key, 'Content-Type': 'application/json' },
    body: JSON.stringify({ text: prompt + '. Immediate onset. Isolated, no voices or background ambience.', duration_seconds, prompt_influence: 0.75 }),
    signal: AbortSignal.timeout(90000)
  });
  if (!response.ok) {
    const error = await response.json().catch(() => ({}));
    throw Error(name + ' HTTP ' + response.status + ' ' + (error.detail?.status || ''));
  }
  if (!response.headers.get('content-type')?.startsWith('audio/')) throw Error('Resposta sem áudio');
  writeFileSync(path, new Uint8Array(await response.arrayBuffer()), {flag: 'wx'});
  console.log(name);
}
