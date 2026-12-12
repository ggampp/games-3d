// Pedidos do vídeo: descarrilar em alta velocidade, passageiros e rotas entre estações.
import { describe, expect, it } from 'vitest';
import { createDefaultProject } from '../src/project/project';
import { buildSim } from '../src/project/runtime';
import { DERAIL_LATERAL, Sim } from '../src/sim/sim';
import { seats } from '../src/sim/train';

function run(sim: Sim, seconds: number, until?: () => boolean): number {
  const steps = Math.round(seconds * 60);
  for (let i = 0; i < steps; i += 1) {
    sim.step();
    if (until?.()) return i / 60;
  }
  return seconds;
}

describe('descarrilar em alta velocidade', () => {
  it('sai dos trilhos na curva com o regulador no máximo e volta ao ser recolocado', () => {
    const sim = buildSim(createDefaultProject());
    const tr = sim.train('expresso')!;
    let event: { speed: number } | null = null;
    sim.events.on('derailed', (e) => {
      event = { speed: e.speed };
    });
    sim.command({ type: 'throttle', train: tr.id, value: 1 });
    run(sim, 240, () => tr.derailed);
    expect(tr.derailed).toBe(true);
    expect(event).not.toBeNull();
    expect(event!.speed * 3.6).toBeGreaterThan(60);
    expect(tr.v).toBe(0);
    // Descarrilado, não anda nem com o regulador aberto.
    const head = tr.headS;
    sim.command({ type: 'throttle', train: tr.id, value: 1 });
    run(sim, 5);
    expect(tr.headS).toBe(head);
    // Recolocado, volta a andar.
    sim.command({ type: 'rerail', train: tr.id });
    sim.command({ type: 'throttle', train: tr.id, value: 0.3 });
    run(sim, 10);
    expect(tr.derailed).toBe(false);
    expect(tr.v).toBeGreaterThan(0.5);
  });

  it('não descarrila em velocidade moderada, nem com a opção desligada', () => {
    const calm = buildSim(createDefaultProject());
    const a = calm.train('expresso')!;
    calm.command({ type: 'throttle', train: a.id, value: 0.35 });
    run(calm, 200);
    expect(a.derailed).toBe(false);
    expect(a.odometer).toBeGreaterThan(894);
    expect(a.lateral).toBeLessThan(DERAIL_LATERAL);

    const off = buildSim(createDefaultProject());
    off.derailEnabled = false;
    const b = off.train('expresso')!;
    off.command({ type: 'throttle', train: b.id, value: 1 });
    run(off, 200);
    expect(b.derailed).toBe(false);
    expect(b.odometer).toBeGreaterThan(2000);
  });
});

describe('passageiros', () => {
  it('embarcam com o trem parado na estação, até a lotação, e descem no destino', () => {
    const sim = buildSim(createDefaultProject());
    const tr = sim.train('expresso')!;
    expect(seats(tr)).toBe(42);
    // O trem começa parado na Estação Serra.
    sim.waiting.set('estacao-serra', Array.from({ length: 6 }, () => ({ dest: 'plataforma-b' })));
    run(sim, 6);
    expect(tr.riders.length).toBe(6);
    expect(sim.waiting.get('estacao-serra')!.length).toBeLessThanOrEqual(2);
    // Em movimento ninguém sobe nem desce.
    sim.command({ type: 'throttle', train: tr.id, value: 0.3 });
    run(sim, 8);
    const riding = tr.riders.length;
    expect(tr.v).toBeGreaterThan(0.5);
    expect(riding).toBe(6);
    // O trem de carga não leva passageiros.
    expect(seats(sim.train('misto')!)).toBe(0);
  });

  it('só aparecem com destino a estações do mesmo circuito', () => {
    const sim = buildSim(createDefaultProject());
    run(sim, 180);
    const serra = new Set(['estacao-serra', 'plataforma-b']);
    for (const [origin, list] of sim.waiting) {
      expect(list.length).toBeLessThanOrEqual(12);
      for (const p of list) {
        expect(p.dest).not.toBe(origin);
        expect(serra.has(p.dest)).toBe(serra.has(origin));
      }
    }
    // A Parada do Vale é a única estação do seu circuito: ninguém tem para onde ir.
    expect(sim.waiting.get('parada-vale') ?? []).toEqual([]);
    expect((sim.waiting.get('estacao-serra')?.length ?? 0) + (sim.waiting.get('plataforma-b')?.length ?? 0)).toBeGreaterThan(5);
  });
});

describe('rotas entre estações', () => {
  it('o trem alterna as estações da rota sozinho, alinha as agulhas e entrega passageiros', () => {
    const sim = buildSim(createDefaultProject());
    const tr = sim.train('expresso')!;
    const arrivals: string[] = [];
    const usedLoop = { passing: false, direct: false };
    sim.events.on('stopArrived', (e) => arrivals.push(e.stop.id));
    sim.command({ type: 'route', train: tr.id, route: { id: 'r1', stops: ['estacao-serra', 'plataforma-b'] } });
    for (let i = 0; i < 60 * 60 * 14; i += 1) {
      sim.step();
      if (tr.path.some((d) => d.seg === 'passagem-b:t')) usedLoop.passing = true;
      if (tr.path.some((d) => d.seg === 'serra:m0')) usedLoop.direct = true;
      expect(tr.riders.length).toBeLessThanOrEqual(seats(tr));
      if (arrivals.length >= 7) break;
    }
    // Estação Serra (onde começa), Plataforma B, Estação Serra, ...
    expect(arrivals.slice(0, 6)).toEqual(['estacao-serra', 'plataforma-b', 'estacao-serra', 'plataforma-b', 'estacao-serra', 'plataforma-b']);
    expect(usedLoop).toEqual({ passing: true, direct: true });
    expect(tr.derailed).toBe(false);
    expect(tr.delivered).toBeGreaterThan(0);
    expect(sim.delivered).toBe(tr.delivered);
  });

  it('vai de ré quando a próxima estação ficou para trás, num ramal', () => {
    const project = createDefaultProject();
    project.stops.push({ id: 'armazem', name: 'Armazém', kind: 'estacao', anchor: { track: 'ramal-armazem', at: 0.8 }, wait: 4, side: 1 });
    const sim = buildSim(project);
    const tr = sim.train('expresso')!;
    const arrivals: string[] = [];
    const reversers: number[] = [];
    sim.events.on('stopArrived', (e) => {
      arrivals.push(e.stop.id);
      reversers.push(tr.reverser);
    });
    sim.command({ type: 'route', train: tr.id, route: { id: 'r2', stops: ['armazem', 'estacao-serra'] } });
    run(sim, 60 * 12, () => arrivals.length >= 4);
    expect(arrivals.slice(0, 4)).toEqual(['armazem', 'estacao-serra', 'armazem', 'estacao-serra']);
    // Entra no ramal de frente e volta à estação de ré.
    expect(reversers.slice(0, 4)).toEqual([1, -1, 1, -1]);
    expect(tr.derailed).toBe(false);
  });

  it('avisa quando a estação da rota não é alcançável e larga a rota se as estações somem', () => {
    const sim = buildSim(createDefaultProject());
    const tr = sim.train('expresso')!;
    let blocked = '';
    sim.events.on('routeBlocked', (e) => {
      blocked = e.stop.id;
    });
    // Parada do Vale fica em outro circuito, sem ligação.
    sim.command({ type: 'route', train: tr.id, route: { id: 'r3', stops: ['parada-vale', 'estacao-serra'] } });
    run(sim, 3);
    expect(blocked).toBe('parada-vale');
    expect(tr.routeBlocked).toBe(true);
    sim.setStops(sim.stops.filter((s) => s.id !== 'parada-vale'));
    expect(tr.route).toBeNull();
  });
});
