// Frota, estações e regras de preço do mundo aberto.

export interface VehicleModel {
  id: string;
  /** Arquivo em public/models (sem extensão). */
  file: string;
  lod?: string;
  length: number;
  height: number;
  seats: number;
}

export const VEHICLES: Record<string, VehicleModel> = {
  serra: { id: 'serra', file: 'mundo/loco_serra', lod: 'mundo/loco_serra_lod', length: 15.5, height: 4.2, seats: 0 },
  cafeeira: { id: 'cafeeira', file: 'mundo/loco_cafeeira', lod: 'mundo/loco_cafeeira_lod', length: 12.5, height: 4.3, seats: 0 },
  diesel: { id: 'diesel', file: 'mundo/loco_diesel', lod: 'mundo/loco_diesel_lod', length: 16, height: 4.2, seats: 0 },
  aero: { id: 'aero', file: 'mundo/loco_aerodinamica', lod: 'mundo/loco_aerodinamica_lod', length: 18, height: 4.2, seats: 0 },
  litorina: { id: 'litorina', file: 'mundo/litorina', lod: 'mundo/litorina_lod', length: 22, height: 3.9, seats: 74 },
  rapido: { id: 'rapido', file: 'mundo/trem_rapido', lod: 'mundo/trem_rapido_lod', length: 22, height: 3.9, seats: 46 },
  passageiros: { id: 'passageiros', file: 'mundo/carro_antigo', lod: 'mundo/carro_antigo_lod', length: 16.5, height: 4, seats: 60 },
  creme: { id: 'creme', file: 'mundo/vagao_creme', lod: 'mundo/vagao_creme_lod', length: 20, height: 4, seats: 78 },
  carro_serra: { id: 'carro_serra', file: 'mundo/carro_serra', lod: 'mundo/carro_serra_lod', length: 20, height: 3.9, seats: 82 },
  carro_rapido: { id: 'carro_rapido', file: 'mundo/carro_rapido', lod: 'mundo/carro_rapido_lod', length: 20, height: 3.9, seats: 88 },
};

export interface TrainModel {
  id: string;
  name: string;
  blurb: string;
  traction: 'vapor' | 'diesel' | 'eletrico';
  /** Veículo de cada ponta. */
  head: string;
  /** Carro do meio, ou null quando a própria unidade se repete. */
  car: string | null;
  vmax: number;
  accel: number;
  cost: number;
  carCost: number;
  upkeep: number;
  carUpkeep: number;
  minCars: number;
  maxCars: number;
  /** Passageiros transportados pela companhia para o modelo ser oferecido. */
  unlock: number;
}

const K = 1 / 3.6;
export const TRAINS: TrainModel[] = [
  { id: 'cafeeira', name: 'Cafeeira', blurb: 'Vapor de serra: barata, charmosa e lenta.', traction: 'vapor', head: 'cafeeira', car: 'passageiros', vmax: 72 * K, accel: 0.42, cost: 70_000, carCost: 16_000, upkeep: 1100, carUpkeep: 160, minCars: 1, maxCars: 6, unlock: 0 },
  { id: 'litorina', name: 'Litorina', blurb: 'Automotriz leve. Arranca rápido e serve bem às vilas.', traction: 'diesel', head: 'litorina', car: null, vmax: 96 * K, accel: 0.62, cost: 84_000, carCost: 62_000, upkeep: 900, carUpkeep: 700, minCars: 1, maxCars: 4, unlock: 0 },
  { id: 'serra', name: 'Serra', blurb: 'Diesel de manobra promovida a linha: força para a subida.', traction: 'diesel', head: 'serra', car: 'creme', vmax: 90 * K, accel: 0.55, cost: 120_000, carCost: 24_000, upkeep: 1500, carUpkeep: 220, minCars: 2, maxCars: 9, unlock: 300 },
  { id: 'diesel', name: 'Imperial', blurb: 'Diesel de linha para trens longos entre cidades grandes.', traction: 'diesel', head: 'diesel', car: 'carro_serra', vmax: 120 * K, accel: 0.6, cost: 190_000, carCost: 32_000, upkeep: 2200, carUpkeep: 280, minCars: 3, maxCars: 11, unlock: 1500 },
  { id: 'aero', name: 'Estrela do Sul', blurb: 'Aerodinâmica de luxo: rapidez que rende passagem mais cara.', traction: 'diesel', head: 'aero', car: 'carro_serra', vmax: 150 * K, accel: 0.66, cost: 310_000, carCost: 38_000, upkeep: 3300, carUpkeep: 340, minCars: 3, maxCars: 11, unlock: 5000 },
  { id: 'rapido', name: 'Aurora', blurb: 'Trem rápido. Pede curvas abertas para mostrar o que sabe.', traction: 'eletrico', head: 'rapido', car: 'carro_rapido', vmax: 230 * K, accel: 0.8, cost: 620_000, carCost: 70_000, upkeep: 6200, carUpkeep: 700, minCars: 2, maxCars: 10, unlock: 12_000 },
];
export const TRAIN_BY_ID = new Map(TRAINS.map((t) => [t.id, t]));

/** Veículos da composição, da cabeça à cauda; `flip` marca os virados para trás. */
export function consist(model: TrainModel, cars: number): { v: VehicleModel; flip: boolean }[] {
  const head = VEHICLES[model.head];
  if (!model.car) return Array.from({ length: cars }, (_, i) => ({ v: head, flip: i >= Math.ceil(cars / 2) && cars > 1 }));
  return [{ v: head, flip: false }, ...Array.from({ length: cars }, () => ({ v: VEHICLES[model.car!], flip: false })), { v: head, flip: true }];
}
export const COUPLING = 0.7;
export function trainLength(model: TrainModel, cars: number): number {
  const c = consist(model, cars);
  return c.reduce((s, q) => s + q.v.length, 0) + COUPLING * (c.length - 1);
}
export const trainSeats = (model: TrainModel, cars: number): number => consist(model, cars).reduce((s, q) => s + q.v.seats, 0);
export const trainPrice = (model: TrainModel, cars: number): number => model.cost + model.carCost * (cars - (model.car ? 0 : 1));

export interface StationSize {
  name: string;
  length: number;
  cost: number;
  /** Gente que cabe esperando. */
  capacity: number;
  upkeep: number;
}
export const STATION_SIZES: StationSize[] = [
  { name: 'Parada', length: 120, cost: 48_000, capacity: 160, upkeep: 500 },
  { name: 'Estação', length: 180, cost: 120_000, capacity: 520, upkeep: 1200 },
  { name: 'Grande estação', length: 280, cost: 310_000, capacity: 1600, upkeep: 2900 },
];

/** Um dia da companhia dura este tanto em segundos de jogo. */
export const DAY = 240;
export const TRACK_UPKEEP = 0.55;

export const LINE_COLORS = ['#c0392b', '#2471a3', '#d68910', '#1e8449', '#7d3c98', '#117a65', '#a04000', '#5d6d7e', '#c2185b', '#6d8b12'];

export const DEMOLITION: Record<string, number> = { casa: 6_000, loja: 11_000, predio: 42_000, torre: 260_000, escola: 60_000, mercado: 50_000, fabrica: 80_000 };

export const money = (v: number): string => `${v < 0 ? '−' : ''}R$\u00a0${Math.abs(Math.round(v)).toLocaleString('pt-BR')}`;
export const moneyShort = (v: number): string => {
  const a = Math.abs(v);
  const s = v < 0 ? '−' : '';
  if (a >= 1e6) return `${s}R$\u00a0${(a / 1e6).toLocaleString('pt-BR', { maximumFractionDigits: 2 })}\u00a0mi`;
  if (a >= 1e4) return `${s}R$\u00a0${Math.round(a / 1e3).toLocaleString('pt-BR')}\u00a0mil`;
  return money(v);
};
