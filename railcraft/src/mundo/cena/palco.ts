// Palco do mundo aberto: renderizador, carga dos modelos e atualização das vistas.

import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { ShaderPass } from 'three/examples/jsm/postprocessing/ShaderPass.js';
import { clamp, lerp, smoothstep } from '../../core/math';
import { VEHICLES } from '../catalogo';
import type { Sim, TrainUnit } from '../sim';
import { Sky } from './ceu';
import { Ground, paintLand, shadeMap } from './chao';
import { CitiesView, loadBuildings } from './cidade3d';
import { StationsView, benchModel, lampModel } from './estacao3d';
import { Grass } from './capim';
import { Extras } from './enfeites';
import { Forest, KINDS } from './mata';
import { Model, model, nightUniforms } from './modelos';
import { Smoke, TrainView3D } from './trem3d';
import { TrackView3D } from './via3d';

export type Quality = 'economica' | 'equilibrada' | 'alta';

interface Loaded {
  vehicles: Map<string, { near: Model; far: Model }>;
  buildings: Map<string, { near: Model; far: Model }>;
  trees: Model[];
  arch: Model;
  pillar: Model;
  portal: Model;
  signal: Model;
  light: Model;
  ship: Model;
  shelter: Model;
  shed: Model;
  shedEnd: Model;
  small: Model;
  mid: Model;
  big: Model;
  warehouse: Model;
  cars: Model[];
}

const FLIP: Record<string, number> = {};

let assets: Promise<Loaded> | null = null;
export function loadAssets(progress: (f: number) => void): Promise<Loaded> {
  if (assets) return assets;
  let done = 0;
  const total = 52;
  const tick = <T>(p: Promise<T>): Promise<T> => p.then((v) => {
    done += 1;
    progress(Math.min(1, done / total));
    return v;
  });
  assets = (async () => {
    const vehicles = new Map<string, { near: Model; far: Model }>();
    const jobs = Object.values(VEHICLES).map(async (v) => {
      const fb: [number, number, number, number] = [2.9, v.height, v.length, v.seats ? 0xc9a066 : 0x7a1f2b];
      const near = await tick(model(v.file, { length: v.length, yaw: FLIP[v.id], shiny: true, fallback: fb }));
      const far = v.lod ? await model(v.lod, { length: v.length, yaw: FLIP[v.id], fallback: fb }) : near;
      vehicles.set(v.id, { near, far: far.missing ? near : far });
    });
    const b = loadBuildings(() => {
      done += 1;
      progress(Math.min(1, done / total));
    });
    const one = (f: string, fit = {}): Promise<Model> => tick(model(f, fit));
    const [trees, arch, pillar, portal, shelter, shed, shedEnd, small, mid, big, warehouse, ca, cb, cc] = await Promise.all([
      Promise.all(KINDS.map((k) => one(`mundo/arvore_${k}`, { fallback: [6, 9, 6, 0x3f6a2c] }))),
      one('mundo/viaduto_arco', { keep: true, fallback: [10.4, 1.4, 20, 0x8d8a83] }),
      one('mundo/viaduto_pilar', { keep: true, fallback: [9, 10, 2.8, 0x8d8a83] }),
      one('mundo/tunel_portal', { keep: true, fallback: [18, 12, 1, 0x8d8a83] }),
      one('mundo/abrigo', { fallback: [4, 3.5, 8, 0x1f5c5a] }),
      one('mundo/gare_modulo', { keep: true, fallback: [20, 0.4, 20, 0x1f5c5a] }),
      one('mundo/gare_ponta', { keep: true, fallback: [20, 0.4, 0.4, 0x1f5c5a] }),
      one('mundo/estacao_pequena', { fallback: [24, 7, 11, 0xeadfc6] }),
      one('mundo/estacao_pequena', { fallback: [24, 7, 11, 0xeadfc6] }),
      one('mundo/estacao_grande', { fallback: [60, 16, 16, 0xeadfc6] }),
      one('mundo/armazem', { fallback: [24, 8, 11, 0x9a5a45] }),
      one('mundo/carro_a', { length: 4.3, fallback: [1.8, 1.4, 4.3, 0xb5553a] }),
      one('mundo/carro_b', { length: 4.3, fallback: [1.8, 1.4, 4.3, 0x1f5c5a] }),
      one('mundo/carro_c', { length: 4.3, fallback: [1.8, 1.4, 4.3, 0xeadfc6] }),
    ]);
    const signal = await one('mundo/sinal', { keep: true, fallback: [0.3, 5, 0.3, 0x333333] });
    const [light, ship] = await Promise.all([one('mundo/farol'), one('mundo/navio', { keep: false })]);
    const bus = await one('mundo/onibus', { length: 11, fallback: [2.5, 3, 11, 0xd9b45a] });
    const truck = await one('mundo/caminhao', { length: 8, fallback: [2.4, 2.9, 8, 0x3b5b7a] });
    await Promise.all(jobs);
    return { vehicles, buildings: await b, trees, arch, pillar, portal, signal, light, ship, shelter, shed, shedEnd, small, mid, big, warehouse, cars: [ca, cb, cc, bus, truck] };
  })();
  return assets;
}

/** Textura repetível de arquivo, com reserva de ruído enquanto não existir. */
function tile(file: string, color: number): THREE.Texture {
  const c = document.createElement('canvas');
  c.width = c.height = 256;
  const g = c.getContext('2d')!;
  const q = new THREE.Color(color);
  g.fillStyle = `#${q.getHexString()}`;
  g.fillRect(0, 0, 256, 256);
  let s = color % 9973;
  const r = (): number => ((s = (s * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 9000; i += 1) {
    g.fillStyle = r() < 0.5 ? 'rgba(255,255,230,0.09)' : 'rgba(20,20,0,0.1)';
    g.fillRect(r() * 256, r() * 256, 1 + r() * 4, 1 + r() * 4);
  }
  const t = new THREE.Texture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 4;
  t.needsUpdate = true;
  const img = new Image();
  img.onload = () => {
    t.dispose();
    t.image = img;
    t.needsUpdate = true;
  };
  img.src = `./texturas/${file}`;
  return t;
}

/** Quadro intermediário do efeito de miniatura: 32 bits por ponto pesam metade na placa integrada. */
const buffer = (q: Quality): THREE.WebGLRenderTarget =>
  new THREE.WebGLRenderTarget(4, 4, q === 'alta' ? { type: THREE.HalfFloatType, samples: 4 } : { format: THREE.RGBFormat, type: THREE.UnsignedInt101111Type, samples: 2 });

const TILT = {
  uniforms: { tDiffuse: { value: null }, uStep: { value: new THREE.Vector2() }, uAmount: { value: 1 }, uY: { value: 0.46 } },
  vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }',
  fragmentShader: `uniform sampler2D tDiffuse; uniform vec2 uStep; uniform float uAmount; uniform float uY; varying vec2 vUv;
    void main(){
      float k = smoothstep(0.17, 0.62, abs(vUv.y - uY)) * uAmount;
      vec4 c = texture2D(tDiffuse, vUv);
      if (k > 0.02) {
        vec2 d = uStep * k; vec4 s = c * 0.2; 
        s += (texture2D(tDiffuse, vUv + d) + texture2D(tDiffuse, vUv - d)) * 0.165;
        s += (texture2D(tDiffuse, vUv + d * 2.1) + texture2D(tDiffuse, vUv - d * 2.1)) * 0.125;
        s += (texture2D(tDiffuse, vUv + d * 3.3) + texture2D(tDiffuse, vUv - d * 3.3)) * 0.075;
        s += (texture2D(tDiffuse, vUv + d * 4.6) + texture2D(tDiffuse, vUv - d * 4.6)) * 0.035;
        c = s;
      }
      gl_FragColor = c;
    }`,
};

export class Stage3D {
  readonly renderer: THREE.WebGLRenderer;
  readonly scene = new THREE.Scene();
  readonly sky: Sky;
  readonly smoke = new Smoke();
  ground!: Ground;
  forest!: Forest;
  cities!: CitiesView;
  stations!: StationsView;
  track!: TrackView3D;
  grass!: Grass;
  extras!: Extras;
  private beat = 0;
  readonly trains = new Map<number, TrainView3D>();
  land!: HTMLCanvasElement;
  map!: HTMLCanvasElement;
  quality: Quality = 'equilibrada';
  tilt = true;
  shadows = true;
  private composer: EffectComposer;
  private pass: RenderPass;
  private blurH: ShaderPass;
  private blurV: ShaderPass;
  private loaded!: Loaded;
  private sim!: Sim;
  private world = new THREE.Group();
  private lampMat: THREE.SpriteMaterial;
  private beam = new THREE.SpotLight(0xffe3ac, 0, 260, 0.34, 0.6, 1);
  private beamOn = false;
  private rain?: THREE.LineSegments;
  private light = new THREE.Color();
  private puffAt = new Map<number, number>();
  private scale = 1;
  private slow = 0;
  private fast = 0;
  frameMs = 16;

  constructor(readonly canvas: HTMLCanvasElement) {
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFShadowMap;
    this.renderer.info.autoReset = false;
    const pm = new THREE.PMREMGenerator(this.renderer);
    this.scene.environment = pm.fromScene(new RoomEnvironment(), 0.04).texture;
    this.scene.environmentIntensity = 0.5;
    pm.dispose();
    this.sky = new Sky(this.scene);
    this.scene.add(this.world, this.smoke.points, this.beam, this.beam.target);
    const c = document.createElement('canvas');
    c.width = c.height = 64;
    const g = c.getContext('2d')!;
    const gr = g.createRadialGradient(32, 32, 0, 32, 32, 32);
    gr.addColorStop(0, 'rgba(255,248,220,1)');
    gr.addColorStop(0.25, 'rgba(255,225,150,0.6)');
    gr.addColorStop(1, 'rgba(255,200,110,0)');
    g.fillStyle = gr;
    g.fillRect(0, 0, 64, 64);
    this.lampMat = new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(c), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, fog: false });
    this.composer = new EffectComposer(this.renderer, buffer('equilibrada'));
    this.pass = new RenderPass(this.scene, new THREE.PerspectiveCamera());
    this.blurH = new ShaderPass(TILT);
    this.blurV = new ShaderPass(TILT);
    this.composer.addPass(this.pass);
    this.composer.addPass(this.blurH);
    this.composer.addPass(this.blurV);
    this.composer.addPass(new OutputPass());
  }

  /** Monta o cenário de um mundo; `progress` recebe fração e texto. */
  async mount(sim: Sim, progress: (f: number, text: string) => void): Promise<void> {
    this.sim = sim;
    const pause = (): Promise<void> => new Promise((r) => setTimeout(r));
    this.loaded = await loadAssets((f) => progress(f * 0.45, 'Trazendo trens, prédios e árvores'));
    const size = this.quality === 'economica' ? 1024 : 2048;
    const it = paintLand(sim.world, size);
    let t0 = performance.now();
    for (;;) {
      const r = it.next();
      if (r.done) {
        this.land = r.value;
        break;
      }
      if (performance.now() - t0 > 30) {
        progress(0.45 + r.value * 0.35, 'Plantando lavouras e abrindo estradas');
        await pause();
        t0 = performance.now();
      }
    }
    progress(0.82, 'Desenhando o mapa');
    await pause();
    this.map = shadeMap(sim.world, this.land, 1024);
    const paint = new THREE.CanvasTexture(this.land);
    paint.colorSpace = THREE.SRGBColorSpace;
    paint.flipY = false;
    paint.anisotropy = 4;
    const a = this.loaded;
    this.world.clear();
    this.trains.clear();
    this.ground = new Ground(sim.world, sim.rails, paint, { grass: tile('grama.jpg', 0x808080), earth: tile('terra.jpg', 0x9a7a55), rock: tile('rocha.jpg', 0x8a8378) });
    this.track = new TrackView3D(sim.rails, a.arch, a.pillar, a.portal, a.signal);
    this.grass = new Grass(sim.rails, (x, z) => this.cities.paved(x, z));
    this.extras = new Extras(sim.world, sim.rails, a.buildings.get('fazenda')!, a.light, a.ship);
    this.forest = new Forest(this.renderer, sim.world, sim.rails, a.trees);
    this.cities = new CitiesView(sim, a.buildings, a.cars);
    this.forest.paved = this.extras.paved = (x, z) => this.cities.paved(x, z);
    this.extras.clear();
    this.stations = new StationsView(sim, { small: a.small, mid: a.mid, big: a.big, shelter: a.shelter, shed: a.shed, shedEnd: a.shedEnd, lamp: lampModel(), bench: benchModel(), warehouse: a.warehouse, car: a.cars[0], tree: a.trees[0] });
    this.world.add(this.ground.group, this.track.group, this.forest.group, this.grass.mesh, this.extras.group, this.cities.group, this.stations.group);
    sim.world.cities.forEach((c, i) => this.forest.setCityTrees(c, sim.plans[i].trees));
    this.applyQuality(this.quality);
    this.railsChanged();
    progress(0.9, 'Levantando a serra');
    await pause();
  }

  /** Constrói o relevo em volta da câmera antes de abrir a cortina. */
  async warm(cam: THREE.PerspectiveCamera, progress: (f: number) => void): Promise<void> {
    for (let i = 0; i < 90; i += 1) {
      this.ground.update(cam.position, 26);
      this.forest.update(cam.position, this.light, 14);
      progress(Math.min(1, i / 40));
      await new Promise((r) => setTimeout(r));
      if (!this.ground.building) break;
    }
  }

  applyQuality(q: Quality): void {
    this.quality = q;
    const s = q === 'alta' ? 3072 : q === 'economica' ? 1024 : 2048;
    const sh = this.sky.sun.shadow;
    if (sh.mapSize.x !== s) {
      sh.mapSize.set(s, s);
      sh.map?.dispose();
      sh.map = null;
    }
    this.sky.sun.castShadow = this.shadows;
    if (this.ground) {
      this.ground.detail = q === 'alta' ? 1.25 : q === 'economica' ? 0.7 : 1;
      this.forest.near = q === 'alta' ? 190 : q === 'economica' ? 70 : 125;
      this.forest.far = q === 'alta' ? 3000 : q === 'economica' ? 1500 : 2300;
      this.grass.reach = q === 'alta' ? 60 : q === 'economica' ? 0 : 46;
      this.grass.reset();
      this.cities.nearRange = q === 'alta' ? 460 : q === 'economica' ? 190 : 320;
    }
    this.composer.reset(buffer(q));
    this.scale = 1;
    this.resize();
  }

  resize(): void {
    const w = this.canvas.clientWidth || innerWidth;
    const h = this.canvas.clientHeight || innerHeight;
    const top = this.quality === 'alta' ? 1.5 : this.quality === 'economica' ? 0.8 : 1;
    // Tela pequena de celular tem poucos pontos de CSS e muitos de verdade: ali a conta é pelo total de pontos.
    const points = this.quality === 'alta' ? 2.2e6 : this.quality === 'economica' ? 0.75e6 : 1.2e6;
    const pr = Math.min(devicePixelRatio, Math.max(top, Math.sqrt(points / Math.max(1, w * h)))) * this.scale;
    this.renderer.setPixelRatio(pr);
    this.renderer.setSize(w, h, false);
    this.composer.setPixelRatio(pr);
    this.composer.setSize(w, h);
    const px = 1.5;
    this.blurH.uniforms.uStep.value.set(px / w, 0);
    this.blurV.uniforms.uStep.value.set(0, px / h);
  }

  /** Bairro novo ou quadra reformada: refaz chão, árvores, ruas e o que mais estiver por perto. */
  townChanged(city: number, x: number, z: number, reach: number): void {
    this.ground.invalidate(x - reach, z - reach, x + reach, z + reach);
    this.forest.setCityTrees(this.sim.world.cities[city], this.sim.plans[city].trees);
    this.forest.invalidate(x - reach, z - reach, x + reach, z + reach);
    this.cities.townChanged(city);
    this.extras.clear();
    this.grass.reset();
  }

  railsChanged(): void {
    for (const b of this.track.sync()) {
      this.ground.invalidate(b.x0, b.z0, b.x1, b.z1);
      this.forest.invalidate(b.x0, b.z0, b.x1, b.z1);
    }
    this.ground.setPortals(this.track.portals());
    this.stations.sync();
    this.grass.reset();
    this.extras.clear();
    this.cities.railsChanged();
  }

  private syncTrains(): void {
    for (const [id, v] of this.trains) if (!this.sim.trains.has(id) || this.sim.trains.get(id) !== v.t) {
      this.world.remove(v.group);
      this.trains.delete(id);
    }
    for (const t of this.sim.trains.values()) if (!this.trains.has(t.id)) {
      const v = new TrainView3D(t, this.loaded.vehicles, this.lampMat);
      this.trains.set(t.id, v);
      this.world.add(v.group);
    }
  }

  view(t: TrainUnit | null): TrainView3D | null {
    return t ? this.trains.get(t.id) ?? null : null;
  }

  /** Posiciona os trens antes da câmera, para ela seguir a posição deste quadro. */
  placeTrains(cam: THREE.Vector3, back: (t: TrainUnit) => number): void {
    this.syncTrains();
    const lod = this.quality === 'economica' ? 120 : 260;
    for (const v of this.trains.values()) v.update(this.sim, cam, this.sky.night, lod, back(v.t));
  }

  render(cam: THREE.PerspectiveCamera, focus: THREE.Vector3, dist: number, dt: number, time: number, driven: TrainUnit | null, free: boolean): void {
    this.renderer.toneMappingExposure = this.sky.exposure;
    nightUniforms.uNight.value = this.sky.night;
    this.light.copy(this.sky.sun.color).multiplyScalar(this.sky.sun.intensity * 0.235 * lerp(1, 0.55, this.sky.night)).add(TMP.copy(this.sky.hemi.color).multiplyScalar(this.sky.hemi.intensity * 0.27 * lerp(1, 0.6, this.sky.night)));
    this.ground.update(cam.position, dt > 0.03 ? 3 : 5);
    this.forest.update(cam.position, TREE.copy(this.light).multiplyScalar(0.8), 2.5);
    this.cities.update(cam.position, dt, time, this.sky.night);
    this.extras.update(cam.position, dt, time);
    this.stations.update(cam.position, this.sky.night, time);
    this.track.update(cam.position, this.quality === 'economica' ? 420 : 900);
    cam.getWorldDirection(TMPV);
    TMPV.y = 0;
    this.grass.update(cam.position, TMPV.normalize());
    this.beat += 1;
    if (this.beat % 15 === 0) this.track.updateSignals((st, dir) => this.sim.signalOpen(st, dir));
    this.puffs(dt);
    this.smoke.update(dt, this.canvas.height, SMOKE.copy(this.light).multiplyScalar(0.95));
    this.headlight(driven);
    this.weather(cam.position, dt);
    const high = cam.position.y - focus.y;
    this.sky.follow(cam.position, focus, clamp(dist * 0.85, 70, 720), clamp(6200 + high * 2.2, 6200, 13000));
    this.sky.sun.castShadow = this.shadows && dist < 1500;
    this.renderer.info.reset();
    const amount = this.tilt && free && this.quality !== 'economica' ? smoothstep((dist - 45) / 60) * (1 - smoothstep((dist - 1100) / 900)) : 0;
    if (amount > 0.05) {
      this.pass.camera = cam;
      this.blurH.uniforms.uAmount.value = this.blurV.uniforms.uAmount.value = amount;
      this.composer.render();
    } else this.renderer.render(this.scene, cam);
    this.adapt(dt);
  }

  /** Baixa a resolução quando o quadro passa de 24 ms e devolve quando sobra folga. */
  private adapt(dt: number): void {
    const ms = dt * 1000;
    if (ms > 200) return;
    this.frameMs += (ms - this.frameMs) * 0.05;
    this.slow = this.frameMs > 25 ? this.slow + dt : 0;
    this.fast = this.frameMs < 17.5 ? this.fast + dt : 0;
    if (this.slow > 1.5 && this.scale > 0.62) {
      this.scale = Math.max(0.62, this.scale - 0.1);
      this.slow = 0;
      this.resize();
    } else if (this.fast > 8 && this.scale < 1) {
      this.scale = Math.min(1, this.scale + 0.1);
      this.fast = 0;
      this.resize();
    }
  }
  get resolution(): number {
    return this.scale;
  }

  private headlight(t: TrainUnit | null): void {
    const v = this.view(t);
    const on = !!v && this.sky.night > 0.15 && v.group.visible;
    if (on) {
      this.beam.position.copy(v.nose).add(TMPV.set(v.dir.x, 2.4, v.dir.z));
      this.beam.target.position.copy(v.nose).addScaledVector(v.dir, 60);
    }
    if (on !== this.beamOn) {
      this.beamOn = on;
      this.beam.intensity = on ? 420 : 0;
    }
  }

  private puffs(dt: number): void {
    for (const v of this.trains.values()) {
      const t = v.t;
      if (!v.group.visible || t.model.traction === 'eletrico' || t.state === 'acidente') continue;
      if (v.pos.distanceToSquared(this.sky.sun.target.position) > 700 * 700) continue;
      const work = clamp(t.accel / t.model.accel, 0, 1);
      const steam = t.model.traction === 'vapor';
      const rate = steam ? 3 + (t.v / t.model.vmax) * 9 + work * 5 : 1.2 + work * 7;
      const left = (this.puffAt.get(t.id) ?? 0) + dt * rate;
      const n = Math.floor(left);
      this.puffAt.set(t.id, left - n);
      for (let i = 0; i < Math.min(n, 3); i += 1) {
        TMPV.copy(v.pos).addScaledVector(v.dir, steam ? 4.6 : -2.4);
        TMPV.y += 4.3;
        this.smoke.emit(TMPV, TMPV2.set(v.dir.x * t.v * 0.35 + (Math.random() - 0.5) * 0.7, 2.6 + work * 2.4 + Math.random(), v.dir.z * t.v * 0.35 + (Math.random() - 0.5) * 0.7), steam ? 1.9 + work : 0.9 + work * 0.8, steam ? 3.6 : 2, steam ? 0.92 - work * 0.35 : 0.34);
      }
    }
  }

  private weather(cam: THREE.Vector3, dt: number): void {
    const k = this.sky.rain;
    if (k < 0.05) {
      if (this.rain) this.rain.visible = false;
      return;
    }
    if (!this.rain) {
      const g = new THREE.BufferGeometry();
      const p = new Float32Array(2600 * 6);
      for (let i = 0; i < p.length; i += 6) {
        p[i] = p[i + 3] = Math.random() * 90 - 45;
        p[i + 1] = Math.random() * 50 - 25;
        p[i + 4] = p[i + 1] + 0.8;
        p[i + 2] = p[i + 5] = Math.random() * 90 - 45;
      }
      g.setAttribute('position', new THREE.BufferAttribute(p, 3));
      this.rain = new THREE.LineSegments(g, new THREE.LineBasicMaterial({ color: 0xcfe2f2, transparent: true, opacity: 0.35, depthWrite: false, fog: false }));
      this.rain.frustumCulled = false;
      this.scene.add(this.rain);
    }
    this.rain.visible = true;
    (this.rain.material as THREE.LineBasicMaterial).opacity = 0.2 * k;
    const a = this.rain.geometry.getAttribute('position') as THREE.BufferAttribute;
    const p = a.array as Float32Array;
    for (let i = 0; i < p.length; i += 6) {
      p[i + 1] -= 34 * dt;
      if (p[i + 1] < -25) p[i + 1] += 50;
      p[i + 4] = p[i + 1] + 0.8;
    }
    a.needsUpdate = true;
    this.rain.position.copy(cam);
  }

  info(): { calls: number; tris: number } {
    const r = this.renderer.info.render;
    return { calls: r.calls, tris: r.triangles };
  }
}
const TMP = new THREE.Color();
const TREE = new THREE.Color();
const SMOKE = new THREE.Color();
const TMPV = new THREE.Vector3();
const TMPV2 = new THREE.Vector3();
