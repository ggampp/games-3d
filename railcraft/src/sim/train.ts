// Composição sobre a rede. O trem guarda a sequência orientada de trechos que ocupa;
// a posição de cada veículo sai sempre desse caminho, nunca da agulha escolhida agora.

import type { Vec3 } from '../core/math';
import { DirSeg, NetNode, NetPos, Network, SwitchNode, hop } from '../rail/network';
import { COUPLING_GAP, ConsistDef, LOCOS, LocoSpec, VehicleSpec, consistLength, vehicleSpecs } from './catalog';

export type AssistState = 'procurando' | 'aproximando' | 'freando' | 'aguardando';

export interface TrainAssist {
  enabled: boolean;
  state: AssistState;
  target: string | null;
  /** Segundos simulados restantes na parada. */
  wait: number;
  /** Paradas já atendidas → distância percorrida desde a partida (rearma ao sair da zona). */
  served: Map<string, number>;
  resumeThrottle: number;
  manualHold: boolean;
}

export interface Passenger {
  /** Estação de destino. */
  dest: string;
}

/** Rota em uso: estações a visitar em ordem, em ciclo. */
export interface TrainRoute {
  id: string;
  stops: string[];
  index: number;
}

/** Lugares por carro de passageiros. */
export const SEATS_PER_CAR = 14;

export interface Train {
  id: string;
  name: string;
  def: ConsistDef;
  loco: LocoSpec;
  vehicles: VehicleSpec[];
  length: number;
  lineId: string;

  /** Trechos ocupados, da cauda para a cabeça, orientados no sentido cauda → cabeça. */
  path: DirSeg[];
  /** Distância da cabeça ao longo do último trecho do caminho. */
  headS: number;
  /** Distância da cauda ao longo do primeiro trecho do caminho. */
  tailS: number;

  /** Velocidade com sinal ao longo do caminho (positiva = no sentido da cabeça). */
  v: number;
  /** Deslocamento aplicado no último passo, para interpolar a renderização. */
  lastDs: number;
  throttle: number;
  brake: number;
  reverser: 1 | -1;
  emergency: boolean;
  lights: boolean;
  bell: boolean;

  assist: TrainAssist;
  /** Distância total percorrida em módulo. */
  odometer: number;
  /** Distância com sinal, para girar rodas. */
  travel: number;
  laps: number;
  lapNet: number;
  lapArmed: boolean;
  atBuffer: boolean;
  /** Aceleração efetiva do último passo (telemetria e áudio). */
  accel: number;

  /** Aceleração lateral na curva, em m/s² (aviso de velocidade e descarrilamento). */
  lateral: number;
  /** Tempo acumulado acima do limite lateral. */
  overspeed: number;
  derailed: boolean;
  /** Segundos desde o descarrilamento (anima o tombo). */
  derailTime: number;
  /** Para que lado a composição saiu: +1 esquerda, -1 direita. */
  derailSide: 1 | -1;

  riders: Passenger[];
  /** Passageiros entregues no destino por este trem. */
  delivered: number;
  route: TrainRoute | null;
  /** O destino da rota não é alcançável pela via. */
  routeBlocked: boolean;
  /** Contagem regressiva entre embarques e desembarques. */
  exchange: number;
}

/** Lugares da composição: só os carros de passageiros contam. */
export function seats(tr: Train): number {
  return tr.def.cars.filter((c) => c === 'passageiros').length * SEATS_PER_CAR;
}

export function createTrain(id: string, name: string, def: ConsistDef, lineId: string): Train {
  const loco = LOCOS[def.loco] ?? LOCOS.serra;
  return {
    id,
    name,
    def: { loco: loco.id, cars: [...def.cars], livery: def.livery },
    loco,
    vehicles: vehicleSpecs(def),
    length: consistLength(def),
    lineId,
    path: [],
    headS: 0,
    tailS: 0,
    v: 0,
    lastDs: 0,
    throttle: 0,
    brake: 0,
    reverser: 1,
    emergency: false,
    lights: false,
    bell: false,
    assist: {
      enabled: false,
      state: 'procurando',
      target: null,
      wait: 0,
      served: new Map(),
      resumeThrottle: 0.3,
      manualHold: false,
    },
    odometer: 0,
    travel: 0,
    laps: 0,
    lapNet: 0,
    lapArmed: false,
    atBuffer: false,
    accel: 0,
    lateral: 0,
    overspeed: 0,
    derailed: false,
    derailTime: 0,
    derailSide: 1,
    riders: [],
    delivered: 0,
    route: null,
    routeBlocked: false,
    exchange: 0,
  };
}

export function setConsist(tr: Train, def: ConsistDef): void {
  tr.loco = LOCOS[def.loco] ?? LOCOS.serra;
  tr.def = { loco: tr.loco.id, cars: [...def.cars], livery: def.livery };
  tr.vehicles = vehicleSpecs(tr.def);
  tr.length = consistLength(tr.def);
}

const segLen = (net: Network, d: DirSeg): number => net.segments.get(d.seg)!.length;

export interface MoveHooks {
  /** A cabeça cruzou um nó (+1 avançando, -1 recuando). */
  headNode?: (node: NetNode, sense: 1 | -1) => void;
  /** Agulha alinhada automaticamente por um trem que chega pelo calcanhar. */
  aligned?: (node: SwitchNode) => void;
  /** A composição encostou num fim de via. */
  hitEnd?: (node: NetNode, end: 'cabeça' | 'cauda') => void;
}

/**
 * Desloca a composição `ds` metros ao longo do caminho (negativo = recuo) e devolve o
 * deslocamento realmente aplicado. Estende o caminho pela ponta que lidera e libera
 * os trechos deixados pela outra ponta.
 */
export function moveTrain(net: Network, tr: Train, ds: number, hooks: MoveHooks = {}): number {
  let applied = ds;
  tr.headS += ds;
  tr.tailS += ds;

  // 1. A cauda lidera um recuo: anexa o trecho anterior.
  let guard = 0;
  while (tr.tailS < 0 && guard++ < 32) {
    const first = tr.path[0];
    const h = hop(net, { seg: first.seg, dir: (first.dir * -1) as 1 | -1 });
    if (!h.next) {
      const excess = -tr.tailS;
      tr.tailS += excess;
      tr.headS += excess;
      applied += excess;
      hooks.hitEnd?.(h.node, 'cauda');
      break;
    }
    if (h.node.type === 'switch' && !h.facing && h.node.state !== h.exitIndex) {
      h.node.state = h.exitIndex as 0 | 1;
      hooks.aligned?.(h.node);
    }
    const entry: DirSeg = { seg: h.next.seg, dir: (h.next.dir * -1) as 1 | -1 };
    tr.path.unshift(entry);
    tr.tailS += segLen(net, entry);
  }

  // 2. A cabeça recuou para o trecho anterior.
  guard = 0;
  while (tr.headS < 0 && tr.path.length > 1 && guard++ < 32) {
    const left = tr.path.pop()!;
    const seg = net.segments.get(left.seg)!;
    const node = net.nodes.get(left.dir > 0 ? seg.a : seg.b)!;
    hooks.headNode?.(node, -1);
    tr.headS += segLen(net, tr.path[tr.path.length - 1]);
  }

  // 3. A cabeça lidera um avanço: anexa o trecho seguinte.
  guard = 0;
  while (guard++ < 32) {
    const last = tr.path[tr.path.length - 1];
    const L = segLen(net, last);
    if (tr.headS <= L) break;
    const h = hop(net, last);
    if (!h.next) {
      const excess = tr.headS - L;
      tr.headS -= excess;
      tr.tailS -= excess;
      applied -= excess;
      hooks.hitEnd?.(h.node, 'cabeça');
      break;
    }
    if (h.node.type === 'switch' && !h.facing && h.node.state !== h.exitIndex) {
      h.node.state = h.exitIndex as 0 | 1;
      hooks.aligned?.(h.node);
    }
    tr.headS -= L;
    tr.path.push(h.next);
    hooks.headNode?.(h.node, 1);
  }

  // 4. A cauda saiu do primeiro trecho: libera.
  guard = 0;
  while (tr.path.length > 1 && guard++ < 32) {
    const L = segLen(net, tr.path[0]);
    if (tr.tailS < L) break;
    tr.tailS -= L;
    tr.path.shift();
  }
  // Tolerância numérica: a cauda nunca fica negativa depois da normalização.
  if (tr.tailS < 0 && tr.tailS > -1e-9) tr.tailS = 0;
  return applied;
}

/** Posiciona a composição com a cabeça em `pos`, apontando no sentido `dir` do trecho. */
export function placeTrain(net: Network, tr: Train, pos: NetPos, dir: 1 | -1 = 1): void {
  const seg = net.segments.get(pos.seg)!;
  const s = dir > 0 ? pos.s : seg.length - pos.s;
  tr.path = [{ seg: pos.seg, dir }];
  tr.headS = s;
  tr.tailS = s;
  tr.v = 0;
  tr.lastDs = 0;
  tr.atBuffer = false;
  // Estende para trás o comprimento da composição.
  tr.tailS -= tr.length;
  moveTrain(net, tr, 0);
}

export interface PathPose {
  pos: Vec3;
  /** Tangente no sentido cauda → cabeça. */
  dir: Vec3;
}

/** Ponto do caminho `d` metros atrás da cabeça (extrapola em linha reta fora do trecho ocupado). */
export function poseBack(net: Network, tr: Train, d: number): PathPose {
  let i = tr.path.length - 1;
  let s = tr.headS - d;
  while (s < 0 && i > 0) {
    i -= 1;
    s += segLen(net, tr.path[i]);
  }
  const entry = tr.path[i];
  const seg = net.segments.get(entry.seg)!;
  const local = entry.dir > 0 ? s : seg.length - s;
  const pos = seg.path.pointAt(local);
  const t = seg.path.tangentAt(local);
  return { pos, dir: entry.dir > 0 ? t : { x: -t.x, y: -t.y, z: -t.z } };
}

export function headPos(tr: Train): NetPos {
  const last = tr.path[tr.path.length - 1];
  return { seg: last.seg, s: tr.headS };
}

/** Posição da cabeça em coordenadas do trecho (independente do sentido). */
export function headNetPos(net: Network, tr: Train): NetPos {
  const last = tr.path[tr.path.length - 1];
  const L = segLen(net, last);
  return { seg: last.seg, s: last.dir > 0 ? tr.headS : L - tr.headS };
}

/** Nós de agulha que estão sob a composição (entre dois trechos do caminho). */
export function interiorNodes(net: Network, tr: Train): string[] {
  const out: string[] = [];
  for (let i = 0; i < tr.path.length - 1; i += 1) {
    const d = tr.path[i];
    const seg = net.segments.get(d.seg)!;
    out.push(d.dir > 0 ? seg.b : seg.a);
  }
  return out;
}

/** Distâncias, a partir da cabeça, do centro e dos truques de cada veículo. */
export function vehicleOffsets(tr: Train): { spec: VehicleSpec; center: number; front: number; rear: number }[] {
  const out: { spec: VehicleSpec; center: number; front: number; rear: number }[] = [];
  let cursor = 0;
  for (const spec of tr.vehicles) {
    const center = cursor + spec.length / 2;
    out.push({ spec, center, front: center - spec.bogie, rear: center + spec.bogie });
    cursor += spec.length + COUPLING_GAP;
  }
  return out;
}
