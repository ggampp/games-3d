// Som do mundo aberto: trens por distância, ambiente por lugar, música, vozes e interface.
// Só começa depois de um gesto do jogador.

import { clamp } from '../core/math';
import type { TrainUnit } from './sim';

const SHOTS = ['junta', 'apito_diesel', 'apito_vapor', 'apito_eletrico', 'freio', 'clique', 'confirma', 'erro', 'estacao', 'obra', 'dinheiro', 'missao', 'demolir', 'descarrilho', 'portas'];
const LOOPS = ['motor_diesel', 'motor_vapor', 'motor_eletrico', 'rodagem', 'ambiente', 'cidade', 'agua', 'chuva', 'plataforma'];
const MUSIC = ['musica_viagem', 'musica_serra', 'musica_noite'];

interface Voice {
  engine: AudioBufferSourceNode | null;
  eg: GainNode;
  roll: AudioBufferSourceNode | null;
  rg: GainNode;
  out: GainNode;
  pan: StereoPannerNode;
  kind: string;
  joint: number;
  brake: number;
}

export interface Prefs {
  muted: boolean;
  master: number;
  music: number;
  voice: number;
}

export class Sound {
  private ctx: AudioContext | null = null;
  private buf = new Map<string, AudioBuffer>();
  private master!: GainNode;
  private world!: GainNode;
  private uiBus!: GainNode;
  private cab!: BiquadFilterNode;
  private beds = new Map<string, GainNode>();
  private voices = new Map<number, Voice>();
  private music = new Audio();
  private talk = new Audio();
  private track = -1;
  prefs: Prefs = { muted: false, master: 0.8, music: 0.45, voice: 0.95 };
  started = false;
  scene: 'menu' | 'jogo' = 'menu';

  async start(): Promise<void> {
    if (this.started) {
      if (this.asleep) return;
      if (this.ctx?.state === 'suspended') void this.ctx.resume();
      if (this.music.paused && this.music.src) this.music.play().catch(() => {});
      return;
    }
    this.started = true;
    const ctx = new AudioContext();
    this.ctx = ctx;
    const gain = (v: number, to: AudioNode): GainNode => {
      const g = ctx.createGain();
      g.gain.value = v;
      g.connect(to);
      return g;
    };
    const comp = ctx.createDynamicsCompressor();
    comp.threshold.value = -14;
    comp.connect(ctx.destination);
    this.master = gain(0, comp);
    this.cab = ctx.createBiquadFilter();
    this.cab.type = 'lowpass';
    this.cab.frequency.value = 18000;
    this.cab.connect(this.master);
    this.world = gain(0.9, this.cab);
    this.uiBus = gain(0.8, this.master);
    this.music.addEventListener('ended', () => this.nextTrack());
    this.apply();
    this.nextTrack();
    await Promise.all([...SHOTS, ...LOOPS].map(async (n) => {
      try {
        const r = await fetch(`./audio/${n}.mp3`);
        if (r.ok && r.headers.get('content-type')?.startsWith('audio')) this.buf.set(n, await ctx.decodeAudioData(await r.arrayBuffer()));
      } catch {
        // Sem o arquivo, só este som falta.
      }
    }));
    for (const n of ['ambiente', 'cidade', 'agua', 'chuva', 'plataforma']) {
      const g = gain(0, this.world);
      if (this.loop(n, g)) this.beds.set(n, g);
    }
  }

  private asleep = false;
  private talking = false;
  /** Jogo fora da frente: nada toca até voltar. */
  sleep(on: boolean): void {
    if (this.asleep === on) return;
    this.asleep = on;
    if (!this.started) return;
    if (on) {
      this.talking = !this.talk.paused && !this.talk.ended;
      this.music.pause();
      this.talk.pause();
      void this.ctx?.suspend();
    } else {
      void this.ctx?.resume();
      this.music.play().catch(() => {});
      if (this.talking && this.talk.src) this.talk.play().catch(() => {});
    }
  }

  private loop(n: string, to: AudioNode): AudioBufferSourceNode | null {
    const b = this.buf.get(n);
    if (!this.ctx || !b) return null;
    const s = this.ctx.createBufferSource();
    s.buffer = b;
    s.loop = true;
    s.connect(to);
    s.start(0, Math.random() * b.duration);
    return s;
  }

  private shot(n: string, to: AudioNode, v = 1, rate = 1): void {
    const b = this.buf.get(n);
    if (!this.ctx || !b) return;
    const s = this.ctx.createBufferSource();
    s.buffer = b;
    s.playbackRate.value = rate;
    const g = this.ctx.createGain();
    g.gain.value = v;
    s.connect(g).connect(to);
    s.start();
  }

  ui(n: string, v = 0.7): void {
    if (this.ctx) this.shot(n, this.uiBus, n === 'clique' ? 0.4 : v);
  }
  at(n: string, near: number, v = 0.8): void {
    if (this.ctx && near > 0.03) this.shot(n, this.world, v * near, 0.95 + Math.random() * 0.1);
  }
  horn(t: TrainUnit, near: number): void {
    if (this.ctx) this.shot(`apito_${t.model.traction}`, this.world, 0.15 + 0.7 * near);
  }

  apply(): void {
    const p = this.prefs;
    if (this.ctx) this.master.gain.setTargetAtTime(p.muted ? 0 : p.master, this.ctx.currentTime, 0.05);
    this.music.volume = p.muted ? 0 : clamp(p.master * p.music * (this.talk.src && !this.talk.paused && !this.talk.ended ? 0.35 : 1), 0, 1);
    this.talk.volume = p.muted ? 0 : clamp(p.master * p.voice, 0, 1);
  }

  private nextTrack(): void {
    const n = this.scene === 'menu' ? 0 : (this.track + 1) % MUSIC.length;
    this.track = n;
    this.music.src = `./audio/${MUSIC[n]}.mp3`;
    this.music.play().catch(() => {});
  }

  speak(file: string): void {
    this.hush();
    if (!this.started) return;
    this.talk.src = `./audio/vozes/${file}.mp3`;
    this.talk.onended = () => this.apply();
    this.talk.play().then(() => this.apply()).catch(() => {});
  }
  hush(): void {
    this.talk.pause();
    this.talk.removeAttribute('src');
    this.apply();
  }

  update(dt: number, trains: Iterable<TrainUnit>, near: (t: TrainUnit) => { v: number; pan: number }, bed: Record<string, number>, paused: boolean, inCab: boolean): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const now = ctx.currentTime;
    this.cab.frequency.setTargetAtTime(inCab ? 1700 : 18000, now, 0.15);
    for (const [n, g] of this.beds) g.gain.setTargetAtTime(clamp(bed[n] ?? 0, 0, 1) * (inCab ? 0.4 : 1), now, 0.5);
    const alive = new Set<number>();
    for (const t of trains) {
      const q = near(t);
      if (q.v < 0.02 || t.state === 'deposito') continue;
      alive.add(t.id);
      let v = this.voices.get(t.id);
      if (!v) {
        const out = ctx.createGain();
        const pan = ctx.createStereoPanner();
        const eg = ctx.createGain();
        const rg = ctx.createGain();
        out.gain.value = eg.gain.value = rg.gain.value = 0;
        eg.connect(out);
        rg.connect(out);
        out.connect(pan).connect(this.world);
        v = { engine: this.loop(`motor_${t.model.traction}`, eg), eg, roll: this.loop('rodagem', rg), rg, out, pan, kind: t.model.traction, joint: t.odometer, brake: 0 };
        this.voices.set(t.id, v);
      }
      const r = t.v / t.model.vmax;
      const load = clamp(t.accel / t.model.accel, 0, 1);
      v.out.gain.setTargetAtTime(paused ? 0 : q.v, now, 0.12);
      v.pan.pan.setTargetAtTime(q.pan * 0.7, now, 0.1);
      if (v.engine) {
        const steam = v.kind === 'vapor';
        v.engine.playbackRate.setTargetAtTime(steam ? clamp(0.45 + r * 1.8, 0.45, 2.3) : 0.82 + load * 0.45 + r * 0.4, now, 0.3);
        v.eg.gain.setTargetAtTime(steam ? (t.v < 0.2 ? 0.05 : 0.3 + load * 0.5) : 0.26 + load * 0.5, now, 0.25);
      }
      if (v.roll) {
        v.roll.playbackRate.setTargetAtTime(0.6 + r * 0.9, now, 0.2);
        v.rg.gain.setTargetAtTime(clamp(t.v / 22, 0, 0.8), now, 0.2);
      }
      if (paused) continue;
      if (t.odometer - v.joint > 13) {
        v.joint = t.odometer;
        this.shot('junta', this.world, q.v * clamp(0.2 + r, 0.2, 0.7), 0.92 + Math.random() * 0.16);
      }
      v.brake -= dt;
      if (t.v > 0.4 && t.v < 4.5 && t.accel < -0.4 && v.brake <= 0 && q.v > 0.12) {
        v.brake = 6;
        this.shot('freio', this.world, q.v * 0.45);
      }
    }
    for (const [id, v] of this.voices) if (!alive.has(id)) {
      v.engine?.stop();
      v.roll?.stop();
      v.pan.disconnect();
      this.voices.delete(id);
    }
  }

  silence(): void {
    for (const v of this.voices.values()) {
      v.engine?.stop();
      v.roll?.stop();
      v.pan.disconnect();
    }
    this.voices.clear();
    for (const g of this.beds.values()) g.gain.value = 0;
    this.hush();
  }
}
