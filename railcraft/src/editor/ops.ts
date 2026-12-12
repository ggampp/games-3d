// Operações reversíveis da oficina, sem dependência de renderização.
// Editar uma linha ocupada reprojeta trens e estações; nenhuma composição some em silêncio.

import { cloneProject, Project, StopData, TrainDef } from '../project/project';
import { rebuildNetwork, resetMotion } from '../project/runtime';
import { sampleClosed } from '../rail/curve';
import type { RailLayout, TrackAnchor } from '../rail/layout';
import { anchorFor, buildNetwork, resolveAnchor } from '../rail/network';
import { RailIssue, validateLayout } from '../rail/validate';
import type { Sim } from '../sim/sim';
import { headNetPos, placeTrain } from '../sim/train';
import type { SceneObject } from '../world/objects';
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
  const issues = validateLayout(rail);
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
  const anchors = trainAnchors(sim);
  project.trains = sim.trains.map((tr) => {
    const prev = project.trains.find((t) => t.id === tr.id);
    return {
      id: tr.id,
      name: tr.name,
      consist: { loco: tr.def.loco, cars: [...tr.def.cars], livery: tr.def.livery },
      lineId: tr.lineId,
      anchor: anchors[tr.id] ?? prev?.anchor ?? { track: tr.lineId, at: 0 },
    };
  });
}
