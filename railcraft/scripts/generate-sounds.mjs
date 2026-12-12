// Gera os efeitos sonoros de Linha da Serra pela API do ElevenLabs.
// Uso: npm run sons   (lê ELEVENLABS_API_KEY do ambiente; pula arquivos já existentes)
import { existsSync, mkdirSync, writeFileSync } from 'node:fs';

const OUT = 'public/audio';
// id: [duração em s, laço?, descrição]
const effects = {
  motor_diesel: [8, true, 'Steady low idle rumble of a vintage diesel-electric locomotive engine, constant even throb, seamless loop, close interior-exterior perspective'],
  motor_vapor: [4, true, 'Steam locomotive chuffing at a steady moderate even rhythm, four evenly spaced exhaust beats, seamless loop'],
  rodagem: [6, true, 'Continuous smooth rolling rumble of steel train wheels on rails at constant speed, no clacks, no squeal, seamless loop'],
  ambiente: [14, true, 'Calm tropical countryside morning ambience, gentle breeze in trees, a few distant songbirds, soft and sparse, seamless loop'],
  junta: [0.6, false, 'Single short ka-chunk of steel train wheels passing a rail joint, tight dry mechanical clack'],
  apito_diesel: [2.6, false, 'Vintage diesel locomotive two-chime air horn, one long confident blast'],
  apito_vapor: [2.8, false, 'Steam locomotive whistle, one long warm rising blast'],
  sino: [3.2, false, 'Brass locomotive bell ringing four evenly spaced clear dings'],
  freio: [2.2, false, 'Train brake shoes squealing softly as a train slows to a stop, short metallic screech fading out'],
  agulha: [0.9, false, 'Heavy railway switch lever thrown, metallic clunk followed by a short rail blade clack'],
  batente: [0.9, false, 'Soft heavy thud of a slow train touching a wooden buffer stop, dull bump with small metal rattle'],
  engate: [0.8, false, 'Railway couplers clanking together once, short heavy steel clank'],
  clique: [0.5, false, 'Single soft wooden toggle switch click, tiny tactile user interface sound'],
  confirma: [0.8, false, 'Small bright brass desk bell ding, pleasant short confirmation chime'],
  erro: [0.5, false, 'Short dull muted wooden knock, low soft blocked user interface sound'],
  estacao: [2.4, false, 'Railway station hand bell rung three times briskly, bright brass tone'],
  foto: [0.6, false, 'Vintage camera shutter click, single crisp mechanical snap'],
  ferramenta: [0.6, false, 'Small wooden block set down on a wooden workbench, soft tap'],
};

const key = process.env.ELEVENLABS_API_KEY;
if (!key) throw Error('ELEVENLABS_API_KEY ausente');
mkdirSync(OUT, { recursive: true });

async function generate(body) {
  return fetch('https://api.elevenlabs.io/v1/sound-generation', {
    method: 'POST',
    headers: { 'xi-api-key': key, 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(120000),
  });
}

let failures = 0;
for (const [name, [duration_seconds, loop, prompt]] of Object.entries(effects)) {
  const path = `${OUT}/${name}.mp3`;
  if (existsSync(path)) continue;
  const text = prompt + (loop ? '.' : '. Immediate onset.') + ' Isolated, no voices, no music.';
  const base = { text, duration_seconds, prompt_influence: 0.7 };
  try {
    let response = await generate(loop ? { ...base, loop: true, model_id: 'eleven_text_to_sound_v2' } : base);
    if (!response.ok && loop) response = await generate(base);
    if (!response.ok) {
      const error = await response.json().catch(() => ({}));
      throw Error('HTTP ' + response.status + ' ' + (error.detail?.status || error.detail?.message || ''));
    }
    if (!response.headers.get('content-type')?.startsWith('audio/')) throw Error('resposta sem áudio');
    writeFileSync(path, new Uint8Array(await response.arrayBuffer()));
    console.log('ok', name);
  } catch (error) {
    failures += 1;
    console.log('falhou', name, String(error.message || error));
  }
}
console.log(failures ? `concluído com ${failures} falha(s)` : 'concluído');
