// Operações reversíveis da oficina, sem dependência de renderização.
// Editar uma linha ocupada reprojeta trens e estações; nenhuma composição some em silêncio.

import { BlockTable } from '../sim/blocks';
import { cloneProject, Project, StopData, TrainDef } from '../project/project';
import { rebuildNetwork, resetMotion } from '../project/runtime';
import { maxGrade, minRadius, sampleClosed } from '../rail/curve';
import { Vec3, clamp, leftOf, mod, newId } from '../core/math';
import { BENCH_LIMITS, Bench, RAIL_LIMITS, RailLayout, TrackAnchor } from '../rail/layout';
import { Network, anchorFor, buildNetwork, nearestOnNetwork, passingPath, pointOf, resolveAnchor, spurPath } from '../rail/network';
import { RailIssue, validateLayout } from '../rail/validate';
import type { Sim } from '../sim/sim';
import { headNetPos, placeTrain } from '../sim/train';
import type { SceneObject } from '../world/objects';
import { OBJECT_BY_ID } from '../world/objects';
import { MAX_BRIDGE_SPAN, Terrain, TerrainPatch, WATER_LEVEL, bridgeSpans } from '../world/terrain';
import type { HistoryEntry } from './history';

/** Folga exigida além do comprimento da composição para ela caber num circuito. */
export const TRAIN_FIT_MARGIN = 20;

export interface Snapshot {
  rail: RailLayout;
  stops: StopData[];
  objects: SceneObject[];
  trains: TrainDef[];
  anchors: Record<string, TrackAnchor | null>;
}

export function trainAnchors(sim: Sim): Record<string, TrackAnchor | null> {
  const out: Record<string, TrackAnchor | null> = {};
  for (const tr of sim.trains) out[tr.id] = tr.path.length ? anchorFor(sim.net, headNetPos(sim.net, tr)) : null;
  return out;
}

export function capture(project: Project, sim: Sim): Snapshot {
  return cloneProject({
    rail: project.rail,
    stops: project.stops,
    objects: project.objects,
    trains: project.trains,
    anchors: trainAnchors(sim),
  });
}

/** Volta o traçado, as paradas, os objetos e as âncoras dos trens ao estado capturado. */
export function restore(project: Project, sim: Sim, snap: Snapshot): void {
  const s = cloneProject(snap);
  project.rail = s.rail;
  project.stops = s.stops;
  project.objects = s.objects;
  project.trains = s.trains;
  rebuildNetwork(sim, project.rail, project);
  for (const tr of sim.trains) {
    const anchor = s.anchors[tr.id];
    const pos = anchor ? resolveAnchor(sim.net, anchor) : null;
    if (pos) {
      resetMotion(tr);
      placeTrain(sim.net, tr, pos, 1);
    }
  }
}

export interface RailCheck {
  ok: boolean;
  issues: RailIssue[];
  /** Primeiro problema, em texto, para mostrar ao jogador. */
  reason: string | null;
}

/** Confere um traçado candidato: geometria, composições que precisam caber e vãos sobre água. */
export function checkRail(sim: Sim, rail: RailLayout, terrain?: Terrain): RailCheck {
  const issues = validateLayout(rail, terrain ? { width: terrain.halfW * 2, depth: terrain.halfD * 2 } : undefined);
  if (rail.lines.length > 8 || rail.turnouts.length > 16 ||
      rail.lines.some(line => line.points.length > 64) || rail.turnouts.some(t => (t.points?.length ?? 0) > 12)) {
    issues.push({ code: 'limite', message: 'Limites da maquete: 8 circuitos de 64 pontos e 16 desvios de até 12 pontos.' });
  }
  for (const tr of sim.trains) {
    const line = rail.lines.find((l) => l.id === tr.lineId);
    if (!line) {
      issues.push({ code: 'comprimento', message: `${tr.name} ficaria sem via. Mova o trem para outro circuito antes de remover este.` });
      continue;
    }
    if (line.points.length < 3) continue;
    const len = sampleClosed(line.points).length;
    const need = tr.length + TRAIN_FIT_MARGIN;
    if (len < need) {
      issues.push({
        code: 'comprimento',
        message: `Via curta para ${tr.name}: a composição precisa de ${need.toFixed(0)} m e a linha ficaria com ${len.toFixed(0)} m.`,
        track: line.id,
      });
    }
  }
  if (!issues.length && new Set(sim.trains.map(t => t.lineId)).size < sim.trains.length) {
    const preview = buildNetwork(rail, new Map(sim.net.switches.map(sw => [sw.id, sw.state])));
    const projected = sim.trains.map(tr => {
      const copy = { ...tr };
      const pos = resolveAnchor(preview, anchorFor(sim.net, headNetPos(sim.net, tr)));
      placeTrain(preview, copy, pos ?? { seg: preview.lines.get(tr.lineId)!.mainSegs[0], s: 0 });
      return copy;
    });
    if (!new BlockTable().reset(preview, projected)) {
      issues.push({ code: 'comprimento', message: 'A edição colocaria dois trens no mesmo bloco.' });
    }
  }
  if (terrain && issues.length === 0) {
    const net = buildNetwork(rail);
    for (const seg of net.segments.values()) {
      let run = 0;
      for (let s = 0; s <= seg.length; s += 2) {
        const p = seg.path.pointAt(s);
        if (terrain.baseAt(p.x, p.z) < WATER_LEVEL + 0.15) {
          run += 2;
          if (run > MAX_BRIDGE_SPAN) {
            issues.push({
              code: 'limite',
              message: `Vão sobre água com mais de ${MAX_BRIDGE_SPAN} m: a ponte não alcança. Desvie a via ou reduza a água.`,
              pos: p,
              track: seg.trackId,
            });
            break;
          }
        } else {
          run = 0;
        }
      }
    }
  }
  return { ok: issues.length === 0, issues, reason: issues[0]?.message ?? null };
}

/** Aplica um traçado já conferido, preservando trens por via e distância proporcional. */
export function applyRail(project: Project, sim: Sim, rail: RailLayout): void {
  project.rail = cloneProject(rail);
  const tracks = new Set([...rail.lines.map((l) => l.id), ...rail.turnouts.map((t) => t.id)]);
  project.stops = project.stops.filter((s) => tracks.has(s.anchor.track));
  rebuildNetwork(sim, project.rail, project);
}

/** Entrada de histórico que troca entre dois estados capturados. */
export function snapshotEntry(label: string, project: Project, sim: Sim, before: Snapshot, after: Snapshot, changed: () => void): HistoryEntry {
  return {
    label,
    undo: () => {
      restore(project, sim, before);
      changed();
    },
    redo: () => {
      restore(project, sim, after);
      changed();
    },
  };
}

/** Entrada de histórico de um gesto de pincel: guarda só a área alterada. */
export function terrainEntry(label: string, terrain: Terrain, patch: TerrainPatch, changed: (patch: TerrainPatch) => void): HistoryEntry {
  return {
    label,
    undo: () => {
      terrain.pasteRect(patch.rect, patch.before);
      changed(patch);
    },
    redo: () => {
      terrain.pasteRect(patch.rect, patch.after);
      changed(patch);
    },
  };
}

/** Maior vão de ponte necessário depois de acomodar a via; acima do limite o gesto é recusado. */
export function longestBridge(terrain: Terrain, sim: Sim): number {
  let longest = 0;
  for (const span of bridgeSpans(terrain, sim.net)) longest = Math.max(longest, span.to - span.from);
  return longest;
}

/** Grava no projeto a posição atual de cada trem, para que a recarga os devolva ao lugar. */
export function syncTrainDefs(project: Project, sim: Sim): void {
  const diverted = sim.net.switches.filter(sw => sw.state === 1).map(sw => sw.id);
  if (diverted.length) project.diverted = diverted;
  else delete project.diverted;
  const anchors = trainAnchors(sim);
  project.trains = sim.trains.map((tr) => {
    const prev = project.trains.find((t) => t.id === tr.id);
    const def: TrainDef = {
      id: tr.id,
      name: tr.name,
      consist: { loco: tr.def.loco, cars: [...tr.def.cars], livery: tr.def.livery },
      lineId: tr.lineId,
      anchor: anchors[tr.id] ?? prev?.anchor ?? { track: tr.lineId, at: 0 },
    };
    if (tr.route) def.routeId = tr.route.id;
    return def;
  });
}

// --- Estações: a peça "Estação" ganha parada e plataforma no trecho mais próximo ---

/** Distância máxima, do eixo da via, para uma estação ser associada a um trecho. */
export const STATION_REACH = 32;

function stationAnchor(net: Network, obj: SceneObject): { anchor: TrackAnchor; side: 1 | -1 } | null {
  const near = nearestOnNetwork(net, { x: obj.x, y: 0, z: obj.z }, STATION_REACH);
  if (!near) return null;
  const seg = net.segments.get(near.seg)!;
  const t = seg.path.tangentAt(near.s);
  const left = leftOf(t);
  const side: 1 | -1 = left.x * (obj.x - near.point.x) + left.z * (obj.z - near.point.z) >= 0 ? 1 : -1;
  // O trem para com a cabeça no marcador: ele fica meio comprimento adiante do prédio,
  // para a composição encostar centrada na plataforma.
  const s = Math.max(Math.min(near.s + 28, seg.length - 2), Math.min(2, seg.length));
  return { anchor: anchorFor(net, { seg: near.seg, s }), side };
}

/**
 * Mantém as paradas de estação em dia com as peças: cria a parada de uma estação nova
 * perto da via, adota uma parada existente ao lado dela e remove a de uma estação apagada.
 * Devolve true se a lista de paradas mudou.
 */
export function syncStations(project: Project, net: Network): boolean {
  let changed = false;
  const stations = project.objects.filter((o) => o.type === 'estacao');
  const before = project.stops.length;
  project.stops = project.stops.filter((s) => !s.objectId || stations.some((o) => o.id === s.objectId));
  if (project.stops.length !== before) changed = true;
  for (const obj of stations) {
    if (project.stops.some((s) => s.objectId === obj.id)) continue;
    const placed = stationAnchor(net, obj);
    if (!placed) continue;
    // Uma parada de estação já existente ao lado do prédio passa a pertencer a ele.
    const adopt = project.stops.find((s) => {
      if (s.kind !== 'estacao' || s.objectId) return false;
      const pos = resolveAnchor(net, s.anchor);
      if (!pos) return false;
      const p = pointOf(net, pos);
      return Math.hypot(p.x - obj.x, p.z - obj.z) < 52;
    });
    if (adopt) {
      adopt.objectId = obj.id;
    } else {
      if (project.stops.length >= 40) continue;
      const n = project.stops.filter((s) => s.kind === 'estacao').length + 1;
      project.stops.push({ id: newId('estacao'), name: `Estação ${n}`, kind: 'estacao', anchor: placed.anchor, wait: 8, side: placed.side, objectId: obj.id });
    }
    changed = true;
  }
  return changed;
}

/** Depois de mover uma estação: leva a parada e a plataforma junto, ou as remove se ficou longe da via. */
export function anchorStation(project: Project, net: Network, objectId: string): void {
  const obj = project.objects.find((o) => o.id === objectId);
  const stop = project.stops.find((s) => s.objectId === objectId);
  if (!obj || obj.type !== 'estacao') return;
  const placed = stationAnchor(net, obj);
  if (stop && placed) {
    stop.anchor = placed.anchor;
    stop.side = placed.side;
  } else if (stop && !placed) {
    project.stops = project.stops.filter((s) => s !== stop);
  } else {
    syncStations(project, net);
  }
}

// --- Tamanho do terreno ---------------------------------------------------------

/** Motivo para recusar um novo tamanho de terreno, ou null se tudo cabe. */
export function benchIssue(project: Project, bench: Bench): string | null {
  const { minWidth, maxWidth, minDepth, maxDepth } = BENCH_LIMITS;
  if (bench.width < minWidth || bench.width > maxWidth || bench.depth < minDepth || bench.depth > maxDepth || bench.width % 4 || bench.depth % 4) {
    return `O terreno deve ter de ${minWidth} a ${maxWidth} m de largura e de ${minDepth} a ${maxDepth} m de profundidade, em passos de 100 m.`;
  }
  const hw = bench.width / 2;
  const hd = bench.depth / 2;
  const fits = (x: number, z: number, margin: number): boolean => Math.abs(x) <= hw - margin && Math.abs(z) <= hd - margin;
  for (const line of project.rail.lines) {
    if (line.points.some((p) => !fits(p.x, p.z, 8))) return `${line.name} ficaria fora do terreno. Aproxime a via do centro antes de diminuir.`;
  }
  for (const t of project.rail.turnouts) {
    if (t.points?.some((p) => !fits(p.x, p.z, 5))) return `${t.name} ficaria fora do terreno. Encurte o ramal antes de diminuir.`;
  }
  const out = project.objects.filter((o) => !fits(o.x, o.z, 2));
  if (out.length) {
    const first = OBJECT_BY_ID.get(out[0].type)?.name ?? 'peça';
    return `${out.length === 1 ? `Uma peça (${first})` : `${out.length} peças`} ficaria${out.length === 1 ? '' : 'm'} fora do terreno. Mova ou exclua antes de diminuir.`;
  }
  return null;
}

// --- Vizinhos que acompanham um ponto movido -----------------------------------

export interface PointRef {
  owner: 'linha' | 'ramal';
  /** Circuito ou ramal a que o ponto pertence. */
  id: string;
  index: number;
}

export interface Accommodation {
  /** A curva (ou a rampa) ficou dentro do limite. */
  ok: boolean;
  /** Quantos pontos vizinhos foram deslocados para isso. */
  adjusted: number;
}

/**
 * Depois de mover (ou subir) um ponto da via, faz os vizinhos acompanharem o deslocamento
 * só o necessário para a mudança caber: em planta, até o raio mínimo; em altura, até a
 * rampa máxima. O ponto movido fica onde o jogador o deixou; `origin` é onde ele estava.
 * Começa pelos vizinhos imediatos, com uma fração pequena do deslocamento, e só aumenta
 * a fração e o alcance se isso não bastar. Se nem assim couber, ninguém sai do lugar.
 */
export function accommodatePoint(rail: RailLayout, ref: PointRef, bench: Bench, mode: 'planta' | 'altura', origin: Vec3): Accommodation {
  const turnout = ref.owner === 'ramal' ? rail.turnouts.find((t) => t.id === ref.id) : undefined;
  const line = rail.lines.find((l) => l.id === (turnout ? turnout.lineId : ref.id));
  const pts = turnout ? turnout.points : line?.points;
  if (!line || !pts || !pts[ref.index] || line.points.length < 3) return { ok: false, adjusted: 0 };
  const closed = !turnout;
  const n = pts.length;
  const k = ref.index;
  // Uma folga pequena acima do limite evita aprovar aqui e reprovar na validação final.
  const radiusGoal = RAIL_LIMITS.minRadius + 0.6;
  const gradeGoal = RAIL_LIMITS.maxGrade - 0.0008;

  const fits = (): boolean => {
    const loop = sampleClosed(line.points);
    if (turnout) {
      const path = spurPath(loop, mod(turnout.at, 1) * loop.length, turnout);
      return mode === 'planta' ? minRadius(path, false).radius >= radiusGoal : maxGrade(path, false).grade <= gradeGoal;
    }
    if (mode === 'altura') return maxGrade(loop, true).grade <= gradeGoal;
    if (minRadius(loop, true).radius < radiusGoal) return false;
    // As vias de passagem seguem a linha deslocadas para o lado: o raio delas também conta.
    for (const t of rail.turnouts) {
      if (t.lineId !== line.id || t.kind !== 'passagem') continue;
      if (minRadius(passingPath(loop, mod(t.at, 1) * loop.length, t), false).radius < radiusGoal) return false;
    }
    return true;
  };
  if (fits()) return { ok: true, adjusted: 0 };

  const original = pts.map((p) => ({ ...p }));
  const moved = pts[k];
  const delta = { x: moved.x - origin.x, y: moved.y - origin.y, z: moved.z - origin.z };
  const hw = bench.width / 2 - 8;
  const hd = bench.depth / 2 - 8;
  const maxWindow = Math.max(1, Math.min(5, closed ? Math.floor((n - 1) / 2) : n - 1));

  // Tentativas da menor para a maior interferência: alcance (quantos vizinhos de cada
  // lado) e fração do deslocamento que o vizinho mais próximo acompanha.
  const tries: { window: number; share: number; cost: number }[] = [];
  for (let window = 1; window <= maxWindow; window += 1) {
    for (const share of [0.15, 0.3, 0.45, 0.6, 0.75, 0.9]) {
      let cost = 0;
      for (let j = 1; j <= window; j += 1) cost += share * (1 - (j - 1) / window);
      tries.push({ window, share, cost });
    }
  }
  tries.sort((a, b) => a.cost - b.cost);

  const apply = (window: number, share: number): void => {
    pts.forEach((p, i) => {
      if (i !== k) Object.assign(p, original[i]);
    });
    const done = new Set<number>([k]);
    for (let j = 1; j <= window; j += 1) {
      // O acompanhamento cai linearmente com a distância até zerar depois do alcance.
      const f = share * (1 - (j - 1) / window);
      for (const sign of [-1, 1]) {
        const raw = k + sign * j;
        if (!closed && (raw < 0 || raw >= n)) continue;
        const i = closed ? mod(raw, n) : raw;
        if (done.has(i)) continue;
        done.add(i);
        const p = pts[i];
        if (mode === 'planta') {
          p.x = clamp(original[i].x + delta.x * f, -hw, hw);
          p.z = clamp(original[i].z + delta.z * f, -hd, hd);
        } else {
          p.y = original[i].y + delta.y * f;
        }
      }
    }
  };

  for (const t of tries) {
    apply(t.window, t.share);
    if (!fits()) continue;
    let adjusted = 0;
    pts.forEach((p, i) => {
      if (i !== k && Math.hypot(p.x - original[i].x, p.y - original[i].y, p.z - original[i].z) > 0.05) adjusted += 1;
    });
    return { ok: true, adjusted };
  }
  // Não coube: os vizinhos voltam ao lugar e a prévia mostra só o que o jogador fez.
  pts.forEach((p, i) => {
    if (i !== k) Object.assign(p, original[i]);
  });
  return { ok: false, adjusted: 0 };
}

/** Tira das rotas as estações que deixaram de existir; rota com menos de duas estações some. */
export function pruneRoutes(project: Project): boolean {
  const stations = new Set(project.stops.filter((s) => s.kind === 'estacao').map((s) => s.id));
  const before = JSON.stringify(project.routes);
  project.routes = project.routes
    .map((r) => ({ ...r, stops: r.stops.filter((id) => stations.has(id)) }))
    .filter((r) => r.stops.length >= 2);
  return JSON.stringify(project.routes) !== before;
}
