// Só para provas no console: liga cidades sem clicar. Carregado sob demanda pela página de prova.
import type { Sim, Station } from './sim';

export function place(sim: Sim, a: number, b: number, size: number): Station {
  const A = sim.world.cities[a];
  const B = sim.world.cities[b];
  const q = Math.atan2(B.x - A.x, B.z - A.z);
  for (const k of [1.18, 1.3, 1.45]) for (const t of [0, 0.2, -0.2, 0.4, -0.4]) {
    const p = sim.planStation(A.x + Math.sin(q + t) * A.radius * k, A.z + Math.cos(q + t) * A.radius * k, q, size, 1, Math.abs(Math.sin(q - A.rot)) > 0.707 ? 0 : 1);
    if (p.ok) return sim.buildStation(p)!;
  }
  throw new Error('sem lugar');
}
export function link(sim: Sim, a: Station, b: Station, straight = false): void {
  const near = (s: Station, o: Station) => {
    const e = sim.rails.edges.get(s.edge)!;
    const [p, q] = [sim.rails.nodes.get(e.a)!, sim.rails.nodes.get(e.b)!];
    return Math.hypot(p.x - o.x, p.z - o.z) < Math.hypot(q.x - o.x, q.z - o.z) ? p : q;
  };
  const A = near(a, b);
  const B = near(b, a);
  for (const k of [2, 3, 4, 5, 6]) {
    const had = new Set(sim.rails.edges.keys());
    let from: any = { x: A.x, z: A.z, node: A.id };
    let ok = true;
    for (let i = 1; i <= k && ok; i += 1) {
      const t = i / k;
      const p = sim.planTrack(from, i === k ? { x: B.x, z: B.z, node: B.id } : { x: A.x + (B.x - A.x) * t, z: A.z + (B.z - A.z) * t }, straight);
      if (!p.ok) ok = false;
      else {
        const n = sim.rails.nodes.get(sim.buildTrack(p)!.b)!;
        from = { x: n.x, z: n.z, node: n.id };
      }
    }
    if (ok) return;
    for (const id of [...sim.rails.edges.keys()]) if (!had.has(id)) sim.rails.removeEdge(id);
  }
  throw new Error('sem via');
}
