// Catálogo do material rodante. Medidas em metros; desempenho em m/s e m/s².

export interface VehicleSpec {
  id: string;
  name: string;
  kind: 'locomotiva' | 'carro' | 'vagao';
  length: number;
  width: number;
  height: number;
  /** Distância do centro do veículo a cada truque. */
  bogie: number;
  /** Modelo GLB opcional em public/models. */
  model: string;
}

export interface LocoSpec extends VehicleSpec {
  kind: 'locomotiva';
  traction: 'diesel' | 'vapor';
  maxSpeed: number;
  accel: number;
  serviceBrake: number;
  emergencyBrake: number;
}

export const COUPLING_GAP = 0.7;

export const LOCOS: Record<string, LocoSpec> = {
  serra: {
    id: 'serra',
    name: 'Serra 1200',
    kind: 'locomotiva',
    traction: 'diesel',
    length: 15.2,
    width: 2.9,
    height: 4.1,
    bogie: 4.6,
    model: 'locomotiva',
    maxSpeed: 25,
    accel: 0.7,
    serviceBrake: 1.0,
    emergencyBrake: 1.8,
  },
  cais: {
    id: 'cais', name: 'Manobreira do Cais', kind: 'locomotiva', traction: 'diesel',
    length: 10.8, width: 2.75, height: 3.9, bogie: 3.1, model: '',
    maxSpeed: 14, accel: 0.92, serviceBrake: 1.2, emergencyBrake: 2,
  },
  litoral: {
    id: 'litoral', name: 'Litorânea 90', kind: 'locomotiva', traction: 'diesel',
    length: 16.5, width: 2.95, height: 4.1, bogie: 5.2, model: '',
    maxSpeed: 28, accel: 0.6, serviceBrake: 1.1, emergencyBrake: 1.9,
  },
  cafeeira: {
    id: 'cafeeira',
    name: 'Cafeeira 262',
    kind: 'locomotiva',
    traction: 'vapor',
    length: 12.4,
    width: 2.8,
    height: 4.0,
    bogie: 3.4,
    model: 'locomotiva_vapor',
    maxSpeed: 19.5,
    accel: 0.55,
    serviceBrake: 0.9,
    emergencyBrake: 1.6,
  },
};

export const CARS: Record<string, VehicleSpec> = {
  passageiros: {
    id: 'passageiros',
    name: 'Carro de passageiros',
    kind: 'carro',
    length: 14.2,
    width: 2.9,
    height: 3.9,
    bogie: 4.7,
    model: 'carro_passageiros',
  },
  fechado: {
    id: 'fechado',
    name: 'Vagão fechado',
    kind: 'vagao',
    length: 11.4,
    width: 2.8,
    height: 3.8,
    bogie: 3.7,
    model: 'vagao_fechado',
  },
  tanque: { id: 'tanque', name: 'Vagão-tanque', kind: 'vagao', length: 12, width: 2.8, height: 4, bogie: 3.8, model: '' },
  toras: { id: 'toras', name: 'Prancha de toras', kind: 'vagao', length: 13, width: 2.8, height: 3.3, bogie: 4.2, model: '' },
  plataforma: { id: 'plataforma', name: 'Prancha vazia', kind: 'vagao', length: 11, width: 2.8, height: 1.5, bogie: 3.5, model: '' },
  gondola: {
    id: 'gondola',
    name: 'Gôndola de café',
    kind: 'vagao',
    length: 11.4,
    width: 2.8,
    height: 2.6,
    bogie: 3.7,
    model: 'vagao_gondola',
  },
};

export interface Livery {
  id: string;
  name: string;
  body: number;
  band: number;
  roof: number;
  /** Multiplicador de cor aplicado às carrocerias geradas (0xffffff = original). */
  tint: number;
}

export const LIVERIES: Livery[] = [
  { id: 'creme-vinho', name: 'Pintura de fábrica', body: 0xefe3c4, band: 0x7a1f2b, roof: 0x4a4744, tint: 0xffffff },
  { id: 'ocre', name: 'Ocre do sertão', body: 0xe6ab49, band: 0x463329, roof: 0x614c3f, tint: 0xffbc72 },
  { id: 'petroleo', name: 'Verde-petróleo', body: 0x1f5c5a, band: 0xd9b45a, roof: 0x2e3432, tint: 0x8fd6cb },
];

export interface ConsistDef {
  loco: string;
  cars: string[];
  livery: string;
}

export function consistLength(def: ConsistDef): number {
  const loco = LOCOS[def.loco] ?? LOCOS.serra;
  let total = loco.length;
  for (const c of def.cars) total += COUPLING_GAP + (CARS[c] ?? CARS.passageiros).length;
  return total;
}

export function vehicleSpecs(def: ConsistDef): VehicleSpec[] {
  return [LOCOS[def.loco] ?? LOCOS.serra, ...def.cars.map((c) => CARS[c] ?? CARS.passageiros)];
}

export const MAX_CARS = 6;
