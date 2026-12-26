// Contrato entre o jogo e a interface: o jogo publica um estado de leitura (10 Hz)
// e a interface devolve ações. A interface nunca altera a simulação diretamente.

import type { CameraMode } from '../render/cameras';
import type { Quality } from '../render/stage';
import type { BrushKind } from '../world/terrain';

export type Mode = 'conducao' | 'mapa' | 'oficina';
export type Tool = 'selecionar' | 'trilho' | 'desvio' | 'relevo' | 'cenario';
export type Units = 'kmh' | 'mph';

export interface TrainInfo {
  id: string;
  index: number;
  name: string;
  loco: string;
  locoName: string;
  traction: string;
  cars: string[];
  livery: string;
  lineId: string;
  lineName: string;
  length: number;
  speed: number;
  throttle: number;
  brake: number;
  reverser: 1 | -1;
  emergency: boolean;
  lights: boolean;
  bell: boolean;
  assist: boolean;
  assistText: string;
  signal?: string;
  laps: number;
  odometer: number;
  lineDist: number;
  lineLength: number;
  /** Passageiros a bordo, lugares e entregues por este trem. */
  riders: number;
  seats: number;
  delivered: number;
  routeId: string | null;
  /** Próxima estação da rota, se houver. */
  routeNext: string | null;
  derailed: boolean;
  /** Aceleração lateral na curva em relação ao limite de descarrilamento (1 = limite). */
  curve: number;
}

export interface RouteInfo {
  id: string;
  name: string;
  stops: string[];
  /** O trem ativo consegue seguir esta rota (todas as estações no circuito dele). */
  usable: boolean;
}

export interface SwitchInfo {
  id: string;
  name: string;
  state: 0 | 1;
  locked: string | null;
}

export interface CardInfo {
  title: string;
  steps: { text: string; state: 'feito' | 'atual' | 'pendente' }[];
  done: boolean;
}

export interface EditorInfo {
  tool: Tool;
  undo: string | null;
  redo: string | null;
  issues: string[];
  hint: string;
  brush: { kind: BrushKind; radius: number; strength: number };
  objectType: string;
  selection: { kind: 'objeto' | 'ponto' | 'desvio'; label: string; detail: string } | null;
  turnout: { kind: 'ramal' | 'passagem'; side: 1 | -1; length: number };
  drawing: boolean;
  drawPoints: number;
  lines: { id: string; name: string; length: number; train: string | null }[];
  turnouts: { id: string; name: string; kind: string }[];
  forest: number;
  objects: number;
  /** Tamanho do terreno, em metros. */
  bench: { width: number; depth: number };
}

export interface ViewState {
  mode: Mode;
  /** Edição pelo mapa 2D ligada (as mesmas ferramentas da oficina). */
  mapEdit: boolean;
  /** Alguma edição em curso (oficina ou mapa): o tempo fica congelado. */
  editing: boolean;
  paused: boolean;
  everStarted: boolean;
  scale: number;
  trains: TrainInfo[];
  activeId: string;
  switches: SwitchInfo[];
  next: { label: string; dist: number } | null;
  card: CardInfo;
  camera: CameraMode;
  time: 'dia' | 'entardecer' | 'noite';
  environment: import('../project/project').Project['env'];
  muted: boolean;
  units: Units;
  save: { state: 'salvo' | 'salvando' | 'falha' | 'pendente'; text: string };
  projectName: string;
  editor: EditorInfo;
  settings: { quality: Quality; dof: boolean; shadows: boolean; reducedMotion: boolean; perf: boolean };
  stops: { id: string; name: string; kind: string }[];
  routes: RouteInfo[];
  /** Estações já escolhidas de uma rota em criação, ou null. */
  routeDraft: string[] | null;
  stations: { id: string; name: string; waiting: number }[];
  /** Passageiros entregues no destino nesta sessão. */
  delivered: number;
  derailOn: boolean;
}

export interface Actions {
  togglePause(): void;
  setScale(scale: number): void;
  selectTrain(id: string): void;
  setThrottle(v: number): void;
  setBrake(v: number): void;
  toggleReverser(): void;
  horn(): void;
  toggleBell(): void;
  toggleLights(): void;
  toggleAssist(): void;
  emergency(): void;
  setMode(mode: Mode): void;
  setCamera(mode: CameraMode): void;
  cycleCamera(): void;
  toggleSwitch(id: string): void;
  toggleTime(): void;
  toggleMute(): void;
  fullscreen(): void;
  photo(): void;
  hideUi(): void;
  removeStop(id: string): void;
  resetCard(): void;
  // Oficina
  setTool(tool: Tool): void;
  undo(): void;
  redo(): void;
  setBrush(patch: Partial<EditorInfo['brush']>): void;
  setObjectType(type: string): void;
  setTurnout(patch: Partial<EditorInfo['turnout']>): void;
  startDrawing(): void;
  cancelDrawing(): void;
  deleteSelection(): void;
  rotateSelection(dir: 1 | -1): void;
  scaleSelection(dir: 1 | -1): void;
  duplicateSelection(): void;
  raisePoint(dir: 1 | -1): void;
  removeLine(id: string): void;
  setForest(density: number): void;
  setMapEdit(on: boolean): void;
  startRoute(): void;
  finishRoute(): void;
  cancelRoute(): void;
  deleteRoute(id: string): void;
  /** Rota do trem ativo; null devolve a condução ao jogador. */
  assignRoute(id: string | null): void;
  renameStop(id: string): void;
  resizeBench(width: number, depth: number): void;
  // Frota
  addTrain(lineId: string): void;
  removeTrain(id: string): void;
  setLoco(trainId: string, loco: string): void;
  addCar(trainId: string, car: string): void;
  removeCar(trainId: string): void;
  setLivery(trainId: string, livery: string): void;
  assignLine(trainId: string, lineId: string): void;
  // Arquivos
  rename(): void;
  newProject(): void;
  duplicateProject(): void;
  region(id: 'porto' | 'chapada'): void;
  restoreInitial(): void;
  exportProject(): void;
  importProject(): void;
  openBackups(): void;
  // Preferências
  setSetting(key: 'quality' | 'dof' | 'shadows' | 'reducedMotion' | 'perf' | 'units' | 'derail' | 'cycle' | 'weather' | 'wires', value: string | boolean): void;
  openSettings(): void;
}
