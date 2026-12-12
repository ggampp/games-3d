// Mapa: projeção superior da mesma rede do mundo 3D. Estações, paradas pessoais e
// desvios se distinguem por forma e texto, não só por cor.

import type { Vec3 } from '../core/math';
import type { StopData } from '../project/project';
import { Network, nearestOnNetwork } from '../rail/network';
import type { RouteSpan } from '../sim/sim';
import { Terrain, WATER_LEVEL } from '../world/terrain';

const NS = 'http://www.w3.org/2000/svg';

function el<K extends keyof SVGElementTagNameMap>(tag: K, attrs: Record<string, string | number>, parent?: Element): SVGElementTagNameMap[K] {
  const node = document.createElementNS(NS, tag);
  for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, String(v));
  parent?.appendChild(node);
  return node;
}

const pathOf = (pts: Vec3[]): string => pts.map((p, i) => `${i ? 'L' : 'M'}${p.x.toFixed(1)} ${p.z.toFixed(1)}`).join('');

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
}

export class MapView {
  readonly root: HTMLDivElement;
  private svg: SVGSVGElement;
  private gWater: SVGGElement;
  private gTrack: SVGGElement;
  private gRoute: SVGGElement;
  private gMarks: SVGGElement;
  private gTrains: SVGGElement;
  private net: Network | null = null;
  private switchEls = new Map<string, SVGGElement>();
  onTrackClick: (pos: { seg: string; s: number }) => void = () => {};
  onStopClick: (id: string) => void = () => {};

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'map-wrap';
    this.svg = el('svg', { viewBox: '-206 -156 412 312', role: 'img', 'aria-label': 'Mapa da ferrovia' });
    el('rect', { x: -200, y: -150, width: 400, height: 300, rx: 5, fill: '#dfe3bd', stroke: '#8a6a48', 'stroke-width': 3 }, this.svg);
    this.gWater = el('g', {}, this.svg);
    this.gTrack = el('g', {}, this.svg);
    this.gRoute = el('g', {}, this.svg);
    this.gMarks = el('g', {}, this.svg);
    this.gTrains = el('g', {}, this.svg);
    this.root.appendChild(this.svg);
    this.svg.addEventListener('click', (ev) => this.onClick(ev));
  }

  private toWorld(ev: MouseEvent): Vec3 {
    const pt = this.svg.createSVGPoint();
    pt.x = ev.clientX;
    pt.y = ev.clientY;
    const p = pt.matrixTransform(this.svg.getScreenCTM()!.inverse());
    return { x: p.x, y: 0, z: p.y };
  }

  private onClick(ev: MouseEvent): void {
    const target = ev.target as Element;
    const stop = target.closest('[data-stop]');
    if (stop) {
      this.onStopClick(stop.getAttribute('data-stop')!);
      return;
    }
    if (!this.net) return;
    const hit = nearestOnNetwork(this.net, this.toWorld(ev), 7);
    if (hit) this.onTrackClick({ seg: hit.seg, s: hit.s });
  }

  /** Redesenha a parte fixa: água, vias, estações, paradas e agulhas. */
  setStatic(net: Network, stops: (StopData & { point: Vec3 })[], terrain: Terrain): void {
    this.net = net;
    this.gWater.replaceChildren();
    this.gTrack.replaceChildren();
    this.gMarks.replaceChildren();
    this.switchEls.clear();

    // Água: junta células em faixas horizontais para manter o SVG leve.
    const step = 4;
    let d = '';
    for (let z = -150; z < 150; z += step) {
      let start: number | null = null;
      for (let x = -200; x <= 200; x += step) {
        const wet = x < 200 && terrain.heightAt(x + step / 2, z + step / 2) < WATER_LEVEL;
        if (wet && start === null) start = x;
        if (!wet && start !== null) {
          d += `M${start} ${z}h${x - start}v${step}h${start - x}z`;
          start = null;
        }
      }
    }
    el('path', { d, fill: '#7fb0b4' }, this.gWater);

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
          'stroke-dasharray': seg.kind === 'main' ? '' : seg.kind === 'ramal' ? '6 2.5' : '',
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
    // Agulhas: triângulo que aponta para a saída escolhida.
    for (const node of net.switches) {
      const g = el('g', { transform: `translate(${node.pos.x.toFixed(1)} ${node.pos.z.toFixed(1)})` }, this.gMarks);
      el('path', { d: 'M0 -5.5L4.8 4.2L-4.8 4.2Z', fill: '#f4ead0', stroke: '#174e4c', 'stroke-width': 1.6 }, g);
      const title = el('title', {}, g);
      title.textContent = node.name;
      this.switchEls.set(node.id, g);
    }
    for (const stop of stops) {
      const g = el('g', { transform: `translate(${stop.point.x.toFixed(1)} ${stop.point.z.toFixed(1)})` }, this.gMarks);
      if (stop.kind === 'estacao') {
        el('rect', { x: -4.6, y: -4.6, width: 9.2, height: 9.2, rx: 1.4, fill: '#174e4c', stroke: '#f4ead0', 'stroke-width': 1.5 }, g);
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
      el('path', { d: pathOf(pts), fill: 'none', stroke: '#e0a030', 'stroke-width': 4.4, 'stroke-linecap': 'round', opacity: 0.9 }, this.gRoute);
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

    this.gTrains.replaceChildren();
    for (const t of dyn.trains) {
      el(
        'line',
        { x1: t.tail.x, y1: t.tail.z, x2: t.head.x, y2: t.head.z, stroke: t.active ? '#7a1f2b' : '#55615f', 'stroke-width': 6.5, 'stroke-linecap': 'round' },
        this.gTrains,
      );
      const ang = (Math.atan2(t.dir.x, -t.dir.z) * 180) / Math.PI;
      const g = el('g', { transform: `translate(${t.head.x.toFixed(1)} ${t.head.z.toFixed(1)})` }, this.gTrains);
      el('path', { d: 'M0 -9L6.5 5L0 2L-6.5 5Z', transform: `rotate(${ang.toFixed(1)})`, fill: t.active ? '#7a1f2b' : '#55615f', stroke: '#f4ead0', 'stroke-width': 1.5 }, g);
      el('circle', { cx: 0, cy: -17, r: 6.6, fill: '#f4ead0', stroke: t.active ? '#7a1f2b' : '#55615f', 'stroke-width': 1.6 }, g);
      const n = el('text', { x: 0, y: -14, 'text-anchor': 'middle', 'font-size': 8.8, 'font-weight': 700, fill: '#23302f' }, g);
      n.textContent = String(t.index);
    }
  }
}
