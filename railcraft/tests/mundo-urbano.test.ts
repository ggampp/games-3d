import { beforeEach, describe, expect, it } from 'vitest';
import { DAY } from '../src/mundo/catalogo';
import { World } from '../src/mundo/gera';
import { inTown, padHits, toLocal, toWorld } from '../src/mundo/ruas';
import { check } from '../src/mundo/salvos';
import { BlockPlan, Sim } from '../src/mundo/sim';
import { WORKS, WorkKind, levelOf } from '../src/mundo/urbano';

// A obra mexe no terreno: cada teste parte de uma cópia limpa das alturas.
const world = new World(1927).buildSync();
const chao = world.grid.slice();
beforeEach(() => world.grid.set(chao));
const novo = (free = true): Sim => {
  const s = new Sim(world);
  s.free = free;
  return s;
};
const run = (s: Sim, sec: number): void => {
  for (let i = 0; i < sec * 30; i += 1) s.step();
};
/** Terreno livre encostado na cidade em que a obra é aceita. */
function livre(sim: Sim, city: number, kind: WorkKind): BlockPlan {
  const c = world.cities[city];
  for (let a = 0; a < 6.28; a += 0.12) for (const k of [0.95, 1.1, 1.25]) {
    const p = sim.planBlock(c.x + Math.sin(a) * c.radius * k, c.z + Math.cos(a) * c.radius * k, kind);
    if (p.ok && p.fresh && p.city === c) return p;
  }
  throw new Error('sem terreno');
}
/** Uma quadra comum da cidade. */
function quadra(sim: Sim, city: number, kind: WorkKind, skip = 0): BlockPlan {
  let n = skip;
  for (const b of sim.plans[city].blocks) if (!b.fixed) {
    const p = sim.planBlock(b.x, b.z, kind);
    if (p.ok && !p.fresh && n-- <= 0) return p;
  }
  throw new Error('sem quadra');
}

describe('obras na cidade', () => {
  it('todas as cidades têm terreno para crescer, encostado nas ruas', () => {
    const sim = novo();
    for (const c of world.cities) {
      const p = livre(sim, c.id, 'casas');
      const g = sim.plans[c.id].grid;
      expect(g.has.has(`${p.i},${p.j}`)).toBe(false);
      expect([[1, 0], [-1, 0], [0, 1], [0, -1]].some(([a, b]) => g.has.has(`${p.i + a},${p.j + b}`))).toBe(true);
      const [u, v] = toLocal(c, p.x, p.z);
      expect(u).toBeCloseTo(p.i * g.px, 5);
      expect(v).toBeCloseTo(p.j * g.pz, 5);
    }
  });

  it('bairro novo aplaina o chão, abre ruas, ergue casas aos poucos e traz moradores', () => {
    const sim = novo();
    const c = world.cities[0];
    const p = livre(sim, 0, 'casas');
    const antes = { pop: sim.cities[0].pop, limit: sim.limit(0), ruas: sim.plans[0].streets.length, lotes: sim.plans[0].lots.length };
    expect(sim.buildBlock(p)).toBe(true);
    const g = sim.plans[0].grid;
    for (const a of [-0.5, 0, 0.5]) for (const b of [-0.5, 0, 0.5]) expect(world.height(...toWorld(c, (p.i + a) * g.px, (p.j + b) * g.pz))).toBeCloseTo(c.y, 1);
    expect(sim.plans[0].streets.length).toBeGreaterThan(antes.ruas);
    expect(sim.limit(0)).toBe(antes.limit + sim.unit(0));
    const pe = (): number => sim.plans[0].lots.filter((l, i) => l.born !== undefined && sim.lotStanding(0, i)).length;
    expect(pe()).toBe(0);
    run(sim, DAY * 0.3);
    const meio = pe();
    expect(meio).toBeGreaterThan(0);
    run(sim, DAY * 0.4);
    expect(pe()).toBe(sim.plans[0].lots.length - antes.lotes);
    expect(pe()).toBeGreaterThan(meio);
    run(sim, DAY * 8);
    expect(sim.cities[0].coming).toBe(0);
    expect(sim.cities[0].pop).toBeGreaterThanOrEqual(antes.pop + sim.unit(0) - 1);
  });

  it('reforma troca a quadra; igreja, prefeitura e obra repetida são recusadas', () => {
    const sim = novo();
    // A primeira vila ainda não tem gente para prédio; a vizinha, sim.
    expect(sim.planBlock(sim.plans[0].blocks.find((b) => !b.fixed)!.x, sim.plans[0].blocks.find((b) => !b.fixed)!.z, 'predios').error).toMatch(/12 mil/);
    const p = quadra(sim, 1, 'predios', 3);
    expect(sim.buildBlock(p)).toBe(true);
    const cell = `${p.i},${p.j}`;
    run(sim, DAY * 0.7);
    const vivos = sim.plans[1].lots.filter((l, i) => l.cell === cell && sim.lotStanding(1, i));
    expect(vivos.length).toBeGreaterThan(3);
    expect(vivos.every((l) => l.type.startsWith('predio'))).toBe(true);
    expect(sim.planBlock(p.x, p.z, 'predios').error).toMatch(/já é de prédios/);
    const c = world.cities[0];
    expect(sim.planBlock(c.x, c.z, 'praca').error).toMatch(/já serve/);
  });

  it('praça acalma, comércio rende e atrai, casa abre espaço; torre pede cidade grande', () => {
    const sim = novo();
    expect(livre(sim, 0, 'praca').homes).toBe(0);
    sim.buildBlock(livre(sim, 0, 'praca'));
    expect(sim.effect(0).calm).toBeGreaterThan(0.04);
    const d = sim.demand(0);
    sim.buildBlock(livre(sim, 0, 'comercio'));
    expect(sim.demand(0)).toBeGreaterThan(d);
    expect(sim.rent(0)).toBeGreaterThan(0);
    const c = world.cities[0];
    expect(sim.planBlock(c.x + c.radius, c.z, 'torres').error).toMatch(/80 mil/);
    expect(livre(sim, 2, 'torres').ok).toBe(true);
    const caixa = sim.money;
    run(sim, DAY);
    expect(sim.history[sim.history.length - 1].rent).toBeGreaterThan(0);
    expect(sim.money).toBeGreaterThan(caixa - sim.upkeep().total);
  });

  it('com obras a vila vira cidade, com prêmio uma vez só', () => {
    const sim = novo();
    const nivel: number[] = [];
    sim.events.on('level', (e) => nivel.push(e.level));
    expect(levelOf(sim.cities[1].pop)).toBe(0);
    for (let k = 0; k < 14 && !nivel.length; k += 1) {
      sim.buildBlock(quadra(sim, 1, 'predios'));
      run(sim, DAY * 2);
    }
    expect(nivel).toEqual([1]);
    expect(sim.cities[1].pop).toBeGreaterThanOrEqual(20_000);
    run(sim, DAY * 2);
    expect(nivel).toEqual([1]);
  });

  it('a cidade pede obra, e construir o que ela pediu paga o prêmio', () => {
    const sim = novo();
    sim.cities[0].connected = true;
    const s1 = sim.buildStation(sim.planStation(world.cities[0].x, world.cities[0].z + 150, 0, 0))!;
    const s2 = sim.buildStation(sim.planStation(world.cities[1].x, world.cities[1].z + 150, 0, 0))!;
    void [s1, s2];
    let c = null as ReturnType<Sim['offerContract']>;
    // Sem trem a rede não tem cidade ligada: a oferta é sorteada direto.
    for (let i = 0; i < 60 && c?.need !== 'praca'; i += 1) {
      if (c) sim.dropContract(c.id);
      c = (sim as unknown as { offerWork(q: unknown): typeof c }).offerWork(world.cities[0]);
    }
    expect(c!.kind).toBe('obra');
    expect(sim.acceptContract(c!.id)).toBeNull();
    const caixa = sim.money;
    for (let i = 0; i < c!.people; i += 1) sim.buildBlock(livre(sim, 0, 'praca'));
    run(sim, 2);
    expect(c!.state).toBe('feito');
    expect(sim.money).toBe(caixa + c!.reward);
  });

  it('bairro abraça a estação da beira sem pôr casa em cima dela', () => {
    const sim = novo();
    const c = world.cities[0];
    let st = null as ReturnType<Sim['buildStation']>;
    for (let a = 0; a < 6.28 && !st; a += 0.2) {
      const p = sim.planStation(c.x + Math.sin(a) * c.radius * 1.12, c.z + Math.cos(a) * c.radius * 1.12, 0, 0);
      if (p.ok && p.front && !inTown(c, sim.plans[0], p.x, p.z)) st = sim.buildStation(p);
    }
    expect(st).not.toBeNull();
    const p = sim.planBlock(st!.x, st!.z, 'casas');
    if (p.ok) {
      sim.buildBlock(p);
      run(sim, DAY * 0.6);
      sim.plans[0].lots.forEach((l, i) => {
        if (sim.lotStanding(0, i)) expect(padHits(sim.pad(st!), l)).toBe(false);
      });
    } else expect(p.error).toMatch(/ferrovia|lugar/);
  });

  it('bairro novo não passa por cima de estação solta, fora do alinhamento das ruas', () => {
    const sim = novo();
    const c = world.cities[0];
    const livres: BlockPlan[] = [];
    for (let a = 0; a < 6.28; a += 0.12) {
      const p = sim.planBlock(c.x + Math.sin(a) * c.radius * 1.1, c.z + Math.cos(a) * c.radius * 1.1, 'casas');
      if (p.ok && p.fresh) livres.push(p);
    }
    let caso: BlockPlan | undefined;
    for (const p of livres) {
      const q = Math.atan2(p.x - c.x, p.z - c.z);
      const s = sim.planStation(p.x + Math.sin(q) * 95, p.z + Math.cos(q) * 95, c.rot + 0.6, 0);
      if (!s.ok || s.front !== undefined) continue;
      const g = sim.plans[0].grid;
      const cell = { x: p.x, z: p.z, rot: c.rot, hw: (g.px + g.sw) / 2, hd: (g.pz + g.sw) / 2 };
      if (!padHits(sim.pad(s), cell as never)) continue;
      sim.buildStation(s);
      caso = p;
      break;
    }
    expect(caso).toBeDefined();
    const depois = sim.planBlock(caso!.x, caso!.z, 'casas');
    expect([depois.i, depois.j]).toEqual([caso!.i, caso!.j]);
    expect(depois.ok).toBe(false);
    expect(depois.error).toMatch(/no caminho das ruas novas/);
    expect(livre(sim, 0, 'casas').ok).toBe(true);
  });

  it('salvar e abrir refaz bairros, chão e prédios; salvo antigo abre sem obras', () => {
    const sim = novo();
    for (const w of WORKS.filter((q) => q.id !== 'torres' && q.id !== 'predios')) sim.buildBlock(livre(sim, 3, w.id));
    sim.buildBlock(quadra(sim, 3, 'predios'));
    run(sim, DAY * 0.4);
    const json = JSON.parse(JSON.stringify(sim.toJSON()));
    const altura = world.grid.slice();
    world.grid.set(chao);
    const de = new Sim(world);
    de.load(json);
    expect(de.plans[3].lots.length).toBe(sim.plans[3].lots.length);
    expect(de.plans[3].lots.map((_, i) => de.lotStanding(3, i))).toEqual(sim.plans[3].lots.map((_, i) => sim.lotStanding(3, i)));
    expect(de.effect(3)).toEqual(sim.effect(3));
    expect(world.grid.every((h, i) => Math.abs(h - altura[i]) < 1e-3)).toBe(true);
    expect(de.toJSON().works).toEqual(json.works);
    delete json.works;
    for (const c of json.cities) {
      delete c.level;
      delete c.coming;
    }
    json.gone = json.gone.map(() => []);
    const velho = new Sim(world);
    velho.load(json);
    expect(velho.works.length).toBe(0);
    expect(velho.cities[3].level).toBe(levelOf(velho.cities[3].pop));
    expect(typeof check({ format: 'x' })).toBe('string');
  });
});
