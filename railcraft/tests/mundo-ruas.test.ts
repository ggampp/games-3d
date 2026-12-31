import { beforeAll, describe, expect, it } from 'vitest';
import { CAMPAIGN_SEED, World } from '../src/mundo/gera';
import { BACK, FRONT, avenue, axisOf, inTown, padHits, roadAt, toLocal, toWorld } from '../src/mundo/ruas';
import { Sim } from '../src/mundo/sim';

let world: World;
beforeAll(() => {
  world = new World(CAMPAIGN_SEED).buildSync();
}, 60_000);
const novo = (): Sim => {
  const s = new Sim(world);
  s.free = true;
  return s;
};

describe('obras na cidade seguem as ruas', () => {
  it('em qualquer ponto e ângulo do bairro, a estação sai paralela à rua, de frente para ela', () => {
    const sim = novo();
    let boas = 0;
    for (const c of world.cities) {
      const g = sim.plans[c.id].grid;
      for (let k = 0; k < 40; k += 1) {
        const a = k * 2.4;
        const r = c.radius * 0.95 * Math.sqrt((k + 0.5) / 40);
        const [px, pz] = [c.x + Math.sin(a) * r, c.z + Math.cos(a) * r];
        if (!inTown(c, sim.plans[c.id], px, pz)) continue;
        const p = sim.planStation(px, pz, k * 0.37, k % 3, k % 2 ? 1 : -1);
        expect(p.axis, `${c.name} ${k}`).toBeDefined();
        expect(axisOf(c, p.dx, p.dz)).toBe(p.axis);
        // A frente cai exatamente na guia de uma rua que existe.
        const f = [p.x + p.dz * p.side * p.front!, p.z - p.dx * p.side * p.front!];
        const [u, v] = toLocal(c, f[0], f[1]);
        const [q, pitch] = p.axis === 0 ? [v, g.pz] : [u, g.px];
        const off = Math.abs(((((q / pitch) % 1) + 1) % 1) - 0.5) * pitch;
        expect(off).toBeCloseTo(g.sw / 2, 3);
        const [cx, cz] = [p.x + p.dz * p.side * (p.front! + g.sw / 2), p.z - p.dx * p.side * (p.front! + g.sw / 2)];
        const perto = Math.min(...sim.plans[c.id].streets.map((s) => {
          const L = Math.hypot(s.bx - s.ax, s.bz - s.az);
          const t = Math.max(0, Math.min(1, ((cx - s.ax) * (s.bx - s.ax) + (cz - s.az) * (s.bz - s.az)) / (L * L)));
          return Math.hypot(s.ax + (s.bx - s.ax) * t - cx, s.az + (s.bz - s.az) * t - cz);
        }));
        expect(perto).toBeLessThan(0.01);
        if (p.ok) boas += 1;
      }
    }
    expect(boas).toBeGreaterThan(200);
  });

  it('girar alterna entre as duas direções das ruas, e o outro lado muda a rua da frente', () => {
    const sim = novo();
    const c = world.cities[0];
    const [x, z] = toWorld(c, 120, 90);
    const a = sim.planStation(x, z, 0, 0, 1, 0);
    const b = sim.planStation(x, z, 0, 0, 1, 1);
    expect(a.axis).toBe(0);
    expect(b.axis).toBe(1);
    expect(Math.abs(a.dx * b.dx + a.dz * b.dz)).toBeLessThan(1e-6);
    const o = sim.planStation(x, z, 0, 0, -1, 0);
    expect(o.side * (o.dx * a.dx + o.dz * a.dz)).toBe(-a.side);
  });

  it('derruba só o que está dentro da área e nenhum prédio fica em cima da estação', () => {
    const sim = novo();
    const c = world.cities[2];
    const [x, z] = toWorld(c, 60, 300);
    const p = sim.planStation(x, z, 0, 2);
    expect(p.ok, p.error).toBe(true);
    const st = sim.buildStation(p)!;
    const pad = sim.pad(st);
    expect(pad.front).toBe(FRONT[2]);
    sim.plans[2].lots.forEach((l, i) => {
      if (sim.lotStanding(2, i)) expect(padHits(pad, l)).toBe(false);
    });
  });

  it('a via atravessa o bairro reta, no rumo das ruas, e só curva do lado de fora', () => {
    const sim = novo();
    const c = world.cities[0];
    const o = world.cities[1];
    const [x, z] = toWorld(c, 0, -150);
    const p = sim.planStation(x, z, 0, 0, 1, 0);
    expect(p.ok, p.error).toBe(true);
    const st = sim.buildStation(p)!;
    const e = sim.rails.edges.get(st.edge)!;
    const [a, b] = [sim.rails.nodes.get(e.a)!, sim.rails.nodes.get(e.b)!];
    const n = Math.hypot(a.x - o.x, a.z - o.z) < Math.hypot(b.x - o.x, b.z - o.z) ? a : b;
    const from = { x: n.x, z: n.z, node: n.id };
    const t = sim.planTrack(from, { x: c.x + (o.x - c.x) * 0.5, z: c.z + (o.z - c.z) * 0.5 });
    expect(t.ok, t.error).toBe(true);
    for (let i = 1; i < t.pts.length; i += 1) {
      const [q, w] = [t.pts[i - 1], t.pts[i]];
      if (!inTown(c, sim.plans[0], w.x, w.z)) continue;
      const L = Math.hypot(w.x - q.x, w.z - q.z);
      expect(axisOf(c, (w.x - q.x) / L, (w.z - q.z) / L)).toBe(0);
    }
    // Ponto solto dentro do bairro também sai reto.
    const [ix, iz] = toWorld(c, 190, -40);
    const curto = sim.planTrack(from, { x: ix, z: iz });
    expect(curto.minRadius).toBeGreaterThan(1e5);
  });

  it('rua que cruza a via vira passagem de nível; rua que chega na estação para na plataforma', () => {
    const sim = novo();
    const c = world.cities[0];
    const [x, z] = toWorld(c, 0, -150);
    const st = sim.buildStation(sim.planStation(x, z, 0, 0, 1, 0))!;
    const e = sim.rails.edges.get(st.edge)!;
    const n = sim.rails.nodes.get(e.b)!;
    const t = sim.planTrack({ x: n.x, z: n.z, node: n.id }, { x: n.x + n.dx * 500, z: n.z + n.dz * 500 });
    expect(t.ok, t.error).toBe(true);
    sim.buildTrack(t);
    const pads = [sim.pad(st)];
    const [vx, vz] = [n.dz, -n.dx];
    const m = [n.x + n.dx * 60, n.z + n.dz * 60];
    const y = c.y + 0.07;
    const em = (d: number) => roadAt(sim.rails, pads, m[0] + vx * d, m[1] + vz * d, vx, vz, y, 3.5);
    expect(em(0).state).toBe(2);
    expect(em(0).y).toBeGreaterThan(c.y + 0.6);
    expect(em(20)).toMatchObject({ state: 0, y });
    expect(roadAt(sim.rails, pads, st.x, st.z, vx, vz, y, 3.5).state).toBe(1);
    expect(roadAt(sim.rails, pads, st.x - st.dz * st.side * (BACK + 2), st.z + st.dx * st.side * (BACK + 2), vx, vz, y, 3.5).state).toBe(0);
  });

  it('estação atravessada de jogo antigo devolve o valor inteiro; a alinhada, um terço', () => {
    const sim = novo();
    const c = world.cities[0];
    const [x, z] = toWorld(c, 0, -150);
    const st = sim.buildStation(sim.planStation(x, z, 0, 0, 1, 0))!;
    const e = sim.rails.edges.get(st.edge)!;
    expect(sim.refund(e)).toBeCloseTo(e.cost * 0.35, 5);
    delete st.front;
    [st.dx, st.dz] = [Math.sin(c.rot + 0.7), Math.cos(c.rot + 0.7)];
    expect(sim.refund(e)).toBe(e.cost);
  });

  it('longe das ruas o ângulo é livre e uma avenida liga o largo à rua', () => {
    const sim = novo();
    const c = world.cities[0];
    const p = sim.planStation(c.x - c.radius * 1.55, c.z + 40, 0.5, 1);
    expect(p.axis).toBeUndefined();
    expect(p.ok, p.error).toBe(true);
    const st = sim.buildStation(p)!;
    const av = avenue(c, sim.plans[0], sim.pad(st));
    expect(av.length).toBeGreaterThan(3);
    const [ex, ez] = av[av.length - 1];
    expect(sim.plans[0].streets.some((s) => Math.hypot(s.ax - ex, s.az - ez) < 0.01 || Math.hypot(s.bx - ex, s.bz - ez) < 0.01)).toBe(true);
  });
});
