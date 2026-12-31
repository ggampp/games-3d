// Controlador do mundo aberto: menu, partida, ferramentas de obra, tempo, salvamento e laço.

import * as THREE from 'three';
import { clamp } from '../core/math';
import { app, onde, pc, telaAcesa } from './aparelho';
import { TRAINS, consist, money } from './catalogo';
import { WorldCamera } from './cena/camera';
import { Quality, Stage3D } from './cena/palco';
import type { Lot } from './cidade';
import { CAMPAIGN_SEED, HALF, World } from './gera';
import { Anchor, Plan } from './malha';
import { MISSIONS, Missions, newMissionState } from './missoes';
import { SaveCard, SaveFile, Saves, newSaveId } from './salvos';
import { BlockPlan, STEP_S, Sim, StationPlan, TrainUnit } from './sim';
import { Prefs, Sound } from './som';
import { LEVELS, WORK_BY_ID, WorkKind } from './urbano';
import { UI } from './ui/ui';

export type Tool = 'nenhuma' | 'estacao' | 'via' | 'remover' | 'bairro';
export type Panel = null | 'construir' | 'linhas' | 'trens' | 'cidades' | 'financas' | 'missoes';

export interface Options {
  quality: Quality;
  tilt: boolean;
  shadows: boolean;
  clock: 'ciclo' | 'dia' | 'tarde' | 'noite';
  sound: Prefs;
}
const OPTIONS_KEY = 'linha-da-serra:mundo';
/** Partida a reabrir depois de o aparelho derrubar o 3D. */
const RESUME_KEY = 'linha-da-serra:retoma';

interface Undo {
  edges: number[];
  cost: number;
}

export class WorldGame {
  readonly stage: Stage3D;
  readonly cam: WorldCamera;
  readonly saves = new Saves();
  readonly sound = new Sound();
  readonly ui: UI;
  options: Options = { quality: matchMedia('(pointer: coarse)').matches ? 'economica' : 'equilibrada', tilt: true, shadows: true, clock: 'ciclo', sound: { muted: false, master: 0.8, music: 0.45, voice: 0.95 } };
  screen: 'menu' | 'carregando' | 'jogo' = 'menu';
  sim: Sim | null = null;
  missions: Missions | null = null;
  card: SaveCard | null = null;
  speed = 1;
  paused = false;
  panel: Panel = null;
  mapOpen = false;
  tool: Tool = 'nenhuma';
  size = 1;
  angle = 0.4;
  /** Direção da rua escolhida com Girar; null deixa o jogo apontar para a cidade vizinha. */
  axis: 0 | 1 | null = null;
  side: 1 | -1 = 1;
  straight = false;
  lift = 0;
  anchor: Anchor | null = null;
  plan: (Plan & { lots: number; razed: Lot[] }) | null = null;
  stationPlan: StationPlan | null = null;
  /** Tipo de quadra escolhido e a prévia dela. */
  work: WorkKind = 'casas';
  blockPlan: BlockPlan | null = null;
  hoverEdge: number | null = null;
  selected: number | null = null;
  draft: number[] | null = null;
  saving = '';
  time = 0;
  /** Hora do cenário, no relógio próprio (um dia a cada 16 min). */
  hour = 8.5;
  weather = 0;
  private weatherTo = 0;
  private weatherIn = 180;
  private undo: Undo[] = [];
  private acc = 0;
  private last = 0;
  private slow = 0;
  private dirtySave = 0;
  private pointer: { x: number; y: number; fresh: boolean; at?: THREE.Vector3 } = { x: 0, y: 0, fresh: false };
  /** O jogador usa os dedos: textos, dicas e confirmação de obra mudam. */
  touching = matchMedia('(pointer: coarse)').matches;
  private markers = new THREE.Group();
  private marker: THREE.Mesh;
  private preview: { rt: THREE.WebGLRenderTarget } | null = null;
  readonly thumbs = new Map<string, string>();

  constructor(canvas: HTMLCanvasElement) {
    this.stage = new Stage3D(canvas);
    this.cam = new WorldCamera(canvas);
    try {
      const o = JSON.parse(localStorage.getItem(OPTIONS_KEY) ?? '{}');
      this.options = { ...this.options, ...o, sound: { ...this.options.sound, ...o.sound } };
    } catch {
      // Preferências ilegíveis: ficam as de fábrica.
    }
    this.sound.prefs = this.options.sound;
    this.ui = new UI(this);
    this.marker = new THREE.Mesh(new THREE.TorusGeometry(1, 0.12, 8, 32).rotateX(Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0xffd97a, depthTest: false, transparent: true, opacity: 0.95, fog: false }));
    this.marker.renderOrder = 30;
    this.marker.visible = false;
    this.stage.scene.add(this.markers, this.marker);
    this.cam.hooks = {
      pick: (x, y) => (this.stage.ground ? this.stage.ground.pick(this.cam.rayAt(x, y).ray) : null),
      move: (x, y) => {
        this.pointer = { x, y, fresh: true };
      },
      click: (x, y, touch) => this.click(x, y, touch),
    };
    this.cam.groundAt = (x, z) => (this.stage.ground ? this.stage.ground.height(x, z) : 0);
    addEventListener('resize', () => this.fit());
    addEventListener('keydown', (e) => this.key(e));
    addEventListener('keyup', (e) => this.cam.keys.delete(e.code));
    addEventListener('blur', () => this.cam.keys.clear());
    // No toque, só o fim do gesto libera o som; por isso os três eventos, e sem parar no primeiro.
    for (const n of ['pointerup', 'click', 'keydown']) addEventListener(n, () => void this.sound.start(), true);
    addEventListener('pointerdown', (e) => {
      if (e.pointerType) this.touching = e.pointerType === 'touch';
    }, true);
    addEventListener('pagehide', () => void this.save(true));
    document.addEventListener('visibilitychange', () => this.away(document.hidden));
    // O aplicativo de Android avisa por conta própria: o navegador interno demora ou nem percebe.
    (globalThis as unknown as { __FORA__: (on: boolean) => void }).__FORA__ = (on) => this.away(on);
    // Celular com pouca memória tira a placa de vídeo do jogo: guarda, reabre e volta à mesma partida.
    canvas.addEventListener('webglcontextlost', (e) => {
      e.preventDefault();
      this.lost = true;
      const id = this.screen === 'jogo' ? this.card?.id : undefined;
      if (id) sessionStorage.setItem(RESUME_KEY, id);
      void this.save(true);
    });
    canvas.addEventListener('webglcontextrestored', () => location.reload());
    pc?.aoFechar(() => this.save(true));
    (globalThis as unknown as { __VOLTA__: () => boolean }).__VOLTA__ = () => this.back();
    // Na web, o gesto de voltar do celular fecha a janela aberta em vez de sair do jogo.
    addEventListener('popstate', () => {
      if (onde !== 'web' || !this.trapped) return;
      this.trapped = false;
      if (this.back()) this.trap();
      else history.back();
    });
    canvas.addEventListener('contextmenu', () => this.cancel());
    this.fit();
  }

  private out = false;
  /** O jogo saiu da frente (outro aplicativo, outra aba, tela apagada) ou voltou. */
  private away(on: boolean): void {
    if (this.out === on) return;
    this.out = on;
    this.sound.sleep(on);
    if (on) {
      this.cam.release();
      void this.save(true);
    } else {
      this.last = performance.now();
      void telaAcesa(this.screen === 'jogo');
    }
  }

  private lost = false;
  private trapped = false;
  private trap(): void {
    if (onde !== 'web' || this.trapped || !this.touching) return;
    this.trapped = true;
    history.pushState({ serra: 1 }, '');
  }

  async boot(): Promise<void> {
    await this.ui.showMenu();
    // Nos aplicativos o som não espera um toque.
    if (onde !== 'web') void this.sound.start();
    const resume = sessionStorage.getItem(RESUME_KEY);
    if (resume) {
      sessionStorage.removeItem(RESUME_KEY);
      void this.loadGame(resume);
    }
    this.last = performance.now();
    const loop = (): void => {
      requestAnimationFrame(loop);
      const now = performance.now();
      const dt = Math.min(0.1, (now - this.last) / 1000);
      this.last = now;
      this.frame(dt);
    };
    loop();
  }

  storeOptions(): void {
    localStorage.setItem(OPTIONS_KEY, JSON.stringify(this.options));
    this.stage.tilt = this.options.tilt;
    this.stage.shadows = this.options.shadows;
    this.stage.applyQuality(this.options.quality);
    this.sound.apply();
  }

  private fit(): void {
    this.stage.resize();
    const c = this.stage.canvas;
    this.cam.cam.aspect = (c.clientWidth || innerWidth) / (c.clientHeight || innerHeight);
  }

  // --- Partidas ------------------------------------------------------------

  async newGame(o: { company: string; mode: 'historia' | 'livre'; seed?: number; rich?: boolean }): Promise<void> {
    const seed = o.mode === 'historia' ? CAMPAIGN_SEED : o.seed ?? 1 + Math.floor(Math.random() * 99999);
    const card: SaveCard = { id: newSaveId(), company: o.company.trim() || 'Companhia Linha da Serra', seed, mode: o.mode, savedAt: Date.now(), createdAt: Date.now(), playSeconds: 0, day: 1, money: 0, carried: 0, cities: 0, chapter: '' };
    await this.open(card, null, !!o.rich);
  }

  async loadGame(id: string): Promise<void> {
    const f = await this.saves.read(id);
    if (typeof f === 'string') {
      this.ui.toast(f, 'erro');
      return;
    }
    const cards = await this.saves.list();
    await this.open({ ...f.card, thumb: cards.find((c) => c.id === id)?.thumb }, f, false);
  }

  private async open(card: SaveCard, file: SaveFile | null, rich: boolean): Promise<void> {
    this.close();
    this.screen = 'carregando';
    this.sound.scene = 'jogo';
    this.ui.loading(0, 'Medindo a serra');
    const pause = (): Promise<void> => new Promise((r) => setTimeout(r));
    await pause();
    try {
      const world = new World(card.seed);
      let t = performance.now();
      for (const f of world.build()) if (performance.now() - t > 40) {
        this.ui.loading(f * 0.12, 'Medindo a serra');
        await pause();
        t = performance.now();
      }
      const sim = new Sim(world);
      sim.company = card.company;
      if (rich) sim.free = true;
      if (file) sim.load(file.sim);
      this.stage.quality = this.options.quality;
      this.stage.tilt = this.options.tilt;
      this.stage.shadows = this.options.shadows;
      await this.stage.mount(sim, (f, text) => this.ui.loading(0.12 + f * 0.68, text));
      this.sim = sim;
      this.card = card;
      this.missions = card.mode === 'historia' || file ? new Missions(sim, file?.missions ?? newMissionState()) : new Missions(sim, { ...newMissionState(), index: MISSIONS.length });
      this.bind(sim);
      this.makeThumbs();
      this.ui.map.base = this.stage.map;
      const c = world.cities[0];
      if (file?.view) {
        this.cam.yaw = file.view.yaw;
        this.cam.go(file.view.x, file.view.z, file.view.dist, file.view.pitch, true);
      } else {
        this.cam.yaw = 0.55;
        this.cam.go(c.x, c.z, 620, 0.5, true);
      }
      this.ui.map.focus(c.x, c.z, 2);
      this.cam.update(0.016, null);
      await this.stage.warm(this.cam.cam, (f) => this.ui.loading(0.8 + f * 0.2, 'Acendendo as fornalhas'));
      this.speed = 1;
      this.paused = false;
      this.undo = [];
      this.selected = null;
      this.time = 0;
      this.hour = 8.5;
      this.screen = 'jogo';
      this.setPanel(null);
      this.ui.enter();
      this.trap();
      void telaAcesa(true);
      if (!file) void this.save(true);
      if (this.missions.current && !this.missions.state.started) setTimeout(() => this.missions?.begin(), 900);
    } catch (e) {
      console.error(e);
      this.close();
      await this.ui.showMenu();
      this.ui.toast('Não foi possível abrir este mundo.', 'erro');
    }
  }

  private bind(sim: Sim): void {
    const e = sim.events;
    e.on('rails', () => {
      this.stage.railsChanged();
      // Obra é o que mais dói perder: grava poucos segundos depois.
      this.dirtySave = Math.max(this.dirtySave, 71);
    });
    e.on('lots', () => this.stage.cities.lotsChanged());
    e.on('town', ({ city, x, z, reach }) => {
      this.stage.townChanged(city, x, z, reach);
      this.touch();
    });
    e.on('level', ({ city, level, prize }) => {
      this.sound.ui('missao');
      this.ui.news('cresceu', { title: `${sim.world.cities[city].name} agora é ${LEVELS[level].toLowerCase()}`, prize });
      this.touch();
    });
    e.on('toast', ({ text, kind }) => this.ui.toast(text, kind));
    e.on('built', () => this.sound.ui('obra', 0.8));
    e.on('delivered', ({ fare, train }) => {
      const v = this.stage.trains.get(train);
      if (v) this.ui.floatMoney(fare, v.pos, train);
    });
    e.on('arrive', ({ station }) => {
      const s = sim.stations.get(station)!;
      this.sound.at('estacao', this.nearness(s.x, s.y, s.z, 260), 0.6);
    });
    e.on('depart', ({ train }) => {
      const t = sim.trains.get(train)!;
      const v = this.stage.trains.get(train);
      if (v) this.sound.horn(t, this.nearness(v.pos.x, v.pos.y, v.pos.z, 420) * 0.5);
    });
    e.on('derail', () => this.sound.ui('descarrilho', 1));
    e.on('manualStop', (q) => this.ui.stopReport(q));
    e.on('day', (r) => {
      this.ui.dayClosed(r);
      this.dirtySave = Math.max(this.dirtySave, 71);
    });
    e.on('contract', ({ c }) => {
      if (c.state === 'feito') {
        this.ui.toast(`${c.title}: ${c.kind === 'obra' ? 'pedido atendido' : 'contrato cumprido'}! ${money(c.reward)}`, 'dinheiro');
        this.sound.ui('missao', 0.8);
      } else if (c.state === 'perdido') this.ui.toast(`${c.title}: o prazo acabou`, 'erro');
    });
    const m = this.missions!;
    m.onStart = (d) => this.ui.dialog(d, 'intro');
    m.onGoal = (g) => {
      this.ui.toast(`Objetivo cumprido: ${g.text}`, 'ok');
      this.sound.ui('confirma');
    };
    m.onOffer = (c) => {
      if (c.kind !== 'obra') return;
      const told = (m.state.told ??= []);
      if (told.includes('pedido')) this.ui.toast(`${c.title}: pedido novo em Missões`, 'info');
      else {
        told.push('pedido');
        this.ui.news('pedido', { panel: 'missoes' });
      }
    };
    m.onDone = (d) => {
      this.sound.ui('missao');
      this.ui.dialog(d, 'outro');
      void this.save(true);
    };
  }

  private close(): void {
    if (this.sim) this.sound.silence();
    this.sim = null;
    this.missions = null;
    this.card = null;
    this.setTool('nenhuma');
    this.mapOpen = false;
    this.draft = null;
  }

  async quit(): Promise<void> {
    await this.save(true);
    this.close();
    this.screen = 'menu';
    this.sound.scene = 'menu';
    void telaAcesa(false);
    await this.ui.showMenu();
  }

  async save(quiet = false): Promise<void> {
    if (!this.sim || !this.card || this.screen !== 'jogo') return;
    const s = this.sim;
    this.dirtySave = 0;
    const c = this.card;
    c.savedAt = Date.now();
    c.day = s.day;
    c.money = Math.round(s.money);
    c.carried = s.carried;
    c.company = s.company;
    c.cities = s.cities.filter((q) => q.connected).length;
    c.chapter = this.missions?.current?.title ?? (c.mode === 'historia' ? 'História concluída' : 'Jogo livre');
    c.thumb = this.snapshot(320, 180) ?? c.thumb;
    try {
      this.saving = 'Salvando…';
      await this.saves.write(c, s, this.missions!.state, { x: this.cam.target.x, z: this.cam.target.z, dist: clamp(this.cam.dist, 60, 3000), yaw: this.cam.yaw, pitch: this.cam.pitch });
      this.saving = 'Salvo';
      if (!quiet) this.ui.toast('Jogo salvo', 'ok');
    } catch {
      this.saving = 'Não foi possível salvar';
      this.ui.toast('Não foi possível salvar: o navegador pode estar sem espaço', 'erro');
    }
  }

  /** Algo importante mudou: grava em poucos segundos. */
  touch(): void {
    this.dirtySave = Math.max(this.dirtySave, 71);
  }

  private snapshot(w: number, h: number): string | null {
    if (this.mapOpen || this.lost) return null;
    try {
      const c = document.createElement('canvas');
      c.width = w;
      c.height = h;
      const r = this.stage.renderer;
      r.render(this.stage.scene, this.cam.cam);
      const s = r.domElement;
      const k = Math.max(w / s.width, h / s.height);
      c.getContext('2d')!.drawImage(s, (w - s.width * k) / 2, (h - s.height * k) / 2, s.width * k, s.height * k);
      return c.toDataURL('image/jpeg', 0.72);
    } catch {
      return null;
    }
  }

  /** Retratos dos trens para a loja, tirados dos próprios modelos. */
  private makeThumbs(): void {
    if (this.thumbs.size) return;
    const r = this.stage.renderer;
    const W = 440;
    const H = 150;
    const rt = new THREE.WebGLRenderTarget(W, H, { samples: 4, colorSpace: THREE.SRGBColorSpace });
    const scene = new THREE.Scene();
    scene.environment = this.stage.scene.environment;
    scene.add(new THREE.HemisphereLight(0xffffff, 0xb09a78, 2));
    const sun = new THREE.DirectionalLight(0xfff0d0, 2.6);
    sun.position.set(6, 9, 5);
    scene.add(sun);
    const cam = new THREE.PerspectiveCamera(9.5, W / H, 1, 400);
    const veh = (this.stage as unknown as { loaded: { vehicles: Map<string, { near: { parts: { geo: THREE.BufferGeometry; mat: THREE.Material }[] } }> } }).loaded.vehicles;
    const px = new Uint8Array(W * H * 4);
    for (const m of TRAINS) {
      const g = new THREE.Group();
      let at = 0;
      for (const q of consist(m, Math.max(2, m.minCars)).slice(0, 3)) {
        const v = new THREE.Group();
        for (const p of veh.get(q.v.id)!.near.parts) v.add(new THREE.Mesh(p.geo, p.mat));
        v.position.z = -(at + q.v.length / 2);
        if (q.flip) v.rotation.y = Math.PI;
        at += q.v.length + 0.7;
        g.add(v);
      }
      scene.add(g);
      cam.position.set(34, 6.5, 24);
      cam.lookAt(0, 2, -9.5);
      const tone = r.toneMapping;
      r.toneMapping = THREE.NoToneMapping;
      r.setRenderTarget(rt);
      r.setClearColor(0x000000, 0);
      r.clear();
      r.render(scene, cam);
      r.readRenderTargetPixels(rt, 0, 0, W, H, px);
      r.setRenderTarget(null);
      r.toneMapping = tone;
      scene.remove(g);
      const c = document.createElement('canvas');
      c.width = W;
      c.height = H;
      const ctx = c.getContext('2d')!;
      const img = ctx.createImageData(W, H);
      for (let y = 0; y < H; y += 1) img.data.set(px.subarray((H - 1 - y) * W * 4, (H - y) * W * 4), y * W * 4);
      ctx.putImageData(img, 0, 0);
      this.thumbs.set(m.id, c.toDataURL('image/png'));
    }
    rt.dispose();
  }

  // --- Ferramentas ---------------------------------------------------------

  setPanel(p: Panel): void {
    this.panel = p;
    if (p !== 'construir') this.setTool('nenhuma');
    if (p !== 'linhas') this.draft = null;
  }

  setTool(t: Tool): void {
    this.tool = t;
    this.lastTap = { x: -999, y: -999 };
    this.anchor = null;
    this.plan = null;
    this.stationPlan = null;
    this.blockPlan = null;
    this.hoverEdge = null;
    this.axis = null;
    this.lift = 0;
    this.clearGhost();
    this.marker && (this.marker.visible = false);
    this.pointer.fresh = true;
    this.updateMarkers();
  }

  /** Tira da tela a prévia da obra e a marca dos prédios que sairiam. */
  private clearGhost(): void {
    this.stage.track?.clearGhost();
    this.stage.stations?.showGhost(null);
    this.stage.cities?.showRazed([]);
    this.stage.cities?.showBlock(null);
  }

  cancel(): void {
    if (this.anchor) {
      this.anchor = null;
      this.plan = null;
      this.lift = 0;
      this.clearGhost();
    } else if (this.tool !== 'nenhuma') this.setTool('nenhuma');
    else if (this.draft) this.draft = null;
  }

  /** Anéis nas pontas soltas da via, onde um traçado pode começar. */
  private updateMarkers(): void {
    this.markers?.clear();
    if (this.tool !== 'via' || !this.sim) return;
    for (const n of this.sim.rails.nodes.values()) {
      if (this.sim.rails.links(n.id).length !== 1) continue;
      const m = new THREE.Mesh(this.marker.geometry, this.marker.material);
      m.position.set(n.x, n.y + 1.2, n.z);
      m.renderOrder = 30;
      this.markers.add(m);
    }
  }

  private snapReach(): number {
    return clamp(this.cam.dist * 0.045, 14, 90);
  }

  /** Transforma o ponto do chão numa ponta de traçado, encaixando em nós e vias. */
  private anchorAt(x: number, z: number): Anchor {
    const r = this.sim!.rails;
    const reach = this.snapReach();
    let best: Anchor | null = null;
    let bd = reach;
    for (const n of r.nodes.values()) {
      const open = r.links(n.id).length === 1;
      const d = Math.hypot(n.x - x, n.z - z) * (open ? 0.7 : 1.25);
      if (d < bd) {
        bd = d;
        best = { x: n.x, z: n.z, node: n.id };
      }
    }
    if (best) return best;
    const e = r.nearest(x, z, reach * 0.8);
    if (e && e.edge.station === null && e.s > 45 && e.s < e.edge.path.length - 45) return { x: e.x, z: e.z, edge: e.edge.id, s: e.s };
    return { x, z };
  }

  private hover(): void {
    if (!this.sim || !this.pointer.fresh || this.tool === 'nenhuma') return;
    this.pointer.fresh = false;
    const p = this.aim();
    if (!p) return;
    if (this.tool === 'estacao') {
      this.stationPlan = this.sim.planStation(p.x, p.z, this.angle, this.size, this.side, this.axis);
      this.stage.stations.showGhost(this.stationPlan);
      this.stage.cities.showRazed(this.stationPlan.razed);
    } else if (this.tool === 'bairro') {
      this.blockPlan = this.sim.planBlock(p.x, p.z, this.work);
      this.stage.cities.showBlock(this.blockPlan);
      this.stage.cities.showRazed(this.blockPlan.razed);
    } else if (this.tool === 'via') {
      const a = this.anchorAt(p.x, p.z);
      const on = a.node !== undefined || a.edge !== undefined;
      this.marker.visible = on;
      if (on) {
        const y = a.node !== undefined ? this.sim.rails.nodes.get(a.node)!.y : this.sim.rails.nearest(a.x, a.z, 20)?.y ?? p.y;
        this.marker.position.set(a.x, y + 1.4, a.z);
      }
      if (this.anchor) {
        const same = (a.node !== undefined && a.node === this.anchor.node) || (a.edge !== undefined && a.edge === this.anchor.edge);
        this.plan = this.sim.planTrack(this.anchor, same ? { x: p.x, z: p.z } : a, this.straight, this.lift);
        this.stage.track.showGhost(this.plan);
        this.stage.cities.showRazed(this.plan.razed);
      }
    } else if (this.tool === 'remover') {
      const e = this.sim.rails.nearest(p.x, p.z, this.snapReach());
      this.hoverEdge = e?.edge.id ?? null;
      if (e) {
        const pts = e.edge.path.pts;
        this.stage.track.showGhost({ ok: false, pts, modes: e.edge.modes, length: 0, cost: 0, minRadius: 0, maxGrade: 0, bridge: 0, tunnel: 0, limit: 0, d0: [1, 0], d1: [1, 0], from: { x: 0, z: 0 }, to: { x: 0, z: 0 } }, 5.6);
      } else this.clearGhost();
    }
  }

  /** Ponto do chão apontado. No toque ele fica preso ao terreno: girar ou subir a via depois de mover a vista não muda o lugar. */
  private aim(): THREE.Vector3 | null {
    const q = this.pointer;
    if (!this.touching || !q.at) q.at = this.cam.hooks.pick(q.x, q.y) ?? undefined;
    return q.at ?? null;
  }

  /** No toque, a obra pede confirmação: o primeiro toque só mostra a prévia. */
  private lastTap: { x: number; y: number; at?: THREE.Vector3 } = { x: -999, y: -999 };

  get canConfirm(): boolean {
    return this.touching && !!((this.tool === 'estacao' && this.stationPlan?.ok) || (this.tool === 'bairro' && this.blockPlan?.ok) || (this.tool === 'via' && this.plan?.ok) || (this.tool === 'remover' && this.hoverEdge !== null));
  }
  confirm(): void {
    if (this.canConfirm) this.commit();
  }

  private click(x: number, y: number, touch = false): void {
    if (this.screen !== 'jogo' || !this.sim) return;
    this.touching = touch;
    this.pointer = { x, y, fresh: true };
    if (this.tool !== 'nenhuma') {
      // O segundo toque só vale no mesmo lugar da tela e do chão: depois de mover a vista, volta a mostrar a prévia.
      const was = this.lastTap;
      const now = was.at && this.cam.hooks.pick(was.x, was.y);
      const again = !!now && Math.hypot(x - was.x, y - was.y) < 30 && now.distanceTo(was.at!) < Math.max(3, this.cam.dist * 0.02);
      this.hover();
      this.lastTap = { x, y, at: this.pointer.at?.clone() };
      if (!touch || again || (this.tool === 'via' && !this.anchor)) this.commit();
      return;
    }
    const ray = this.cam.rayAt(x, y).ray;
    let best: TrainUnit | null = null;
    let bd = 1e9;
    for (const v of this.stage.trains.values()) {
      if (!v.group.visible) continue;
      for (let b = 0; b <= v.t.length; b += 10) {
        const p = this.sim.pose(v.t, b);
        const q = new THREE.Vector3(p.x, p.y + 2, p.z);
        const d = ray.distanceToPoint(q);
        const far = ray.origin.distanceTo(q);
        if (d < Math.max(4, far * 0.018) && far < bd) {
          bd = far;
          best = v.t;
        }
      }
    }
    if (best) {
      this.selectTrain(best.id);
      return;
    }
    const p = this.cam.hooks.pick(x, y);
    if (!p) return;
    for (const s of this.sim.stations.values()) if (Math.hypot(s.x - p.x, s.z - p.z) < 70) {
      this.stationClicked(s.id);
      return;
    }
  }

  stationClicked(id: number): void {
    if (this.draft) {
      const i = this.draft.indexOf(id);
      if (i >= 0) this.draft.splice(i, 1);
      else this.draft.push(id);
      this.sound.ui('clique');
      return;
    }
    this.ui.openStation(id);
  }

  selectTrain(id: number | null): void {
    this.selected = id;
    if (id !== null) {
      this.panel = 'trens';
      if (this.cam.mode === 'livre' && this.sim!.trains.get(id)!.state !== 'deposito') this.cam.setMode('seguir');
      this.sound.ui('clique');
    }
  }

  private commit(): void {
    const s = this.sim!;
    this.lastTap = { x: -999, y: -999 };
    if (this.tool === 'estacao' && this.stationPlan) {
      const p = this.stationPlan;
      if (!p.ok) return this.refuse(p.error!);
      const st = s.buildStation(p)!;
      this.undo = [];
      this.ui.toast(`Estação ${st.name} construída`, 'ok');
      this.stationPlan = null;
      this.clearGhost();
      if (this.missions?.state.index === 0 && s.stations.size >= 2) {
        this.setTool('via');
        this.ui.toast(this.ui.say('Agora clique na ponta de uma plataforma e puxe os trilhos'), 'info');
      }
      return;
    }
    if (this.tool === 'bairro' && this.blockPlan) {
      const p = this.blockPlan;
      if (!p.ok) return this.refuse(p.error!);
      s.buildBlock(p);
      this.undo = [];
      this.ui.toast(p.fresh ? `Bairro novo em ${p.city!.name}: ${WORK_BY_ID.get(p.kind)!.name.toLowerCase()} em obras` : `Quadra em obras em ${p.city!.name}`, 'ok');
      this.blockPlan = null;
      this.clearGhost();
      return;
    }
    if (this.tool === 'via') {
      const p = this.aim();
      if (!p) return;
      if (!this.anchor) {
        this.anchor = this.anchorAt(p.x, p.z);
        this.sound.ui('clique');
        return;
      }
      if (!this.plan) return;
      if (!this.plan.ok) return this.refuse(this.plan.error!);
      const before = new Set(s.rails.edges.keys());
      const plan = this.plan;
      const e = s.buildTrack(plan)!;
      this.undo.push({ edges: [e.id], cost: plan.cost });
      if (this.undo.length > 20) this.undo.shift();
      void before;
      const linked = plan.to.node !== undefined || plan.to.edge !== undefined;
      const end = s.rails.nodes.get(e.b)!;
      this.plan = null;
      this.lift = 0;
      this.clearGhost();
      this.anchor = linked ? null : { x: end.x, z: end.z, node: end.id };
      if (linked) this.ui.toast('Trilhos ligados', 'ok');
      this.updateMarkers();
      return;
    }
    if (this.tool === 'remover' && this.hoverEdge !== null) {
      const e = s.rails.edges.get(this.hoverEdge);
      const back = e ? s.refund(e) : 0;
      const err = s.removeEdge(this.hoverEdge);
      if (err) return this.refuse(err);
      this.undo = [];
      this.sound.ui('demolir');
      this.ui.toast(`Trecho removido. Voltaram ${money(back)}`, 'info');
      this.hoverEdge = null;
      this.clearGhost();
    }
  }

  private refuse(text: string): void {
    this.sound.ui('erro');
    this.ui.toast(text, 'erro');
  }

  get canUndo(): boolean {
    return this.undo.length > 0;
  }

  /** Desfaz o último trecho desta sequência, com reembolso integral. */
  undoLast(): void {
    const u = this.undo.pop();
    if (!u || !this.sim) return;
    const r = this.sim.rails;
    for (const id of u.edges) {
      const e = r.edges.get(id);
      if (!e) continue;
      const back = u.cost - e.cost * 0.35;
      const err = this.sim.removeEdge(id);
      if (err) return this.refuse(err);
      this.sim.earn(back);
      this.sim.report.build -= u.cost;
      this.sim.report.other += u.cost;
    }
    this.anchor = null;
    this.plan = null;
    this.clearGhost();
    this.updateMarkers();
    this.ui.toast('Trecho desfeito', 'info');
  }

  /** Dentro da cidade só há duas posições, as das ruas; em campo aberto o giro é livre. */
  rotate(d: number): void {
    const p = this.stationPlan;
    if (d && p?.axis !== undefined) this.axis = (1 - p.axis) as 0 | 1;
    else this.angle += d;
    this.pointer.fresh = true;
  }

  // --- Trens ---------------------------------------------------------------

  drive(id: number, on: boolean): void {
    const t = this.sim!.trains.get(id)!;
    if (on && t.state === 'deposito') return this.refuse('O trem ainda está no depósito');
    this.sim!.drive(id, on);
    if (on) {
      this.speed = 1;
      this.paused = false;
      this.selected = id;
      this.setPanel(null);
      this.cam.setMode('seguir');
      this.cam.dist = 62;
      this.cam.pitch = 0.26;
      this.cam.yaw = Math.PI + 0.35;
      const v = this.stage.view(t);
      if (v) this.cam.yaw = Math.atan2(-v.dir.x, -v.dir.z) + 0.35;
    } else this.cam.setMode('livre');
  }

  get driven(): TrainUnit | null {
    if (!this.sim) return null;
    for (const t of this.sim.trains.values()) if (t.manual) return t;
    return null;
  }

  // --- Teclado -------------------------------------------------------------

  private key(e: KeyboardEvent): void {
    if ((e.target as HTMLElement).tagName === 'INPUT' && (e.target as HTMLInputElement).type !== 'range') return;
    if (this.screen !== 'jogo' || this.ui.modal) {
      if (e.code === 'Escape' || (e.code === 'Enter' && this.ui.modal)) this.ui.escape();
      return;
    }
    const d = this.driven;
    if (d) {
      if (e.code === 'KeyW' || e.code === 'ArrowUp') d.lever = clamp(Math.round((d.lever + 0.2) * 5) / 5, -1, 1);
      else if (e.code === 'KeyS' || e.code === 'ArrowDown') d.lever = clamp(Math.round((d.lever - 0.2) * 5) / 5, -1, 1);
      else if (e.code === 'KeyX') d.emergency = true;
      else if (e.code === 'KeyZ') d.lever = 0;
      else if (e.code === 'KeyH' && !e.repeat) this.honk();
      else if (e.code === 'Escape') this.drive(d.id, false);
      else if (e.code === 'KeyC') this.nextCamera();
      else return;
      e.preventDefault();
      return;
    }
    if (e.ctrlKey && e.code === 'KeyZ') {
      e.preventDefault();
      this.undoLast();
      return;
    }
    if (e.ctrlKey && e.code === 'KeyS') {
      e.preventDefault();
      void this.save();
      return;
    }
    if (e.ctrlKey || e.altKey || e.metaKey) return;
    if (this.tool === 'estacao' && ['KeyR', 'KeyF', 'KeyQ', 'KeyE'].includes(e.code)) {
      if (e.code === 'KeyF') this.side = -this.side as 1 | -1;
      else if (e.repeat && this.stationPlan?.axis !== undefined) return;
      else this.rotate(e.code === 'KeyQ' || e.shiftKey ? -Math.PI / 24 : Math.PI / 24);
      this.pointer.fresh = true;
      return;
    }
    const pan = ['KeyW', 'KeyA', 'KeyS', 'KeyD', 'KeyQ', 'KeyE', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'];
    if (pan.includes(e.code)) {
      this.cam.keys.add(e.code);
      e.preventDefault();
      return;
    }
    if (e.repeat) return;
    const panels: Record<string, Panel> = { KeyB: 'construir', KeyL: 'linhas', KeyT: 'trens', KeyI: 'cidades', KeyF: 'financas', KeyJ: 'missoes' };
    if (panels[e.code]) this.setPanel(this.panel === panels[e.code] ? null : panels[e.code]);
    else if (e.code === 'Space') this.paused = !this.paused;
    else if (e.code === 'Digit1') this.setSpeed(1);
    else if (e.code === 'Digit2') this.setSpeed(2);
    else if (e.code === 'Digit3') this.setSpeed(4);
    else if (e.code === 'Digit4') this.setSpeed(8);
    else if (e.code === 'KeyM') this.mapOpen = !this.mapOpen;
    else if (e.code === 'KeyC') this.nextCamera();
    else if (e.code === 'KeyG' && this.tool === 'via') {
      this.straight = !this.straight;
      this.pointer.fresh = true;
    } else if ((e.code === 'PageUp' || e.code === 'PageDown') && this.tool === 'via') {
      this.lift = clamp(this.lift + (e.code === 'PageUp' ? 2 : -2), -40, 60);
      this.pointer.fresh = true;
    } else if (e.code === 'Escape') this.back();
    else return;
    e.preventDefault();
  }

  /** Esc no teclado, Voltar no Android: desfaz um passo. Devolve false quando não há mais o que fechar (menu principal). */
  back(): boolean {
    if (this.screen === 'carregando') return true;
    if (this.ui.modal) {
      this.ui.escape();
      return true;
    }
    if (this.screen === 'menu') return false;
    const d = this.driven;
    if (d) this.drive(d.id, false);
    else if (this.mapOpen) this.mapOpen = false;
    else if (this.anchor || this.tool !== 'nenhuma' || this.draft) this.cancel();
    else if (this.panel) this.setPanel(null);
    else if (this.cam.mode !== 'livre') this.cam.setMode('livre');
    else this.ui.pauseMenu();
    return true;
  }

  setSpeed(v: number): void {
    if (this.driven && v !== 1) return this.refuse('Dirigindo, o tempo corre normal');
    this.speed = v;
    this.paused = false;
  }

  honk(): void {
    const d = this.driven ?? (this.selected !== null ? this.sim?.trains.get(this.selected) : null);
    if (d) this.sound.horn(d, 1);
  }

  nextCamera(): void {
    const id = this.driven?.id ?? this.selected;
    const t = id !== null && id !== undefined ? this.sim?.trains.get(id) : null;
    if (!t || t.state === 'deposito') {
      this.cam.setMode('livre');
      return this.ui.toast('Escolha um trem para usar as câmeras de bordo', 'info');
    }
    const order = this.driven ? (['seguir', 'cabine', 'passagem'] as const) : (['livre', 'seguir', 'cabine', 'passagem'] as const);
    this.cam.setMode(order[((order as readonly string[]).indexOf(this.cam.mode) + 1) % order.length]);
  }

  // --- Laço ----------------------------------------------------------------

  private nearness(x: number, y: number, z: number, reach: number): number {
    return clamp(1 - this.cam.cam.position.distanceTo(V.set(x, y, z)) / reach, 0, 1);
  }

  private frame(dt: number): void {
    if (this.lost || this.out) return;
    if (this.screen !== 'jogo' || !this.sim) {
      this.ui.frame(dt);
      return;
    }
    const s = this.sim;
    const hold = this.paused || this.ui.blocking;
    const rate = hold ? 0 : this.speed;
    if (rate) {
      this.acc += dt * rate;
      let n = 0;
      const max = 4 * rate + 4;
      while (this.acc >= STEP_S && n < max) {
        s.step();
        this.acc -= STEP_S;
        n += 1;
      }
      if (n >= max) this.acc = 0;
      this.time += dt;
      if (this.card) this.card.playSeconds += dt;
      this.hour = (this.hour + dt / 40) % 24;
      // A noite passa mais depressa que o dia.
      if (this.hour > 20 || this.hour < 5) this.hour = (this.hour + dt / 40) % 24;
      this.weatherIn -= dt;
      if (this.weatherIn < 0) {
        this.weatherTo = this.weatherTo > 0 ? 0 : Math.random() < 0.45 ? 0.5 + Math.random() * 0.5 : 0;
        this.weatherIn = this.weatherTo > 0 ? 70 + Math.random() * 60 : 150 + Math.random() * 200;
      }
      this.weather += clamp(this.weatherTo - this.weather, -dt / 14, dt / 14);
    }
    const clock = this.options.clock;
    const hour = clock === 'dia' ? 10 : clock === 'tarde' ? 16.8 : clock === 'noite' ? 21.5 : this.hour;
    this.stage.sky.rain = this.weather;
    this.stage.sky.set(hour, performance.now() / 1000);
    const rest = this.acc;
    this.stage.placeTrains(this.cam.cam.position, (t) => (t.state === 'andando' ? -t.v * rest : 0));
    const id = this.driven?.id ?? this.selected;
    const t = id !== null && id !== undefined ? s.trains.get(id) ?? null : null;
    const v = this.stage.view(t);
    this.cam.rise = this.driven && this.ui.small ? innerHeight * (innerWidth > innerHeight ? 0.14 : 0.1) : 0;
    this.cam.shift = !this.panel || this.driven || this.tool !== 'nenhuma' && this.ui.small ? 0 : innerWidth > 820 && !this.ui.small ? 200 : innerWidth > innerHeight ? 160 : 0;
    this.cam.update(dt, t && v?.group.visible ? { pos: v.pos, dir: v.dir, nose: v.nose, speed: t.v, ahead: (d) => { const q = s.pose(t, -d); return new THREE.Vector3(q.x, q.y, q.z); } } : null);
    this.hover();
    const k = clamp(this.cam.dist * 0.016, 3, 26) * (1 + Math.sin(performance.now() / 220) * 0.08);
    this.marker.scale.setScalar(k * 1.25);
    for (const m of this.markers.children) m.scale.setScalar(k * 0.8);
    const close = this.cam.mode === 'cabine' || this.cam.mode === 'passagem';
    if (!this.mapOpen) this.stage.render(this.cam.cam, this.cam.focus, close ? 130 : this.cam.dist, dt, performance.now() / 1000, t, this.cam.mode === 'livre');
    this.slow += dt;
    if (this.slow > 0.25) {
      this.missions?.refresh();
      this.missions?.contracts(hold ? 0 : this.slow * rate);
      this.slow = 0;
    }
    if (!hold || this.dirtySave > 70) this.dirtySave += dt;
    if (this.dirtySave > 75 && !this.driven) void this.save(true);
    this.hearing(dt, hold);
    this.ui.frame(dt);
  }

  private hearing(dt: number, hold: boolean): void {
    const s = this.sim!;
    const c = this.cam.cam.position;
    const w = s.world;
    const h = c.y - Math.max(0, w.heightFast(c.x, c.z));
    const low = clamp(1 - h / 700, 0, 1);
    let city = 0;
    for (const q of w.cities) city = Math.max(city, clamp(1.15 - Math.hypot(q.x - c.x, q.z - c.z) / (q.radius * 1.3), 0, 1) * (0.4 + q.tier * 0.2));
    let water = 0;
    for (const [dx, dz] of [[0, 0], [90, 0], [-90, 0], [0, 90], [0, -90]]) if (w.heightFast(c.x + dx, c.z + dz) < 0.5) water += 0.22;
    let crowd = 0;
    for (const st of s.stations.values()) crowd = Math.max(crowd, this.nearness(st.x, st.y, st.z, 260) * clamp(s.waitingAt(st) / 80, 0.1, 1));
    const e = this.cam.cam.matrixWorld.elements;
    this.sound.update(dt, s.trains.values(), (t) => {
      const v = this.stage.trains.get(t.id);
      if (!v || !v.group.visible) return { v: 0, pan: 0 };
      const d = c.distanceTo(v.pos);
      const pan = clamp(((v.pos.x - c.x) * e[0] + (v.pos.y - c.y) * e[1] + (v.pos.z - c.z) * e[2]) / Math.max(20, d), -1, 1);
      return { v: Math.pow(clamp(1 - d / 520, 0, 1), 1.6), pan };
    }, { ambiente: low * 0.55 * (1 - city * 0.7) * (1 - this.weather * 0.6), cidade: city * low * 0.5, agua: Math.min(1, water) * low * 0.5, chuva: this.weather * 0.7, plataforma: crowd * 0.5 }, hold, this.cam.mode === 'cabine');
  }

  /** Cópia do jogo em arquivo. */
  async exportGame(id: string): Promise<void> {
    if (this.card?.id === id) await this.save(true);
    const f = await this.saves.read(id);
    if (typeof f === 'string') return this.ui.toast(f, 'erro');
    const name = `${f.card.company.replace(/[^\p{L}\p{N}]+/gu, '-').toLowerCase()}-dia-${f.card.day}.json`;
    if (app) return app.guarda(name, JSON.stringify(f));
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([JSON.stringify(f)], { type: 'application/json' }));
    a.download = name;
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 5000);
  }
}
const V = new THREE.Vector3();
export { HALF };
