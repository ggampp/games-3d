// Catálogo das doze primeiras peças de cenário e distribuição semeada da vegetação.

import { fbm, rng, valueNoise } from '../core/math';
import type { Network } from '../rail/network';
import { nearestOnNetwork } from '../rail/network';
import type { Terrain } from './terrain';

export interface ObjectType {
  id: string;
  name: string;
  group: 'Edificações' | 'Vegetação' | 'Detalhes';
  /** Raio da área ocupada, em metros, na escala padrão. */
  radius: number;
  /** Maior dimensão em planta do modelo na escala padrão (normaliza os GLB). */
  size: number;
  /** Altura aproximada, usada pelo contorno de seleção. */
  height: number;
  /** Espaçamento mínimo ao distribuir em série. */
  spacing: number;
  /** Distância mínima do eixo da via. */
  clearance: number;
  model: string;
}

// Peças construídas diretamente em Three.js. Dimensões em metros.
const extras: [string, string, ObjectType['group'], number, number][] = [
  ['capela', 'Capela', 'Edificações', 10, 12],
  ['galpao', 'Galpão de carga', 'Edificações', 16, 7],
  ['guarita', 'Guarita', 'Edificações', 4, 4],
  ['farol', 'Farol', 'Edificações', 5, 17],
  ['silo', 'Silo de grãos', 'Edificações', 7, 12],
  ['chale', 'Chalé', 'Edificações', 8, 6],
  ['ipe', 'Ipê-amarelo', 'Vegetação', 7, 9],
  ['pinheiro', 'Pinheiro', 'Vegetação', 5, 12],
  ['cacto', 'Mandacaru', 'Vegetação', 2, 4],
  ['moita', 'Moita', 'Vegetação', 3, 2],
  ['barril', 'Barril', 'Detalhes', 1, 1.3],
  ['caixote', 'Caixote', 'Detalhes', 1.6, 1.5],
  ['conteiner', 'Contêiner', 'Detalhes', 6, 2.6],
  ['pallet', 'Palete', 'Detalhes', 2, 0.3],
  ['lenha', 'Pilha de lenha', 'Detalhes', 3, 1.5],
  ['muro', 'Muro de pedra', 'Detalhes', 5, 1.5],
  ['floreira', 'Floreira', 'Detalhes', 2, 1],
  ['mesa', 'Mesa de piquenique', 'Detalhes', 2.6, 1],
  ['poco', 'Poço', 'Detalhes', 2, 2.6],
];

export const OBJECT_TYPES: ObjectType[] = [
  { id: 'estacao', name: 'Estação', group: 'Edificações', radius: 13, size: 26, height: 8, spacing: 30, clearance: 11, model: 'estacao' },
  { id: 'armazem', name: 'Armazém', group: 'Edificações', radius: 12, size: 24, height: 8, spacing: 28, clearance: 9, model: 'armazem' },
  { id: 'casa', name: 'Casa', group: 'Edificações', radius: 6, size: 11, height: 6, spacing: 14, clearance: 8, model: 'casa' },
  { id: 'caixa_dagua', name: 'Caixa-d’água', group: 'Edificações', radius: 3.5, size: 6.5, height: 11, spacing: 12, clearance: 5.5, model: 'caixa_dagua' },
  { id: 'arvore', name: 'Árvore de copa larga', group: 'Vegetação', radius: 3.2, size: 11, height: 11, spacing: 9, clearance: 6.5, model: 'arvore' },
  { id: 'araucaria', name: 'Araucária', group: 'Vegetação', radius: 2.4, size: 8, height: 17, spacing: 8, clearance: 6, model: 'araucaria' },
  { id: 'arbusto', name: 'Arbusto de café', group: 'Vegetação', radius: 1.1, size: 2.4, height: 2, spacing: 3, clearance: 4.2, model: 'arbusto' },
  { id: 'rocha', name: 'Rocha', group: 'Detalhes', radius: 1.8, size: 4, height: 2.4, spacing: 5, clearance: 4.6, model: 'rocha' },
  { id: 'cerca', name: 'Cerca', group: 'Detalhes', radius: 2, size: 5, height: 1.4, spacing: 5, clearance: 4, model: 'cerca' },
  { id: 'poste', name: 'Poste', group: 'Detalhes', radius: 0.6, size: 2.2, height: 8, spacing: 24, clearance: 4, model: 'poste' },
  { id: 'banco', name: 'Banco', group: 'Detalhes', radius: 1, size: 2.2, height: 1.1, spacing: 4, clearance: 3.4, model: 'banco' },
  { id: 'placa', name: 'Placa', group: 'Detalhes', radius: 1.2, size: 3.2, height: 2.6, spacing: 8, clearance: 3.6, model: 'placa' },
  ...extras.map(([id, name, group, size, height]) => ({
    id, name, group, size, height, radius: size * 0.55, clearance: 3 + size * 0.55, spacing: size * 1.15, model: '',
  })),
  { id: 'carro', name: 'Automóvel', group: 'Detalhes', radius: 2.4, size: 4.6, height: 1.7, spacing: 7, clearance: 4.4, model: 'carro' },
];

export const OBJECT_BY_ID = new Map(OBJECT_TYPES.map((t) => [t.id, t]));

export interface SceneObject {
  id: string;
  type: string;
  x: number;
  z: number;
  /** Rotação em torno do eixo vertical, em radianos. */
  rot: number;
  scale: number;
}

export const OBJECT_LIMIT = 600;

/** Motivo para recusar uma peça na posição dada, ou null se ela cabe. */
export function placementIssue(
  type: ObjectType,
  x: number,
  z: number,
  scale: number,
  net: Network,
  terrain: Terrain,
): string | null {
  if (!terrain.inside(x, z, 2)) return 'Fora da bancada.';
  const near = nearestOnNetwork(net, { x, y: 0, z }, type.clearance * Math.max(1, scale) + 0.01);
  if (near) return `Invade o espaço do trem (precisa de ${type.clearance.toFixed(1)} m do eixo da via).`;
  if (type.group !== 'Detalhes' && terrain.isWater(x, z)) return 'Não pode ficar dentro d’água.';
  return null;
}

export interface ForestItem {
  type: 'arvore' | 'araucaria' | 'arbusto' | 'rocha';
  x: number;
  z: number;
  rot: number;
  scale: number;
}

/**
 * Vegetação automática. A semente fixa devolve sempre as mesmas árvores após recarga;
 * a densidade (0..1) apenas corta a lista, sem embaralhar as que ficam.
 */
export function scatterForest(
  seed: number,
  density: number,
  net: Network,
  terrain: Terrain,
  objects: SceneObject[],
): ForestItem[] {
  const rand = rng(seed * 7919 + 13);
  const zone = valueNoise(seed + 501);
  const out: ForestItem[] = [];
  // Candidatos proporcionais à área da bancada, com teto para não pesar na placa de vídeo.
  const total = Math.min(5200, Math.round((2200 * terrain.halfW * terrain.halfD * 4) / 120000));
  const blocked = (x: number, z: number, r: number): boolean => {
    for (const o of objects) {
      const t = OBJECT_BY_ID.get(o.type);
      if (!t || t.group === 'Vegetação') continue;
      if (Math.hypot(o.x - x, o.z - z) < t.radius * o.scale + r) return true;
    }
    return false;
  };
  for (let i = 0; i < total; i += 1) {
    const x = (rand() - 0.5) * (terrain.halfW * 2 - 8);
    const z = (rand() - 0.5) * (terrain.halfD * 2 - 8);
    const pick = rand();
    const rot = rand() * Math.PI * 2;
    const size = 0.75 + rand() * 0.6;
    const keep = rand();
    const clearing = rand();
    if (keep > density) continue;
    const h = terrain.heightAt(x, z);
    if (terrain.isWater(x, z) || terrain.bedAt(x, z) > 0.05) continue;
    const grove = fbm(zone, x * 0.016, z * 0.016, 3);
    const hill = h > 3.2;
    // Clareiras: fora dos bosques só sobra uma fração das árvores.
    if (!hill && grove < 0.5 && clearing > 0.22) continue;
    let type: ForestItem['type'];
    if (hill) type = pick < 0.5 ? 'araucaria' : pick < 0.8 ? 'arvore' : pick < 0.93 ? 'arbusto' : 'rocha';
    else type = pick < 0.52 ? 'arvore' : pick < 0.7 ? 'araucaria' : pick < 0.92 ? 'arbusto' : 'rocha';
    const clearance = type === 'arvore' ? 11 : type === 'araucaria' ? 8.5 : 5.5;
    if (nearestOnNetwork(net, { x, y: 0, z }, clearance)) continue;
    if (blocked(x, z, type === 'arbusto' || type === 'rocha' ? 1.5 : 7)) continue;
    out.push({ type, x, z, rot, scale: size });
  }
  return out;
}

/** Fileiras de café nas encostas do nordeste, parte fixa da região. */
export function coffeeRows(seed: number, net: Network, terrain: Terrain): ForestItem[] {
  const rand = rng(seed + 4242);
  const out: ForestItem[] = [];
  for (let row = 0; row < 9; row += 1) {
    const z = -112 - row * 3.6;
    for (let x = 72; x < 188; x += 2.9) {
      const jitter = (rand() - 0.5) * 0.5;
      const px = x + jitter;
      const pz = z + Math.sin(x * 0.03) * 3 + jitter;
      const miss = rand() < 0.06;
      if (miss || !terrain.inside(px, pz, 4) || terrain.isWater(px, pz)) continue;
      if (nearestOnNetwork(net, { x: px, y: 0, z: pz }, 6)) continue;
      out.push({ type: 'arbusto', x: px, z: pz, rot: rand() * 6.28, scale: 0.85 + rand() * 0.3 });
    }
  }
  return out;
}
