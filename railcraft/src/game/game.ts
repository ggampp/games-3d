// Liga simulação, mundo, câmeras, interface, áudio, oficina e arquivos.

import * as THREE from 'three';
import { AudioEngine } from '../audio/audio';
import { FixedClock } from '../core/clock';
import { leftOf, newId } from '../core/math';
import { History } from '../editor/history';
import { TRAIN_FIT_MARGIN, benchIssue, pruneRoutes, syncTrainDefs } from '../editor/ops';
import { EditorTools } from '../editor/tools';
import { Project, StopData, cloneProject, createRegion, createBlankProject, createDefaultProject } from '../project/project';
import { BlockTable } from '../sim/blocks';
import { buildSim, resetMotion } from '../project/runtime';
import { exportProject, parseProject } from '../project/validate';
import type { TrackAnchor } from '../rail/layout';
import { NetPos, anchorFor, lineDistance, pointOf, resolveAnchor } from '../rail/network';
import { Assets, loadAssets } from '../render/assets';
import { CAMERA_ORDER, CameraMode, CameraRig, CameraState, Subject } from '../render/cameras';
import { PersonSpot, Quality, Stage } from '../render/stage';
import { CARS, LOCOS, MAX_CARS, consistLength } from '../sim/catalog';
import { DERAIL_LATERAL, Sim } from '../sim/sim';
import { Train, createTrain, headNetPos, placeTrain, seats, setConsist } from '../sim/train';
import { IndexedKV, MemoryKV, ProjectStore } from '../storage/store';
import type { MapDynamic } from '../ui/map';
import type { Actions, Mode, Tool, Units, ViewState } from '../ui/types';
import { UI } from '../ui/ui';
import { coffeeRows, scatterForest } from '../world/objects';
import { Rect, Terrain, generateSerra, resizeTerrain } from '../world/terrain';
import { OperationCard } from './card';

interface Prefs {
  quality: Quality;
  dof: boolean;
  shadows: boolean;
  reducedMotion: boolean;
  perf: boolean;
  units: Units;
  muted: boolean;
  coachDone: boolean;
  /** Descarrilar nas curvas em alta velocidade. */
  derail: boolean;
}

interface Session {
  projectId: string;
  camera: CameraState;
  scale: number;
  activeId: string;
  diverted?: string[];
  trains: { id: string; anchor: TrackAnchor; reverser: 1 | -1; lights: boolean; laps: number; delivered?: number }[];
  delivered?: number;
}

const PREFS_KEY = 'linha-da-serra:preferencias';

const COACH = {
  inicio: 'Toque em <b>Iniciar</b> para partir com 25% de potência.',
  conduzir: '<kbd>W</kbd> aumenta a tração e <kbd>S</kbd> reduz. Toque o apito com <kbd>H</kbd> e mude a câmera com <kbd>C</kbd> — experimente a cabine.',
  assistida: 'A próxima estação aparece em <b>A seguir</b> e no mapa (<kbd>V</kbd>). Ligue a <b>Parada assistida</b> (<kbd>P</kbd>) para o trem frear sozinho na plataforma.',
  ramal: 'Agora o armazém: em <b>Desvios</b>, mude o <b>Ramal do Armazém</b> para desviada. O mapa destaca o caminho e a distância até o batente.',
  inverter: 'Fim da via. Zere o regulador (<kbd>S</kbd>) e aperte <kbd>R</kbd> para inverter o sentido; depois acelere para sair de ré.',
  oficina: 'Bom trabalho. Abra a <b>Oficina</b> para alongar uma curva e plantar árvores — lá o tempo congela.',
  construir: 'Na ferramenta <b>Trilho</b>, arraste um ponto da via. <kbd>Ctrl</kbd>+<kbd>Z</kbd> desfaz e <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>Z</kbd> refaz. A maquete é salva sozinha.',
  voltar: 'Volte à <b>Condução</b> e use a câmera <b>Passagem</b> para ver o trem cruzar o trecho alterado. O botão <b>Foto</b> registra a cena.',
} as const;
type CoachKey = keyof typeof COACH;

export class Game {
  project!: Project;
  sim!: Sim;
  terrain = new Terrain();
  stage!: Stage;
  rig!: CameraRig;
  ui!: UI;
  readonly audio = new AudioEngine();
  readonly history = new History(50);
  readonly clock = new FixedClock();
  readonly card = new OperationCard();
  editor!: EditorTools;
  private store!: ProjectStore;
  private assets!: Assets;
  mode: Mode = 'conducao';
  /** Edição pelo mapa 2D (as ferramentas da oficina recebendo pontos do mapa). */
  private mapEdit = false;
  /** Oficina ou edição pelo mapa em curso: o tempo fica congelado. */
  private editing = false;
  private stopsKey = '';
  activeId = '';
  private everStarted = false;
  private prefs: Prefs = { quality: 'equilibrada', dof: true, shadows: true, reducedMotion: false, perf: false, units: 'kmh', muted: false, coachDone: false, derail: true };
  private save: ViewState['save'] = { state: 'salvo', text: 'Sem alterações' };
  private saveTimer = 0;
  private revision = 0;
  private saveFailedOnce = false;
  private forestTimer = 0;
  private uiTimer = 0;
  private sessionTimer = 0;
  private lastTime = 0;
  private frames: number[] = [];
  private pausedBeforeBuild = true;
  private cameraBeforeBuild: CameraState | null = null;
  private coachKey: CoachKey | null = null;
  private coachSeen = new Set<CoachKey>();
  private coachDelay = 0;
  private uiHidden = false;
  /** Estações escolhidas para uma rota em criação. */
  private routeDraft: string[] | null = null;
  private peopleKey = '';
  private unsub: (() => void)[] = [];

  async boot(): Promise<void> {
    this.loadPrefs();
    this.ui = new UI(this.actions());
    this.ui.setLoading(0, 1, 'Carregando modelos da maquete…');
    this.assets = await loadAssets((done, total) => this.ui.setLoading(done, total + 2));
    const canvas = document.getElementById('stage') as HTMLCanvasElement;
    this.stage = new Stage(canvas, this.assets);
    this.rig = new CameraRig(canvas);
    this.rig.reducedMotion = this.prefs.reducedMotion;
    this.rig.groundAt = (x, z) => this.terrain.heightAt(x, z);
    this.stage.applySettings({ quality: this.prefs.quality, dof: this.prefs.dof, shadows: this.prefs.shadows });
    this.audio.muted = this.prefs.muted;

    let kv;
    try {
      kv = new IndexedKV();
      await kv.keys();
    } catch {
      kv = new MemoryKV();
      this.ui.toast('Este navegador não permite salvar localmente. Use Exportar JSON para guardar a maquete.', 'aviso', 8000);
    }
    this.store = new ProjectStore(kv);
    this.ui.setLoading(1, 1, 'Assentando os trilhos…');
    const loaded = await this.store.load();
    const session = (await this.store.loadSession()) as Session | undefined;
    this.loadProject(loaded?.project ?? createDefaultProject(), session);
    if (loaded?.source === 'anterior') this.ui.toast('O último salvamento estava danificado. Abrimos a versão anterior.', 'aviso', 8000);
    this.save = loaded ? { state: 'salvo', text: 'Salvo neste navegador' } : { state: 'salvo', text: 'Maquete inicial' };

    this.editor = new EditorTools({
      get project() {
        return game.project;
      },
      get sim() {
        return game.sim;
      },
      get terrain() {
        return game.terrain;
      },
      stage: this.stage,
      rig: this.rig,
      history: this.history,
      toast: (text, tone) => this.ui.toast(text, tone),
      sound: (name) => this.audio.ui(name),
      railChanged: () => this.railChanged(),
      objectsChanged: () => this.objectsChanged(),
      terrainChanged: (rect, final) => this.terrainChanged(rect, final),
    });
    // eslint-disable-next-line @typescript-eslint/no-this-alias
    const game = this;
    this.history.onChange = () => {
      this.uiTimer = 0;
    };

    this.bindInput();
    // No mapa, as ferramentas recebem o ponto do terreno direto, sem raio de câmera.
    const flat = <T>(p: { x: number; z: number }, tol: number, fn: () => T): T => {
      this.editor.flat = new THREE.Vector3(p.x, 0, p.z);
      this.editor.flatTol = tol;
      try {
        return fn();
      } finally {
        this.editor.flat = null;
        this.ui.map.setOverlay(this.editor.overlay2d());
        this.uiTimer = Math.min(this.uiTimer, 0.03);
      }
    };
    this.ui.map.edit = {
      down: (p, tol, ev) => flat(p, tol, () => this.editor.down(ev)),
      move: (p, tol, ev, dragging) => flat(p, tol, () => this.editor.move(ev, dragging)),
      up: (p, tol, ev, wasClick) => flat(p, tol, () => this.editor.up(ev, wasClick)),
      click: (p, tol, ev) => flat(p, tol, () => this.editor.click(ev)),
      wheel: (ev) => this.editor.wheel(ev),
    };
    this.card.onProgress = (step, done) => {
      this.audio.ui('confirma');
      this.ui.toast(done ? 'Cartão de operação concluído!' : `Etapa ${step} de 3 concluída.`, 'ok');
      if (done) this.showCoach('oficina');
    };
    window.addEventListener('resize', () => this.resize());
    document.addEventListener('visibilitychange', () => {
      // Aba oculta: nenhum avanço escondido. O intervalo é descartado na volta.
      this.clock.discard();
      this.lastTime = performance.now();
      if (document.hidden) {
        if (this.save.state === 'pendente') void this.saveNow();
        void this.saveSession();
      }
    });
    window.addEventListener('beforeunload', () => {
      void this.saveSession();
    });
    this.resize();
    this.ui.hideLoading();
    if (!this.prefs.coachDone) this.showCoach('inicio');
    this.lastTime = performance.now();
    requestAnimationFrame((t) => this.frame(t));
  }

  // --- Projeto e mundo ---------------------------------------------------------

  private loadProject(project: Project, session?: Session): void {
    for (const off of this.unsub) off();
    this.unsub = [];
    this.project = project;
    this.terrain = new Terrain(project.bench.width, project.bench.depth);
    if (!this.terrain.load(project.terrain)) generateSerra(this.terrain, project.seed);
    this.rig.bounds = { halfW: this.terrain.halfW, halfD: this.terrain.halfD };
    this.stopsKey = JSON.stringify(project.stops);
    this.sim = buildSim(project);
    this.ui.coach(null);
    this.coachDelay = 0;
    this.sim.derailEnabled = this.prefs.derail;
    this.routeDraft = null;
    this.peopleKey = '';
    this.wireSim();
    this.terrain.conform(this.sim.net);
    this.stage.setTerrain(this.terrain, this.project.region);
    this.stage.track.wires = !!project.env.wires;
    this.stage.setTime(project.env.time);
    this.cycleSeconds = 0;
    this.history.clear();
    this.frames.length = 0;
    this.card.reset(project.region !== 'serra-do-cafe');
    this.clock.paused = true;
    this.clock.scale = 1;
    this.everStarted = false;
    this.activeId = this.sim.trains[0]?.id ?? '';
    if (session && session.projectId === project.id && Array.isArray(session.trains)) {
      if (Array.isArray(session.diverted)) {
        for (const sw of this.sim.net.switches) sw.state = session.diverted.includes(sw.id) ? 1 : 0;
      }
      for (const st of session.trains) {
        if (!st?.anchor || !Number.isFinite(st.anchor.at)) continue;
        const tr = this.sim.train(st.id);
        const pos = tr && resolveAnchor(this.sim.net, st.anchor);
        if (tr && pos && this.sim.net.segments.get(pos.seg)?.lineId === tr.lineId) {
          placeTrain(this.sim.net, tr, pos, 1);
          tr.reverser = st.reverser === -1 ? -1 : 1;
          tr.lights = !!st.lights;
          tr.laps = Number(st.laps) || 0;
          tr.delivered = Number(st.delivered) || 0;
        }
      }
      if (!new BlockTable().reset(this.sim.net, this.sim.trains)) {
        for (const sw of this.sim.net.switches) sw.state = project.diverted?.includes(sw.id) ? 1 : 0;
        for (const def of project.trains) {
          const tr = this.sim.train(def.id);
          const pos = resolveAnchor(this.sim.net, def.anchor);
          if (tr && pos) placeTrain(this.sim.net, tr, pos);
        }
      }
      if (this.sim.train(session.activeId)) this.activeId = session.activeId;
      if ([0.5, 1, 2].includes(session.scale)) this.clock.scale = session.scale;
      this.sim.delivered = Number(session.delivered) || 0;
    }
    // O regulador começa em 25% para o primeiro movimento ser imediato.
    const active = this.active;
    if (active) active.throttle = 0.25;
    if (!session && project.env.time !== 'dia') for (const tr of this.sim.trains) tr.lights = true;
    this.rebuildWorld();
    for (const view of this.stage.trains.values()) view.update(this.sim.net, 1);
    if (session && session.projectId === project.id && session.camera) {
      this.rig.restore(session.camera);
    } else {
      this.frameActive();
    }
    this.editor?.refresh();
  }

  private frameActive(): void {
    const view = this.stage.trains.get(this.activeId);
    if (view) {
      this.rig.setMode('orbita');
      this.rig.lookAt(view.locoPos);
      this.rig.yaw = Math.atan2(view.locoDir.x, view.locoDir.z) - 0.96;
      this.rig.pitch = 0.33;
      this.rig.dist = 46;
    }
  }

  private rebuildWorld(): void {
    this.stage.rebuildTrack(this.sim.net, this.terrain, this.project.stops);
    this.stage.syncTrains(this.sim.trains);
    this.stage.rebuildObjects(this.project.objects, this.terrain);
    this.rebuildForest();
    this.updateMapStatic();
  }

  private rebuildForest(): void {
    const items = [
      ...scatterForest(this.project.seed, this.project.forest.density, this.sim.net, this.terrain, this.project.objects),
      ...(this.project.region === 'serra-do-cafe' && this.project.forest.density > 0 ? coffeeRows(this.project.seed, this.sim.net, this.terrain) : []),
    ];
    this.stage.rebuildForest(items, this.terrain);
    this.ui.map.setForest(items);
  }

  private scheduleForest(): void {
    clearTimeout(this.forestTimer);
    this.forestTimer = window.setTimeout(() => this.rebuildForest(), 350);
  }

  private updateMapStatic(): void {
    const stops = this.sim.stops.map((s) => ({ ...(s as StopData), point: pointOf(this.sim.net, s.pos) }));
    this.ui.map.setStatic(this.sim.net, stops, this.terrain, this.project.objects);
  }

  railChanged(): void {
    this.terrain.conform(this.sim.net);
    this.stage.terrainView?.update();
    this.stage.rebuildTrack(this.sim.net, this.terrain, this.project.stops);
    this.stage.syncTrains(this.sim.trains);
    this.stage.rebuildObjects(this.project.objects, this.terrain);
    for (const view of this.stage.trains.values()) view.update(this.sim.net, 1);
    this.scheduleForest();
    this.stopsKey = JSON.stringify(this.project.stops);
    pruneRoutes(this.project);
    this.updateMapStatic();
    this.markDirty();
  }

  objectsChanged(): void {
    this.stage.rebuildObjects(this.project.objects, this.terrain);
    // Estações criam e removem paradas: plataformas e marcadores acompanham.
    const key = JSON.stringify(this.project.stops);
    if (key !== this.stopsKey) {
      this.stopsKey = key;
      this.sim.setStops(this.project.stops);
      pruneRoutes(this.project);
      this.stage.rebuildTrack(this.sim.net, this.terrain, this.project.stops);
      this.updateMapStatic();
    } else {
      this.ui.map.setObjects(this.project.objects);
    }
    this.scheduleForest();
    this.markDirty();
  }

  terrainChanged(rect: Rect | null, final: boolean): void {
    this.terrain.conform(this.sim.net);
    this.stage.terrainView?.update(rect ?? undefined);
    if (!final) {
      // O rio aparece no mapa enquanto o pincel passa.
      if (this.mode === 'mapa') this.ui.map.setWater(this.terrain);
      return;
    }
    this.stage.rebuildTrack(this.sim.net, this.terrain, this.project.stops);
    this.stage.rebuildObjects(this.project.objects, this.terrain);
    this.scheduleForest();
    this.updateMapStatic();
    this.markDirty();
  }

  // --- Salvamento ----------------------------------------------------------------

  private markDirty(): void {
    this.revision++;
    this.save = { state: 'pendente', text: 'Alterações por salvar' };
    clearTimeout(this.saveTimer);
    // Grava 1 s depois do último comando confirmado.
    this.saveTimer = window.setTimeout(() => void this.saveNow(), 1000);
  }

  private snapshotProject(): Project {
    syncTrainDefs(this.project, this.sim);
    this.project.terrain = this.terrain.serialize();
    this.project.env.time = this.stage.time;
    return this.project;
  }

  private async saveNow(): Promise<boolean> {
    clearTimeout(this.saveTimer);
    const revision = ++this.revision;
    this.save = { state: 'salvando', text: 'Salvando…' };
    try {
      await this.store.save(this.snapshotProject());
      if (revision !== this.revision) return true;
      const now = new Date();
      this.save = { state: 'salvo', text: `Salvo às ${now.toLocaleTimeString('pt-BR', { hour: '2-digit', minute: '2-digit' })}` };
      this.saveFailedOnce = false;
      return true;
    } catch {
      if (revision !== this.revision) return false;
      this.save = { state: 'falha', text: 'Falha ao salvar' };
      if (!this.saveFailedOnce) {
        this.saveFailedOnce = true;
        this.ui.toast('Não foi possível salvar (o navegador pode estar sem espaço). O trabalho continua na memória: use Exportar JSON para não perdê-lo.', 'erro', 9000);
      }
      return false;
    }
  }

  private async saveSession(): Promise<void> {
    if (!this.sim) return;
    const session: Session = {
      projectId: this.project.id,
      diverted: this.sim.net.switches.filter(sw => sw.state === 1).map(sw => sw.id),
      camera: this.mode === 'oficina' && this.cameraBeforeBuild ? this.cameraBeforeBuild : this.rig.state,
      scale: this.clock.scale,
      activeId: this.activeId,
      trains: this.sim.trains
        .filter((t) => t.path.length)
        .map((t) => ({ id: t.id, anchor: anchorFor(this.sim.net, headNetPos(this.sim.net, t)), reverser: t.reverser, lights: t.lights, laps: t.laps, delivered: t.delivered })),
      delivered: this.sim.delivered,
    };
    try {
      await this.store.saveSession(session);
    } catch {
      // A sessão é conveniência; a falha não interrompe o jogo.
    }
  }

  private loadPrefs(): void {
    try {
      const raw = localStorage.getItem(PREFS_KEY);
      if (raw) Object.assign(this.prefs, JSON.parse(raw));
    } catch {
      // Sem preferências salvas.
    }
    if (window.matchMedia?.('(prefers-reduced-motion: reduce)').matches) this.prefs.reducedMotion = true;
  }

  private savePrefs(): void {
    try {
      localStorage.setItem(PREFS_KEY, JSON.stringify(this.prefs));
    } catch {
      // Sem armazenamento: as preferências valem só nesta sessão.
    }
  }

  // --- Simulação e eventos -----------------------------------------------------

  get active(): Train | undefined {
    return this.sim.train(this.activeId) ?? this.sim.trains[0];
  }

  private wireSim(): void {
    const ev = this.sim.events;
    const on = this.unsub;
    on.push(
      ev.on('switchChanged', ({ node, by }) => {
        this.audio.world3d('agulha', by === 'jogador' ? 0.8 : 0.4);
        if (by === 'jogador') this.ui.toast(`${node.name}: ${node.state === 1 ? 'desviada — o trem entra no desvio' : 'reta — o trem segue pela linha'}.`, 'info', 2600);
        this.uiTimer = 0;
      }),
      ev.on('switchBlocked', ({ text }) => {
        this.audio.ui('erro');
        this.ui.toast(text, 'aviso', 5200);
      }),
      ev.on('stopArrived', ({ train, stop }) => {
        this.audio.world3d('estacao', 0.6);
        this.ui.toast(`${train.name} parou em ${stop.name}. Partida em ${Math.round(stop.wait)} s.`, 'ok');
        if (this.coachKey === 'assistida') this.showCoach('ramal');
      }),
      ev.on('stopDeparted', ({ train, auto }) => {
        if (!auto) this.ui.toast(`Partida automática de ${train.name} cancelada pelo freio manual. Solte o freio e acelere para seguir.`, 'info', 5200);
      }),
      ev.on('stopMissed', ({ stop }) => this.ui.toast(`${stop.name} foi criada tarde demais para frear: fica para a próxima passagem.`, 'aviso')),
      ev.on('bufferReached', ({ train }) => {
        this.audio.world3d('batente', 0.7);
        this.ui.toast(`${train.name} chegou ao fim da via. Zere o regulador e inverta o sentido (R) para voltar.`, 'info', 6500);
        if (!this.prefs.coachDone && train.id === this.activeId) this.showCoach('inverter');
      }),
      ev.on('lap', ({ train, laps }) => {
        this.ui.toast(`${train.name}: ${laps}ª volta completa.`, 'info', 2400);
        if (train.id === this.activeId && this.coachKey === 'assistida') this.showCoach('ramal');
      }),
      ev.on('reverser', ({ ok, text, train }) => {
        this.audio.ui(ok ? 'clique' : 'erro');
        this.ui.toast(text, ok ? 'info' : 'aviso', ok ? 2200 : 4600);
        if (ok && this.coachKey === 'inverter' && train.reverser < 0) this.showCoach(null);
      }),
      ev.on('emergency', ({ train, on: active }) => {
        this.ui.toast(active ? `Emergência em ${train.name}: freio aplicado até parar. Depois aperte Rearmar.` : `${train.name}: freio de emergência rearmado.`, active ? 'aviso' : 'info');
      }),
      ev.on('horn', ({ train }) => this.audio.horn(train, this.proximity(train))),
      ev.on('started', ({ train }) => {
        if (train.id === this.activeId && this.coachKey === 'inicio') this.showCoach('conduzir', 1.2);
      }),
      ev.on('derailed', ({ train, speed }) => {
        this.audio.world3d('batente', 1);
        this.audio.world3d('engate', 0.9);
        this.ui.toast(`${train.name} descarrilou na curva a ${Math.round(speed * 3.6)} km/h! Aperte Recolocar (X) e entre mais devagar.`, 'erro', 8000);
        this.uiTimer = 0;
      }),
      ev.on('rerailed', ({ train }) => {
        this.audio.ui('confirma');
        this.ui.toast(`${train.name} de volta aos trilhos.`, 'ok', 2600);
      }),
      ev.on('routeBlocked', ({ train, stop }) => {
        this.audio.ui('erro');
        this.ui.toast(`${train.name} não tem caminho até ${stop.name}. Confira se a estação fica no mesmo circuito do trem.`, 'aviso', 7000);
      }),
    );
  }

  private proximity(tr: Train): number {
    const view = this.stage.trains.get(tr.id);
    if (!view) return 0;
    if (this.rig.mode === 'cabine' && tr.id === this.activeId) return 1;
    const d = this.rig.active.position.distanceTo(view.locoPos);
    const base = this.rig.mode === 'superior' ? 0.55 : THREE.MathUtils.clamp(1 - (d - 35) / 460, 0.06, 1);
    return tr.id === this.activeId ? Math.max(base, 0.35) : base * 0.8;
  }

  // --- Dicas dos primeiros minutos -----------------------------------------------

  private showCoach(key: CoachKey | null, delay = 0): void {
    if (this.prefs.coachDone) return;
    if (key && this.coachSeen.has(key)) return;
    this.coachKey = key;
    this.coachDelay = delay;
    if (!key) {
      this.ui.coach(null);
      return;
    }
    this.coachSeen.add(key);
    if (delay <= 0) this.presentCoach();
    else this.ui.coach(null);
  }

  private presentCoach(): void {
    const key = this.coachKey;
    if (!key || this.uiHidden) return;
    this.ui.coach(COACH[key], {
      ok: () => {
        this.audio.ui('clique');
        this.ui.coach(null);
        if (key === 'conduzir') this.showCoach('assistida', 14);
        else if (key === 'voltar') this.finishCoach();
      },
      skip: () => this.finishCoach(),
    });
  }

  private finishCoach(): void {
    this.prefs.coachDone = true;
    this.coachKey = null;
    this.ui.coach(null);
    this.savePrefs();
  }

  // --- Laço principal --------------------------------------------------------------

  private cycleSeconds = 0;

  private frame(now: number): void {
    requestAnimationFrame((t) => this.frame(t));
    if (document.hidden) { this.lastTime = now; return; }
    const elapsed = Math.max(0, now - this.lastTime);
    const realDt = Math.min(0.5, elapsed / 1000);
    this.lastTime = now;
    this.frames.push(elapsed);
    if (this.frames.length > 300) this.frames.shift();

    const steps = this.clock.advance(realDt);
    for (let i = 0; i < steps; i += 1) {
      this.sim.step();
      this.clock.tick();
      this.card.update(this.sim, this.active);
    }
    // Com o relógio parado, os comandos (agulhas, regulador) continuam valendo.
    if (steps === 0) this.sim.flush();

    const alpha = this.clock.paused ? 1 : this.clock.alpha;
    for (const view of this.stage.trains.values()) {
      view.update(this.sim.net, alpha);
      view.setSelected(this.mode !== 'oficina' && view.train.id === this.activeId && this.sim.trains.length > 1 && this.rig.mode !== 'cabine' && !this.uiHidden);
    }

    this.rig.update(realDt, this.subject());
    this.editor.frame();
    this.stage.track.setArrowsVisible(this.rig.mode !== 'cabine' || this.mode === 'oficina');
    const dofOk = this.mode !== 'oficina' && this.rig.mode !== 'cabine' && this.rig.mode !== 'bancada';
    // Com o mapa em tela cheia a cena 3D fica coberta: não há o que desenhar.
    if (this.project.env.cycle && (this.cycleSeconds += steps / 60) >= 120) {
      this.cycleSeconds = 0;
      this.actions().toggleTime();
    }
    this.stage.updateWeather(this.project.env.weather ?? 'limpo', this.prefs.reducedMotion ? 0 : steps / 60, this.rig.focus, this.editing);
    if (!this.ui.mapCovers) this.stage.render(this.rig.active, this.rig.focus, dofOk);
    this.audio.update(realDt, this.sim.trains, (t) => this.proximity(t), this.clock.paused, this.rig.mode === 'cabine');

    if (this.coachDelay > 0 && !this.clock.paused) {
      this.coachDelay -= realDt;
      if (this.coachDelay <= 0) this.presentCoach();
    }
    this.sessionTimer += realDt;
    if (this.sessionTimer > 6) {
      this.sessionTimer = 0;
      void this.saveSession();
    }
    // Instrumentos a 10 Hz; o movimento 3D segue independente.
    this.uiTimer -= realDt;
    if (this.uiTimer <= 0) {
      this.uiTimer = 0.1;
      this.publish();
    }
  }

  private subject(): Subject | null {
    const tr = this.active;
    const view = tr && this.stage.trains.get(tr.id);
    if (!tr || !view) return null;
    return {
      locoPos: view.locoPos,
      locoDir: view.locoDir,
      headPos: view.headPos,
      tailPos: view.tailPos,
      speed: tr.v,
      ahead: (dist) => {
        const sense: 1 | -1 = tr.v > 0.05 ? 1 : tr.v < -0.05 ? -1 : tr.reverser;
        let left = dist;
        for (const span of this.sim.route(tr, sense, dist + 20).spans) {
          const len = span.to - span.from;
          if (left <= len) {
            const seg = this.sim.net.segments.get(span.seg)!;
            const s = span.dir > 0 ? span.from + left : span.to - left;
            const p = seg.path.pointAt(s);
            const t = seg.path.tangentAt(s);
            return { pos: new THREE.Vector3(p.x, p.y, p.z), dir: new THREE.Vector3(t.x * span.dir, 0, t.z * span.dir) };
          }
          left -= len;
        }
        return null;
      },
    };
  }

  private resize(): void {
    this.stage.resize();
    const canvas = this.stage.renderer.domElement;
    this.rig.setAspect(canvas.clientWidth || window.innerWidth, canvas.clientHeight || window.innerHeight);
  }

  // --- Estado publicado para a interface ------------------------------------------

  private publish(): void {
    const sim = this.sim;
    const net = sim.net;
    const locked = new Map<string, string>();
    for (const sw of net.switches) {
      const holder = sim.lockedBy(sw.id);
      if (holder) locked.set(sw.id, holder.name);
    }
    this.stage.track.updateSwitches(new Set(locked.keys()));

    const active = this.active;
    let next: ViewState['next'] = null;
    let route: MapDynamic['route'] = [];
    let end: MapDynamic['end'] = null;
    if (active && active.path.length) {
      const sense: 1 | -1 = active.v > 0.05 ? 1 : active.v < -0.05 ? -1 : active.reverser;
      const r = sim.route(active, sense, 520);
      route = r.spans;
      for (const e of r.events) {
        if (e.type === 'parada') {
          next = { label: e.stop.name, dist: e.dist };
        } else if (e.type === 'agulha' && e.facing) {
          next = { label: `${e.node.name} (${e.exit === 1 ? 'desviada' : 'reta'})`, dist: e.dist };
        } else if (e.type === 'fim') {
          next = { label: 'Fim da via (batente)', dist: Math.max(0, e.dist - 2) };
          end = e.node.pos;
        } else continue;
        break;
      }
    }

    const stopName = new Map(this.project.stops.map((st) => [st.id, st.name]));
    const stationLine = new Map(sim.stops.filter((st) => st.kind === 'estacao').map((st) => [st.id, net.segments.get(st.pos.seg)?.lineId ?? '']));
    const trains = sim.trains.map((tr, i) => {
      const line = net.lines.get(tr.lineId);
      const pos: NetPos | null = tr.path.length ? headNetPos(net, tr) : null;
      const as = tr.assist;
      const assistText = !as.enabled
        ? 'Desligada'
        : as.state === 'aguardando'
          ? `Parado — parte em ${Math.max(0, Math.ceil(as.wait))} s`
          : as.state === 'freando'
            ? 'Freando para a parada'
            : as.state === 'aproximando'
              ? 'Aproximando da parada'
              : 'Procurando a próxima parada';
      return {
        id: tr.id,
        index: i + 1,
        name: tr.name,
        loco: tr.def.loco,
        locoName: tr.loco.name,
        traction: tr.loco.traction,
        cars: tr.def.cars,
        livery: tr.def.livery,
        lineId: tr.lineId,
        lineName: line?.name ?? '—',
        length: tr.length,
        speed: Math.abs(tr.v),
        throttle: tr.throttle,
        brake: tr.brake,
        reverser: tr.reverser,
        emergency: tr.emergency,
        lights: tr.lights,
        bell: tr.bell,
        assist: as.enabled,
        assistText,
        signal: sim.waitingFor.get(tr.id),
        laps: tr.laps,
        odometer: tr.odometer,
        lineDist: pos ? lineDistance(net, pos) : 0,
        lineLength: line?.length ?? 0,
        riders: tr.riders.length,
        seats: seats(tr),
        delivered: tr.delivered,
        routeId: tr.route?.id ?? null,
        routeNext: tr.route ? (stopName.get(tr.route.stops[tr.route.index]) ?? null) : null,
        derailed: tr.derailed,
        curve: tr.lateral / DERAIL_LATERAL,
      };
    });

    const info = this.editor.info();
    const state: ViewState = {
      mode: this.mode,
      mapEdit: this.mapEdit,
      editing: this.editing,
      paused: this.clock.paused,
      everStarted: this.everStarted,
      scale: this.clock.scale,
      trains,
      activeId: this.activeId,
      switches: net.switches.map((sw) => ({ id: sw.id, name: sw.name, state: sw.state, locked: locked.get(sw.id) ?? null })),
      next,
      card: this.card.info(this.project.rail.turnouts.some((t) => t.kind === 'ramal')),
      camera: this.rig.mode,
      time: this.stage.time,
      environment: this.project.env,
      muted: this.audio.muted,
      units: this.prefs.units,
      save: this.save,
      projectName: this.project.name,
      editor: {
        ...info,
        undo: this.history.undoLabel,
        redo: this.history.redoLabel,
        lines: this.project.rail.lines.map((l) => ({
          id: l.id,
          name: l.name,
          length: net.lines.get(l.id)?.length ?? 0,
          train: sim.trains.filter((t) => t.lineId === l.id).map(t => t.name).join(', ') || null,
        })),
        turnouts: this.project.rail.turnouts.map((t) => ({ id: t.id, name: t.name, kind: t.kind })),
        forest: this.project.forest.density,
        objects: this.project.objects.length,
        bench: { ...this.project.bench },
      },
      settings: { quality: this.prefs.quality, dof: this.prefs.dof, shadows: this.prefs.shadows, reducedMotion: this.prefs.reducedMotion, perf: this.prefs.perf },
      stops: this.project.stops.map((s) => ({ id: s.id, name: s.name, kind: s.kind })),
      routes: this.project.routes.map((r) => ({
        id: r.id,
        name: r.name,
        stops: r.stops.map((id) => stopName.get(id) ?? '?'),
        usable: !!active && r.stops.every((id) => stationLine.get(id) === active.lineId),
      })),
      routeDraft: this.routeDraft ? this.routeDraft.map((id) => stopName.get(id) ?? '?') : null,
      stations: sim.stops.filter((st) => st.kind === 'estacao').map((st) => ({ id: st.id, name: st.name, waiting: sim.waiting.get(st.id)?.length ?? 0 })),
      delivered: sim.delivered,
      derailOn: this.prefs.derail,
    };
    this.ui.render(state);

    if (this.mode === 'mapa') {
      this.ui.map.setOverlay(this.mapEdit ? this.editor.overlay2d() : null);
      this.ui.map.update({
        route,
        end,
        stations: sim.stops
          .filter((st) => st.kind === 'estacao')
          .map((st) => ({ id: st.id, waiting: sim.waiting.get(st.id)?.length ?? 0, order: this.routeDraft ? this.routeDraft.indexOf(st.id) + 1 : 0 })),
        switches: net.switches.map((sw) => ({ id: sw.id, state: sw.state, locked: locked.has(sw.id) })),
        trains: sim.trains
          .filter((t) => t.path.length)
          .map((t, i) => {
            const view = this.stage.trains.get(t.id)!;
            const d = view.locoDir;
            return {
              id: t.id,
              index: i + 1,
              active: t.id === this.activeId,
              head: { x: view.headPos.x, y: 0, z: view.headPos.z },
              tail: { x: view.tailPos.x, y: 0, z: view.tailPos.z },
              dir: { x: d.x * (t.reverser > 0 ? 1 : -1), y: 0, z: d.z * (t.reverser > 0 ? 1 : -1) },
            };
          }),
      });
    }

    this.updatePeople();

    if (this.prefs.perf) {
      const sorted = [...this.frames].sort((a, b) => a - b);
      const avg = sorted.reduce((a, b) => a + b, 0) / Math.max(sorted.length, 1);
      const p95 = sorted[Math.floor(sorted.length * 0.95)] ?? 0;
      const i = this.stage.info();
      this.ui.perf(`quadro  ${avg.toFixed(1)} ms (${(1000 / Math.max(avg, 0.1)).toFixed(0)} fps)\np95     ${p95.toFixed(1)} ms\nchamadas ${i.calls}\ntriâng.  ${(i.triangles / 1000).toFixed(0)} mil\ngeom/tex ${i.geometries}/${i.textures}`);
    } else {
      this.ui.perf(null);
    }
  }

  // --- Entrada ------------------------------------------------------------------

  private bindInput(): void {
    this.rig.hooks = {
      down: (ev) => (this.mode === 'oficina' ? this.editor.down(ev) : false),
      move: (ev, dragging) => {
        if (this.mode === 'oficina') this.editor.move(ev, dragging);
      },
      up: (ev, wasClick) => {
        if (this.mode === 'oficina') this.editor.up(ev, wasClick);
      },
      click: (ev) => {
        void this.audio.start();
        if (this.mode === 'oficina') {
          this.editor.click(ev);
          return;
        }
        const ray = this.rig.rayFrom(ev);
        const sw = this.stage.track.pickSwitch(ray);
        const train = this.stage.pickTrain(ray);
        if (train && train !== this.activeId) this.selectTrain(train);
        else if (sw && !train) this.sim.command({ type: 'switch', node: sw });
      },
      wheel: (ev) => (this.mode === 'oficina' ? this.editor.wheel(ev) : false),
    };

    window.addEventListener('keydown', (ev) => {
      const target = ev.target as HTMLElement | null;
      const typing = !!target && (target.tagName === 'INPUT' ? (target as HTMLInputElement).type === 'text' : target.tagName === 'SELECT' || target.tagName === 'TEXTAREA');
      const dialog = (document.getElementById('dialog') as HTMLDialogElement).open;
      // Atalhos suspensos enquanto se edita texto ou há um diálogo aberto.
      if (typing || dialog) return;
      void this.audio.start();
      const a = this.actions();
      const key = ev.key.toLowerCase();
      if (ev.ctrlKey || ev.metaKey) {
        if (key === 'z') {
          ev.preventDefault();
          if (this.editing) ev.shiftKey ? a.redo() : a.undo();
        } else if (key === 'y') {
          ev.preventDefault();
          if (this.editing) a.redo();
        } else if (key === 'd' && this.editing) {
          ev.preventDefault();
          a.duplicateSelection();
        }
        return;
      }
      if (key === 'f9') {
        ev.preventDefault();
        a.hideUi();
        return;
      }
      if (this.mode === 'mapa' && (key === '+' || key === '=' || key === '-' || key === '0')) {
        if (key === '0') this.ui.map.fit();
        else this.ui.map.zoomBy(key === '-' ? 1 / 1.3 : 1.3);
        return;
      }
      if (key === 'c') return a.cycleCamera();
      if (key === 'v') return a.setMode(this.mode === 'mapa' ? 'conducao' : 'mapa');
      if (this.editing) {
        if (key === 'escape') {
          if (this.editor.cancelGesture()) this.ui.toast('Gesto cancelado.', 'info', 1800);
        } else if (key === 'q') a.rotateSelection(-1);
        else if (key === 'e') a.rotateSelection(1);
        else if (key === 'delete' || key === 'backspace') a.deleteSelection();
        else if ('12345'.includes(key)) a.setTool((['selecionar', 'trilho', 'desvio', 'relevo', 'cenario'] as Tool[])[Number(key) - 1]);
        return;
      }
      const tr = this.active;
      if (key === ' ' || ev.code === 'Space') {
        ev.preventDefault();
        a.togglePause();
      } else if (key === 'tab') {
        ev.preventDefault();
        const ids = this.sim.trains.map((t) => t.id);
        if (ids.length > 1) this.selectTrain(ids[(ids.indexOf(this.activeId) + 1) % ids.length]);
      } else if (!tr) {
        return;
      } else if (key === 'w' || key === 'arrowup') a.setThrottle(tr.throttle + 0.05);
      else if (key === 's' || key === 'arrowdown') a.setThrottle(tr.throttle - 0.05);
      else if (key === 'd' || key === 'arrowright') a.setBrake(tr.brake + 0.1);
      else if (key === 'a' || key === 'arrowleft') a.setBrake(tr.brake - 0.1);
      else if (key === 'x') a.emergency();
      else if (key === 'r') a.toggleReverser();
      else if (key === 'h' && !ev.repeat) a.horn();
      else if (key === 'b') a.toggleBell();
      else if (key === 'l') a.toggleLights();
      else if (key === 'p') a.toggleAssist();
    });
  }

  private selectTrain(id: string): void {
    if (!this.sim.train(id)) return;
    this.activeId = id;
    this.audio.ui('clique');
    const view = this.stage.trains.get(id);
    if (view && (this.rig.mode === 'orbita' || this.rig.mode === 'superior')) this.rig.lookAt(view.locoPos);
    this.uiTimer = 0;
  }

  private setMode(mode: Mode): void {
    if (mode === this.mode) return;
    void this.audio.start();
    this.audio.ui('clique');
    const prev = this.mode;
    this.mode = mode;
    if (mode === 'oficina') {
      this.cameraBeforeBuild = this.rig.state;
      if (this.rig.mode === 'cabine' || this.rig.mode === 'passagem' || this.rig.mode === 'acompanhar') this.rig.setMode('orbita');
      if (this.coachKey === 'oficina' || (!this.prefs.coachDone && !this.coachSeen.has('construir'))) this.showCoach('construir');
    } else if (prev === 'oficina') {
      if (this.cameraBeforeBuild) this.rig.restore(this.cameraBeforeBuild);
      this.cameraBeforeBuild = null;
      if (this.coachKey === 'construir') this.showCoach('voltar');
    }
    this.syncEditing();
    this.uiTimer = 0;
  }

  /** Liga ou desliga as ferramentas conforme o modo. Editar congela o tempo e guarda o estado anterior. */
  private syncEditing(): void {
    const want = this.mode === 'oficina' || (this.mode === 'mapa' && this.mapEdit);
    if (want === this.editing) return;
    this.editing = want;
    if (want) {
      this.pausedBeforeBuild = this.clock.paused;
      this.clock.paused = true;
      this.clock.discard();
      this.editor.enter();
    } else {
      this.editor.leave();
      this.clock.paused = this.pausedBeforeBuild;
      this.clock.discard();
      this.ui.map.setOverlay(null);
      void this.saveNow();
    }
  }

  // --- Ações da interface -----------------------------------------------------------

  private actions(): Actions {
    const cmd = (c: Parameters<Sim['command']>[0]): void => {
      void this.audio.start();
      this.sim.command(c);
      this.uiTimer = 0;
    };
    const withTrain = (fn: (tr: Train) => void): void => {
      const tr = this.active;
      if (tr) fn(tr);
    };
    return {
      togglePause: () => {
        if (this.editing) return;
        void this.audio.start();
        this.audio.ui('clique');
        this.clock.paused = !this.clock.paused;
        this.clock.discard();
        if (!this.clock.paused) this.everStarted = true;
        this.uiTimer = 0;
      },
      setScale: (scale) => {
        this.clock.scale = scale;
        this.audio.ui('clique');
        this.uiTimer = 0;
      },
      selectTrain: (id) => this.selectTrain(id),
      setThrottle: (v) => withTrain((tr) => cmd({ type: 'throttle', train: tr.id, value: Math.round(v * 100) / 100 })),
      setBrake: (v) => withTrain((tr) => cmd({ type: 'brake', train: tr.id, value: Math.round(v * 100) / 100 })),
      toggleReverser: () => withTrain((tr) => cmd({ type: 'reverser', train: tr.id, value: tr.reverser > 0 ? -1 : 1 })),
      horn: () => withTrain((tr) => cmd({ type: 'horn', train: tr.id })),
      toggleBell: () => withTrain((tr) => cmd({ type: 'bell', train: tr.id, value: !tr.bell })),
      toggleLights: () =>
        withTrain((tr) => {
          cmd({ type: 'lights', train: tr.id, value: !tr.lights });
          this.stage.trains.get(tr.id)?.setLights(!tr.lights, this.stage.time !== 'dia');
        }),
      toggleAssist: () =>
        withTrain((tr) => {
          cmd({ type: 'assist', train: tr.id, value: !tr.assist.enabled });
          this.ui.toast(!tr.assist.enabled ? 'Parada assistida ligada: o trem freia sozinho na próxima parada.' : 'Parada assistida desligada.', 'info', 2600);
        }),
      emergency: () => withTrain((tr) => cmd(tr.derailed ? { type: 'rerail', train: tr.id } : tr.emergency ? { type: 'reset', train: tr.id } : { type: 'emergency', train: tr.id })),
      setMode: (mode) => this.setMode(mode),
      setCamera: (mode) => this.setCamera(mode),
      cycleCamera: () => {
        const order = this.mode === 'oficina' ? (['orbita', 'superior', 'bancada'] as CameraMode[]) : CAMERA_ORDER;
        this.setCamera(order[(order.indexOf(this.rig.mode) + 1) % order.length]);
      },
      toggleSwitch: (id) => cmd({ type: 'switch', node: id }),
      toggleTime: () => {
        this.stage.setTime(this.stage.time === 'dia' ? 'entardecer' : this.stage.time === 'entardecer' ? 'noite' : 'dia');
        // Ao entardecer as luzes dos trens acendem sozinhas.
        for (const tr of this.sim.trains) {
          tr.lights = this.stage.time !== 'dia';
          this.stage.trains.get(tr.id)?.setLights(tr.lights, tr.lights);
        }
        this.project.env.time = this.stage.time;
        this.audio.ui('clique');
        this.markDirty();
      },
      toggleMute: () => {
        void this.audio.start();
        this.audio.setMuted(!this.audio.muted);
        this.prefs.muted = this.audio.muted;
        this.savePrefs();
        this.uiTimer = 0;
      },
      fullscreen: () => {
        if (document.fullscreenElement) void document.exitFullscreen();
        else void document.documentElement.requestFullscreen?.();
      },
      photo: () => this.photo(),
      hideUi: () => {
        this.uiHidden = !this.uiHidden;
        this.ui.setHidden(this.uiHidden);
        if (!this.uiHidden) this.presentCoach();
      },
      startRoute: () => {
        if (this.sim.stops.filter((st) => st.kind === 'estacao').length < 2) {
          this.ui.toast('Uma rota precisa de pelo menos duas estações. Em Mapa → Editar → Cenário, coloque uma Estação perto da via.', 'aviso', 7000);
          return;
        }
        if (this.mapEdit) {
          this.mapEdit = false;
          this.syncEditing();
        }
        if (this.mode !== 'mapa') this.setMode('mapa');
        this.routeDraft = [];
        this.audio.ui('clique');
        this.ui.toast('Nova rota: toque nas estações do mapa, na ordem da viagem.', 'info', 5200);
        this.uiTimer = 0;
      },
      finishRoute: () => {
        const draft = this.routeDraft;
        if (!draft || draft.length < 2) return;
        if (this.project.routes.length >= 12) {
          this.ui.toast('Limite de 12 rotas atingido. Exclua uma para criar outra.', 'aviso');
          return;
        }
        const names = draft.map((id) => this.project.stops.find((st) => st.id === id)?.name ?? '?');
        const name = `${names[0]} → ${names[names.length - 1]}${draft.length > 2 ? ` (${draft.length} estações)` : ''}`.slice(0, 80);
        const route = { id: newId('rota'), name, stops: [...draft] };
        this.project.routes.push(route);
        this.routeDraft = null;
        this.audio.ui('confirma');
        this.ui.toast(`Rota criada: ${name}. Toque em Usar para o trem ativo segui-la.`, 'ok', 6000);
        this.markDirty();
        this.uiTimer = 0;
      },
      cancelRoute: () => {
        this.routeDraft = null;
        this.uiTimer = 0;
      },
      deleteRoute: (id) => {
        const route = this.project.routes.find((r) => r.id === id);
        if (!route) return;
        this.project.routes = this.project.routes.filter((r) => r.id !== id);
        for (const tr of this.sim.trains) if (tr.route?.id === id) cmd({ type: 'route', train: tr.id, route: null });
        this.ui.toast(`Rota excluída: ${route.name}.`, 'info', 2600);
        this.markDirty();
        this.uiTimer = 0;
      },
      assignRoute: (id) =>
        withTrain((tr) => {
          if (!id) {
            if (!tr.route) return;
            cmd({ type: 'route', train: tr.id, route: null });
            this.ui.toast(`${tr.name}: rota desligada. Agora quem dirige é você.`, 'info', 3200);
            this.markDirty();
            return;
          }
          const route = this.project.routes.find((r) => r.id === id);
          if (!route) return;
          const lines = new Map(this.sim.stops.map((st) => [st.id, this.sim.net.segments.get(st.pos.seg)?.lineId ?? '']));
          if (!route.stops.every((st) => lines.get(st) === tr.lineId)) {
            this.audio.ui('erro');
            this.ui.toast(`${tr.name} circula em outro circuito: esta rota tem estações que ele não alcança.`, 'aviso', 6000);
            return;
          }
          cmd({ type: 'route', train: tr.id, route: { id: route.id, stops: route.stops } });
          this.audio.ui('confirma');
          this.ui.toast(`${tr.name} na rota ${route.name}. ${this.clock.paused ? 'Aperte Iniciar para ele partir.' : 'Ele parte sozinho.'}`, 'ok', 5200);
          this.markDirty();
        }),
      renameStop: (id) => {
        const stop = this.project.stops.find((st) => st.id === id);
        if (!stop) return;
        void this.ui.prompt('Nome da estação', 'Nome', stop.name).then((name) => {
          if (!name || name === stop.name) return;
          stop.name = name;
          this.stopsChanged(`Estação renomeada para ${name}.`);
        });
      },
      removeStop: (id) => {
        const stop = this.project.stops.find((s) => s.id === id);
        if (!stop || stop.kind !== 'parada') return;
        this.project.stops = this.project.stops.filter((s) => s.id !== id);
        this.stopsChanged(`${stop.name} removida.`);
      },
      resetCard: () => {
        this.card.reset();
        this.uiTimer = 0;
      },
      setTool: (tool) => {
        this.editor.setTool(tool);
        this.audio.ui('clique');
        this.uiTimer = 0;
      },
      undo: () => {
        const label = this.history.undo();
        if (label) this.ui.toast(`Desfeito: ${label}.`, 'info', 2200);
        this.editor.refresh();
      },
      redo: () => {
        const label = this.history.redo();
        if (label) this.ui.toast(`Refeito: ${label}.`, 'info', 2200);
        this.editor.refresh();
      },
      setBrush: (patch) => {
        Object.assign(this.editor.brush, patch);
        this.uiTimer = 0;
      },
      setObjectType: (type) => {
        this.editor.setObjectType(type);
        this.uiTimer = 0;
      },
      setTurnout: (patch) => {
        this.editor.setTurnout(patch);
        this.uiTimer = 0;
      },
      startDrawing: () => this.editor.startDrawing(),
      cancelDrawing: () => this.editor.cancelDrawing(),
      deleteSelection: () => this.editor.deleteSelection(),
      rotateSelection: (dir) => this.editor.rotate(dir),
      scaleSelection: (dir) => this.editor.scale(dir),
      duplicateSelection: () => this.editor.duplicate(),
      raisePoint: (dir) => this.editor.raisePoint(dir),
      removeLine: (id) => {
        const line = this.project.rail.lines.find((l) => l.id === id);
        if (!line) return;
        void this.ui.confirm('Remover circuito', `Remover ${line.name} e os desvios ligados a ele? Dá para desfazer com Ctrl+Z.`, 'Remover', true).then((ok) => {
          if (ok) this.editor.removeLine(id);
        });
      },
      setMapEdit: (on) => {
        this.mapEdit = on;
        this.audio.ui('clique');
        this.syncEditing();
        this.uiTimer = 0;
      },
      resizeBench: (width, depth) => void this.resizeBench(width, depth),
      setForest: (density) => {
        this.project.forest.density = density;
        this.scheduleForest();
        this.markDirty();
      },
      addTrain: (lineId) => {
        if (this.sim.trains.length >= 4 || !this.sim.net.lines.has(lineId)) return;
        const names = new Set(this.sim.trains.map(tr => tr.name));
        let i = 1;
        while (names.has('Trem ' + i)) i++;
        const tr = createTrain(newId('trem'), 'Trem ' + i, { loco: 'cais', cars: ['passageiros'], livery: 'ocre' }, '');
        this.sim.trains.push(tr);
        this.assignLine(tr.id, lineId);
        if (!tr.path.length) { this.sim.trains.pop(); return; }
        this.stage.syncTrains(this.sim.trains);
        this.stage.trains.get(tr.id)?.update(this.sim.net, 1);
        this.selectTrain(tr.id);
      },
      removeTrain: (id) => {
        const tr = this.sim.train(id);
        if (!tr || this.sim.trains.length < 2) return;
        void this.ui.confirm('Retirar trem', `Retirar ${tr.name} e seus carros desta maquete?`, 'Retirar', true).then(ok => {
          if (!ok || this.sim.train(id) !== tr || this.sim.trains.length < 2) return;
          this.sim.trains = this.sim.trains.filter(t => t !== tr);
          this.stage.syncTrains(this.sim.trains);
          if (this.activeId === id) this.selectTrain(this.sim.trains[0].id);
          this.card.reset();
          this.markDirty();
          this.uiTimer = 0;
        });
      },
      setLoco: (trainId, loco) => this.changeConsist(trainId, (def) => ({ ...def, loco })),
      addCar: (trainId, car) => this.changeConsist(trainId, (def) => (def.cars.length >= MAX_CARS || !CARS[car] ? def : { ...def, cars: [...def.cars, car] })),
      removeCar: (trainId) => this.changeConsist(trainId, (def) => ({ ...def, cars: def.cars.slice(0, -1) })),
      setLivery: (trainId, livery) => this.changeConsist(trainId, (def) => ({ ...def, livery })),
      assignLine: (trainId, lineId) => this.assignLine(trainId, lineId),
      rename: () => {
        void this.ui.prompt('Nome da maquete', 'Nome', this.project.name).then((name) => {
          if (!name) return;
          this.project.name = name;
          this.markDirty();
        });
      },
      newProject: () => void this.replaceProject('Nova maquete', 'Começar uma bancada quase vazia? A maquete atual fica guardada em Cópias guardadas.', 'Antes de nova maquete', () => createBlankProject()),
      region: (id) => void this.replaceProject(id === 'porto' ? 'Porto das Marés' : 'Chapada de Pedra',
        'Abrir a região? A maquete atual será guardada em Cópias guardadas.', 'Antes de trocar de região', () => createRegion(id)),
      restoreInitial: () =>
        void this.replaceProject('Restaurar a maquete inicial', 'Voltar à Serra do Café original? O trabalho atual fica guardado em Cópias guardadas.', 'Antes de restaurar', () => createDefaultProject()),
      duplicateProject: () => void this.duplicateProject(),
      exportProject: () => this.exportFile(),
      importProject: () => this.importFile(),
      openBackups: () => void this.openBackups(),
      setSetting: (key, value) => {
        if (key === 'weather' || key === 'cycle' || key === 'wires') {
          if (key === 'weather') this.project.env.weather = value === 'chuva' || value === 'neblina' ? value : 'limpo';
          else if (key === 'cycle') { this.project.env.cycle = !!value; this.cycleSeconds = 0; }
          else {
            this.stage.track.wires = this.project.env.wires = !!value;
            this.stage.rebuildTrack(this.sim.net, this.terrain, this.project.stops);
          }
          this.markDirty();
          return;
        }
        if (key === 'units') this.prefs.units = value === 'mph' ? 'mph' : 'kmh';
        else if (key === 'derail') {
          this.prefs.derail = !!value;
          this.sim.derailEnabled = this.prefs.derail;
        }
        else if (key === 'quality') {
          this.prefs.quality = value as Quality;
          this.frames.length = 0;
        }
        else (this.prefs[key] as boolean) = !!value;
        this.rig.reducedMotion = this.prefs.reducedMotion;
        this.stage.applySettings({ quality: this.prefs.quality, dof: this.prefs.dof, shadows: this.prefs.shadows });
        if (key === 'quality') this.rebuildForest();
        this.resize();
        this.savePrefs();
        this.uiTimer = 0;
      },
      openSettings: () => {
        const s = this.ui.current;
        if (s) this.ui.settings(s);
      },
    };
  }

  private setCamera(mode: CameraMode): void {
    if (this.mode === 'oficina' && (mode === 'cabine' || mode === 'passagem' || mode === 'acompanhar')) {
      this.ui.toast('Na Oficina use Órbita, Vista superior ou Bancada.', 'info', 2600);
      return;
    }
    this.rig.setMode(mode);
    this.audio.ui('clique');
    this.uiTimer = 0;
  }

  /** Cria uma parada pessoal a partir de um toque no mapa. */
  addStopAt(pos: NetPos): void {
    if (this.project.stops.length >= 40) {
      this.ui.toast('Limite de 40 paradas atingido.', 'aviso');
      return;
    }
    const n = this.project.stops.filter((s) => s.kind === 'parada').length + 1;
    const stop: StopData = { id: newId('parada'), name: `Parada ${n}`, kind: 'parada', anchor: anchorFor(this.sim.net, pos), wait: 8 };
    this.project.stops.push(stop);
    this.stopsChanged(`${stop.name} criada: espera de 8 s. Ligue a Parada assistida para o trem atendê-la.`);
  }

  /** Toque numa estação do mapa: entra na rota em criação. */
  stationClicked(id: string): void {
    const stop = this.sim.stops.find((st) => st.id === id);
    if (!stop) return;
    const draft = this.routeDraft;
    if (!draft) {
      const n = this.sim.waiting.get(id)?.length ?? 0;
      this.ui.toast(`${stop.name}: ${n === 0 ? 'ninguém esperando' : n === 1 ? '1 pessoa esperando' : `${n} pessoas esperando`}. Para ligar estações, use Nova rota.`, 'info', 3600);
      return;
    }
    if (draft[draft.length - 1] === id) return;
    const lineOf = (stopId: string): string => {
      const st = this.sim.stops.find((x) => x.id === stopId);
      return st ? (this.sim.net.segments.get(st.pos.seg)?.lineId ?? '') : '';
    };
    if (draft.length > 0 && lineOf(draft[0]) !== lineOf(id)) {
      this.audio.ui('erro');
      this.ui.toast(`${stop.name} fica em outro circuito, sem ligação com as estações já escolhidas.`, 'aviso', 5200);
      return;
    }
    if (draft.length >= 12) {
      this.ui.toast('Uma rota tem no máximo 12 estações.', 'aviso');
      return;
    }
    draft.push(id);
    this.audio.ui('clique');
    this.uiTimer = 0;
  }

  /** Passageiros esperando: figuras nas plataformas, em lugares fixos por estação. */
  private updatePeople(): void {
    const sim = this.sim;
    const stations = sim.stops.filter((st) => st.kind === 'estacao');
    const key = stations.map((st) => `${st.id}:${sim.waiting.get(st.id)?.length ?? 0}:${st.pos.seg}:${st.pos.s.toFixed(0)}`).join('|');
    if (key === this.peopleKey) return;
    this.peopleKey = key;
    const spots: PersonSpot[] = [];
    for (const st of stations) {
      const n = sim.waiting.get(st.id)?.length ?? 0;
      const seg = sim.net.segments.get(st.pos.seg);
      if (!n || !seg) continue;
      const side = (st as StopData).side ?? 1;
      let h = 0;
      for (let i = 0; i < st.id.length; i += 1) h = (h * 31 + st.id.charCodeAt(i)) >>> 0;
      for (let i = 0; i < n; i += 1) {
        const seed = (h + i * 2654435761) >>> 0;
        // A plataforma vai de 60 m atrás do marcador até 4 m à frente dele.
        const s = Math.max(0.5, st.pos.s - 3 - ((seed % 997) / 997) * 52);
        const p = seg.path.pointAt(s);
        const left = leftOf(seg.path.tangentAt(s));
        const lateral = side * (2.9 + (((seed >>> 10) % 100) / 100) * 2.1);
        spots.push({ x: p.x + left.x * lateral, y: p.y + 0.62, z: p.z + left.z * lateral, seed: seed % 100000 });
      }
    }
    this.stage.setPeople(spots);
  }

  private stopsChanged(message: string): void {
    this.sim.setStops(this.project.stops);
    pruneRoutes(this.project);
    this.stopsKey = JSON.stringify(this.project.stops);
    this.stage.rebuildTrack(this.sim.net, this.terrain, this.project.stops);
    this.updateMapStatic();
    this.audio.ui('confirma');
    this.ui.toast(message, 'ok');
    this.markDirty();
  }

  private changeConsist(trainId: string, fn: (def: Train['def']) => Train['def']): void {
    const tr = this.sim.train(trainId);
    if (!tr) return;
    const next = fn(tr.def);
    if (!LOCOS[next.loco]) return;
    const line = this.sim.net.lines.get(tr.lineId);
    const need = consistLength(next) + TRAIN_FIT_MARGIN;
    if (line && line.length < need) {
      // Explica o comprimento necessário antes de aplicar.
      this.ui.toast(`Via curta para esta composição: ${line.name} tem ${Math.round(line.length)} m e seriam necessários ${Math.round(need)} m.`, 'aviso', 6000);
      this.audio.ui('erro');
      this.uiTimer = 0;
      return;
    }
    const anchor = tr.path.length ? anchorFor(this.sim.net, headNetPos(this.sim.net, tr)) : null;
    if (anchor) {
      const candidate = { ...tr };
      setConsist(candidate, next);
      placeTrain(this.sim.net, candidate, headNetPos(this.sim.net, tr));
      if (!new BlockTable().reset(this.sim.net, this.sim.trains.map(t => t === tr ? candidate : t))) {
        this.ui.toast('Sem espaço livre para engatar. Afaste o outro trem.', 'aviso');
        return;
      }
    }
    if (tr.riders.length > seats({ ...tr, def: next })) {
      this.ui.toast('Há passageiros a bordo. Aguarde o desembarque antes de retirar o carro.', 'aviso');
      return;
    }
    setConsist(tr, next);
    const pos = anchor && resolveAnchor(this.sim.net, anchor);
    if (pos) {
      resetMotion(tr);
      placeTrain(this.sim.net, tr, pos, 1);
    }
    this.stage.syncTrains(this.sim.trains);
    this.audio.world3d('engate', 0.6);
    this.markDirty();
    this.uiTimer = 0;
  }

  private assignLine(trainId: string, lineId: string): void {
    const tr = this.sim.train(trainId);
    const line = this.sim.net.lines.get(lineId);
    if (!tr || !line || tr.lineId === lineId) return;
    if (tr.riders.length) {
      this.ui.toast('Aguarde o desembarque antes de mudar de circuito.', 'aviso');
      return;
    }
    if (line.length < tr.length + TRAIN_FIT_MARGIN) {
      this.ui.toast(`Via curta: ${line.name} tem ${Math.round(line.length)} m e ${tr.name} precisa de ${Math.round(tr.length + TRAIN_FIT_MARGIN)} m.`, 'aviso', 6000);
      return;
    }
    const candidate = { ...tr, lineId };
    const others = this.sim.trains.filter(t => t !== tr);
    const available = new BlockTable();
    const table = [candidate, ...others];
    const net = this.sim.net;
    let free = false;
    for (let i = 0; i < 100; i++) {
      const pos = resolveAnchor(net, { track: lineId, at: (0.65 + i / 100) % 1 });
      if (!pos || pos.s < tr.length + 2) continue;
      placeTrain(net, candidate, pos);
      if (available.reset(net, table)) { free = true; break; }
    }
    if (!free) {
      this.ui.toast('Nenhum trecho livre para esta composição.', 'aviso');
      return;
    }
    tr.route = null;
    tr.riders = [];
    tr.lineId = lineId;
    resetMotion(tr);
    tr.laps = 0;
    tr.lapArmed = false;
    placeTrain(net, tr, headNetPos(net, candidate));
    this.ui.toast(`${tr.name} agora circula em ${line.name}.`, 'ok');
    this.markDirty();
    this.uiTimer = 0;
  }

  // --- Arquivos ---------------------------------------------------------------------

  private async replaceProject(title: string, text: string, label: string, make: () => Project): Promise<void> {
    if (!(await this.ui.confirm(title, text, 'Continuar'))) return;
    try {
      await this.store.backup(cloneProject(this.snapshotProject()), label);
    } catch {
      this.ui.toast('Sem espaço para guardar a maquete atual. Exporte o JSON antes de continuar.', 'erro');
      return;
    }
    this.openProject(make());
    this.ui.toast('Maquete aberta. A anterior está em Cópias guardadas.', 'ok');
  }

  private openProject(project: Project): void {
    if (this.editing) {
      this.editor.leave();
      this.editing = false;
      this.mapEdit = false;
      this.mode = 'conducao';
      this.cameraBeforeBuild = null;
    }
    this.loadProject(project);
    void this.saveNow();
    this.uiTimer = 0;
  }

  /** Muda o tamanho do terreno a partir do centro, mantendo relevo, vias e peças. */
  private async resizeBench(width: number, depth: number): Promise<void> {
    const old = this.project.bench;
    if (old.width === width && old.depth === depth) {
      this.ui.toast('O terreno já tem esse tamanho.', 'info', 2400);
      return;
    }
    const issue = benchIssue(this.project, { width, depth });
    if (issue) {
      this.audio.ui('erro');
      this.ui.toast(issue, 'aviso', 7000);
      return;
    }
    const ok = await this.ui.confirm(
      'Mudar o tamanho do terreno',
      `De ${old.width} × ${old.depth} m para ${width} × ${depth} m. O relevo, as vias e as peças ficam onde estão. O histórico de desfazer é limpo e uma cópia da maquete atual fica em Cópias guardadas.`,
      'Mudar tamanho',
    );
    if (!ok) return;
    try {
      await this.store.backup(cloneProject(this.snapshotProject()), 'Antes de mudar o tamanho');
    } catch {
      this.ui.toast('Sem espaço para a cópia. Tamanho preservado.', 'erro');
      return;
    }
    this.terrain = resizeTerrain(this.terrain, width, depth, this.project.seed);
    this.project.bench = { width, depth };
    this.project.terrain = this.terrain.serialize();
    this.rig.bounds = { halfW: this.terrain.halfW, halfD: this.terrain.halfD };
    this.terrain.conform(this.sim.net);
    this.stage.setTerrain(this.terrain, this.project.region);
    this.history.clear();
    this.rebuildWorld();
    this.editor.refresh();
    this.ui.map.fit();
    this.audio.ui('confirma');
    this.ui.toast(`Terreno com ${width} × ${depth} m.`, 'ok');
    this.markDirty();
  }

  private async duplicateProject(): Promise<void> {
    try {
      await this.store.backup(cloneProject(this.snapshotProject()), 'Original da cópia');
    } catch {
      this.ui.toast('Sem espaço para guardar o original. Exporte o JSON.', 'erro');
      return;
    }
    this.project.id = newId('maquete');
    this.project.name = `${this.project.name} (cópia)`.slice(0, 60);
    this.markDirty();
    this.ui.toast('Você está editando uma cópia. O original ficou em Cópias guardadas.', 'ok');
  }

  private exportFile(): void {
    const text = exportProject(cloneProject(this.snapshotProject()));
    const blob = new Blob([text], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `${this.project.name.replace(/[^\p{L}\p{N}]+/gu, '-').replace(/^-|-$/g, '').toLowerCase() || 'maquete'}.linha-da-serra.json`;
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 2000);
    this.ui.toast('Projeto exportado em JSON.', 'ok');
  }

  private importFile(): void {
    const input = document.getElementById('file-input') as HTMLInputElement;
    input.value = '';
    input.onchange = async () => {
      const file = input.files?.[0];
      if (!file) return;
      const res = file.size > 3_000_000 ? ({ ok: false, error: 'Arquivo grande demais para uma maquete (limite de 3 MB).' } as const) : parseProject(await file.text());
      if (!res.ok) {
        this.audio.ui('erro');
        this.ui.toast(`Importação recusada: ${res.error}`, 'erro', 8000);
        return;
      }
      try {
        await this.store.backup(cloneProject(this.snapshotProject()), 'Antes de importar');
      } catch {
        this.ui.toast('Sem espaço para guardar o trabalho atual. Importação cancelada.', 'erro');
        return;
      }
      // Abre pausada, numa nova cópia.
      const project = res.project;
      project.id = newId('maquete');
      project.name = `${project.name} (importada)`.slice(0, 60);
      this.openProject(project);
      this.ui.toast(res.warnings.length ? `Importada com avisos: ${res.warnings[0]}` : 'Maquete importada. Ela abre pausada, numa nova cópia.', res.warnings.length ? 'aviso' : 'ok', 6500);
    };
    input.click();
  }

  private async openBackups(): Promise<void> {
    const list = await this.store.backups();
    const fmt = (t: number): string => new Date(t).toLocaleString('pt-BR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
    const key = await this.ui.choose(
      'Cópias guardadas',
      'Cópias feitas antes de restaurar, importar ou começar outra maquete. Ficam as seis mais recentes.',
      list.map((b) => ({ key: b.key, preview: b.preview, label: b.name, detail: `${b.label} · ${fmt(b.savedAt)}` })),
    );
    if (!key) return;
    const project = await this.store.loadBackup(key);
    if (!project) {
      this.ui.toast('Esta cópia está danificada e não pôde ser aberta.', 'erro');
      return;
    }
    try {
      await this.store.backup(cloneProject(this.snapshotProject()), 'Antes de abrir uma cópia');
    } catch {
      this.ui.toast('Não foi possível guardar a maquete atual. Exporte o JSON antes de continuar.', 'erro');
      return;
    }
    this.openProject(project);
    this.ui.toast(`${project.name} aberta.`, 'ok');
  }

  private photo(): void {
    this.audio.ui('foto');
    // Renderiza um quadro sem marcadores e lê o canvas no mesmo instante.
    for (const view of this.stage.trains.values()) view.setSelected(false);
    this.stage.track.setArrowsVisible(false);
    this.stage.overlay.visible = false;
    this.stage.render(this.rig.active, this.rig.focus, this.rig.mode !== 'cabine');
    const canvas = this.stage.renderer.domElement;
    canvas.toBlob((blob) => {
      this.stage.overlay.visible = true;
      if (!blob) return;
      const a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = `linha-da-serra-${new Date().toISOString().slice(0, 19).replace(/[:T]/g, '-')}.png`;
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 2000);
      this.ui.toast('Foto salva sem a interface.', 'ok', 2600);
    }, 'image/png');
  }
}
