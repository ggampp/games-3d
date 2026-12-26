// Constrói a simulação a partir de um projeto e reposiciona composições após edições.

import { RailLayout } from '../rail/layout';
import { Network, anchorFor, buildNetwork, resolveAnchor } from '../rail/network';
import { Sim } from '../sim/sim';
import { Train, createTrain, headNetPos, placeTrain } from '../sim/train';
import type { Project } from './project';

export function buildSim(project: Project): Sim {
  const net = buildNetwork(project.rail, new Map(project.diverted?.map(id => [id, 1 as const])));
  const sim = new Sim(net);
  sim.setStops(project.stops);
  for (const def of project.trains) {
    const tr = createTrain(def.id, def.name, def.consist, def.lineId);
    const pos = resolveAnchor(net, def.anchor) ?? firstPos(net, def.lineId);
    if (pos) {
      placeTrain(net, tr, pos, 1);
      const route = def.routeId ? project.routes.find((r) => r.id === def.routeId) : undefined;
      if (route) tr.route = { id: route.id, stops: [...route.stops], index: 0 };
      sim.trains.push(tr);
    }
  }
  return sim;
}

function firstPos(net: Network, lineId: string): { seg: string; s: number } | null {
  const line = net.lines.get(lineId) ?? [...net.lines.values()][0];
  return line ? { seg: line.mainSegs[0], s: 0 } : null;
}

/**
 * Troca a rede da simulação depois de uma edição. Cada composição é reprojetada
 * pela via de origem e pela distância proporcional; nenhuma é descartada.
 */
export function rebuildNetwork(sim: Sim, rail: RailLayout, project: Project): void {
  const old = sim.net;
  const states = new Map<string, 0 | 1>();
  for (const sw of old.switches) states.set(sw.id, sw.state);
  const anchors = sim.trains.map((tr) => ({ tr, anchor: tr.path.length ? anchorFor(old, headNetPos(old, tr)) : null }));
  const net = buildNetwork(rail, states);
  sim.net = net;
  sim.setStops(project.stops);
  for (const { tr, anchor } of anchors) {
    let pos = anchor ? resolveAnchor(net, anchor) : null;
    if (!pos) pos = firstPos(net, tr.lineId);
    if (!pos) {
      tr.path = [];
      continue;
    }
    const seg = net.segments.get(pos.seg)!;
    if (!net.lines.has(tr.lineId)) tr.lineId = seg.lineId;
    resetMotion(tr);
    placeTrain(net, tr, pos, 1);
  }
}

export function resetMotion(tr: Train): void {
  tr.v = 0;
  tr.throttle = 0;
  tr.lastDs = 0;
  tr.accel = 0;
  tr.assist.state = 'procurando';
  tr.assist.target = null;
  tr.assist.wait = 0;
  tr.assist.served.clear();
}
