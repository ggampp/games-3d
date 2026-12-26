// Projeto (o que é salvo e exportado) e a maquete inicial da Serra do Café.
// A sessão — velocidades, caminho ocupado, câmera, relógio — fica fora daqui.

import { Vec3, newId } from '../core/math';
import type { Bench, RailLayout, TrackAnchor } from '../rail/layout';
import type { ConsistDef } from '../sim/catalog';
import type { StopDef } from '../sim/sim';
import type { SceneObject } from '../world/objects';
import { Terrain, TerrainData, generateSerra } from '../world/terrain';

export const FORMAT = 'linha-da-serra';
export const FORMAT_VERSION = 1;

export interface TrainDef {
  id: string;
  name: string;
  consist: ConsistDef;
  lineId: string;
  /** Posição inicial da cabeça. */
  anchor: TrackAnchor;
  /** Rota que o trem segue sozinho; sem ela, quem dirige é o jogador. */
  routeId?: string;
}

/** Rota: estações a visitar em ordem, em ciclo. */
export interface RouteDef {
  id: string;
  name: string;
  stops: string[];
}

export interface StopData extends StopDef {
  /** Lado da plataforma em relação ao sentido crescente (só estações). */
  side?: 1 | -1;
  /** Peça "Estação" a que esta parada pertence; some junto com ela. */
  objectId?: string;
}

export interface Project {
  format: typeof FORMAT;
  version: number;
  id: string;
  name: string;
  region: 'serra-do-cafe' | 'porto' | 'chapada';
  seed: number;
  /** Tamanho do terreno, em metros. */
  bench: Bench;
  rail: RailLayout;
  stops: StopData[];
  routes: RouteDef[];
  diverted?: string[];
  objects: SceneObject[];
  trains: TrainDef[];
  forest: { density: number };
  env: { time: 'dia' | 'entardecer' | 'noite'; weather?: 'limpo' | 'chuva' | 'neblina'; cycle?: boolean; wires?: boolean };
  terrain: TerrainData;
  updatedAt: number;
}

const p = (x: number, z: number, y = 0): Vec3 => ({ x, y, z });

/** Maquete inicial: circuito externo com passagem e ramal do armazém, mais a linha interna do vale. */
export function createDefaultProject(): Project {
  const seed = 1932;
  const terrain = new Terrain();
  generateSerra(terrain, seed);

  const rail: RailLayout = {
    lines: [
      {
        id: 'serra',
        name: 'Linha da Serra',
        points: [
          p(-118, 84),
          p(-45, 86),
          p(35, 86),
          p(108, 80),
          p(156, 46),
          p(168, -8),
          p(150, -60),
          p(104, -90, 1.2),
          p(24, -97, 2.5),
          p(-56, -95, 2.3),
          p(-122, -86, 0.8),
          p(-163, -48),
          p(-171, 8),
          p(-155, 56),
        ],
      },
      {
        id: 'vale',
        name: 'Linha do Vale',
        points: [
          p(-88, 46),
          p(-30, 47),
          p(22, 34),
          p(42, -4),
          p(24, -44),
          p(-28, -58),
          p(-90, -56),
          p(-128, -32),
          p(-138, 2),
          p(-124, 32),
        ],
      },
    ],
    turnouts: [
      { id: 'passagem-b', name: 'Passagem B', lineId: 'serra', kind: 'passagem', at: 0.02, side: -1, length: 160 },
      {
        id: 'ramal-armazem',
        name: 'Ramal do Armazém',
        lineId: 'serra',
        kind: 'ramal',
        at: 0.246,
        side: 1,
        length: 130,
        points: [p(121, 73), p(134.5, 59), p(139.5, 40), p(134, 22), p(120, 8), p(98, 1)],
      },
    ],
  };

  const stops: StopData[] = [
    { id: 'estacao-serra', name: 'Estação Serra', kind: 'estacao', anchor: { track: 'serra', at: 0.149 }, wait: 8, side: 1 },
    { id: 'plataforma-b', name: 'Plataforma B', kind: 'estacao', anchor: { track: 'passagem-b', at: 0.7 }, wait: 8, side: 1 },
    { id: 'parada-vale', name: 'Parada do Vale', kind: 'estacao', anchor: { track: 'vale', at: 0.06 }, wait: 8, side: -1 },
  ];

  const obj = (type: string, x: number, z: number, rotDeg = 0, scale = 1): SceneObject => ({
    id: newId('obj'),
    type,
    x,
    z,
    rot: (rotDeg * Math.PI) / 180,
    scale,
  });

  const objects: SceneObject[] = [
    obj('estacao', -15, 70.5, 0),
    obj('placa', -52, 79.4, 0),
    obj('banco', -38, 79.4, 0),
    obj('banco', 8, 79.4, 0),
    obj('poste', 24, 79, 0),
    obj('poste', -62, 79, 0),
    obj('caixa_dagua', -92, 74, 20),
    obj('armazem', 115, -7, -22),
    obj('poste', 94, -9, 0),
    obj('cerca', 132, -4, -22),
    obj('cerca', 136.6, -2.1, -22),
    obj('casa', 60, 52, 180),
    obj('casa', 84, 40, 200),
    obj('casa', -8, 112, 170),
    obj('casa', 18, 116, 190),
    obj('cerca', 40, 104, 0),
    obj('cerca', 45, 104, 0),
    obj('cerca', 50, 104, 0),
    obj('casa', -72, 22, 10),
    obj('placa', -86, 52, 180),
    obj('banco', -74, 52.5, 180),
    obj('caixa_dagua', -112, 20, 0),
    obj('rocha', -66, -18, 40, 1.4),
    obj('rocha', -8, 8, 110, 1.2),
    obj('rocha', 30, -118, 0, 1.6),
    obj('casa', 150, 118, 215),
    obj('casa', -168, 122, 150),
    obj('poste', 20, 96, 0),
    obj('poste', 96, 92, 0),
  ];

  return {
    format: FORMAT,
    version: FORMAT_VERSION,
    id: newId('maquete'),
    name: 'Serra do Café',
    region: 'serra-do-cafe',
    seed,
    bench: { width: 400, depth: 300 },
    rail,
    stops,
    routes: [{ id: 'serra-plataforma-b', name: 'Estação Serra → Plataforma B', stops: ['estacao-serra', 'plataforma-b'] }],
    objects,
    trains: [
      {
        id: 'expresso',
        name: 'Expresso da Serra',
        consist: { loco: 'serra', cars: ['passageiros', 'passageiros', 'passageiros'], livery: 'creme-vinho' },
        lineId: 'serra',
        anchor: { track: 'serra', at: 0.149 },
      },
      {
        id: 'misto',
        name: 'Misto do Vale',
        consist: { loco: 'cafeeira', cars: ['fechado', 'gondola', 'gondola'], livery: 'creme-vinho' },
        lineId: 'vale',
        anchor: { track: 'vale', at: 0.06 },
      },
    ],
    forest: { density: 0.55 },
    env: { time: 'dia' },
    terrain: terrain.serialize(),
    updatedAt: Date.now(),
  };
}

/** Bancada quase vazia para construir do zero: um oval, um trem e relevo suave. */
export function createBlankProject(): Project {
  const base = createDefaultProject();
  const terrain = new Terrain();
  const seed = 1 + Math.floor(Math.random() * 90000);
  generateSerra(terrain, seed);
  // Aplaina o miolo: fica só a ondulação leve e os morros da borda norte.
  for (let iz = 0; iz < terrain.rows; iz += 1) {
    for (let ix = 0; ix < terrain.cols; ix += 1) {
      const i = terrain.idx(ix, iz);
      const z = terrain.gz(iz);
      if (z > -100) terrain.base[i] = Math.max(terrain.base[i], 0.1) * 0.6 + 0.1;
    }
  }
  const points: Vec3[] = [];
  for (let i = 0; i < 12; i += 1) {
    const a = (i / 12) * Math.PI * 2;
    points.push({ x: Math.cos(a) * 120, y: 0, z: 20 + Math.sin(a) * 70 });
  }
  return {
    ...base,
    id: newId('maquete'),
    name: 'Nova maquete',
    seed,
    rail: { lines: [{ id: 'linha-1', name: 'Circuito 1', points }], turnouts: [] },
    stops: [],
    routes: [],
    objects: [],
    trains: [{ ...base.trains[0], lineId: 'linha-1', anchor: { track: 'linha-1', at: 0.75 } }],
    forest: { density: 0.25 },
    terrain: terrain.serialize(),
    updatedAt: Date.now(),
  };
}

export function cloneProject<T>(value: T): T {
  return JSON.parse(JSON.stringify(value)) as T;
}

/** Duas linhas costeiras ou um circuito entre mesas de arenito. */
export function createRegion(region: 'porto' | 'chapada'): Project {
  const project = createDefaultProject();
  const coast = region === 'porto';
  project.region = region;
  project.name = coast ? 'Porto das Marés' : 'Chapada de Pedra';
  project.seed = coast ? 823 : 1761;
  project.forest.density = coast ? 0.19 : 0.06;
  project.env = { time: coast ? 'dia' : 'entardecer', weather: coast ? 'neblina' : 'limpo', wires: coast };
  const terrain = new Terrain();
  for (let j = 0; j < terrain.rows; j++) {
    for (let i = 0; i < terrain.cols; i++) {
      const x = terrain.gx(i), z = terrain.gz(j);
      const noise = Math.sin(x / 13) * Math.cos(z / 9);
      const shore = z - 105 + 9 * Math.sin(x / 29);
      const mesa = (cx: number, cz: number, r: number) =>
        Math.min(1, Math.max(0, (r - Math.hypot(cx - x, cz - z) + noise * 4) / 12));
      terrain.base[terrain.idx(i, j)] = coast
        ? Math.max(-2.6, Math.min(0.25 + noise * 0.3, -shore / 4)) + 12 * mesa(-150, -120, 45)
        : 0.2 + noise * 0.35 + 26 * mesa(-50, -12, 46) + 19 * mesa(55, 0, 38) + 30 * mesa(165, -125, 43);
    }
  }
  project.terrain = terrain.serialize();
  project.rail = { lines: [], turnouts: [] };
  project.objects = [];
  project.stops = [];
  project.routes = [];
  project.trains = project.trains.slice(0, coast ? 2 : 1);
  const add = (type: string, x: number, z: number, rot = 0, scale = 1) =>
    project.objects.push({ id: newId('obj'), type, x, z, rot, scale });
  project.trains.forEach((train, index) => {
    const id = region + '-' + index;
    const rx = coast ? (index ? 88 : 155) : 153;
    const rz = coast ? (index ? 58 : 100) : 110;
    const center = coast ? -20 : 0;
    const points = Array.from({ length: 20 }, (_, k) => {
      const angle = k * Math.PI / 10;
      return p(rx * Math.cos(angle), center + rz * Math.sin(angle));
    });
    const names = coast ? (index ? ['Mercado', 'Vila Alta'] : ['Cais Sul', 'Farol']) : ['Pedreira', 'Mirante'];
    project.rail.lines.push({ id, name: names.join(' – '), points });
    if (coast) train.consist = index
      ? { loco: 'cais', cars: ['tanque', 'tanque', 'plataforma'], livery: 'ocre' }
      : { ...train.consist, loco: 'litoral', livery: 'petroleo' };
    train.lineId = id;
    train.anchor = { track: id, at: 0.25 };
    train.name = coast ? (index ? 'Cargueiro do Porto' : 'Litorâneo') : 'Expresso do Sertão';
    const stops = names.map((name, k) => {
      const stop = id + '-' + k;
      const side = k ? -1 : 1;
      project.stops.push({ id: stop, name, kind: 'estacao', anchor: { track: id, at: k ? 0.75 : 0.25 }, wait: 8, side: 1 });
      add('estacao', side * 18, center + side * (rz - 15), k * Math.PI);
      add('caixa_dagua', side * 42, center + side * (rz - 20));
      return stop;
    });
    project.routes.push({ id, name: names.join(' → '), stops });
  });
  if (coast) {
    add('farol', -144, 71);
    add('guarita', 137, 66);
    for (const x of [-15, -7, 1, 9]) add('conteiner', x, 91);
    for (const x of [-76, -46, 48, 78]) add('armazem', x, 83);
    for (let x = -100; x <= 100; x += 20) add('poste', x, 93);
  } else {
    add('capela', 72, 117);
    for (let i = 0; i < 15; i++) add('cacto', 108 * Math.cos(i * 1.7), 63 * Math.sin(i * 1.7));
    for (let i = 0; i < 24; i++) add('rocha', 90 * Math.cos(i * 1.7), 57 * Math.sin(i * 1.7), i, 1 + (i % 4) * 0.6);
    for (let i = 0; i < 5; i++) add('casa', -60 + i * 20, 130, Math.PI);
  }
  return project;
}
