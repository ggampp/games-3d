// Biblioteca de modelos: GLB gerados (public/models) com peças procedurais de reserva.
// Cada peça sai normalizada: pivô na base, centrada, na escala padrão do catálogo.

import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { CARS, LOCOS, VehicleSpec } from '../sim/catalog';
import { OBJECT_TYPES } from '../world/objects';

interface ModelFit {
  /** Normaliza pela altura (peças esguias) ou pela maior dimensão em planta. */
  by: 'altura' | 'planta';
  value: number;
  /** Giro extra, em graus, para alinhar a frente do modelo gerado. */
  yaw?: number;
  /** Afunda a base, em metros, para esconder a placa do modelo gerado. */
  sink?: number;
}

const OBJECT_FIT: Record<string, ModelFit> = {
  estacao: { by: 'planta', value: 27 },
  armazem: { by: 'planta', value: 25 },
  casa: { by: 'planta', value: 11.5 },
  caixa_dagua: { by: 'altura', value: 11.5 },
  arvore: { by: 'planta', value: 10.5 },
  araucaria: { by: 'altura', value: 17 },
  arbusto: { by: 'planta', value: 2.6 },
  rocha: { by: 'planta', value: 4.2 },
  cerca: { by: 'planta', value: 5 },
  poste: { by: 'altura', value: 8 },
  banco: { by: 'planta', value: 2.3 },
  placa: { by: 'planta', value: 3.4 },
  carro: { by: 'planta', value: 4.6 },
};

/** Veículos gerados: inverter quando a frente do modelo ficou para trás. */
const VEHICLE_FLIP: Record<string, boolean> = {};

export interface Assets {
  /** Modelo de cenário normalizado (clonar antes de usar). */
  object(type: string): THREE.Object3D;
  /** Versão leve para a mata instanciada. */
  objectLod(type: string, simple?: boolean): THREE.Object3D;
  /** Carroceria gerada do veículo, ou null para usar a procedural. */
  vehicle(spec: VehicleSpec): THREE.Object3D | null;
  loaded: string[];
  missing: string[];
}

const mat = (color: number, rough = 0.85, metal = 0): THREE.MeshStandardMaterial =>
  new THREE.MeshStandardMaterial({ color, roughness: rough, metalness: metal });

const PALETTE = {
  cream: mat(0xeadfc6),
  tile: mat(0xb5553a, 0.8),
  teal: mat(0x1f5c5a, 0.6),
  wood: mat(0x8a6a48),
  darkWood: mat(0x5a4532),
  brick: mat(0x9a5a45),
  stone: mat(0x8d8a83, 0.95),
  iron: mat(0x3b3d40, 0.6, 0.3),
  wine: mat(0x7a1f2b, 0.6),
  leaf: mat(0x3f7a3a, 0.9),
  leafDark: mat(0x2c5e33, 0.9),
  leafLight: mat(0x5c9442, 0.9),
  trunk: mat(0x6b4c33, 0.95),
  cherry: mat(0xb02a2a, 0.6),
  glass: mat(0x25323a, 0.3),
  sack: mat(0xb89b6a, 0.95),
};

function mesh(geo: THREE.BufferGeometry, material: THREE.Material, x = 0, y = 0, z = 0): THREE.Mesh {
  const m = new THREE.Mesh(geo, material);
  m.position.set(x, y, z);
  m.castShadow = true;
  m.receiveShadow = true;
  return m;
}
const box = (w: number, h: number, d: number, material: THREE.Material, x = 0, y = 0, z = 0): THREE.Mesh =>
  mesh(new THREE.BoxGeometry(w, h, d), material, x, y + h / 2, z);

/** Telhado de duas águas ao longo do eixo X. */
function gableRoof(w: number, d: number, h: number, material: THREE.Material, y: number): THREE.Mesh {
  const shape = new THREE.Shape();
  shape.moveTo(-d / 2, 0);
  shape.lineTo(d / 2, 0);
  shape.lineTo(0, h);
  shape.closePath();
  const geo = new THREE.ExtrudeGeometry(shape, { depth: w, bevelEnabled: false });
  geo.rotateY(Math.PI / 2);
  geo.translate(-w / 2, 0, 0);
  return mesh(geo, material, 0, y, 0);
}

function building(w: number, d: number, wallH: number, roofH: number, wall: THREE.Material, trim: THREE.Material): THREE.Group {
  const g = new THREE.Group();
  g.add(box(w, 0.5, d + 0.6, PALETTE.stone));
  g.add(box(w - 0.6, wallH, d - 0.4, wall, 0, 0.5));
  g.add(gableRoof(w + 1, d + 1.6, roofH, PALETTE.tile, 0.5 + wallH));
  const n = Math.max(2, Math.floor(w / 4.5));
  for (let i = 0; i < n; i += 1) {
    const x = -w / 2 + (w / n) * (i + 0.5);
    for (const side of [1, -1]) {
      g.add(box(1.3, i % 2 ? 2.6 : 1.5, 0.16, i % 2 ? trim : PALETTE.glass, x, 0.5 + (i % 2 ? 0 : 1.3), (side * (d - 0.4)) / 2));
    }
  }
  return g;
}

function proceduralObject(type: string): THREE.Object3D {
  const g = new THREE.Group();
  switch (type) {
    case 'capela':
      g.add(building(10, 6, 5, 2, PALETTE.cream, PALETTE.wood), building(3, 3, 10, 2, PALETTE.cream, PALETTE.teal).translateX(3));
      break;
    case 'galpao': g.add(building(16, 8, 5, 2, PALETTE.brick, PALETTE.iron)); break;
    case 'guarita': g.add(building(4, 3, 3, 1, PALETTE.teal, PALETTE.cream)); break;
    case 'chale': g.add(building(8, 6, 3, 3, PALETTE.wood, PALETTE.cream)); break;
    case 'farol':
      for (let i = 0; i < 5; i++) g.add(mesh(new THREE.CylinderGeometry(2.3 - i * 0.22, 2.52 - i * 0.22, 2.8, 16), i % 2 ? PALETTE.tile : PALETTE.cream, 0, i * 2.8 + 1.4));
      g.add(mesh(new THREE.CylinderGeometry(1.65, 1.65, 1.9, 12), mat(0xffdd84), 0, 14.95),
        mesh(new THREE.ConeGeometry(2.1, 1.2, 12), PALETTE.wine, 0, 16.5));
      break;
    case 'silo':
      g.add(mesh(new THREE.CylinderGeometry(3.5, 3.5, 10, 24), PALETTE.stone, 0, 5),
        mesh(new THREE.ConeGeometry(3.6, 2, 24), PALETTE.teal, 0, 11));
      break;
    case 'ipe':
    case 'pinheiro':
    case 'moita': {
      const pine = type === 'pinheiro';
      const low = type === 'moita';
      if (!low) g.add(mesh(new THREE.CylinderGeometry(0.2, 0.45, 7, 8), PALETTE.trunk, 0, 3.5));
      if (pine) {
        for (let i = 0; i < 3; i++) g.add(mesh(new THREE.ConeGeometry(2.5 - i * 0.4, 5, 9), PALETTE.leafDark, 0, 5.5 + i * 2));
      } else {
        const leaves = low ? PALETTE.leafLight : mat(0xeaba26);
        for (let i = -1; i <= 1; i++) g.add(mesh(new THREE.DodecahedronGeometry(low ? 0.88 : 2.22), leaves, i * (low ? 0.68 : 1.55), (low ? 1 : 7) - Math.abs(i) * 0.45));
      }
      break;
    }
    case 'cacto':
      g.add(box(0.5, 4, 0.5, PALETTE.leaf, 0, 0));
      for (const x of [-0.8, 0.8]) g.add(box(0.8, 0.35, 0.35, PALETTE.leaf, x / 2, 1.6 + x / 2), box(0.35, 1.4, 0.35, PALETTE.leaf, x, 1.6 + x / 2));
      break;
    case 'barril':
      g.add(mesh(new THREE.CylinderGeometry(0.5, 0.5, 1.3, 12), PALETTE.wood, 0, 0.65));
      for (const y of [0.2, 1.1]) g.add(mesh(new THREE.CylinderGeometry(0.52, 0.52, 0.1, 12), PALETTE.iron, 0, y));
      break;
    case 'caixote':
    case 'conteiner': {
      const large = type === 'conteiner';
      const w = large ? 6 : 1.6, h = large ? 2.6 : 1.5, d = large ? 2.4 : 1.5;
      g.add(box(w, h, d, large ? PALETTE.teal : PALETTE.wood, 0, 0));
      for (let x = 0.12; x < w; x += 0.45) g.add(box(0.09, h, d + 0.1, large ? PALETTE.iron : PALETTE.darkWood, x - w / 2, 0));
      break;
    }
    case 'pallet':
      for (const z of [-0.6, 0.6]) g.add(box(2, 0.2, 0.18, PALETTE.darkWood, 0, 0, z));
      for (let i = -3; i <= 3; i++) g.add(box(0.23, 0.1, 1.5, PALETTE.wood, i * 0.28, 0.2));
      break;
    case 'lenha':
      for (let i = 0; i < 3; i++) for (let j = 0; j < 3 - i; j++)
        g.add(mesh(new THREE.CylinderGeometry(0.26, 0.26, 3, 9).rotateZ(Math.PI / 2), PALETTE.trunk, 0, 0.26 + i * 0.46, (j - 1 + i / 2) * 0.52));
      break;
    case 'muro':
      g.add(box(5, 1.4, 0.45, PALETTE.stone, 0, 0), box(5, 0.12, 0.56, PALETTE.cream, 0, 1.4)); break;
    case 'floreira':
      g.add(box(2, 0.5, 0.65, PALETTE.tile, 0, 0));
      for (const x of [-0.7, 0, 0.7]) g.add(mesh(new THREE.DodecahedronGeometry(0.36), PALETTE.leaf, x, 0.63), mesh(new THREE.SphereGeometry(0.17, 6, 4), PALETTE.cherry, x, 0.92));
      break;
    case 'mesa':
      g.add(box(2.6, 0.12, 1, PALETTE.wood, 0, 0.88));
      for (const x of [-1, 1]) g.add(box(0.16, 0.9, 0.8, PALETTE.darkWood, x, 0), box(2.6, 0.14, 0.45, PALETTE.wood, 0, 0.46, x));
      break;
    case 'poco':
      g.add(mesh(new THREE.CylinderGeometry(1, 1, 1, 12), PALETTE.stone, 0, 0.5), gableRoof(2.1, 2, 0.6, PALETTE.tile, 2));
      for (const x of [-0.85, 0.85]) g.add(box(0.13, 1.1, 0.14, PALETTE.wood, x, 0.95));
      break;
    case 'estacao': {
      g.add(building(22, 7, 4.2, 2.6, PALETTE.cream, PALETTE.teal));
      // Alpendre da plataforma, do lado +Z.
      const canopy = box(24, 0.25, 4.4, PALETTE.tile, 0, 4.1, 5.4);
      canopy.rotation.x = 0.12;
      g.add(canopy);
      for (let i = 0; i < 6; i += 1) g.add(box(0.28, 3.7, 0.28, PALETTE.darkWood, -10 + i * 4, 0.5, 7.2));
      g.add(box(26, 0.5, 5, PALETTE.stone, 0, 0, 5.6));
      break;
    }
    case 'armazem': {
      g.add(building(21, 9, 5, 3, PALETTE.brick, PALETTE.teal));
      g.add(box(8, 1.1, 2.6, PALETTE.wood, 0, 0, 5.8));
      for (let i = 0; i < 5; i += 1) g.add(box(1.1, 0.5, 0.8, PALETTE.sack, -2.4 + i * 1.2, 1.1, 5.9));
      break;
    }
    case 'casa':
      g.add(building(9, 6.5, 3.2, 2.2, PALETTE.cream, PALETTE.teal));
      break;
    case 'caixa_dagua': {
      for (const [x, z] of [[-1.8, -1.8], [1.8, -1.8], [-1.8, 1.8], [1.8, 1.8]] as const) g.add(box(0.4, 7, 0.4, PALETTE.darkWood, x, 0, z));
      g.add(box(4.4, 0.3, 4.4, PALETTE.darkWood, 0, 7));
      g.add(mesh(new THREE.CylinderGeometry(2.6, 2.6, 3.4, 18), PALETTE.wine, 0, 9, 0));
      g.add(mesh(new THREE.ConeGeometry(2.9, 1, 18), PALETTE.iron, 0, 11.2, 0));
      break;
    }
    case 'arvore': {
      g.add(mesh(new THREE.CylinderGeometry(0.45, 0.7, 4.6, 7), PALETTE.trunk, 0, 2.3, 0));
      const crown: [number, number, number, number, THREE.Material][] = [
        [0, 7, 0, 3.6, PALETTE.leaf],
        [2, 6.2, 0.6, 2.6, PALETTE.leafDark],
        [-1.8, 6.4, -0.8, 2.7, PALETTE.leafLight],
        [0.3, 6, -2, 2.4, PALETTE.leaf],
        [-0.4, 8.6, 0.5, 2.4, PALETTE.leafLight],
      ];
      for (const [x, y, z, r, m] of crown) g.add(mesh(new THREE.IcosahedronGeometry(r, 1), m, x, y, z));
      break;
    }
    case 'araucaria': {
      g.add(mesh(new THREE.CylinderGeometry(0.32, 0.5, 14, 7), PALETTE.trunk, 0, 7, 0));
      for (let i = 0; i < 3; i += 1) {
        const r = 4.2 - i * 1.1;
        const disc = mesh(new THREE.CylinderGeometry(r, r * 0.55, 0.9, 9), i % 2 ? PALETTE.leaf : PALETTE.leafDark, 0, 13.2 + i * 1.5, 0);
        g.add(disc);
      }
      break;
    }
    case 'arbusto': {
      g.add(mesh(new THREE.IcosahedronGeometry(1.1, 1), PALETTE.leafDark, 0, 0.9, 0));
      g.add(mesh(new THREE.IcosahedronGeometry(0.75, 1), PALETTE.leaf, 0.6, 1.2, 0.3));
      for (let i = 0; i < 5; i += 1) {
        const a = i * 1.26;
        g.add(mesh(new THREE.SphereGeometry(0.09, 5, 4), PALETTE.cherry, Math.cos(a) * 0.95, 1 + (i % 3) * 0.25, Math.sin(a) * 0.95));
      }
      break;
    }
    case 'rocha': {
      const a = mesh(new THREE.DodecahedronGeometry(1.6, 0), PALETTE.stone, 0, 0.9, 0);
      a.scale.set(1.2, 0.75, 1);
      const b = mesh(new THREE.DodecahedronGeometry(1, 0), PALETTE.stone, 1.4, 0.5, 0.6);
      b.rotation.set(0.4, 0.8, 0.1);
      g.add(a, b);
      break;
    }
    case 'cerca': {
      for (const x of [-2.4, 0, 2.4]) g.add(box(0.2, 1.4, 0.2, PALETTE.darkWood, x, 0, 0));
      g.add(box(5, 0.14, 0.08, PALETTE.wood, 0, 0.55, 0), box(5, 0.14, 0.08, PALETTE.wood, 0, 1.05, 0));
      break;
    }
    case 'poste': {
      g.add(mesh(new THREE.CylinderGeometry(0.13, 0.18, 8, 7), PALETTE.darkWood, 0, 4, 0));
      g.add(box(2.2, 0.16, 0.16, PALETTE.darkWood, 0, 7.2, 0));
      const lamp = mesh(new THREE.ConeGeometry(0.45, 0.4, 10), PALETTE.teal, 0.9, 6.7, 0);
      lamp.name = 'lampada';
      g.add(lamp);
      break;
    }
    case 'banco': {
      g.add(box(2.2, 0.1, 0.6, PALETTE.wood, 0, 0.5, 0), box(2.2, 0.55, 0.08, PALETTE.wood, 0, 0.6, -0.3));
      for (const x of [-0.95, 0.95]) g.add(box(0.1, 0.5, 0.6, PALETTE.teal, x, 0, 0));
      break;
    }
    case 'placa': {
      for (const x of [-1.2, 1.2]) g.add(box(0.16, 2.4, 0.16, PALETTE.darkWood, x, 0, 0));
      g.add(box(3, 0.9, 0.1, PALETTE.teal, 0, 1.5, 0));
      g.add(box(2.7, 0.66, 0.12, mat(0x245f5c, 0.5), 0, 1.62, 0));
      break;
    }
    case 'carro': {
      g.add(box(4.4, 0.7, 1.8, PALETTE.wine, 0, 0.35));
      g.add(box(2.2, 0.65, 1.6, PALETTE.cream, -0.2, 1.05));
      const tyre = new THREE.CylinderGeometry(0.36, 0.36, 0.26, 10);
      tyre.rotateX(Math.PI / 2);
      for (const [x, z] of [[-1.4, -0.85], [1.4, -0.85], [-1.4, 0.85], [1.4, 0.85]] as const) g.add(mesh(tyre, PALETTE.iron, x, 0.36, z));
      break;
    }
    default:
      g.add(box(2, 2, 2, PALETTE.stone));
  }
  return g;
}

/** Versões leves para a mata instanciada (poucas centenas de triângulos). */
function proceduralLod(type: string): THREE.Object3D {
  const g = new THREE.Group();
  if (type === 'arvore') {
    g.add(mesh(new THREE.CylinderGeometry(0.4, 0.65, 4.4, 5), PALETTE.trunk, 0, 2.2, 0));
    g.add(mesh(new THREE.IcosahedronGeometry(3.5, 0), PALETTE.leaf, 0, 6.8, 0));
    g.add(mesh(new THREE.IcosahedronGeometry(2.4, 0), PALETTE.leafLight, 1.7, 6.2, 0.9));
    g.add(mesh(new THREE.IcosahedronGeometry(2.5, 0), PALETTE.leafDark, -1.6, 6.3, -1));
  } else if (type === 'araucaria') {
    g.add(mesh(new THREE.CylinderGeometry(0.3, 0.48, 14, 5), PALETTE.trunk, 0, 7, 0));
    g.add(mesh(new THREE.CylinderGeometry(4.2, 2.2, 0.9, 7), PALETTE.leafDark, 0, 13.2, 0));
    g.add(mesh(new THREE.CylinderGeometry(3, 1.6, 0.9, 7), PALETTE.leaf, 0, 14.7, 0));
    g.add(mesh(new THREE.ConeGeometry(1.8, 1.4, 7), PALETTE.leafDark, 0, 16.1, 0));
  } else if (type === 'arbusto') {
    g.add(mesh(new THREE.IcosahedronGeometry(1.15, 0), PALETTE.leafDark, 0, 0.9, 0));
  } else {
    const r = mesh(new THREE.DodecahedronGeometry(1.6, 0), PALETTE.stone, 0, 0.8, 0);
    r.scale.set(1.2, 0.7, 1);
    g.add(r);
  }
  return g;
}

function prepare(root: THREE.Object3D): void {
  root.traverse((o) => {
    const m = o as THREE.Mesh;
    if (!m.isMesh) return;
    m.castShadow = true;
    m.receiveShadow = true;
    const mats = Array.isArray(m.material) ? m.material : [m.material];
    for (const material of mats) {
      const std = material as THREE.MeshStandardMaterial;
      if (std.isMeshStandardMaterial) {
        // Miniatura pintada: sem brilho metálico, que escurece sem reflexo de ambiente.
        std.metalness = Math.min(std.metalness, 0.05);
        std.metalnessMap = null;
        std.roughness = Math.max(std.roughness, 0.62);
        if (std.map) std.map.anisotropy = 4;
      }
    }
  });
}

/** Centraliza em planta, apoia a base em y = 0 e aplica a escala alvo. */
function normalize(root: THREE.Object3D, fit: ModelFit): THREE.Group {
  const wrapper = new THREE.Group();
  root.rotation.y = ((fit.yaw ?? 0) * Math.PI) / 180;
  root.updateMatrixWorld(true);
  let bounds = new THREE.Box3().setFromObject(root);
  const size = bounds.getSize(new THREE.Vector3());
  const ref = fit.by === 'altura' ? size.y : Math.max(size.x, size.z);
  const s = ref > 1e-6 ? fit.value / ref : 1;
  root.scale.multiplyScalar(s);
  root.updateMatrixWorld(true);
  bounds = new THREE.Box3().setFromObject(root);
  const center = bounds.getCenter(new THREE.Vector3());
  root.position.x -= center.x;
  root.position.z -= center.z;
  root.position.y -= bounds.min.y + (fit.sink ?? 0);
  wrapper.add(root);
  return wrapper;
}

/** Alinha um veículo gerado: comprimento em +Z, rodas em y = 0, do tamanho do catálogo. */
function normalizeVehicle(root: THREE.Object3D, spec: VehicleSpec): THREE.Group {
  const wrapper = new THREE.Group();
  root.updateMatrixWorld(true);
  let bounds = new THREE.Box3().setFromObject(root);
  let size = bounds.getSize(new THREE.Vector3());
  if (size.x > size.z) root.rotation.y = Math.PI / 2;
  if (VEHICLE_FLIP[spec.model]) root.rotation.y += Math.PI;
  root.updateMatrixWorld(true);
  bounds = new THREE.Box3().setFromObject(root);
  size = bounds.getSize(new THREE.Vector3());
  const s = spec.length / size.z;
  root.scale.multiplyScalar(s);
  root.updateMatrixWorld(true);
  bounds = new THREE.Box3().setFromObject(root);
  const center = bounds.getCenter(new THREE.Vector3());
  root.position.x -= center.x;
  root.position.z -= center.z;
  root.position.y -= bounds.min.y;
  wrapper.add(root);
  return wrapper;
}

export async function loadAssets(onProgress: (done: number, total: number) => void): Promise<Assets> {
  const loader = new GLTFLoader();
  const objects = new Map<string, THREE.Object3D>();
  const lods = new Map<string, THREE.Object3D>();
  const vehicles = new Map<string, THREE.Object3D>();
  const loaded: string[] = [];
  const missing: string[] = [];

  const vehicleSpecs: VehicleSpec[] = [...Object.values(LOCOS), ...Object.values(CARS)];
  const jobs: { id: string; run: (root: THREE.Object3D) => void }[] = [];
  for (const t of OBJECT_TYPES) {
    if (!t.model) continue;
    jobs.push({ id: t.model, run: (root) => objects.set(t.id, normalize(root, OBJECT_FIT[t.id])) });
  }
  for (const id of ['arvore', 'araucaria', 'arbusto', 'rocha']) {
    jobs.push({ id: `${id}_lod`, run: (root) => lods.set(id, normalize(root, OBJECT_FIT[id])) });
  }
  for (const spec of vehicleSpecs) {
    if (!spec.model) continue;
    jobs.push({ id: spec.model, run: (root) => vehicles.set(spec.model, normalizeVehicle(root, spec)) });
  }

  let manifest: string[] | null = null;
  try {
    const res = await fetch('./models/manifest.json', { cache: 'no-cache' });
    if (res.ok) manifest = ((await res.json()) as { models: string[] }).models;
  } catch {
    manifest = null;
  }

  let done = 0;
  await Promise.all(
    jobs.map(async (job) => {
      try {
        if (manifest && !manifest.includes(job.id)) throw new Error('ausente');
        const gltf = await loader.loadAsync(`./models/${job.id}.glb`);
        prepare(gltf.scene);
        job.run(gltf.scene);
        loaded.push(job.id);
      } catch {
        missing.push(job.id);
      }
      done += 1;
      onProgress(done, jobs.length);
    }),
  );

  const fallbackObjects = new Map<string, THREE.Object3D>();
  const fallbackLods = new Map<string, THREE.Object3D>();
  return {
    loaded,
    missing,
    object(type) {
      const found = objects.get(type);
      if (found) return found;
      let fb = fallbackObjects.get(type);
      if (!fb) {
        fb = proceduralObject(type);
        fallbackObjects.set(type, fb);
      }
      return fb;
    },
    objectLod(type, simple) {
      const found = !simple && lods.get(type);
      if (found) return found;
      let fb = fallbackLods.get(type);
      if (!fb) {
        fb = proceduralLod(type);
        fallbackLods.set(type, fb);
      }
      return fb;
    },
    vehicle(spec) {
      return vehicles.get(spec.model) ?? null;
    },
  };
}

/** Cria malhas instanciadas a partir de um modelo, uma por malha do original. */
export function instanced(template: THREE.Object3D, matrices: THREE.Matrix4[]): THREE.Group {
  const group = new THREE.Group();
  template.updateMatrixWorld(true);
  const inv = new THREE.Matrix4().copy(template.matrixWorld).invert();
  const tmp = new THREE.Matrix4();
  template.traverse((o) => {
    const m = o as THREE.Mesh;
    if (!m.isMesh) return;
    const local = new THREE.Matrix4().multiplyMatrices(inv, m.matrixWorld);
    const im = new THREE.InstancedMesh(m.geometry, m.material, matrices.length);
    for (let i = 0; i < matrices.length; i += 1) {
      tmp.multiplyMatrices(matrices[i], local);
      im.setMatrixAt(i, tmp);
    }
    im.instanceMatrix.needsUpdate = true;
    im.castShadow = true;
    im.receiveShadow = true;
    im.computeBoundingSphere();
    group.add(im);
  });
  return group;
}

export const sharedMaterials = PALETTE;
export { mat as makeMaterial, box as makeBox, mesh as makeMesh };
