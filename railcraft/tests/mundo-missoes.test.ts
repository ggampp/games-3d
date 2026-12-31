import { beforeAll, describe, expect, it } from 'vitest';
import { DAY, TRAINS, TRAIN_BY_ID, trainLength } from '../src/mundo/catalogo';
import { planCity } from '../src/mundo/cidade';
import { CAMPAIGN_SEED, World } from '../src/mundo/gera';
import { PONTE, TUNEL } from '../src/mundo/malha';
import { MISSIONS, Missions, newMissionState } from '../src/mundo/missoes';
import { Saves, check } from '../src/mundo/salvos';
import { Sim, Station } from '../src/mundo/sim';
import { MemoryKV } from '../src/storage/store';

let world: World;
beforeAll(() => {
  world = new World(CAMPAIGN_SEED).buildSync();
}, 60_000);

function place(sim: Sim, a: number, b: number, size = 1): Station {
  const A = world.cities[a];
  const B = world.cities[b];
  const base = Math.atan2(B.x - A.x, B.z - A.z);
  for (const k of [1.18, 1.3, 1.45]) for (const t of [0, 0.2, -0.2, 0.4, -0.4]) {
    const p = sim.planStation(A.x + Math.sin(base + t) * A.radius * k, A.z + Math.cos(base + t) * A.radius * k, base, size, 1, Math.abs(Math.sin(base - A.rot)) > 0.707 ? 0 : 1);
    if (p.ok) return sim.buildStation(p)!;
  }
  throw new Error('sem lugar');
}
/** Liga pelas pontas que se olham, com divisões cada vez menores. */
function link(sim: Sim, a: Station, b: Station, straight = false): number {
  const near = (s: Station, o: Station): number => {
    const e = sim.rails.edges.get(s.edge)!;
    const [p, q] = [sim.rails.nodes.get(e.a)!, sim.rails.nodes.get(e.b)!];
    return Math.hypot(p.x - o.x, p.z - o.z) < Math.hypot(q.x - o.x, q.z - o.z) ? p.id : q.id;
  };
  const na = sim.rails.nodes.get(near(a, b))!;
  const nb = sim.rails.nodes.get(near(b, a))!;
  const errors: string[] = [];
  for (const parts of [2, 3, 4, 5, 6]) {
    const had = new Set(sim.rails.edges.keys());
    let from: any = { x: na.x, z: na.z, node: na.id };
    let ok = true;
    for (let i = 1; i <= parts; i += 1) {
      const t = i / parts;
      const p = sim.planTrack(from, i === parts ? { x: nb.x, z: nb.z, node: nb.id } : { x: na.x + (nb.x - na.x) * t, z: na.z + (nb.z - na.z) * t }, straight);
      if (!p.ok) {
        errors.push(`${parts}/${i} ${p.error}`);
        ok = false;
        break;
      }
      const n = sim.rails.nodes.get(sim.buildTrack(p)!.b)!;
      from = { x: n.x, z: n.z, node: n.id };
    }
    if (ok) return parts;
    for (const id of [...sim.rails.edges.keys()]) if (!had.has(id)) sim.rails.removeEdge(id);
  }
  throw new Error(errors.join(' | '));
}
const run = (sim: Sim, s: number, each?: () => void): void => {
  for (let i = 0; i < s * 30; i += 1) {
    sim.step(1 / 30);
    if (each && i % 8 === 0) each();
  }
};
const must = <T>(v: T | string): T => {
  if (typeof v === 'string') throw new Error(v);
  return v;
};

describe('cidades', () => {
  it('têm lotes de todos os portes, sem sobreposição entre prédios', () => {
    for (const c of world.cities) {
      const p = planCity(c);
      expect(p.lots.length).toBeGreaterThan(c.tier === 0 ? 40 : 200);
      expect(p.lots.some((l) => l.type === 'igreja')).toBe(true);
      if (c.tier >= 2) expect(p.lots.some((l) => l.type.startsWith('torre'))).toBe(true);
    }
  });
});

describe('história', () => {
  it('o primeiro capítulo se cumpre com duas estações, trilhos, linha, trem e sessenta passageiros', () => {
    const sim = new Sim(world);
    const m = new Missions(sim, newMissionState());
    let done = '';
    m.onDone = (d) => (done = d.id);
    m.begin();
    const a = place(sim, 0, 1);
    const b = place(sim, 1, 0);
    link(sim, a, b);
    m.refresh();
    expect(m.goals.slice(0, 3).every((g) => g.done)).toBe(true);
    const line = must(sim.addLine([a.id, b.id]));
    must(sim.buyTrain('litorina', 2, line.id));
    const cash = sim.money;
    run(sim, DAY * 3, () => m.refresh());
    expect(done).toBe('primeiro-apito');
    expect(m.state.index).toBe(1);
    expect(sim.money).toBeGreaterThan(cash + MISSIONS[0].reward);
  });

  it('dá para atravessar a serra: túnel, trem do outro lado e baldeação na capital', () => {
    const sim = new Sim(world);
    sim.free = true;
    const v = place(sim, 1, 2);
    const p1 = place(sim, 2, 1, 2);
    link(sim, v, p1);
    const s4 = place(sim, 4, 2, 2);
    const p2 = place(sim, 2, 4, 2);
    link(sim, s4, p2, true);
    const modes = [...sim.rails.edges.values()].flatMap((e) => [...e.modes]);
    expect(modes.filter((q) => q === TUNEL).length).toBeGreaterThan(10);
    expect(modes.some((q) => q === PONTE)).toBe(true);
    const l = must(sim.addLine([s4.id, p2.id]));
    must(sim.buyTrain('aero', 5, l.id));
    run(sim, DAY * 5);
    expect(sim.cities[4].connected).toBe(true);
    expect(sim.carried).toBeGreaterThan(100);
  });

  it('dirigir e parar perto da marca conta para o terceiro capítulo', () => {
    const sim = new Sim(world);
    sim.free = true;
    const m = new Missions(sim, { ...newMissionState(), index: 2 });
    m.begin();
    const a = place(sim, 0, 1);
    const b = place(sim, 1, 0);
    link(sim, a, b);
    const l = must(sim.addLine([a.id, b.id]));
    const t = must(sim.buyTrain('litorina', 1, l.id));
    run(sim, 20);
    sim.drive(t.id, true);
    for (let i = 0; i < 30 * 400 && m.state.index === 2; i += 1) {
      const stop = (t.v * t.v) / (2 * 0.75) + 4;
      t.lever = t.state !== 'andando' ? 0 : t.toStop < stop ? -0.85 : t.v < Math.min(t.limit, t.nextLimit) * 0.93 - 1 ? 1 : 0;
      if (t.toStop < 1.2 && t.v < 2) t.lever = -1;
      sim.step(1 / 30);
      if (i % 8 === 0) m.refresh();
    }
    expect(m.state.done).toContain('regulador');
  });

  it('correr demais numa curva descarrila', () => {
    const sim = new Sim(world);
    sim.free = true;
    const a = place(sim, 0, 1);
    const b = place(sim, 1, 0);
    link(sim, a, b);
    // Faz de conta que há uma curva de 50 km/h no meio de cada trecho.
    for (const e of sim.rails.edges.values()) if (e.station === null) e.limit.fill(14, Math.floor(e.limit.length * 0.5), Math.floor(e.limit.length * 0.8));
    const t = must(sim.buyTrain('litorina', 1, must(sim.addLine([a.id, b.id])).id));
    run(sim, 15);
    sim.drive(t.id, true);
    let off = false;
    sim.events.on('derail', () => (off = true));
    for (let i = 0; i < 30 * 120 && !off; i += 1) {
      t.lever = 1;
      sim.step(1 / 30);
    }
    expect(off).toBe(true);
    run(sim, 20);
    expect(t.state).toBe('andando');
  });
});

describe('contratos e banco', () => {
  it('sorteia, aceita e paga um contrato de grupo', () => {
    const sim = new Sim(world);
    sim.free = true;
    const a = place(sim, 0, 1);
    const b = place(sim, 1, 0);
    link(sim, a, b);
    const l = must(sim.addLine([a.id, b.id]));
    must(sim.buyTrain('litorina', 3, l.id));
    run(sim, 30);
    let c = sim.offerContract();
    for (let i = 0; i < 40 && c?.kind !== 'grupo'; i += 1) {
      if (c) sim.dropContract(c.id);
      c = sim.offerContract();
    }
    expect(c?.kind).toBe('grupo');
    expect(sim.acceptContract(c!.id)).toBeNull();
    run(sim, DAY * 3);
    expect(c!.state).toBe('feito');
  });

  it('empresta até o limite e cobra juros', () => {
    const sim = new Sim(world);
    expect(sim.borrow(400_000)).toBeNull();
    expect(sim.borrow(400_000)).toMatch(/banco/);
    expect(sim.upkeep().loan).toBeCloseTo(3200, 0);
    expect(sim.borrow(-1_000_000)).toBeNull();
    expect(sim.loan).toBe(0);
  });
});

describe('frota e jogos salvos', () => {
  it('toda composição cabe em alguma plataforma e as mais fortes custam mais', () => {
    for (const t of TRAINS) expect(trainLength(t, t.minCars)).toBeLessThan(180 - 14);
    expect(TRAIN_BY_ID.get('rapido')!.cost).toBeGreaterThan(TRAIN_BY_ID.get('cafeeira')!.cost);
  });

  it('guarda vários jogos, recusa arquivo estragado e volta ao anterior', async () => {
    const kv = new MemoryKV();
    const saves = new Saves(kv);
    const sim = new Sim(world);
    const card = (id: string): any => ({ id, company: `Cia ${id}`, seed: CAMPAIGN_SEED, mode: 'historia', savedAt: Number(id), createdAt: 1, playSeconds: 0, day: 1, money: 0, carried: 0, cities: 0, chapter: '' });
    await saves.write(card('1'), sim, newMissionState());
    await saves.write(card('2'), sim, newMissionState());
    expect((await saves.list()).map((c) => c.id)).toEqual(['2', '1']);
    const f = await saves.read('1');
    if (typeof f === 'string') throw new Error(f);
    expect(typeof (await saves.import(JSON.stringify(f)))).toBe('object');
    expect(await saves.import('{')).toMatch(/ler o arquivo/);
    expect(check({ ...f, sim: { ...f.sim, rails: { n: [], e: [{ a: 1 }] } } })).toMatch(/trilhos/);
    // Segundo salvamento corrompido: abre o anterior.
    await saves.write(card('1'), sim, newMissionState());
    await kv.set('mundo:dados:1', { format: 'x' });
    expect(typeof (await saves.read('1'))).toBe('object');
    await saves.remove('1');
    expect(await saves.read('1')).toMatch(/não encontrado/);
  });
});
