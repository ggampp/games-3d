import { syncTrainDefs } from '../src/editor/ops';
import { MemoryKV, ProjectStore } from '../src/storage/store';
import { describe, expect, it } from 'vitest';
import { createDefaultProject } from '../src/project/project';
import { buildSim } from '../src/project/runtime';
import { validateProjectData } from '../src/project/validate';
import { BlockTable } from '../src/sim/blocks';

function shared() {
  const p = createDefaultProject();
  p.trains[0].lineId = 'vale';
  p.trains[0].anchor = { track: 'vale', at: 0.56 };
  return p;
}

describe('T09 · circulação compartilhada', () => {
  it('protege os dois sentidos e libera a via após recuo', () => {
    const sim = buildSim(shared());
    const [a, b] = sim.trains;
    a.reverser = -1;
    a.throttle = b.throttle = 0.35;
    sim.derailEnabled = false;
    const table = new BlockTable();
    for (let i = 0; i < 3600; i++) {
      sim.step();
      if (!table.reset(sim.net, sim.trains)) throw Error('Bloco ocupado por dois trens');
    }
    expect(sim.waitingFor.size).toBeGreaterThan(0);
    expect(Math.abs(a.v) + Math.abs(b.v)).toBeLessThan(0.01);
    const before = b.odometer;
    a.reverser = 1;
    for (let i = 0; i < 1800; i++) sim.step();
    expect(b.odometer).toBeGreaterThan(before + 20);
  });
  it('aceita via compartilhada e rejeita sobreposição ou posição em outra linha', () => {
    const p = shared();
    expect(validateProjectData(p).ok).toBe(true);
    p.trains[0].anchor = p.trains[1].anchor;
    expect(validateProjectData(p).ok).toBe(false);
    p.trains[0].lineId = 'serra';
    expect(validateProjectData(p).ok).toBe(false);
  });
  it('recusa IDs ambíguos e modelos inválidos', () => {
    const p = shared();
    p.objects[0].id = p.objects[1].id;
    expect(validateProjectData(p).ok).toBe(false);
    const q = shared();
    q.trains[0].consist.loco = 'constructor';
    expect(validateProjectData(q).ok).toBe(false);
  });
});

it('restaura as agulhas e mantém a última gravação válida após erro', async () => {
  const store = new ProjectStore(new MemoryKV());
  const p = createDefaultProject();
  const sim = buildSim(p);
  sim.net.switches[0].state = 1;
  syncTrainDefs(p, sim);
  const one = store.save(p);
  p.name = 'Segunda versão';
  await Promise.all([one, store.save(p)]);
  p.trains[1].id = p.trains[0].id;
  await expect(store.save(p)).rejects.toThrow();
  const saved = (await store.load())!.project;
  expect(saved.name).toBe('Segunda versão');
  expect(buildSim(saved).net.switches[0].state).toBe(1);
});
