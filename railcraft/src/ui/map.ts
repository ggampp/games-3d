// Mapa: projeção superior da mesma rede do mundo 3D. Estações, paradas pessoais e
// desvios se distinguem por forma e texto, não só por cor. O mapa preenche a sua
// janela, aceita zoom (roda, pinça) e arrasto, separa clique de arrasto por 6 px e,
// no modo de edição, entrega os gestos às mesmas ferramentas da oficina.

import type { Vec3 } from '../core/math';
import type { Overlay2D } from '../editor/tools';
import type { StopData } from '../project/project';
import { Network, nearestOnNetwork } from '../rail/network';
import type { RouteSpan } from '../sim/sim';
import type { ForestItem, SceneObject } from '../world/objects';
import { Terrain, WATER_LEVEL } from '../world/terrain';

const NS = 'http://www.w3.org/2000/svg';
const DRAG_THRESHOLD = 6;
const MAX_ZOOM = 12;
/** Folga da moldura em volta do terreno, em metros. */
const FRAME = 6;

function el<K extends keyof SVGElementTagNameMap>(tag: K, attrs: Record<string, string | number>, parent?: Element): SVGElementTagNameMap[K] {
  const node = document.createElementNS(NS, tag);
  for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, String(v));
  parent?.appendChild(node);
  return node;
}

const pathOf = (pts: Vec3[]): string => pts.map((p, i) => `${i ? 'L' : 'M'}${p.x.toFixed(1)} ${p.z.toFixed(1)}`).join('');
const dot = (x: number, z: number, r: number): string => `M${(x - r).toFixed(1)} ${z.toFixed(1)}a${r} ${r} 0 1 0 ${r * 2} 0a${r} ${r} 0 1 0 ${-r * 2} 0`;

export interface MapTrain {
  id: string;
  index: number;
  active: boolean;
  head: Vec3;
  tail: Vec3;
  dir: Vec3;
}

export interface MapDynamic {
  trains: MapTrain[];
  route: RouteSpan[];
  switches: { id: string; state: 0 | 1; locked: boolean }[];
  /** Ponto final previsto da rota (batente), se houver. */
  end: Vec3 | null;
  /** Estações: passageiros esperando e posição numa rota em criação (1, 2, ...) ou 0. */
  stations: { id: string; waiting: number; order: number }[];
}

/** Margens, em px, que a interface cobre sobre a janela do mapa. */
export interface MapInsets {
  top: number;
  right: number;
  bottom: number;
  left: number;
}

/** Gestos do mapa em modo de edição: ponto do terreno + tolerância de clique, em metros. */
export interface MapEditHooks {
  /** Devolve true se a ferramenta consome o arrasto; senão o arrasto move o mapa. */
  down(p: Vec3, tol: number, ev: PointerEvent): boolean;
  move(p: Vec3, tol: number, ev: PointerEvent, dragging: boolean): void;
  up(p: Vec3, tol: number, ev: PointerEvent, wasClick: boolean): void;
  click(p: Vec3, tol: number, ev: PointerEvent): void;
  wheel(ev: WheelEvent): boolean;
}

/** Desenho em planta de cada peça de cenário (medidas em metros). */
function drawObject(o: SceneObject, parent: Element): void {
  const g = el('g', { transform: `translate(${o.x.toFixed(1)} ${o.z.toFixed(1)}) rotate(${((-o.rot * 180) / Math.PI).toFixed(1)}) scale(${o.scale.toFixed(2)})` }, parent);
  const box = (w: number, d: number, fill: string, stroke: string, rx = 0.4): void => {
    el('rect', { x: -w / 2, y: -d / 2, width: w, height: d, rx, fill, stroke, 'stroke-width': 0.5 }, g);
  };
  const ridge = (w: number): void => {
    el('line', { x1: -w / 2, y1: 0, x2: w / 2, y2: 0, stroke: '#f1d9c4', 'stroke-width': 0.5, opacity: 0.8 }, g);
  };
  switch (o.type) {
    case 'estacao':
      box(24, 8, '#b5553a', '#6b2f20');
      ridge(24);
      el('rect', { x: -12, y: 4, width: 24, height: 2.4, fill: '#174e4c', opacity: 0.85 }, g);
      break;
    case 'armazem':
      box(22, 9, '#9a5a45', '#5a2f22');
      ridge(22);
      break;
    case 'casa':
      box(9, 6.5, '#c0623f', '#6b2f20');
      ridge(9);
      break;
    case 'caixa_dagua':
      el('circle', { r: 3, fill: '#7a1f2b', stroke: '#3d0f15', 'stroke-width': 0.5 }, g);
      break;
    case 'arvore':
      el('circle', { r: 4.6, fill: '#4f8a45', stroke: '#2f5e33', 'stroke-width': 0.5, opacity: 0.92 }, g);
      break;
    case 'araucaria':
      el('circle', { r: 3.4, fill: '#2f6a3a', stroke: '#1d4526', 'stroke-width': 0.5, opacity: 0.92 }, g);
      el('circle', { r: 0.8, fill: '#6b4c33' }, g);
      break;
    case 'arbusto':
      el('circle', { r: 1.3, fill: '#3d7a3c', stroke: '#2a5a2c', 'stroke-width': 0.3 }, g);
      break;
    case 'rocha':
      el('path', { d: 'M-1.8 0.4L-0.8 -1.5L1.2 -1.3L2 0.3L0.6 1.5L-1.1 1.3Z', fill: '#9a968e', stroke: '#5f5c56', 'stroke-width': 0.3 }, g);
      break;
    case 'cerca':
      el('line', { x1: -2.5, y1: 0, x2: 2.5, y2: 0, stroke: '#6b4c33', 'stroke-width': 0.7 }, g);
      for (const x of [-2.4, 0, 2.4]) el('circle', { cx: x, r: 0.45, fill: '#4a3424' }, g);
      break;
    case 'poste':
      el('circle', { r: 0.9, fill: '#5a4532', stroke: '#f4ead0', 'stroke-width': 0.3 }, g);
      break;
    case 'banco':
      box(2.2, 0.9, '#8a6a48', '#4a3424', 0.2);
      break;
    case 'placa':
      box(3.2, 0.7, '#174e4c', '#f4ead0', 0.2);
      break;
    case 'carro':
      box(4.4, 1.9, '#7a1f2b', '#3d0f15', 0.7);
      el('rect', { x: -1, y: -0.75, width: 2, height: 1.5, rx: 0.4, fill: '#e9dcc0' }, g);
      break;
    default:
      el('circle', { r: 1.5, fill: '#8d8a83' }, g);
  }
}

export class MapView {
  readonly root: HTMLDivElement;
  private svg: SVGSVGElement;
  private bg: SVGRectElement;
  private gWater: SVGGElement;
  private gForest: SVGGElement;
  private gObjects: SVGGElement;
  private gTrack: SVGGElement;
  private gRoute: SVGGElement;
  private gMarks: SVGGElement;
  private gTrains: SVGGElement;
  private gOverlay: SVGGElement;
  private net: Network | null = null;
  private switchEls = new Map<string, SVGGElement>();
  private stationEls = new Map<string, { mark: SVGRectElement; label: SVGTextElement; name: string; text: string; x: number; z: number }>();
  private overlay: Overlay2D | null = null;
  onTrackClick: (pos: { seg: string; s: number }) => void = () => {};
  onStopClick: (id: string) => void = () => {};
  onSwitchClick: (id: string) => void = () => {};
  onStationClick: (id: string) => void = () => {};
  /** A interface informa quanto da janela está coberto por placas e painéis. */
  insets: () => MapInsets = () => ({ top: 8, right: 8, bottom: 8, left: 8 });
  /** Com edição ligada, os gestos vão para as ferramentas em vez de operar a ferrovia. */
  editing = false;
  edit: MapEditHooks | null = null;

  // Terreno em volta da origem, com a moldura.
  private world = { x: -206, z: -156, w: 412, h: 312 };
  // Vista: centro em metros e escala em px por metro.
  private cx = 0;
  private cz = 0;
  private scale = 1;
  private fitScale = 1;
  /** Enquanto o jogador não mexe na vista, ela se reenquadra ao redimensionar. */
  private auto = true;
  private pointers = new Map<number, { x: number; y: number; button: number }>();
  private dragDist = 0;
  private pinch = 0;
  private consumed = false;

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'map-wrap';
    this.svg = el('svg', { role: 'img', 'aria-label': 'Mapa da ferrovia', preserveAspectRatio: 'none' });
    this.bg = el('rect', { x: -200, y: -150, width: 400, height: 300, rx: 5, fill: '#dfe3bd', stroke: '#8a6a48', 'stroke-width': 3 }, this.svg);
    this.gWater = el('g', { style: 'pointer-events:none' }, this.svg);
    this.gForest = el('g', { style: 'pointer-events:none' }, this.svg);
    this.gObjects = el('g', { style: 'pointer-events:none' }, this.svg);
    this.gTrack = el('g', {}, this.svg);
    this.gRoute = el('g', {}, this.svg);
    this.gMarks = el('g', {}, this.svg);
    this.gTrains = el('g', {}, this.svg);
    this.gOverlay = el('g', { style: 'pointer-events:none' }, this.svg);
    this.root.appendChild(this.svg);

    this.svg.addEventListener('pointerdown', (ev) => this.onDown(ev));
    this.svg.addEventListener('pointermove', (ev) => this.onMove(ev));
    this.svg.addEventListener('pointerup', (ev) => this.onUp(ev));
    this.svg.addEventListener('pointercancel', (ev) => this.onUp(ev));
    this.svg.addEventListener('wheel', (ev) => this.onWheel(ev), { passive: false });
    this.svg.addEventListener('contextmenu', (ev) => ev.preventDefault());
    new ResizeObserver(() => this.resized()).observe(this.root);
  }

  // --- Vista ------------------------------------------------------------------

  private size(): { w: number; h: number } {
    return { w: this.root.clientWidth, h: this.root.clientHeight };
  }

  /** Enquadra o terreno inteiro na área livre da janela. */
  fit(): void {
    const { w, h } = this.size();
    if (w < 2 || h < 2) return;
    const i = this.insets();
    const freeW = Math.max(120, w - i.left - i.right);
    const freeH = Math.max(90, h - i.top - i.bottom);
    this.fitScale = Math.min(freeW / this.world.w, freeH / this.world.h);
    this.scale = this.fitScale;
    // Centro do terreno no centro da área livre, não da janela.
    const offX = (i.left - i.right) / 2;
    const offY = (i.top - i.bottom) / 2;
    this.cx = -offX / this.scale;
    this.cz = -offY / this.scale;
    this.auto = true;
    this.apply();
  }

  private resized(): void {
    if (this.auto) this.fit();
    else this.apply();
  }

  private apply(): void {
    const { w, h } = this.size();
    if (w < 2 || h < 2) return;
    const vw = w / this.scale;
    const vh = h / this.scale;
    // Mantém ao menos um pedaço do terreno à vista.
    const wd = this.world;
    this.cx = Math.max(wd.x - vw * 0.35, Math.min(wd.x + wd.w + vw * 0.35, this.cx));
    this.cz = Math.max(wd.z - vh * 0.35, Math.min(wd.z + wd.h + vh * 0.35, this.cz));
    this.svg.setAttribute('viewBox', `${(this.cx - vw / 2).toFixed(2)} ${(this.cz - vh / 2).toFixed(2)} ${vw.toFixed(2)} ${vh.toFixed(2)}`);
    this.drawOverlay();
  }

  /** Aproxima ou afasta mantendo fixo o ponto sob (px, py), em px da janela. */
  zoomBy(factor: number, px?: number, py?: number): void {
    const { w, h } = this.size();
    const ax = (px ?? w / 2) - w / 2;
    const ay = (py ?? h / 2) - h / 2;
    const before = this.scale;
    const next = Math.max(this.fitScale * 0.6, Math.min(this.fitScale * MAX_ZOOM, before * factor));
    if (next === before) return;
    const wx = this.cx + ax / before;
    const wz = this.cz + ay / before;
    this.scale = next;
    this.cx = wx - ax / next;
    this.cz = wz - ay / next;
    this.auto = false;
    this.apply();
  }

  /** Zoom relativo ao enquadramento completo (1 = terreno inteiro). */
  get zoom(): number {
    return this.scale / this.fitScale;
  }

  private local(ev: { clientX: number; clientY: number }): { x: number; y: number } {
    const r = this.root.getBoundingClientRect();
    return { x: ev.clientX - r.left, y: ev.clientY - r.top };
  }

  private toWorld(ev: { clientX: number; clientY: number }): Vec3 {
    const { w, h } = this.size();
    const p = this.local(ev);
    return { x: this.cx + (p.x - w / 2) / this.scale, y: 0, z: this.cz + (p.y - h / 2) / this.scale };
  }

  /** Tolerância de clique constante na tela: aproximar o mapa dá mais precisão. */
  private get tol(): number {
    return Math.max(1.2, 11 / this.scale);
  }

  // --- Gestos -----------------------------------------------------------------

  private onDown(ev: PointerEvent): void {
    try {
      this.svg.setPointerCapture(ev.pointerId);
    } catch {
      // Ponteiro sem captura (alguns leitores de tela e testes): o gesto segue sem ela.
    }
    this.pointers.set(ev.pointerId, { x: ev.clientX, y: ev.clientY, button: ev.button });
    if (this.pointers.size === 1) {
      this.dragDist = 0;
      this.consumed = this.editing && ev.button === 0 && !!this.edit?.down(this.toWorld(ev), this.tol, ev);
    } else {
      // Segundo dedo: o gesto vira navegação (a ferramenta cancela o que começou).
      if (this.consumed) this.edit?.up(this.toWorld(ev), this.tol, ev, false);
      this.consumed = false;
      const [a, b] = [...this.pointers.values()];
      this.pinch = Math.hypot(a.x - b.x, a.y - b.y);
      this.dragDist = DRAG_THRESHOLD + 1;
    }
  }

  private onMove(ev: PointerEvent): void {
    const p = this.pointers.get(ev.pointerId);
    if (!p) {
      if (this.editing) this.edit?.move(this.toWorld(ev), this.tol, ev, false);
      return;
    }
    const dx = ev.clientX - p.x;
    const dy = ev.clientY - p.y;
    p.x = ev.clientX;
    p.y = ev.clientY;
    this.dragDist += Math.hypot(dx, dy);
    if (this.pointers.size === 2) {
      const [a, b] = [...this.pointers.values()];
      const d = Math.hypot(a.x - b.x, a.y - b.y);
      const mid = this.local({ clientX: (a.x + b.x) / 2, clientY: (a.y + b.y) / 2 });
      if (this.pinch > 0 && d > 0) this.zoomBy(d / this.pinch, mid.x, mid.y);
      this.pinch = d;
      this.cx -= dx / 2 / this.scale;
      this.cz -= dy / 2 / this.scale;
      this.apply();
      return;
    }
    const dragging = this.dragDist > DRAG_THRESHOLD;
    if (this.consumed) {
      this.edit?.move(this.toWorld(ev), this.tol, ev, dragging);
      return;
    }
    if (!dragging) return;
    this.cx -= dx / this.scale;
    this.cz -= dy / this.scale;
    this.auto = false;
    this.svg.style.cursor = 'grabbing';
    this.apply();
  }

  private onUp(ev: PointerEvent): void {
    const p = this.pointers.get(ev.pointerId);
    if (!p) return;
    this.pointers.delete(ev.pointerId);
    this.svg.style.cursor = '';
    this.pinch = 0;
    const wasClick = ev.type === 'pointerup' && this.pointers.size === 0 && this.dragDist <= DRAG_THRESHOLD;
    if (this.consumed) {
      this.consumed = false;
      this.edit?.up(this.toWorld(ev), this.tol, ev, wasClick);
      return;
    }
    if (!wasClick || p.button !== 0) return;
    if (this.editing) this.edit?.click(this.toWorld(ev), this.tol, ev);
    else this.clicked(ev);
  }

  private onWheel(ev: WheelEvent): void {
    ev.preventDefault();
    if (this.editing && this.edit?.wheel(ev)) return;
    const p = this.local(ev);
    this.zoomBy(Math.exp(-Math.max(-240, Math.min(240, ev.deltaY)) * 0.0016), p.x, p.y);
  }

  /** Clique de operação: parada, agulha ou via. */
  private clicked(ev: PointerEvent): void {
    // A captura de ponteiro redireciona o alvo: procura o elemento sob o cursor.
    const target = document.elementFromPoint(ev.clientX, ev.clientY);
    const stop = target?.closest('[data-stop]');
    if (stop) {
      this.onStopClick(stop.getAttribute('data-stop')!);
      return;
    }
    const sw = target?.closest('[data-switch]');
    if (sw) {
      this.onSwitchClick(sw.getAttribute('data-switch')!);
      return;
    }
    // Estações vizinhas (plataforma direta e de passagem) têm áreas de toque sobrepostas:
    // vale a de marcador mais próximo do ponto tocado, não a que foi desenhada por cima.
    const world = this.toWorld(ev);
    let nearest: string | null = null;
    let nearestD = Math.max(9, this.tol);
    for (const [id, st] of this.stationEls) {
      const d = Math.hypot(st.x - world.x, st.z - world.z);
      if (d < nearestD) {
        nearestD = d;
        nearest = id;
      }
    }
    if (nearest) {
      this.onStationClick(nearest);
      return;
    }
    if (!this.net) return;
    const hit = nearestOnNetwork(this.net, this.toWorld(ev), Math.max(2.5, this.tol));
    if (hit) this.onTrackClick({ seg: hit.seg, s: hit.s });
  }

  // --- Conteúdo ---------------------------------------------------------------

  /** Água: junta células em faixas horizontais para manter o SVG leve. */
  setWater(terrain: Terrain): void {
    const step = 4;
    const hw = terrain.halfW;
    const hd = terrain.halfD;
    let d = '';
    for (let z = -hd; z < hd; z += step) {
      let start: number | null = null;
      for (let x = -hw; x <= hw; x += step) {
        const wet = x < hw && terrain.heightAt(x + step / 2, z + step / 2) < WATER_LEVEL;
        if (wet && start === null) start = x;
        if (!wet && start !== null) {
          d += `M${start} ${z}h${x - start}v${step}h${start - x}z`;
          start = null;
        }
      }
    }
    this.gWater.replaceChildren();
    el('path', { d, fill: '#7fb0b4' }, this.gWater);
  }

  setObjects(objects: SceneObject[]): void {
    this.gObjects.replaceChildren();
    for (const o of objects) drawObject(o, this.gObjects);
  }

  /** Mata automática: pontos discretos, só para situar. */
  setForest(items: ForestItem[]): void {
    this.gForest.replaceChildren();
    let trees = '';
    let bushes = '';
    for (const it of items) {
      if (it.type === 'arvore') trees += dot(it.x, it.z, 3.6 * it.scale);
      else if (it.type === 'araucaria') trees += dot(it.x, it.z, 2.6 * it.scale);
      else if (it.type === 'arbusto') bushes += dot(it.x, it.z, 1 * it.scale);
    }
    el('path', { d: trees, fill: '#6f9f5c', opacity: 0.42 }, this.gForest);
    el('path', { d: bushes, fill: '#4f8a45', opacity: 0.5 }, this.gForest);
  }

  /** Redesenha a parte fixa: terreno, água, vias, estações, paradas e agulhas. */
  setStatic(net: Network, stops: (StopData & { point: Vec3 })[], terrain: Terrain, objects: SceneObject[]): void {
    this.net = net;
    const hw = terrain.halfW;
    const hd = terrain.halfD;
    const resized = this.world.w !== hw * 2 + FRAME * 2 || this.world.h !== hd * 2 + FRAME * 2;
    this.world = { x: -hw - FRAME, z: -hd - FRAME, w: hw * 2 + FRAME * 2, h: hd * 2 + FRAME * 2 };
    this.bg.setAttribute('x', String(-hw));
    this.bg.setAttribute('y', String(-hd));
    this.bg.setAttribute('width', String(hw * 2));
    this.bg.setAttribute('height', String(hd * 2));
    this.gTrack.replaceChildren();
    this.gMarks.replaceChildren();
    this.switchEls.clear();
    this.stationEls.clear();
    this.setWater(terrain);
    this.setObjects(objects);

    for (const seg of net.segments.values()) {
      const pts = seg.path.resample(3);
      el('path', { d: pathOf(pts), fill: 'none', stroke: '#fbf5e3', 'stroke-width': 6, 'stroke-linecap': 'round' }, this.gTrack);
    }
    for (const seg of net.segments.values()) {
      const pts = seg.path.resample(3);
      el(
        'path',
        {
          d: pathOf(pts),
          fill: 'none',
          stroke: '#3a4442',
          'stroke-width': seg.kind === 'main' ? 2.6 : 2.2,
          'stroke-linecap': 'round',
          'stroke-dasharray': seg.kind === 'ramal' ? '6 2.5' : '',
        },
        this.gTrack,
      );
    }
    // Batentes: barra atravessada na ponta do ramal.
    for (const node of net.nodes.values()) {
      if (node.type !== 'end') continue;
      const nx = node.dir.z;
      const nz = -node.dir.x;
      el(
        'line',
        { x1: node.pos.x - nx * 5, y1: node.pos.z - nz * 5, x2: node.pos.x + nx * 5, y2: node.pos.z + nz * 5, stroke: '#7a1f2b', 'stroke-width': 3.4, 'stroke-linecap': 'round' },
        this.gMarks,
      );
    }
    // Agulhas: triângulo que aponta para a saída escolhida; clique alterna.
    for (const node of net.switches) {
      const g = el('g', { transform: `translate(${node.pos.x.toFixed(1)} ${node.pos.z.toFixed(1)})`, 'data-switch': node.id, style: 'cursor:pointer' }, this.gMarks);
      el('path', { d: 'M0 -5.5L4.8 4.2L-4.8 4.2Z', fill: '#f4ead0', stroke: '#174e4c', 'stroke-width': 1.6 }, g);
      // Área de toque maior que o desenho.
      el('circle', { r: 8, fill: 'transparent' }, g);
      const title = el('title', {}, g);
      title.textContent = `${node.name} — clique para mudar`;
      this.switchEls.set(node.id, g);
    }
    for (const stop of stops) {
      const g = el('g', { transform: `translate(${stop.point.x.toFixed(1)} ${stop.point.z.toFixed(1)})` }, this.gMarks);
      let mark: SVGRectElement | null = null;
      if (stop.kind === 'estacao') {
        g.setAttribute('data-station', stop.id);
        g.setAttribute('style', 'cursor:pointer');
        mark = el('rect', { x: -4.6, y: -4.6, width: 9.2, height: 9.2, rx: 1.4, fill: '#174e4c', stroke: '#f4ead0', 'stroke-width': 1.5 }, g);
        // Área de toque maior que o desenho.
        el('circle', { r: 9, fill: 'transparent' }, g);
      } else {
        g.setAttribute('data-stop', stop.id);
        g.setAttribute('style', 'cursor:pointer');
        el('path', { d: 'M0 -6L6 0L0 6L-6 0Z', fill: '#7a1f2b', stroke: '#f4ead0', 'stroke-width': 1.5 }, g);
        const title = el('title', {}, g);
        title.textContent = `${stop.name} — clique para remover`;
      }
      const label = el(
        'text',
        {
          x: 0,
          y: stop.point.z > 0 ? 15.5 : -8.5,
          'text-anchor': 'middle',
          'font-size': 8.6,
          'font-weight': 600,
          fill: '#23302f',
          stroke: '#e9dfc4',
          'stroke-width': 2.6,
          'paint-order': 'stroke',
          style: 'pointer-events:none',
        },
        g,
      );
      label.textContent = stop.name;
      if (mark) this.stationEls.set(stop.id, { mark, label, name: stop.name, text: stop.name, x: stop.point.x, z: stop.point.z });
    }
    if (resized) this.fit();
  }

  /** Prévia das ferramentas de edição (alças, linhas, pincel, seleção). */
  setOverlay(overlay: Overlay2D | null): void {
    this.overlay = overlay;
    this.drawOverlay();
  }

  private drawOverlay(): void {
    const g = this.gOverlay;
    g.replaceChildren();
    const o = this.overlay;
    if (!o) return;
    const px = 1 / this.scale;
    // No papel claro do mapa, a prévia "válida" vai em verde-petróleo.
    const css = (c: number): string => (c === 0xd8392b ? '#c7281b' : c === 0xe0a030 ? '#c8870f' : '#174e4c');
    for (const line of o.lines) {
      el('path', { d: pathOf(line.pts), fill: 'none', stroke: '#fbf5e3', 'stroke-width': 5.5 * px, 'stroke-linecap': 'round', opacity: 0.9 }, g);
      el('path', { d: pathOf(line.pts), fill: 'none', stroke: css(line.color), 'stroke-width': 2.6 * px, 'stroke-linecap': 'round', 'stroke-dasharray': `${9 * px} ${5 * px}` }, g);
    }
    if (o.ring) {
      el('circle', { cx: o.ring.x, cy: o.ring.z, r: o.ring.r, fill: css(o.ring.color), 'fill-opacity': 0.12, stroke: css(o.ring.color), 'stroke-width': 2 * px }, g);
    }
    if (o.sel) {
      el('circle', { cx: o.sel.x, cy: o.sel.z, r: o.sel.r, fill: 'none', stroke: '#c8870f', 'stroke-width': 2.6 * px, 'stroke-dasharray': `${7 * px} ${4 * px}` }, g);
    }
    for (const p of o.points) {
      el('rect', { x: p.x - 5 * px, y: p.z - 5 * px, width: 10 * px, height: 10 * px, fill: '#174e4c', stroke: '#fbf5e3', 'stroke-width': 1.5 * px }, g);
    }
    for (const h of o.handles) {
      el(
        'circle',
        { cx: h.x, cy: h.z, r: (h.selected ? 8 : 6.5) * px, fill: h.selected ? '#e0a030' : h.spur ? '#7a1f2b' : '#174e4c', stroke: '#fbf5e3', 'stroke-width': 1.8 * px },
        g,
      );
    }
  }

  update(dyn: MapDynamic): void {
    const net = this.net;
    if (!net) return;
    this.gRoute.replaceChildren();
    for (const span of dyn.route) {
      const seg = net.segments.get(span.seg);
      if (!seg || span.to - span.from < 0.5) continue;
      const pts = seg.path.slice(span.from, span.to).resample(3);
      el('path', { d: pathOf(pts), fill: 'none', stroke: '#e0a030', 'stroke-width': 4.4, 'stroke-linecap': 'round', opacity: 0.9, style: 'pointer-events:none' }, this.gRoute);
    }
    if (dyn.end) el('circle', { cx: dyn.end.x, cy: dyn.end.z, r: 6.5, fill: 'none', stroke: '#b3261e', 'stroke-width': 1.8, 'stroke-dasharray': '3 2' }, this.gRoute);

    for (const sw of dyn.switches) {
      const g = this.switchEls.get(sw.id);
      const node = net.nodes.get(sw.id);
      if (!g || !node || node.type !== 'switch') continue;
      const base = (Math.atan2(node.dir.x, -node.dir.z) * 180) / Math.PI;
      const turn = sw.state === 1 ? -24 * node.side : 0;
      g.setAttribute('transform', `translate(${node.pos.x.toFixed(1)} ${node.pos.z.toFixed(1)}) rotate(${(base + turn).toFixed(1)})`);
      const tri = g.firstElementChild!;
      tri.setAttribute('fill', sw.locked ? '#b3261e' : sw.state === 1 ? '#e0a030' : '#f4ead0');
    }

    // Estações: quantos esperam e a ordem numa rota em criação.
    for (const st of dyn.stations) {
      const view = this.stationEls.get(st.id);
      if (!view) continue;
      const text = `${st.order ? `${st.order}. ` : ''}${view.name}${st.waiting ? ` · ${st.waiting}` : ''}`;
      if (text !== view.text) {
        view.text = text;
        view.label.textContent = text;
      }
      view.mark.setAttribute('fill', st.order ? '#e0a030' : '#174e4c');
      view.mark.setAttribute('stroke', st.order ? '#23302f' : '#f4ead0');
    }

    this.gTrains.replaceChildren();
    for (const t of dyn.trains) {
      el(
        'line',
        { x1: t.tail.x, y1: t.tail.z, x2: t.head.x, y2: t.head.z, stroke: t.active ? '#7a1f2b' : '#55615f', 'stroke-width': 6.5, 'stroke-linecap': 'round', style: 'pointer-events:none' },
        this.gTrains,
      );
      const ang = (Math.atan2(t.dir.x, -t.dir.z) * 180) / Math.PI;
      const g = el('g', { transform: `translate(${t.head.x.toFixed(1)} ${t.head.z.toFixed(1)})`, style: 'pointer-events:none' }, this.gTrains);
      el('path', { d: 'M0 -9L6.5 5L0 2L-6.5 5Z', transform: `rotate(${ang.toFixed(1)})`, fill: t.active ? '#7a1f2b' : '#55615f', stroke: '#f4ead0', 'stroke-width': 1.5 }, g);
      el('circle', { cx: 0, cy: -17, r: 6.6, fill: '#f4ead0', stroke: t.active ? '#7a1f2b' : '#55615f', 'stroke-width': 1.6 }, g);
      const n = el('text', { x: 0, y: -14, 'text-anchor': 'middle', 'font-size': 8.8, 'font-weight': 700, fill: '#23302f' }, g);
      n.textContent = String(t.index);
    }
  }
}
