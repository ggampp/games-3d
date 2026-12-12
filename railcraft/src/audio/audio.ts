// Áudio em quatro vias: motor, rodas, ambiente e interface. Só começa depois de um
// gesto do jogador. A carga modula o motor; a distância percorrida dispara as juntas.

import { clamp } from '../core/math';
import type { Train } from '../sim/train';

const FILES = [
  'motor_diesel',
  'motor_vapor',
  'rodagem',
  'ambiente',
  'junta',
  'apito_diesel',
  'apito_vapor',
  'sino',
  'freio',
  'agulha',
  'batente',
  'engate',
  'clique',
  'confirma',
  'erro',
  'estacao',
  'foto',
  'ferramenta',
] as const;
export type SoundId = (typeof FILES)[number];

interface TrainVoice {
  engine: AudioBufferSourceNode | null;
  engineGain: GainNode;
  roll: AudioBufferSourceNode | null;
  rollGain: GainNode;
  out: GainNode;
  kind: string;
  lastJoint: number;
  bellTimer: number;
  brakeCooldown: number;
}

const JOINT_SPACING = 12.5;

export class AudioEngine {
  private ctx: AudioContext | null = null;
  private buffers = new Map<string, AudioBuffer>();
  private master!: GainNode;
  private world!: GainNode;
  private cabFilter!: BiquadFilterNode;
  private buses!: { motor: GainNode; rodas: GainNode; ambiente: GainNode; interface: GainNode };
  private voices = new Map<string, TrainVoice>();
  private ambience: AudioBufferSourceNode | null = null;
  muted = false;
  volume = 0.8;
  started = false;

  /** Chamar a partir de um gesto do jogador (clique, tecla). */
  async start(): Promise<void> {
    if (this.started) {
      void this.ctx?.resume();
      return;
    }
    this.started = true;
    const Ctx = window.AudioContext ?? (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    const ctx = new Ctx();
    this.ctx = ctx;
    this.master = ctx.createGain();
    this.master.gain.value = this.muted ? 0 : this.volume;
    const comp = ctx.createDynamicsCompressor();
    comp.threshold.value = -14;
    comp.ratio.value = 4;
    this.master.connect(comp).connect(ctx.destination);
    // Dentro da cabine os agudos do mundo são filtrados.
    this.cabFilter = ctx.createBiquadFilter();
    this.cabFilter.type = 'lowpass';
    this.cabFilter.frequency.value = 18000;
    this.world = ctx.createGain();
    this.world.connect(this.cabFilter).connect(this.master);
    const bus = (gain: number, dest: AudioNode): GainNode => {
      const g = ctx.createGain();
      g.gain.value = gain;
      g.connect(dest);
      return g;
    };
    this.buses = {
      motor: bus(0.9, this.world),
      rodas: bus(0.9, this.world),
      ambiente: bus(0.5, this.world),
      interface: bus(0.8, this.master),
    };
    await Promise.all(
      FILES.map(async (name) => {
        try {
          const res = await fetch(`./audio/${name}.mp3`);
          if (!res.ok) return;
          this.buffers.set(name, await ctx.decodeAudioData(await res.arrayBuffer()));
        } catch {
          // Sem o arquivo, o som correspondente apenas não toca.
        }
      }),
    );
    this.ambience = this.loop('ambiente', this.buses.ambiente, 1);
  }

  private loop(name: string, dest: AudioNode, rate: number): AudioBufferSourceNode | null {
    const buffer = this.buffers.get(name);
    if (!this.ctx || !buffer) return null;
    const src = this.ctx.createBufferSource();
    src.buffer = buffer;
    src.loop = true;
    src.playbackRate.value = rate;
    src.connect(dest);
    src.start(0, Math.random() * buffer.duration);
    return src;
  }

  private shot(name: SoundId, dest: AudioNode, gain = 1, rate = 1): void {
    const buffer = this.buffers.get(name);
    if (!this.ctx || !buffer) return;
    const src = this.ctx.createBufferSource();
    src.buffer = buffer;
    src.playbackRate.value = rate;
    const g = this.ctx.createGain();
    g.gain.value = gain;
    src.connect(g).connect(dest);
    src.start();
  }

  /** Retorno sonoro dos menus: continua ativo com a simulação em pausa. */
  ui(name: 'clique' | 'confirma' | 'erro' | 'foto' | 'ferramenta'): void {
    if (this.ctx) this.shot(name, this.buses.interface, name === 'clique' ? 0.5 : 0.7);
  }

  /** Sons pontuais do mundo (agulha, batente, sino da estação). */
  world3d(name: 'agulha' | 'batente' | 'estacao' | 'engate', gain = 0.8): void {
    if (this.ctx) this.shot(name, this.buses.rodas, gain);
  }

  horn(train: Train, proximity: number): void {
    if (!this.ctx) return;
    this.shot(train.loco.traction === 'vapor' ? 'apito_vapor' : 'apito_diesel', this.buses.motor, 0.25 + 0.75 * proximity);
  }

  setMuted(muted: boolean): void {
    this.muted = muted;
    if (this.ctx) this.master.gain.setTargetAtTime(muted ? 0 : this.volume, this.ctx.currentTime, 0.05);
  }

  private voice(train: Train): TrainVoice | null {
    const ctx = this.ctx;
    if (!ctx) return null;
    let v = this.voices.get(train.id);
    if (v && v.kind !== train.loco.traction) {
      v.engine?.stop();
      v.roll?.stop();
      v.out.disconnect();
      this.voices.delete(train.id);
      v = undefined;
    }
    if (!v) {
      const out = ctx.createGain();
      out.gain.value = 0;
      const engineGain = ctx.createGain();
      const rollGain = ctx.createGain();
      engineGain.gain.value = 0;
      rollGain.gain.value = 0;
      engineGain.connect(out);
      rollGain.connect(out);
      out.connect(this.buses.motor);
      v = {
        engine: this.loop(train.loco.traction === 'vapor' ? 'motor_vapor' : 'motor_diesel', engineGain, 1),
        engineGain,
        roll: this.loop('rodagem', rollGain, 1),
        rollGain,
        out,
        kind: train.loco.traction,
        lastJoint: train.odometer,
        bellTimer: 0,
        brakeCooldown: 0,
      };
      this.voices.set(train.id, v);
    }
    return v;
  }

  /**
   * Atualiza as fontes contínuas. `proximity` (0..1) atenua trens distantes da câmera;
   * em pausa a tração silencia, mas a interface continua audível.
   */
  update(dt: number, trains: Train[], proximity: (t: Train) => number, paused: boolean, inCab: boolean): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const now = ctx.currentTime;
    this.cabFilter.frequency.setTargetAtTime(inCab ? 1500 : 18000, now, 0.15);
    this.buses.ambiente.gain.setTargetAtTime(inCab ? 0.2 : 0.5, now, 0.3);
    for (const tr of trains) {
      const v = this.voice(tr);
      if (!v) continue;
      const near = clamp(proximity(tr), 0, 1);
      v.out.gain.setTargetAtTime(paused ? 0 : near, now, 0.12);
      const speed = Math.abs(tr.v);
      const ratio = speed / tr.loco.maxSpeed;
      const load = tr.emergency || tr.brake > 0 ? 0 : tr.throttle;
      if (v.engine) {
        if (tr.loco.traction === 'vapor') {
          // O ritmo das bufadas acompanha a velocidade.
          v.engine.playbackRate.setTargetAtTime(clamp(0.45 + ratio * 1.9, 0.45, 2.3), now, 0.2);
          v.engineGain.gain.setTargetAtTime(speed < 0.15 ? 0.05 : 0.3 + load * 0.55, now, 0.2);
        } else {
          v.engine.playbackRate.setTargetAtTime(0.85 + load * 0.5 + ratio * 0.35, now, 0.35);
          v.engineGain.gain.setTargetAtTime(0.3 + load * 0.55, now, 0.25);
        }
      }
      if (v.roll) {
        v.roll.playbackRate.setTargetAtTime(0.6 + ratio * 0.9, now, 0.2);
        v.rollGain.gain.setTargetAtTime(clamp(ratio * 1.5, 0, 0.75), now, 0.2);
      }
      if (paused) continue;
      // Juntas dos trilhos disparadas pela distância percorrida.
      if (tr.odometer - v.lastJoint >= JOINT_SPACING) {
        v.lastJoint = tr.odometer;
        if (near > 0.05) this.shot('junta', this.buses.rodas, near * clamp(0.25 + ratio, 0.25, 0.8), 0.92 + Math.random() * 0.16);
      }
      v.brakeCooldown -= dt;
      if (speed > 0.4 && speed < 4.5 && tr.accel < -0.45 && v.brakeCooldown <= 0 && near > 0.1) {
        v.brakeCooldown = 5;
        this.shot('freio', this.buses.rodas, near * 0.5);
      }
      if (tr.bell) {
        v.bellTimer -= dt;
        if (v.bellTimer <= 0) {
          v.bellTimer = 3.3;
          this.shot('sino', this.buses.motor, near * 0.7);
        }
      } else {
        v.bellTimer = 0;
      }
    }
    for (const [id, v] of this.voices) {
      if (!trains.some((t) => t.id === id)) {
        v.engine?.stop();
        v.roll?.stop();
        v.out.disconnect();
        this.voices.delete(id);
      }
    }
    void this.ambience;
  }
}
