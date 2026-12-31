// Obras na cidade: quarteirões novos encostados na malha e reformas de quadras que já existem.
// Cada obra é um registro pequeno (cidade, célula, tipo, hora); refazer a lista na ordem refaz a cidade.

import { rng } from '../core/math';
import { DAY } from './catalogo';
import { BUILDINGS, CityPlan, addStreets, reachOf } from './cidade';
import type { City } from './gera';
import { toWorld } from './ruas';

export type WorkKind = 'casas' | 'predios' | 'torres' | 'comercio' | 'praca' | 'escola' | 'mercado' | 'fabrica';
export interface WorkDef {
  id: WorkKind;
  name: string;
  blurb: string;
  cost: number;
  /** Moradias, em quadras de casas. */
  homes: number;
  /** Quanto puxa a satisfação para cima ou para baixo. */
  calm: number;
  /** Quanto atrai viagens. */
  draw: number;
  /** Aluguel por dia para a companhia. */
  rent: number;
  /** População para o tipo ser oferecido. */
  pop: number;
}
export const WORKS: WorkDef[] = [
  { id: 'casas', name: 'Casas', blurb: 'Abre lugar para famílias novas.', cost: 80_000, homes: 1, calm: 0, draw: 0, rent: 0, pop: 0 },
  { id: 'predios', name: 'Prédios', blurb: 'Mais que o dobro de moradores na mesma quadra.', cost: 210_000, homes: 2.4, calm: -0.01, draw: 0.02, rent: 1800, pop: 12_000 },
  { id: 'torres', name: 'Torres', blurb: 'Muita gente e aluguel alto. Só em cidade grande.', cost: 780_000, homes: 6, calm: -0.02, draw: 0.06, rent: 14_000, pop: 80_000 },
  { id: 'comercio', name: 'Comércio', blurb: 'Lojas que atraem visitantes e pagam aluguel.', cost: 150_000, homes: 0.2, calm: 0.02, draw: 0.07, rent: 5200, pop: 0 },
  { id: 'praca', name: 'Praça', blurb: 'Árvores e sossego: a cidade fica mais satisfeita.', cost: 55_000, homes: 0, calm: 0.06, draw: 0.01, rent: 0, pop: 0 },
  { id: 'escola', name: 'Escola', blurb: 'Satisfação, e alunos viajando todo dia.', cost: 170_000, homes: 0, calm: 0.05, draw: 0.05, rent: 0, pop: 0 },
  { id: 'mercado', name: 'Mercado', blurb: 'Gente de toda a região vem comprar.', cost: 190_000, homes: 0, calm: 0.03, draw: 0.1, rent: 6500, pop: 8000 },
  { id: 'fabrica', name: 'Fábrica', blurb: 'Emprego e aluguel, com um pouco de fumaça.', cost: 290_000, homes: 0, calm: -0.05, draw: 0.14, rent: 9800, pop: 10_000 },
];
export const WORK_BY_ID = new Map(WORKS.map((w) => [w.id, w]));

/** Uma obra feita, como fica no jogo salvo. */
export interface Work {
  c: number;
  i: number;
  j: number;
  k: WorkKind;
  t: number;
}

/** Porte da cidade pela população de agora. */
export const LEVELS = ['Vila', 'Cidade', 'Cidade grande', 'Metrópole'];
const STEPS = [0, 20_000, 80_000, 180_000];
export const levelOf = (pop: number): number => (pop >= STEPS[3] ? 3 : pop >= STEPS[2] ? 2 : pop >= STEPS[1] ? 1 : 0);
export const nextLevel = (pop: number): number | null => STEPS[levelOf(pop) + 1] ?? null;
/** Terreno e mão de obra custam mais em cidade maior. */
export const LAND = [1, 1.25, 1.6, 2];
/** Ruas e redes de um quarteirão novo. */
export const NEW_BLOCK = 25_000;

const pick = <T>(r: () => number, list: T[]): T => list[Math.floor(r() * list.length)];

/** Prédios e árvores de uma obra, no lugar em que vão ficar. */
export function layout(city: City, plan: CityPlan, i: number, j: number, kind: WorkKind): { lots: { type: string; x: number; z: number; rot: number; hw: number; hd: number; h: number }[]; trees: { x: number; z: number; s: number }[] } {
  const g = plan.grid;
  const BW = g.px - g.sw;
  const BD = g.pz - g.sw;
  const big = city.tier >= 2;
  const u = i * g.px;
  const v = j * g.pz;
  const r = rng(city.id * 9176 + (i + 60) * 131 + (j + 60) * 7919 + kind.length * 37 + kind.charCodeAt(0));
  const out: ReturnType<typeof layout> = { lots: [], trees: [] };
  const add = (type: string, a: number, b: number, turn = 0, k = 1): void => {
    const [w, h, d] = BUILDINGS[type];
    const [x, z] = toWorld(city, u + a, v + b);
    out.lots.push({ type, x, z, rot: city.rot + turn, hw: (w * k) / 2, hd: (d * k) / 2, h });
  };
  const tree = (a: number, b: number, s: number): void => {
    const [x, z] = toWorld(city, u + a, v + b);
    out.trees.push({ x, z, s });
  };
  for (const q of [-1, 1]) for (let k = -2; k <= 2; k += 1) if (r() < 0.62) tree((k * BW) / 5.2 + 4, q * (BD / 2 - 2), 0.5 + r() * 0.22);
  const rows = (n: number, back: number, types: () => string, k = 1): void => {
    for (const q of [-1, 1]) for (let m = 0; m < n; m += 1) {
      const type = types();
      add(type, ((m + 0.5) / n - 0.5) * (BW - 5), q * (BD / 2 - back - BUILDINGS[type][2] / 2), q > 0 ? 0 : Math.PI, k);
    }
  };
  if (kind === 'casas') {
    rows(big ? 6 : 5, 6.5, () => pick(r, ['casa_a', 'casa_b', 'casa_c', 'casa_d']));
    for (let k = 0; k < 6; k += 1) tree((r() - 0.5) * (BW - 16), (r() - 0.5) * 9, 0.45 + r() * 0.35);
  } else if (kind === 'predios') rows(big ? 4 : 3, 5, () => pick(r, ['predio_a', 'predio_b', 'predio_c', 'predio_d', 'predio_e', 'predio_f']), 0.95);
  else if (kind === 'comercio') rows(big ? 6 : 5, 4.5, () => pick(r, ['loja_a', 'loja_b', 'loja_c']));
  else if (kind === 'torres') {
    for (const k of [-1, 0, 1]) if (k || big) add(pick(r, ['torre_a', 'torre_b', 'torre_c', 'torre_d', 'torre_e']), (k * BW) / (big ? 3.05 : 3.9), 0, r() < 0.5 ? 0 : Math.PI);
    for (let k = 0; k < 8; k += 1) tree((k % 4 < 2 ? -1 : 1) * BW * 0.165 + (r() - 0.5) * 5, ((k % 2) - 0.5) * (12 + r() * 30), 0.45 + r() * 0.25);
  } else if (kind === 'praca') {
    // Fora dos passeios em cruz e do largo do meio.
    for (let k = 0; k < 60 && out.trees.length < 30; k += 1) {
      const a = (r() - 0.5) * (BW - 14);
      const b = (r() - 0.5) * (BD - 14);
      if (Math.abs(a) < 5 || Math.abs(b) < 4.5 || Math.hypot(a, b) < 17) continue;
      tree(a, b, 0.6 + r() * 0.45);
    }
  } else {
    add(kind, 0, 0);
    const [w, , d] = BUILDINGS[kind];
    for (let k = 0; k < 9; k += 1) tree((k % 2 ? 1 : -1) * (w / 2 + 9 + r() * Math.max(2, (BW - w) / 2 - 15)), (r() - 0.5) * Math.min(BD - 14, d + 20), 0.6 + r() * 0.3);
  }
  return out;
}

/** Põe a obra na planta. Devolve os índices dos lotes que saíram e dos que entraram. */
export function applyWork(city: City, plan: CityPlan, w: Work): { out: number[]; first: number } {
  const g = plan.grid;
  const key = `${w.i},${w.j}`;
  const out: number[] = [];
  const green = w.k === 'praca' || w.k === 'escola' || w.k === 'casas';
  if (g.has.has(key)) {
    plan.lots.forEach((l, n) => {
      if (l.cell === key) out.push(n);
    });
    plan.trees = plan.trees.filter((t) => t.cell !== key);
    const b = plan.blocks.find((q) => q.key === key)!;
    b.green = green;
    b.kind = w.k;
  } else {
    g.has.add(key);
    addStreets(city, plan, w.i, w.j);
    const [x, z] = toWorld(city, w.i * g.px, w.j * g.pz);
    plan.blocks.push({ x, z, hw: (g.px - g.sw) / 2, hd: (g.pz - g.sw) / 2, green, key, kind: w.k });
  }
  const first = plan.lots.length;
  const l = layout(city, plan, w.i, w.j, w.k);
  // Os prédios sobem um a um, ao longo de meio dia.
  l.lots.forEach((q, n) => plan.lots.push({ ...q, at: 0, cell: key, born: w.t + DAY * (0.05 + (0.45 * (n + 1)) / l.lots.length) }));
  for (const t of l.trees) plan.trees.push({ ...t, cell: key });
  plan.reach = reachOf(city, plan);
  plan.version += 1;
  return { out, first };
}

export interface Effects {
  homes: number;
  calm: number;
  draw: number;
  rent: number;
}
/** Soma do que as obras de uma cidade fazem por ela. Em cidade maior, cada praça pesa menos. */
export function effects(plan: CityPlan, works: Work[]): Effects {
  const last = new Map<string, Work>();
  for (const w of works) last.set(`${w.i},${w.j}`, w);
  const k = Math.min(1, 24 / plan.grid.base.size);
  const e: Effects = { homes: 0, calm: 0, draw: 0, rent: 0 };
  for (const [key, w] of last) {
    const d = WORK_BY_ID.get(w.k)!;
    // Quadra reformada já tinha gente morando.
    e.homes += d.homes - (plan.grid.base.has(key) ? 1 : 0);
    e.calm += d.calm * k;
    e.draw += d.draw * k;
    e.rent += d.rent;
  }
  return e;
}
