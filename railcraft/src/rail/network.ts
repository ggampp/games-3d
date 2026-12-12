// Rede percorrível: nós conectados por trechos que valem nos dois sentidos.
// Um circuito é dividido em trechos nas agulhas sem alterar a sua forma.

import { Vec3, add, leftOf, mod, scale, smootherstep } from '../core/math';
import { Polyline, sampleClosed, sampleHermite } from './curve';
import { RAIL_LIMITS, RailLayout, TrackAnchor, Turnout } from './layout';

export type End = 'a' | 'b';
export interface SegEnd {
  seg: string;
  end: End;
}
/** Trecho com sentido: dir +1 percorre de a para b. */
export interface DirSeg {
  seg: string;
  dir: 1 | -1;
}

export interface Segment {
  id: string;
  kind: 'main' | 'passagem' | 'ramal';
  /** Circuito (trechos principais) ou desvio a que o trecho pertence. */
  trackId: string;
  lineId: string;
  path: Polyline;
  length: number;
  a: string;
  b: string;
  /** Faixa correspondente ao longo do circuito (para mapa, âncoras e voltas). */
  lineS0: number;
  lineS1: number;
}

export interface JointNode {
  id: string;
  type: 'joint';
  pos: Vec3;
  ends: [SegEnd, SegEnd];
}
export interface SwitchNode {
  id: string;
  type: 'switch';
  name: string;
  turnoutId: string;
  lineId: string;
  pos: Vec3;
  /** Sentido do tronco para as saídas, em planta. */
  dir: Vec3;
  side: 1 | -1;
  trunk: SegEnd;
  /** 0 = direta (linha principal), 1 = desviada. */
  exits: [SegEnd, SegEnd];
  state: 0 | 1;
}
export interface EndNode {
  id: string;
  type: 'end';
  pos: Vec3;
  dir: Vec3;
  end: SegEnd;
  turnoutId: string;
}
export type NetNode = JointNode | SwitchNode | EndNode;

export interface LineInfo {
  id: string;
  name: string;
  loop: Polyline;
  length: number;
  mainSegs: string[];
  /** Nó por onde toda composição do circuito passa; referência de voltas. */
  lapNode: string;
}

export interface Network {
  segments: Map<string, Segment>;
  nodes: Map<string, NetNode>;
  lines: Map<string, LineInfo>;
  turnoutSeg: Map<string, string>;
  switches: SwitchNode[];
}

const sameEnd = (a: SegEnd, b: SegEnd): boolean => a.seg === b.seg && a.end === b.end;

/** Eixo da via de passagem: a linha principal deslocada lateralmente com entrada e saída suaves. */
export function passingPath(loop: Polyline, sA: number, t: Turnout): Polyline {
  const L = loop.length;
  const len = t.length;
  const tr = Math.min(42, len * 0.32);
  const n = Math.max(8, Math.ceil(len / 1.5));
  const pts: Vec3[] = [];
  for (let i = 0; i <= n; i += 1) {
    const u = (len * i) / n;
    const s = mod(sA + u, L);
    const p = loop.pointAt(s);
    const profile = Math.min(smootherstep(u / tr), smootherstep((len - u) / tr));
    const left = leftOf(loop.tangentAt(s));
    pts.push(add(p, scale(left, t.side * RAIL_LIMITS.passingGap * profile)));
  }
  return new Polyline(pts);
}

/** Pontos livres padrão de um ramal novo: sai tangente e abre para o lado escolhido. */
export function defaultSpurPoints(loop: Polyline, s: number, side: 1 | -1, length: number): Vec3[] {
  const p = loop.pointAt(s);
  const t = loop.tangentAt(s);
  const dir = { x: t.x, y: 0, z: t.z };
  const left = leftOf(t);
  const at = (f: number, l: number): Vec3 => {
    const q = add(add(p, scale(dir, length * f)), scale(left, side * length * l));
    return { x: q.x, y: p.y, z: q.z };
  };
  return [at(0.36, 0.045), at(0.68, 0.14), at(0.96, 0.25)];
}

export function spurPath(loop: Polyline, s: number, t: Turnout): Polyline {
  const start = loop.pointAt(s);
  const dir = loop.tangentAt(s);
  const pts = t.points && t.points.length > 0 ? t.points : defaultSpurPoints(loop, s, t.side, t.length);
  return sampleHermite(start, dir, pts);
}

/** Monta a rede a partir do traçado. Estados de agulha anteriores são preservados pelo id. */
export function buildNetwork(layout: RailLayout, prevStates?: Map<string, 0 | 1>): Network {
  const net: Network = {
    segments: new Map(),
    nodes: new Map(),
    lines: new Map(),
    turnoutSeg: new Map(),
    switches: [],
  };

  for (const line of layout.lines) {
    if (line.points.length < 3) continue;
    const loop = sampleClosed(line.points);
    const L = loop.length;
    const turnouts = layout.turnouts.filter((t) => t.lineId === line.id);

    interface Cut {
      s: number;
      turnout: Turnout | null;
      role: 'in' | 'out' | 'seam';
    }
    const cuts: Cut[] = [];
    for (const t of turnouts) {
      const sA = mod(t.at, 1) * L;
      cuts.push({ s: sA, turnout: t, role: 'in' });
      if (t.kind === 'passagem') cuts.push({ s: mod(sA + t.length, L), turnout: t, role: 'out' });
    }
    if (cuts.length === 0) cuts.push({ s: 0, turnout: null, role: 'seam' });
    cuts.sort((x, y) => x.s - y.s);

    const n = cuts.length;
    const mainIds: string[] = [];
    const nodeIdOf = (c: Cut): string => (c.turnout ? `${c.turnout.id}:${c.role}` : `${line.id}:seam`);

    for (let i = 0; i < n; i += 1) {
      const c0 = cuts[i];
      const c1 = cuts[(i + 1) % n];
      const s1 = i === n - 1 ? c1.s + L : c1.s;
      const path = loop.sliceWrapped(c0.s, s1);
      const id = `${line.id}:m${i}`;
      net.segments.set(id, {
        id,
        kind: 'main',
        trackId: line.id,
        lineId: line.id,
        path,
        length: path.length,
        a: nodeIdOf(c0),
        b: nodeIdOf(c1),
        lineS0: c0.s,
        lineS1: s1,
      });
      mainIds.push(id);
    }

    for (let i = 0; i < n; i += 1) {
      const c = cuts[i];
      const prev: SegEnd = { seg: mainIds[(i - 1 + n) % n], end: 'b' };
      const next: SegEnd = { seg: mainIds[i], end: 'a' };
      const pos = loop.pointAt(c.s);
      const tan = loop.tangentAt(c.s);
      const id = nodeIdOf(c);
      if (!c.turnout) {
        net.nodes.set(id, { id, type: 'joint', pos, ends: [prev, next] });
        continue;
      }
      const t = c.turnout;
      const tSegId = `${t.id}:t`;
      if (c.role === 'in') {
        const sA = c.s;
        const path = t.kind === 'passagem' ? passingPath(loop, sA, t) : spurPath(loop, sA, t);
        const endNode = t.kind === 'passagem' ? `${t.id}:out` : `${t.id}:end`;
        net.segments.set(tSegId, {
          id: tSegId,
          kind: t.kind,
          trackId: t.id,
          lineId: line.id,
          path,
          length: path.length,
          a: id,
          b: endNode,
          lineS0: sA,
          lineS1: sA + (t.kind === 'passagem' ? t.length : 0),
        });
        net.turnoutSeg.set(t.id, tSegId);
        const sw: SwitchNode = {
          id,
          type: 'switch',
          name: t.kind === 'passagem' ? `${t.name} · entrada` : t.name,
          turnoutId: t.id,
          lineId: line.id,
          pos,
          dir: { x: tan.x, y: 0, z: tan.z },
          side: t.side,
          trunk: prev,
          exits: [next, { seg: tSegId, end: 'a' }],
          state: prevStates?.get(id) ?? 0,
        };
        net.nodes.set(id, sw);
        net.switches.push(sw);
        if (t.kind === 'ramal') {
          const last = path.length;
          net.nodes.set(endNode, {
            id: endNode,
            type: 'end',
            pos: path.pointAt(last),
            dir: path.tangentAt(last),
            end: { seg: tSegId, end: 'b' },
            turnoutId: t.id,
          });
        }
      } else {
        const sw: SwitchNode = {
          id,
          type: 'switch',
          name: `${t.name} · saída`,
          turnoutId: t.id,
          lineId: line.id,
          pos,
          dir: { x: -tan.x, y: 0, z: -tan.z },
          side: (t.side * -1) as 1 | -1,
          trunk: next,
          exits: [prev, { seg: tSegId, end: 'b' }],
          state: prevStates?.get(id) ?? 0,
        };
        net.nodes.set(id, sw);
        net.switches.push(sw);
      }
    }

    net.lines.set(line.id, {
      id: line.id,
      name: line.name,
      loop,
      length: L,
      mainSegs: mainIds,
      lapNode: nodeIdOf(cuts[0]),
    });
  }
  return net;
}

export interface Hop {
  next: DirSeg | null;
  node: NetNode;
  /** Em agulha: true quando chega pelo tronco e escolhe a saída. */
  facing: boolean;
  exitIndex: 0 | 1 | -1;
}

/** Trecho seguinte ao sair de `d` pelo fim do seu sentido. */
export function hop(net: Network, d: DirSeg): Hop {
  const seg = net.segments.get(d.seg)!;
  const node = net.nodes.get(d.dir > 0 ? seg.b : seg.a)!;
  const arriving: SegEnd = { seg: d.seg, end: d.dir > 0 ? 'b' : 'a' };
  const toDir = (e: SegEnd): DirSeg => ({ seg: e.seg, dir: e.end === 'a' ? 1 : -1 });
  if (node.type === 'joint') {
    const other = sameEnd(node.ends[0], arriving) ? node.ends[1] : node.ends[0];
    return { next: toDir(other), node, facing: false, exitIndex: -1 };
  }
  if (node.type === 'switch') {
    if (sameEnd(node.trunk, arriving)) {
      return { next: toDir(node.exits[node.state]), node, facing: true, exitIndex: node.state };
    }
    const exitIndex = sameEnd(node.exits[0], arriving) ? 0 : 1;
    return { next: toDir(node.trunk), node, facing: false, exitIndex };
  }
  return { next: null, node, facing: false, exitIndex: -1 };
}

export interface NetPos {
  seg: string;
  s: number;
}

export function resolveAnchor(net: Network, anchor: TrackAnchor): NetPos | null {
  const line = net.lines.get(anchor.track);
  if (line) {
    const s = mod(anchor.at, 1) * line.length;
    for (const id of line.mainSegs) {
      const seg = net.segments.get(id)!;
      const local = s >= seg.lineS0 ? s - seg.lineS0 : s + line.length - seg.lineS0;
      if (local >= 0 && local <= seg.length + 1e-6) return { seg: id, s: Math.min(local, seg.length) };
    }
    const first = line.mainSegs[0];
    return first ? { seg: first, s: 0 } : null;
  }
  const segId = net.turnoutSeg.get(anchor.track);
  if (!segId) return null;
  const seg = net.segments.get(segId)!;
  return { seg: segId, s: Math.min(Math.max(anchor.at, 0), 1) * seg.length };
}

export function anchorFor(net: Network, pos: NetPos): TrackAnchor {
  const seg = net.segments.get(pos.seg)!;
  if (seg.kind === 'main') {
    const line = net.lines.get(seg.lineId)!;
    return { track: seg.lineId, at: mod(seg.lineS0 + pos.s, line.length) / line.length };
  }
  return { track: seg.trackId, at: seg.length > 0 ? pos.s / seg.length : 0 };
}

export function pointOf(net: Network, pos: NetPos): Vec3 {
  return net.segments.get(pos.seg)!.path.pointAt(pos.s);
}

export function nearestOnNetwork(
  net: Network,
  p: Vec3,
  maxDist = Infinity,
): { seg: string; s: number; d: number; point: Vec3 } | null {
  let best: { seg: string; s: number; d: number; point: Vec3 } | null = null;
  for (const seg of net.segments.values()) {
    const r = seg.path.nearest(p);
    if (r.d <= maxDist && (!best || r.d < best.d)) best = { seg: seg.id, s: r.s, d: r.d, point: r.point };
  }
  return best;
}

/** Posição ao longo do circuito (0..L) usada pelo mapa e pela telemetria. */
export function lineDistance(net: Network, pos: NetPos): number {
  const seg = net.segments.get(pos.seg)!;
  const line = net.lines.get(seg.lineId)!;
  if (seg.kind === 'main') return mod(seg.lineS0 + pos.s, line.length);
  if (seg.kind === 'passagem') return mod(seg.lineS0 + (pos.s / seg.length) * (seg.lineS1 - seg.lineS0), line.length);
  return mod(seg.lineS0, line.length);
}
