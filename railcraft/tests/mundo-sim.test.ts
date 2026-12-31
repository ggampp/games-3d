import { beforeAll, describe, expect, it } from 'vitest';
import { DAY } from '../src/mundo/catalogo';
import { CAMPAIGN_SEED, World } from '../src/mundo/gera';
import { MAX_GRADE, Rails } from '../src/mundo/malha';
import { Sim, Station } from '../src/mundo/sim';

let world: World;
beforeAll(() => {
  world = new World(CAMPAIGN_SEED).buildSync();
}, 60_000);

/** Estação na beira da cidade `a`, com a via apontando para a cidade `b`. */
function stationToward(sim: Sim, a: number, b: number, size = 1): Station {
  const A = world.cities[a];
  const B = world.cities[b];
  const base = Math.atan2(B.x - A.x, B.z - A.z);
  for (const k of [1.18, 1.3, 1.45]) for (const turn of [0, 0.2, -0.2, 0.4, -0.4]) {
    const q = base + turn;
    const p = sim.planStation(A.x + Math.sin(q) * A.radius * k, A.z + Math.cos(q) * A.radius * k, base, size);
    if (p.ok) return sim.buildStation(p)!;
  }
  throw new Error(`sem lugar em ${A.name}`);
}

/** Liga duas estações com pontos intermediários e devolve os trechos feitos. */
function connect(sim: Sim, a: Station, b: Station): number {
  const ea = sim.rails.edges.get(a.edge)!;
  const eb = sim.rails.edges.get(b.edge)!;
  const na = sim.rails.nodes.get(ea.b)!;
  const nb = sim.rails.nodes.get(eb.b)!;
  const errors: string[] = [];
  for (const parts of [1, 2, 3, 4]) {
    const before = [...sim.rails.edges.keys()];
    let from: any = { x: na.x, z: na.z, node: na.id };
    let ok = true;
    for (let i = 1; i <= parts && ok; i += 1) {
      const t = i / parts;
      const to = i === parts ? { x: nb.x, z: nb.z, node: nb.id } : { x: na.x + (nb.x - na.x) * t, z: na.z + (nb.z - na.z) * t };
      const p = sim.planTrack(from, to);
      if (!p.ok) {
        errors.push(`${parts}/${i}: ${p.error}`);
        ok = false;
        break;
      }
      const e = sim.buildTrack(p)!;
      const n = sim.rails.nodes.get(e.b)!;
      from = { x: n.x, z: n.z, node: n.id };
    }
    if (ok) return parts;
    for (const id of [...sim.rails.edges.keys()]) if (!before.includes(id)) sim.rails.removeEdge(id);
  }
  throw new Error(errors.join(' | '));
}

const run = (sim: Sim, seconds: number, each?: () => void): void => {
  for (let i = 0; i < seconds * 30; i += 1) {
    sim.step(1 / 30);
    each?.();
  }
};

describe('mundo aberto', () => {
  it('gera oito cidades em terreno construível e longe do rio', () => {
    for (const seed of [CAMPAIGN_SEED, 55, 777]) {
      const w = seed === CAMPAIGN_SEED ? world : new World(seed).buildSync();
      expect(w.cities).toHaveLength(8);
      for (const c of w.cities) {
        expect(w.height(c.x, c.z)).toBeCloseTo(c.y, 0);
        for (let a = 0; a < 6.28; a += 0.3) expect(w.height(c.x + Math.cos(a) * c.radius, c.z + Math.sin(a) * c.radius)).toBeGreaterThan(3);
        for (const o of w.cities) if (o !== c) expect(Math.hypot(o.x - c.x, o.z - c.z)).toBeGreaterThan(1500);
      }
    }
  }, 60_000);

  it('traça a via com tangente contínua, rampa e raio dentro do limite', () => {
    const r = new Rails(world);
    const c = world.cities[0];
    const p1 = r.plan({ x: c.x + 400, z: c.z }, { x: c.x + 700, z: c.z + 150 });
    expect(p1.ok).toBe(true);
    const e1 = r.build(p1);
    const n = r.nodes.get(e1.b)!;
    const p2 = r.plan({ x: n.x, z: n.z, node: n.id }, { x: n.x + 500, z: n.z - 100 });
    expect(p2.ok, p2.error).toBe(true);
    const e2 = r.build(p2);
    const t1 = e1.path.tangentAt(e1.path.length);
    const t2 = e2.path.tangentAt(0);
    expect(t1.x * t2.x + t1.z * t2.z).toBeGreaterThan(0.995);
    for (const e of [e1, e2]) for (let i = 1; i < e.path.pts.length; i += 1) {
      const a = e.path.pts[i - 1];
      const b = e.path.pts[i];
      expect(Math.abs(b.y - a.y) / Math.hypot(b.x - a.x, b.z - a.z)).toBeLessThan(MAX_GRADE + 0.004);
    }
    expect(r.next({ edge: e1.id, dir: 1 })).toEqual([{ edge: e2.id, dir: 1 }]);
    expect(r.next({ edge: e2.id, dir: -1 })).toEqual([{ edge: e1.id, dir: -1 }]);
  });

  it('o chão obedece ao leito em solo e fica intacto sob pontes e túneis', () => {
    const sim = new Sim(world);
    sim.free = true;
    const a = stationToward(sim, 0, 1);
    const b = stationToward(sim, 1, 0);
    connect(sim, a, b);
    let bridges = 0;
    for (const e of sim.rails.edges.values()) e.path.pts.forEach((p, i) => {
      if (e.modes[i] === 0 && (i === 0 || e.modes[i - 1] === 0) && (i + 1 >= e.modes.length || e.modes[i + 1] === 0)) expect(Math.abs(sim.rails.ground(p.x, p.z) - (p.y - 0.62))).toBeLessThan(0.7);
      if (e.modes[i] === 1) bridges += 1;
    });
    expect(bridges).toBeGreaterThan(5);
  });

  it('leva passageiros entre as duas primeiras cidades e dá lucro na operação', () => {
    const sim = new Sim(world);
    const a = stationToward(sim, 0, 1);
    const b = stationToward(sim, 1, 0);
    connect(sim, a, b);
    console.log('dinheiro após obras', sim.money, 'via', sim.rails.totalLength());
    const line = sim.addLine([a.id, b.id]);
    if (typeof line === 'string') throw new Error(line);
    const t = sim.buyTrain('litorina', 2, line.id);
    if (typeof t === 'string') throw new Error(t);
    const m0 = sim.money;
    run(sim, DAY * 6);
    console.log('transportados', sim.carried, 'caixa', Math.round(sim.money - m0), 'dias', sim.history.map((h) => `${h.people}/${Math.round(h.fares)}/${Math.round(h.upkeep)}`).join(' '));
    expect(sim.carried).toBeGreaterThan(60);
    expect(sim.money).toBeGreaterThan(m0);
  });

  it('vários trens na mesma linha não se atravessam nem travam', () => {
    const sim = new Sim(world);
    sim.free = true;
    const a = stationToward(sim, 0, 1, 1);
    const b = stationToward(sim, 1, 0, 1);
    connect(sim, a, b);
    const line = sim.addLine([a.id, b.id]);
    if (typeof line === 'string') throw new Error(line);
    for (let i = 0; i < 4; i += 1) sim.buyTrain(i % 2 ? 'cafeeira' : 'litorina', 2, line.id);
    let worst = Infinity;
    let maxBlocked = 0;
    let n = 0;
    run(sim, DAY * 8, () => {
      n += 1;
      if (n % 15) return;
      const on = [...sim.trains.values()].filter((t) => t.state !== 'deposito');
      for (const t of on) maxBlocked = Math.max(maxBlocked, t.blocked);
      for (let i = 0; i < on.length; i += 1) for (let j = i + 1; j < on.length; j += 1)
        for (let p = 0; p <= on[i].length; p += 9) for (let q = 0; q <= on[j].length; q += 9) {
          const u = sim.pose(on[i], p);
          const v = sim.pose(on[j], q);
          worst = Math.min(worst, Math.hypot(u.x - v.x, u.z - v.z));
        }
    });
    console.log('menor distância', worst.toFixed(2), 'maior bloqueio', maxBlocked.toFixed(0), 'entregues', [...sim.trains.values()].map((t) => t.delivered));
    expect(worst).toBeGreaterThan(3);
    expect(maxBlocked).toBeLessThan(95);
    for (const t of sim.trains.values()) expect(t.delivered).toBeGreaterThan(0);
  });

  it('salva e carrega o mesmo jogo', () => {
    const sim = new Sim(world);
    const a = stationToward(sim, 0, 1);
    const b = stationToward(sim, 1, 0);
    connect(sim, a, b);
    const line = sim.addLine([a.id, b.id]);
    if (typeof line === 'string') throw new Error(line);
    sim.buyTrain('litorina', 1, line.id);
    run(sim, 300);
    const data = JSON.parse(JSON.stringify(sim.toJSON()));
    const back = new Sim(world);
    back.load(data);
    expect(back.rails.edges.size).toBe(sim.rails.edges.size);
    expect(back.money).toBeCloseTo(sim.money, -1);
    run(back, 400);
    expect(back.carried).toBeGreaterThan(sim.carried);
  });
});
