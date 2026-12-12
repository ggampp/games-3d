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
  region: 'serra-do-cafe';
  seed: number;
  /** Tamanho do terreno, em metros. */
  bench: Bench;
  rail: RailLayout;
  stops: StopData[];
  routes: RouteDef[];
  objects: SceneObject[];
  trains: TrainDef[];
  forest: { density: number };
  env: { time: 'dia' | 'entardecer' };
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
