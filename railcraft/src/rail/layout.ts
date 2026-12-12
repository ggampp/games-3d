// Dados editáveis da ferrovia. A geometria percorrível é derivada em network.ts.

import type { Vec3 } from '../core/math';

/** Circuito fechado definido por pontos de controle. */
export interface TrackLine {
  id: string;
  name: string;
  points: Vec3[];
}

export type TurnoutKind = 'ramal' | 'passagem';

/**
 * Desvio anexado a um circuito. A posição é guardada como fração do comprimento
 * do circuito, o que reprojeta a agulha proporcionalmente quando a linha é remodelada.
 */
export interface Turnout {
  id: string;
  name: string;
  lineId: string;
  kind: TurnoutKind;
  /** Fração do circuito (0..1) onde fica a agulha de entrada. */
  at: number;
  /** 1 = à esquerda do sentido crescente; -1 = à direita. */
  side: 1 | -1;
  /** Comprimento: ao longo da linha (passagem) ou do próprio ramal. */
  length: number;
  /** Pontos livres do ramal, depois da agulha. O último é o batente. */
  points?: Vec3[];
}

export interface RailLayout {
  lines: TrackLine[];
  turnouts: Turnout[];
}

/** Posição sobre a rede que sobrevive a edições: via (circuito ou desvio) + fração. */
export interface TrackAnchor {
  track: string;
  at: number;
}

export const RAIL_LIMITS = {
  minRadius: 30,
  maxGrade: 0.04,
  /** Afastamento entre eixos da linha e da via de passagem. */
  passingGap: 7.5,
  /** Distância mínima entre agulhas vizinhas (libera a cauda de uma composição curta). */
  minJunctionGap: 30,
  minPassingLength: 90,
  maxPassingLength: 320,
  minSpurLength: 60,
  maxSpurLength: 260,
  /** Margem preservada antes do batente. */
  bufferMargin: 2,
  bench: { width: 400, depth: 300 },
} as const;
