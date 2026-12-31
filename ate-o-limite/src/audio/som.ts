import type { Classe } from '../drive/carros.ts';
import { clamp, damp } from '../core/util.ts';

interface Item { arquivo: string; laco: boolean; segundos: number; texto?: string; /** Numa música, o segundo em que a voz entra. */ entra?: number }
type Barra = 'motor' | 'efeitos' | 'voz' | 'musica';
export interface Volumes { geral: number; motor: number; efeitos: number; voz: number; musica: number }

const BASE = import.meta.env.BASE_URL + 'audio/';

/** Mixer do jogo. Carrega o essencial primeiro e as falas quando forem pedidas. */
export class Som {
  private ctx: AudioContext | null = null;
  private saida!: GainNode; private abafa!: BiquadFilterNode;
  private barras = {} as Record<Barra, GainNode>;
  private man: Record<string, Item[]> = {};
  private buf = new Map<string, Promise<AudioBuffer | null>>();
  private ultimo = new Map<string, number>();
  private lacos = new Map<string, { g: GainNode; s: AudioBufferSourceNode | null; alvo: number; tom: number }>();
  private vol: Volumes = { geral: 0.8, motor: 0.7, efeitos: 0.9, voz: 1, musica: 0.5 };
  mudo = new URLSearchParams(location.search).has('mudo');
  private falando = 0;
  private musica: HTMLAudioElement | null = null; private faixa = '';
  /** O aparelho de rádio: um só, porque o iPhone libera o som de cada um em separado, no primeiro toque. */
  private rad: HTMLAudioElement | null = null; private noAr: { arquivo: string; de: number; seg: number } | null = null; private parado = false; private baixa = 0;
  private classe: Classe = 'velocidade';
  private marcha = 0; private rpm = 0;

  async prepara() { this.man = await fetch(BASE + 'manifesto.json').then((r) => r.json()).catch(() => ({})); }

  /** O navegador só deixa tocar depois de um gesto. */
  acorda() {
    if (this.mudo) return;
    if (this.ctx) { void this.ctx.resume(); if (this.noAr && this.rad!.paused && !this.rad!.ended && !this.parado) void this.rad!.play().catch(() => {}); return; }
    const c = (this.ctx = new AudioContext()), lim = c.createDynamicsCompressor();
    lim.threshold.value = -8; lim.ratio.value = 8;
    this.saida = c.createGain(); this.abafa = c.createBiquadFilter(); this.abafa.type = 'lowpass'; this.abafa.frequency.value = 20000;
    for (const b of ['motor', 'efeitos'] as const) { this.barras[b] = c.createGain(); this.barras[b].connect(this.abafa); }
    for (const b of ['voz', 'musica'] as const) { this.barras[b] = c.createGain(); this.barras[b].connect(this.saida); }
    this.abafa.connect(this.saida); this.saida.connect(lim); lim.connect(c.destination);
    this.volumes(this.vol);
    for (const n of ['batida_forte', 'batida_media', 'batida_leve', 'vidro_quebra', 'peca_cai', 'grave_impacto', 'tempo_impacto', 'turbo_liga', 'explosao', 'passa_raspando']) (this.man[n] ?? []).forEach((i) => void this.carrega(i.arquivo));
    this.rad = new Audio(); this.rad.preload = 'auto'; if (this.noAr) this.sintoniza(); else { const z = this.man.radio_sintoniza?.[0]; if (z) { this.rad.src = BASE + z.arquivo; this.rad.volume = 0; void this.rad.play().catch(() => {}); } }
    if (this.faixa) { const f = this.faixa; this.faixa = ''; this.toca(f); }
  }
  volumes(v: Volumes) {
    this.vol = v;
    if (!this.ctx) return;
    this.saida.gain.value = v.geral;
    for (const b of ['motor', 'efeitos', 'voz', 'musica'] as const) this.barras[b].gain.value = v[b];
    this.nivela();
  }
  /** Música e rádio no volume certo: mais baixas enquanto alguém fala. */
  private nivela() { const v = clamp(this.vol.geral * this.vol.musica * (this.baixa ? 0.28 : 1), 0, 1); if (this.musica) this.musica.volume = v; if (this.rad && this.noAr) this.rad.volume = v; }
  private sintoniza() { const r = this.rad, n = this.noAr; if (!r || !n) return; r.src = BASE + n.arquivo; r.currentTime = n.de; this.nivela(); if (!this.parado) void r.play().catch(() => {}); }
  /** Dados de uma música da rádio. */
  dados(nome: string) { const i = this.man[nome]?.[0]; return i ? { segundos: i.segundos, entra: i.entra ?? 0, texto: i.texto ?? '' } : null; }
  poeRadio(nome: string, de: number) { const i = this.man[nome]?.[0]; if (!i) return; this.noAr = { arquivo: i.arquivo, de, seg: i.segundos }; this.sintoniza(); }
  tiraRadio() { this.noAr = null; this.rad?.pause(); }
  /** Em que segundo a rádio está, ou nada enquanto a música não chega. */
  ondeRadio() { const r = this.rad, n = this.noAr; return !r || !n ? null : r.ended ? n.seg : r.paused || r.readyState < 2 ? null : r.currentTime; }
  private carrega(a: string) {
    let p = this.buf.get(a);
    if (!p) this.buf.set(a, (p = fetch(BASE + a).then((r) => r.arrayBuffer()).then((b) => this.ctx!.decodeAudioData(b)).catch(() => null)));
    return p;
  }
  pausa(sim: boolean) { this.parado = sim; if (this.ctx) void (sim ? this.ctx.suspend() : this.ctx.resume()); for (const a of [this.musica, this.noAr && !this.rad?.ended ? this.rad : null]) if (a) { if (sim) a.pause(); else void a.play().catch(() => {}); } }

  /** O jogo saiu da frente: outro aplicativo, outra aba ou a tela apagada. */
  esconde(sim: boolean) { if (this.ctx) this.pausa(sim); }

  /** Som único. `dist` em metros abaixa o volume; `tom` muda a velocidade. */
  um(nome: string, o: { vol?: number; tom?: number; dist?: number; pan?: number; barra?: Barra; espera?: number } = {}) {
    const l = this.man[nome];
    if (!this.ctx || !l?.length) return;
    const t = this.ctx.currentTime, k = this.ultimo.get(nome) ?? -9;
    if (t - k < (o.espera ?? 0.05)) return;
    const v = (o.vol ?? 1) / (1 + ((o.dist ?? 0) / 28) ** 1.6);
    if (v < 0.02) return;
    this.ultimo.set(nome, t);
    void this.carrega(l[Math.floor(Math.random() * l.length)].arquivo).then((b) => {
      if (!b || !this.ctx) return;
      const s = this.ctx.createBufferSource(), g = this.ctx.createGain(), p = this.ctx.createStereoPanner();
      s.buffer = b; s.playbackRate.value = (o.tom ?? 1) * (0.94 + Math.random() * 0.12); g.gain.value = v; p.pan.value = clamp(o.pan ?? 0, -0.8, 0.8);
      s.connect(g).connect(p).connect(this.barras[o.barra ?? 'efeitos']); s.start();
    });
  }

  /** Apito curto, feito na hora: a contagem da largada. */
  bip(tom: number, seg = 0.14) {
    if (!this.ctx) return; const c = this.ctx, o = c.createOscillator(), g = c.createGain(), t = c.currentTime;
    o.type = 'triangle'; o.frequency.value = tom; g.gain.setValueAtTime(0.32, t); g.gain.exponentialRampToValueAtTime(0.001, t + seg); o.connect(g).connect(this.barras.efeitos); o.start(); o.stop(t + seg);
  }

  /** Fala do narrador ou da rádio. Uma por vez; devolve o texto para a legenda. */
  fala(nome: string, prioridade = false): { texto: string; seg: number } | null {
    const l = this.man[nome], agora = performance.now() / 1000;
    if (!l?.length || (agora < this.falando && !prioridade)) return null;
    const i = l[Math.floor(Math.random() * l.length)];
    this.falando = agora + i.segundos + 0.15;
    if (this.ctx) void this.carrega(i.arquivo).then((b) => {
      if (!b || !this.ctx) return;
      this.voz?.stop(); const s = (this.voz = this.ctx.createBufferSource()); s.buffer = b;
      const g = this.ctx.createGain(); g.gain.value = 1.25; s.connect(g);
      if (/^(rock|samba)_/.test(nome)) { const hp = this.ctx.createBiquadFilter(), lp = this.ctx.createBiquadFilter(); hp.type = 'highpass'; hp.frequency.value = 140; lp.type = 'lowpass'; lp.frequency.value = 8500; g.connect(hp).connect(lp).connect(this.barras.voz); } else g.connect(this.barras.voz);
      s.start();
      const vez = ++this.baixa; this.nivela(); setTimeout(() => { if (this.baixa === vez) { this.baixa = 0; this.nivela(); } }, i.segundos * 1000 + 200);
    });
    return { texto: i.texto ?? '', seg: i.segundos };
  }
  private voz: AudioBufferSourceNode | null = null;
  cala() { this.voz?.stop(); this.voz = null; this.falando = 0; this.baixa = 0; this.nivela(); }

  laco(nome: string, vol: number, tom = 1, barra: Barra = 'efeitos') {
    let l = this.lacos.get(nome);
    if (!l) {
      if (!this.ctx || vol < 0.01 || !this.man[nome]?.length) return;
      l = { g: this.ctx.createGain(), s: null, alvo: 0, tom: 1 };
      l.g.gain.value = 0; l.g.connect(this.barras[barra]);
      this.lacos.set(nome, l);
      const q = l;
      void this.carrega(this.man[nome][0].arquivo).then((b) => { if (!b || !this.ctx) return; const s = this.ctx.createBufferSource(); s.buffer = b; s.loop = true; s.connect(q.g); s.start(0, Math.random() * b.duration); q.s = s; });
    }
    l.alvo = vol; l.tom = tom;
  }

  /** Motor: três gravações por família, misturadas pela rotação, com marchas de mentira. */
  motor(classe: Classe, v: number, vmax: number, acel: boolean, turbo: boolean, noChao: boolean, dt: number) {
    if (classe !== this.classe) { for (const r of ['lenta', 'media', 'alta']) this.laco(`motor_${this.classe}_${r}`, 0, 1, 'motor'); this.classe = classe; }
    const M = 5, x = clamp(Math.abs(v) / vmax, 0, 1.4) * M;
    let m = Math.min(M - 1, Math.floor(x));
    if (m < this.marcha && x > this.marcha - 0.25) m = this.marcha;
    this.marcha = m;
    const alvo = clamp((m === 0 ? x : 0.42 + (x - m) * 0.58) * (acel ? 1 : 0.8) + (noChao ? 0 : 0.25), 0.02, 1.15);
    this.rpm = damp(this.rpm, alvo, 9, dt);
    const r = this.rpm, a = clamp(1 - r / 0.38, 0, 1), c = clamp((r - 0.5) / 0.35, 0, 1), b = clamp(1 - a - c, 0, 1), g = acel ? 1 : 0.55;
    this.laco(`motor_${classe}_lenta`, a * 0.7, 0.85 + r * 0.9, 'motor'); this.laco(`motor_${classe}_media`, b * 0.75 * g, 0.72 + r * 0.75, 'motor'); this.laco(`motor_${classe}_alta`, c * 0.7 * g, 0.6 + r * 0.55, 'motor');
    this.laco('turbo_laco', turbo ? 0.55 : 0, 1, 'motor');
  }
  silencia() { for (const l of this.lacos.values()) l.alvo = 0; }

  passo(dt: number, escala: number) {
    if (!this.ctx) return;
    const lento = clamp(escala, 0.25, 1);
    this.abafa.frequency.value = damp(this.abafa.frequency.value, escala < 0.8 ? 900 : 20000, escala < 0.8 ? 14 : 5, dt);
    for (const l of this.lacos.values()) { l.g.gain.value = damp(l.g.gain.value, l.alvo, 11, dt); if (l.s) l.s.playbackRate.value = damp(l.s.playbackRate.value, l.tom * (0.45 + 0.55 * lento), 14, dt); }
  }

  toca(nome: string) {
    if (nome === this.faixa) return;
    this.faixa = nome;
    if (!this.ctx) return;
    const velha = this.musica;
    if (velha) { let v = velha.volume; const t = setInterval(() => { v -= 0.05; if (v <= 0) { clearInterval(t); velha.pause(); } else velha.volume = v; }, 50); }
    this.musica = null;
    const i = this.man[`musica_${nome}`]?.[0];
    if (!i) return;
    const a = new Audio(BASE + i.arquivo); a.loop = true;
    this.musica = a; this.nivela(); if (!this.parado) void a.play().catch(() => {});
  }
}
