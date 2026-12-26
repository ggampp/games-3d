// Palco 3D: renderizador, luz, sala ao fundo, foco seletivo e as vistas do mundo.

import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { BokehPass } from 'three/examples/jsm/postprocessing/BokehPass.js';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import type { Network } from '../rail/network';
import type { Train } from '../sim/train';
import { ForestItem, OBJECT_BY_ID, SceneObject } from '../world/objects';
import type { Terrain } from '../world/terrain';
import { Assets, instanced } from './assets';
import { TerrainView } from './terrainMesh';
import { TrackView } from './trackMesh';
import { TrainView } from './trainMesh';

export type TimeOfDay = 'dia' | 'entardecer' | 'noite';
export type Quality = 'economica' | 'equilibrada' | 'alta';

/** Um passageiro esperando na plataforma. */
export interface PersonSpot {
  x: number;
  y: number;
  z: number;
  /** Variação de roupa e altura. */
  seed: number;
}

const PEOPLE_MAX = 260;
const CLOTHES = [0x7a1f2b, 0x1f5c5a, 0xd9b45a, 0x3b5b7a, 0xeadfc6, 0x8a6a48, 0xb5553a, 0x4f6b3a];
const SKIN = [0xe8c39e, 0xc68c5a, 0x8d5a3b, 0xf0d2b6];

export interface StageSettings {
  quality: Quality;
  dof: boolean;
  shadows: boolean;
}

function glowTexture(): THREE.Texture {
  const c = document.createElement('canvas');
  c.width = 64;
  c.height = 64;
  const ctx = c.getContext('2d')!;
  const g = ctx.createRadialGradient(32, 32, 0, 32, 32, 32);
  g.addColorStop(0, 'rgba(255,226,160,1)');
  g.addColorStop(0.3, 'rgba(255,200,110,0.55)');
  g.addColorStop(1, 'rgba(255,180,90,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 64, 64);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

export class Stage {
  readonly renderer: THREE.WebGLRenderer;
  readonly scene = new THREE.Scene();
  readonly world = new THREE.Group();
  readonly overlay = new THREE.Group();
  readonly track = new TrackView();
  terrainView: TerrainView | null = null;
  readonly trains = new Map<string, TrainView>();
  readonly objects = new Map<string, THREE.Object3D>();
  private objectsGroup = new THREE.Group();
  private forestGroup = new THREE.Group();
  private glowGroup = new THREE.Group();
  private glowMat: THREE.SpriteMaterial;
  private bodies: THREE.InstancedMesh;
  private heads: THREE.InstancedMesh;
  private sun: THREE.DirectionalLight;
  private hemi: THREE.HemisphereLight;
  private room: THREE.Group;
  private roomMats: THREE.MeshStandardMaterial[] = [];
  private windowMat: THREE.MeshBasicMaterial;
  private composer: EffectComposer;
  private renderPass: RenderPass;
  private bokeh: BokehPass;
  private sunDir = new THREE.Vector3(-0.5, 0.78, 0.42).normalize();
  settings: StageSettings = { quality: 'equilibrada', dof: true, shadows: true };
  time: TimeOfDay = 'dia';
  /** Tempo médio de quadro em ms (medidor). */
  frameMs = 16.7;

  constructor(
    canvas: HTMLCanvasElement,
    private assets: Assets,
  ) {
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.02;
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;

    const pmrem = new THREE.PMREMGenerator(this.renderer);
    this.scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
    this.scene.environmentIntensity = 0.45;
    this.scene.background = new THREE.Color(0xcdb89a);
    pmrem.dispose();

    this.hemi = new THREE.HemisphereLight(0xe3ecf4, 0x8c7a58, 0.9);
    this.sun = new THREE.DirectionalLight(0xfff0d4, 3.1);
    this.sun.castShadow = true;
    this.sun.shadow.bias = -0.0004;
    this.sun.shadow.normalBias = 0.6;
    const cam = this.sun.shadow.camera;
    cam.near = 10;
    cam.far = 900;
    this.scene.add(this.hemi, this.sun, this.sun.target);

    this.windowMat = new THREE.MeshBasicMaterial({ color: 0xfff6e0 });
    this.room = this.buildRoom();
    this.scene.add(this.room);

    this.glowMat = new THREE.SpriteMaterial({
      map: glowTexture(),
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      transparent: true,
    });
    this.glowGroup.visible = false;
    // Passageiros: corpo e cabeça instanciados, com cor por pessoa.
    const body = new THREE.CapsuleGeometry(0.24, 0.72, 3, 8);
    body.translate(0, 0.6, 0);
    this.bodies = new THREE.InstancedMesh(body, new THREE.MeshStandardMaterial({ roughness: 0.85 }), PEOPLE_MAX);
    this.heads = new THREE.InstancedMesh(new THREE.SphereGeometry(0.19, 10, 8), new THREE.MeshStandardMaterial({ roughness: 0.8 }), PEOPLE_MAX);
    for (const mesh of [this.bodies, this.heads]) {
      mesh.count = 0;
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      mesh.frustumCulled = false;
    }
    this.world.add(this.track.group, this.objectsGroup, this.forestGroup, this.glowGroup, this.bodies, this.heads);
    this.scene.add(this.world, this.overlay);

    const target = new THREE.WebGLRenderTarget(4, 4, { type: THREE.HalfFloatType, samples: 4 });
    this.composer = new EffectComposer(this.renderer, target);
    const dummy = new THREE.PerspectiveCamera();
    this.renderPass = new RenderPass(this.scene, dummy);
    this.bokeh = new BokehPass(this.scene, dummy, { focus: 80, aperture: 0.00008, maxblur: 0.007 });
    this.composer.addPass(this.renderPass);
    this.composer.addPass(this.bokeh);
    this.composer.addPass(new OutputPass());
    this.applySettings(this.settings);
    this.setTime('dia');
  }

  private buildRoom(): THREE.Group {
    const g = new THREE.Group();
    const wall = new THREE.MeshStandardMaterial({ color: 0xd8c4a4, roughness: 0.95, side: THREE.BackSide });
    const floor = new THREE.MeshStandardMaterial({ color: 0x8c6a48, roughness: 0.85 });
    const shelf = new THREE.MeshStandardMaterial({ color: 0x9a7650, roughness: 0.8 });
    this.roomMats.push(wall, floor, shelf);
    const shell = new THREE.Mesh(new THREE.BoxGeometry(2100, 760, 1800), wall);
    shell.position.y = 280;
    g.add(shell);
    const ground = new THREE.Mesh(new THREE.PlaneGeometry(2100, 1800), floor);
    ground.rotation.x = -Math.PI / 2;
    ground.position.y = -99;
    ground.receiveShadow = true;
    g.add(ground);
    // Janela na parede do fundo: a fonte da luz lateral quente.
    for (const x of [-420, 60]) {
      const win = new THREE.Mesh(new THREE.PlaneGeometry(330, 380), this.windowMat);
      win.position.set(x, 250, -898);
      g.add(win);
      const barMat = shelf;
      const bar1 = new THREE.Mesh(new THREE.BoxGeometry(346, 12, 8), barMat);
      bar1.position.set(x, 250, -894);
      const bar2 = new THREE.Mesh(new THREE.BoxGeometry(12, 396, 8), barMat);
      bar2.position.set(x, 250, -894);
      g.add(bar1, bar2);
    }
    // Estante com caixas, desfocada pelo foco seletivo.
    const colors = [0x1f5c5a, 0x7a1f2b, 0xeadfc6, 0xc9a45a, 0x3b5b7a, 0x8a6a48];
    for (let level = 0; level < 3; level += 1) {
      const board = new THREE.Mesh(new THREE.BoxGeometry(620, 10, 90), shelf);
      board.position.set(640, 70 + level * 130, -840);
      g.add(board);
      for (let i = 0; i < 7; i += 1) {
        const w = 50 + ((i * 37 + level * 11) % 40);
        const h = 60 + ((i * 53 + level * 29) % 50);
        const m = new THREE.MeshStandardMaterial({ color: colors[(i + level * 2) % colors.length], roughness: 0.8 });
        this.roomMats.push(m);
        const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, 60), m);
        b.position.set(380 + i * 82, 75 + level * 130 + h / 2, -840);
        g.add(b);
      }
    }
    for (const x of [340, 940]) {
      const post = new THREE.Mesh(new THREE.BoxGeometry(14, 520, 90), shelf);
      post.position.set(x, 160, -840);
      g.add(post);
    }
    return g;
  }

  setTerrain(terrain: Terrain, region?: string): void {
    if (this.terrainView) {
      this.world.remove(this.terrainView.group);
      this.terrainView.dispose();
    }
    this.terrainView = new TerrainView(terrain, region);
    this.world.add(this.terrainView.group);
  }

  setTime(time: TimeOfDay): void {
    this.time = time;
    const dusk = time !== 'dia';
    this.sunDir.set(dusk ? -0.82 : -0.5, dusk ? 0.3 : 0.78, dusk ? 0.36 : 0.42).normalize();
    this.sun.color.set(dusk ? 0xff9c58 : 0xfff0d4);
    this.sun.intensity = dusk ? 2.5 : 3.1;
    this.hemi.color.set(dusk ? 0x8c9cc4 : 0xe3ecf4);
    this.hemi.groundColor.set(dusk ? 0x4a3b32 : 0x8c7a58);
    this.hemi.intensity = dusk ? 0.5 : 0.9;
    this.scene.environmentIntensity = dusk ? 0.22 : 0.45;
    (this.scene.background as THREE.Color).set(dusk ? 0x6f5a4c : 0xcdb89a);
    this.windowMat.color.set(dusk ? 0xffb070 : 0xfff6e0);
    this.renderer.toneMappingExposure = dusk ? 0.95 : 1.02;
    if (time === 'noite') {
      this.sun.color.set(0x9dbfff);
      this.sun.intensity = 0.65;
      this.hemi.intensity = 0.28;
      this.scene.environmentIntensity = 0.12;
      this.windowMat.color.set(0x263865);
      (this.scene.background as THREE.Color).set(0x111e38);
    }
    this.glowGroup.visible = dusk;
    for (const view of this.trains.values()) view.setLights(view.train.lights, dusk);
  }

  private rain?: THREE.LineSegments;
  private weather = '';

  updateWeather(weather: string, dt: number, focus: THREE.Vector3, editing: boolean): void {
    const mode = editing ? 'limpo' : weather;
    const key = mode + this.time;
    if (key !== this.weather) {
      this.weather = key;
      const tint = this.time === 'noite' ? 0x263655 : this.time === 'dia' ? 0xc6d4d9 : 0x988984;
      this.scene.fog = mode === 'limpo' ? null : new THREE.FogExp2(tint, mode === 'chuva' ? 0.0025 : 0.006);
      if (this.rain) this.rain.visible = mode === 'chuva';
    }
    if (mode !== 'chuva') return;
    if (!this.rain) {
      const geometry = new THREE.BufferGeometry();
      const positions = new Float32Array(3600 * 6);
      for (let i = 0; i < positions.length; i += 6) {
        positions[i] = Math.random() * 200 - 100;
        positions[i + 1] = Math.random() * 68;
        positions[i + 2] = Math.random() * 200 - 100;
      }
      geometry.setAttribute('position', new THREE.BufferAttribute(positions, 3).setUsage(THREE.DynamicDrawUsage));
      this.rain = new THREE.LineSegments(geometry, new THREE.LineBasicMaterial({
        color: 0xd3eaff, transparent: true, opacity: 0.38, depthWrite: false,
      }));
      this.rain.frustumCulled = false;
      this.scene.add(this.rain);
    }
    this.rain.position.set(focus.x, 0, focus.z);
    const attr = this.rain.geometry.getAttribute('position');
    const v = attr.array;
    for (let i = 0; i < v.length; i += 6) {
      v[i + 1] = (v[i + 1] + 68 - 30 * dt) % 68;
      v[i + 3] = v[i] + 0.18;
      v[i + 4] = v[i + 1] + 1.2;
      v[i + 5] = v[i + 2];
    }
    attr.needsUpdate = true;
  }

  applySettings(s: StageSettings): void {
    this.settings = { ...s };
    const ratio = s.quality === 'economica' ? 0.85 : s.quality === 'alta' ? Math.min(devicePixelRatio, 2) : Math.min(devicePixelRatio, 1.5);
    this.renderer.setPixelRatio(ratio);
    const size = s.quality === 'alta' ? 4096 : s.quality === 'economica' ? 1024 : 2048;
    if (this.sun.shadow.mapSize.x !== size) {
      this.sun.shadow.mapSize.set(size, size);
      this.sun.shadow.map?.dispose();
      this.sun.shadow.map = null;
    }
    this.sun.castShadow = s.shadows;
    this.resize();
  }

  resize(): void {
    const canvas = this.renderer.domElement;
    const w = canvas.clientWidth || window.innerWidth;
    const h = canvas.clientHeight || window.innerHeight;
    this.renderer.setSize(w, h, false);
    this.composer.setPixelRatio(this.renderer.getPixelRatio());
    this.composer.setSize(w, h);
  }

  // --- Mundo ---------------------------------------------------------------

  rebuildTrack(net: Network, terrain: Terrain, stops: import('../project/project').StopData[]): void {
    this.track.rebuild(net, terrain, stops);
  }

  syncTrains(trains: Train[]): void {
    const alive = new Set(trains.map((t) => t.id));
    for (const [id, view] of this.trains) {
      if (!alive.has(id) || view.train !== trains.find((t) => t.id === id)) {
        this.world.remove(view.group);
        view.dispose();
        this.trains.delete(id);
      }
    }
    for (const tr of trains) {
      let view = this.trains.get(tr.id);
      if (!view) {
        view = new TrainView(tr, this.assets);
        this.trains.set(tr.id, view);
        this.world.add(view.group);
      } else {
        view.refresh();
      }
      view.setLights(tr.lights, this.time !== 'dia');
    }
  }

  placeObject(view: THREE.Object3D, o: SceneObject, terrain: Terrain): void {
    view.position.set(o.x, terrain.heightAt(o.x, o.z), o.z);
    view.rotation.y = o.rot;
    view.scale.setScalar(o.scale);
  }

  rebuildObjects(list: SceneObject[], terrain: Terrain): void {
    this.objectsGroup.clear();
    this.glowGroup.clear();
    this.objects.clear();
    for (const o of list) {
      if (!OBJECT_BY_ID.has(o.type)) continue;
      const view = this.assets.object(o.type).clone(true);
      view.userData.objectId = o.id;
      this.placeObject(view, o, terrain);
      this.objectsGroup.add(view);
      this.objects.set(o.id, view);
      if (o.type === 'poste' || o.type === 'estacao' || o.type === 'casa') {
        const glow = new THREE.Sprite(this.glowMat);
        const h = o.type === 'poste' ? 6.8 : o.type === 'estacao' ? 4.2 : 2.6;
        glow.position.set(o.x, view.position.y + h * o.scale, o.z);
        glow.scale.setScalar(o.type === 'poste' ? 7 : 10);
        this.glowGroup.add(glow);
      }
    }
  }

  /** Cria uma peça fantasma para a prévia de colocação. */
  makeGhost(type: string): THREE.Object3D {
    const ghost = this.assets.object(type).clone(true);
    ghost.traverse((o) => {
      const m = o as THREE.Mesh;
      if (!m.isMesh) return;
      const material = (m.material as THREE.MeshStandardMaterial).clone();
      material.transparent = true;
      material.opacity = 0.62;
      material.depthWrite = false;
      m.material = material;
      m.castShadow = false;
    });
    return ghost;
  }

  rebuildForest(items: ForestItem[], terrain: Terrain): void {
    for (const child of [...this.forestGroup.children]) {
      this.forestGroup.remove(child);
      child.traverse((o) => {
        const im = o as THREE.InstancedMesh;
        if (im.isInstancedMesh) im.dispose();
      });
    }
    const byType = new Map<string, THREE.Matrix4[]>();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    for (const it of items) {
      const m = new THREE.Matrix4().compose(
        new THREE.Vector3(it.x, terrain.heightAt(it.x, it.z) - 0.05, it.z),
        q.setFromAxisAngle(up, it.rot),
        new THREE.Vector3(it.scale, it.scale * (0.9 + ((it.x * 13.7 + it.z * 7.3) % 1 + 1) % 1 * 0.25), it.scale),
      );
      let list = byType.get(it.type);
      if (!list) {
        list = [];
        byType.set(it.type, list);
      }
      list.push(m);
    }
    for (const [type, mats] of byType) this.forestGroup.add(instanced(this.assets.objectLod(type, this.settings.quality === 'economica'), mats));
  }

  /** Passageiros esperando nas plataformas. */
  setPeople(spots: PersonSpot[]): void {
    const n = Math.min(spots.length, PEOPLE_MAX);
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const color = new THREE.Color();
    for (let i = 0; i < n; i += 1) {
      const s = spots[i];
      const tall = 0.9 + (s.seed % 7) * 0.03;
      q.setFromAxisAngle(up, s.seed * 1.7);
      m.compose(new THREE.Vector3(s.x, s.y, s.z), q, new THREE.Vector3(1, tall, 1));
      this.bodies.setMatrixAt(i, m);
      this.bodies.setColorAt(i, color.setHex(CLOTHES[s.seed % CLOTHES.length]));
      m.compose(new THREE.Vector3(s.x, s.y + 1.42 * tall, s.z), q, new THREE.Vector3(1, 1, 1));
      this.heads.setMatrixAt(i, m);
      this.heads.setColorAt(i, color.setHex(SKIN[(s.seed >> 3) % SKIN.length]));
    }
    for (const mesh of [this.bodies, this.heads]) {
      mesh.count = n;
      mesh.instanceMatrix.needsUpdate = true;
      if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
    }
  }

  pickObject(raycaster: THREE.Raycaster): string | null {
    const hits = raycaster.intersectObjects(this.objectsGroup.children, true);
    for (const hit of hits) {
      let o: THREE.Object3D | null = hit.object;
      while (o && !o.userData.objectId) o = o.parent;
      if (o) return o.userData.objectId as string;
    }
    return null;
  }

  pickTrain(raycaster: THREE.Raycaster): string | null {
    for (const [id, view] of this.trains) {
      if (raycaster.intersectObject(view.group, true).length) return id;
    }
    return null;
  }

  pickGround(raycaster: THREE.Raycaster): THREE.Vector3 | null {
    if (!this.terrainView) return null;
    const hit = raycaster.intersectObject(this.terrainView.ground, false)[0];
    return hit ? hit.point : null;
  }

  // --- Quadro --------------------------------------------------------------

  render(camera: THREE.Camera, focus: THREE.Vector3, dofWanted: boolean): void {
    // A sombra acompanha o ponto de interesse, em degraus para não tremer.
    const snap = 6;
    const fx = Math.round(focus.x / snap) * snap;
    const fz = Math.round(focus.z / snap) * snap;
    this.sun.target.position.set(fx, 0, fz);
    this.sun.position.set(fx + this.sunDir.x * 420, this.sunDir.y * 420, fz + this.sunDir.z * 420);
    const persp = camera as THREE.PerspectiveCamera;
    const dist = camera.position.distanceTo(focus);
    if (this.scene.fog instanceof THREE.FogExp2) {
      const density = this.weather.startsWith('chuva') ? 0.0025 : 0.006;
      this.scene.fog.density = Math.min(density, 0.62 / Math.max(dist, 1));
    }
    const extent = persp.isPerspectiveCamera ? THREE.MathUtils.clamp(dist * 0.95, 110, 300) : 300;
    const sc = this.sun.shadow.camera;
    if (Math.abs(sc.right - extent) > 12) {
      sc.left = -extent;
      sc.right = extent;
      sc.top = extent;
      sc.bottom = -extent;
      sc.updateProjectionMatrix();
    }
    const useDof = dofWanted && this.settings.dof && persp.isPerspectiveCamera && this.settings.quality !== 'economica';
    if (useDof) {
      this.renderPass.camera = camera;
      this.bokeh.camera = camera;
      const u = this.bokeh.uniforms as Record<string, { value: number }>;
      u.focus.value = dist;
      // Mais desfoque de perto, para vender a escala de miniatura.
      u.aperture.value = THREE.MathUtils.clamp(0.011 / Math.max(dist, 20), 0.00003, 0.00042);
      u.maxblur.value = 0.0075;
      this.composer.render();
    } else {
      this.renderer.render(this.scene, camera);
    }
  }

  info(): { calls: number; triangles: number; geometries: number; textures: number } {
    const i = this.renderer.info;
    return { calls: i.render.calls, triangles: i.render.triangles, geometries: i.memory.geometries, textures: i.memory.textures };
  }
}
