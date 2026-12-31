// Plano urbano: quarteirões girados, ruas e lotes com tipo de prédio por distância do centro.
// Os lotes saem ordenados por prioridade; a população decide quantos já estão de pé.

import { clamp, rng } from '../core/math';
import type { City } from './gera';

export interface Lot {
  type: string;
  x: number;
  z: number;
  rot: number;
  /** Metade da frente e da profundidade, em metros. */
  hw: number;
  hd: number;
  h: number;
  /** Fração da cidade (0..1) a partir da qual o prédio existe. */
  at: number;
  /** Quarteirão a que pertence ("i,j"). */
  cell?: string;
  /** Hora em que fica de pé, nos prédios de obras da companhia. */
  born?: number;
}

export interface Street {
  ax: number;
  az: number;
  bx: number;
  bz: number;
  width: number;
}
export interface Block {
  x: number;
  z: number;
  hw: number;
  hd: number;
  green: boolean;
  key: string;
  /** Tipo de obra da companhia, quando houver. */
  kind?: string;
  /** Igreja, prefeitura e outros prédios que a cidade já tinha: não se reforma. */
  fixed?: boolean;
}
export interface CityPlan {
  lots: Lot[];
  streets: Street[];
  blocks: Block[];
  /** Árvores de rua e de praça. */
  trees: { x: number; z: number; s: number; cell?: string }[];
  /** Malha: passo dos quarteirões nos dois sentidos, largura da rua com calçada e quais quarteirões existem. */
  grid: { px: number; pz: number; sw: number; has: Set<string>; base: Set<string>; done: Set<string> };
  /** Distância do centro à esquina mais longe. */
  reach: number;
  /** Muda a cada obra, para o desenho saber que precisa refazer. */
  version: number;
}

/** Medidas nominais (frente, altura, profundidade); servem à simulação, sem ler os modelos. */
export const BUILDINGS: Record<string, [number, number, number]> = {
  torre_a: [30, 106, 30], torre_b: [32, 68, 34], torre_c: [30, 130, 26], torre_d: [32, 92, 32], torre_e: [32, 68, 30],
  predio_a: [19, 19, 17], predio_b: [22, 18, 16], predio_c: [22, 34, 12], predio_d: [15, 19, 12], predio_e: [18, 22, 10], predio_f: [19, 17, 17],
  loja_a: [13, 9, 12], loja_b: [13, 9, 12], loja_c: [14, 10, 12],
  casa_a: [11, 6, 9], casa_b: [11, 6, 9], casa_c: [11, 6, 9], casa_d: [11, 6, 9],
  igreja: [16, 28, 30], prefeitura: [36, 18, 20], fabrica: [55, 20, 30], escola: [40, 12, 20], mercado: [44, 19, 28], fazenda: [18, 9, 14],
};

const pick = <T>(r: () => number, list: T[]): T => list[Math.floor(r() * list.length)];

export function planCity(city: City): CityPlan {
  const rand = rng(city.id * 7919 + Math.round(city.x) * 31 + Math.round(city.z));
  const big = city.tier >= 2;
  const BW = big ? 104 : 88;
  const BD = big ? 66 : 58;
  const SW = big ? 15 : 11;
  const PX = BW + SW;
  const PZ = BD + SW;
  const has = new Set<string>();
  const plan: CityPlan = { lots: [], streets: [], blocks: [], trees: [], grid: { px: PX, pz: PZ, sw: SW, has, base: new Set(), done: new Set() }, reach: 0, version: 0 };
  const c = Math.cos(city.rot);
  const s = Math.sin(city.rot);
  const world = (u: number, v: number): [number, number] => [city.x + u * c + v * s, city.z - u * s + v * c];
  const R = city.radius;
  const ni = Math.ceil(R / PX);
  const nj = Math.ceil(R / PZ);
  const inside = (i: number, j: number): boolean => {
    const u = i * PX;
    const v = j * PZ;
    const a = Math.atan2(v, u);
    return Math.hypot(u, v) < R * (0.93 + 0.09 * Math.sin(a * 3 + city.id) + 0.05 * Math.sin(a * 7 + 2));
  };
  for (let i = -ni; i <= ni; i += 1) for (let j = -nj; j <= nj; j += 1) if (inside(i, j)) has.add(`${i},${j}`);

  for (const key of has) plan.grid.base.add(key);

  const specials: [string, number, number][] = [['igreja', 0, 0], ['prefeitura', 0, 1], ['escola', 1, -1], ['mercado', -1, 0]];
  if (city.tier >= 1) specials.push(['fabrica', ni > 2 ? -ni + 1 : -2, 1], ['escola', -2, 2]);
  if (big) specials.push(['fabrica', ni - 1, -2], ['igreja', 3, 3], ['mercado', 3, -3], ['escola', -4, -2], ['fabrica', -ni + 2, -2]);

  const add = (type: string, u: number, v: number, turn: number, at: number, k = 1): void => {
    const [w, h, d] = BUILDINGS[type];
    const [x, z] = world(u, v);
    plan.lots.push({ type, x, z, rot: city.rot + turn, hw: (w * k) / 2, hd: (d * k) / 2, h, at });
  };

  for (const key of has) {
    const [i, j] = key.split(',').map(Number);
    const u = i * PX;
    const v = j * PZ;
    addStreets(city, plan, i, j);
    const t = Math.hypot(u, v) / R;
    const [bx, bz] = world(u, v);
    const sp = specials.find(([, a, b]) => a === i && b === j);
    const plaza = i === 0 && j === 0;
    const park = !sp && !plaza && rand() < 0.05;
    plan.blocks.push({ x: bx, z: bz, hw: BW / 2, hd: BD / 2, green: plaza || park || t > 0.62 || sp?.[0] === 'escola', key, fixed: !!sp || plaza });
    // Árvores na calçada.
    for (let q = -1; q <= 1; q += 2) for (let k = -2; k <= 2; k += 1) if (rand() < (big ? 0.5 : 0.6)) {
      const [x, z] = world(u + (k * BW) / 5.2 + 4, v + q * (BD / 2 - 2));
      plan.trees.push({ x, z, s: 0.5 + rand() * 0.22 });
    }
    const growth = (base: number): number => clamp(base + rand() * 0.34 - 0.08, 0, 0.98);
    if (sp) {
      const [w, , d] = BUILDINGS[sp[0]];
      add(sp[0], u, v, sp[0] === 'igreja' ? Math.PI / 2 : 0, sp[0] === 'fabrica' ? 0.4 : 0);
      if (BW - w > 40) for (let k = 0; k < 7; k += 1) {
        const side = k % 2 ? 1 : -1;
        const [x, z] = world(u + side * (w / 2 + 10 + rand() * Math.max(2, (BW - w) / 2 - 16)), v + (rand() - 0.5) * Math.min(BD - 14, d + 20));
        plan.trees.push({ x, z, s: 0.6 + rand() * 0.3 });
      }
      continue;
    }
    if (park) {
      for (let k = 0; k < 14; k += 1) {
        const [x, z] = world(u + (rand() - 0.5) * (BW - 14), v + (rand() - 0.5) * (BD - 14));
        plan.trees.push({ x, z, s: 0.6 + rand() * 0.45 });
      }
      continue;
    }
    if (big && t < (city.tier === 3 ? 0.36 : 0.22)) {
      // Três terrenos por quadra: torre, torre ou par de prédios, com jardim entre eles.
      [-1, 0, 1].forEach((k) => {
        const x = u + (k * BW) / 3.05;
        if (rand() < (k === 0 ? 0.42 : 0.66)) add(pick(rand, ['torre_a', 'torre_b', 'torre_c', 'torre_d', 'torre_e']), x, v, rand() < 0.5 ? 0 : Math.PI, growth(0.04 + t * 0.8 + Math.abs(k) * 0.08));
        else for (const q of [-1, 1]) add(pick(rand, ['predio_a', 'predio_c', 'predio_d', 'predio_f']), x, v + q * 19, q > 0 ? 0 : Math.PI, growth(0.05));
      });
      for (let k = 0; k < 8; k += 1) {
        const [x, z] = world(u + (k % 4 < 2 ? -1 : 1) * BW * 0.165 + (rand() - 0.5) * 5, v + ((k % 2) - 0.5) * (12 + rand() * 34));
        plan.trees.push({ x, z, s: 0.45 + rand() * 0.25 });
      }
    } else if (city.tier >= 1 && t < (big ? 0.68 : 0.4)) {
      const n = 4;
      for (const q of [-1, 1]) for (let k = 0; k < n; k += 1) {
        const type = rand() < 0.76 ? pick(rand, ['predio_a', 'predio_b', 'predio_c', 'predio_d', 'predio_e', 'predio_f']) : pick(rand, ['loja_a', 'loja_b', 'loja_c']);
        const d = BUILDINGS[type][2];
        add(type, u + ((k + 0.5) / n - 0.5) * (BW - 6), v + q * (BD / 2 - 5 - d / 2), q > 0 ? 0 : Math.PI, growth(t * 0.8), type.startsWith('predio') ? 0.95 : 1);
      }
    } else {
      const n = big ? 6 : 5;
      for (const q of [-1, 1]) for (let k = 0; k < n; k += 1) {
        const type = t < 0.42 && rand() < 0.6 ? pick(rand, ['loja_a', 'loja_b', 'loja_c']) : pick(rand, ['casa_a', 'casa_b', 'casa_c', 'casa_d']);
        const d = BUILDINGS[type][2];
        add(type, u + ((k + 0.5) / n - 0.5) * (BW - 4), v + q * (BD / 2 - 6 - d / 2 - rand() * 2), q > 0 ? 0 : Math.PI, growth(t * 0.7));
        if (type.startsWith('casa') && rand() < 0.45) {
          const [x, z] = world(u + ((k + 0.5) / n - 0.5) * (BW - 4) + 3, v + q * (3 + rand() * 6));
          plan.trees.push({ x, z, s: 0.45 + rand() * 0.35 });
        }
      }
    }
  }
  // Cada lote e cada árvore sabe de que quarteirão é, para uma obra poder trocar a quadra inteira.
  for (const q of [...plan.lots, ...plan.trees]) {
    const dx = q.x - city.x;
    const dz = q.z - city.z;
    q.cell = `${Math.round((dx * c - dz * s) / PX)},${Math.round((dx * s + dz * c) / PZ)}`;
  }
  plan.lots.sort((a, b) => a.at - b.at);
  plan.reach = reachOf(city, plan);
  return plan;
}

/** Ruas em volta de um quarteirão: um trecho por lado, sem repetir os que já existem. */
export function addStreets(city: City, plan: CityPlan, i: number, j: number): void {
  const g = plan.grid;
  const c = Math.cos(city.rot);
  const s = Math.sin(city.rot);
  const [u, v, eu, ev] = [i * g.px, j * g.pz, g.px / 2, g.pz / 2];
  for (const [u0, v0, u1, v1] of [[u - eu, v - ev, u + eu, v - ev], [u - eu, v + ev, u + eu, v + ev], [u - eu, v - ev, u - eu, v + ev], [u + eu, v - ev, u + eu, v + ev]]) {
    const key = `${Math.round(u0)},${Math.round(v0)},${Math.round(u1)},${Math.round(v1)}`;
    if (g.done.has(key)) continue;
    g.done.add(key);
    plan.streets.push({ ax: city.x + u0 * c + v0 * s, az: city.z - u0 * s + v0 * c, bx: city.x + u1 * c + v1 * s, bz: city.z - u1 * s + v1 * c, width: g.sw - 4 });
  }
}

export function reachOf(city: City, plan: CityPlan): number {
  return plan.streets.reduce((m, s) => Math.max(m, Math.hypot(s.ax - city.x, s.az - city.z), Math.hypot(s.bx - city.x, s.bz - city.z)), 0);
}

/** Fração construída da cidade para uma população: começa em 74% e enche ao dobrar de tamanho. */
export const builtFraction = (pop: number, basePop: number): number => clamp(0.74 + 0.26 * (pop / basePop - 1), 0.6, 1);
