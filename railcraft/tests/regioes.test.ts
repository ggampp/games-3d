import { OperationCard } from '../src/game/card';
import { MemoryKV, ProjectStore } from '../src/storage/store';
import { it, expect } from 'vitest';
import { createRegion } from '../src/project/project';
import { buildSim } from '../src/project/runtime';
import { validateProjectData } from '../src/project/validate';

it.each(['porto','chapada'] as const)('valida, salva e percorre a região %s', (id) => {
  const p = createRegion(id);
  p.env.cycle = true;
  p.env.weather = 'chuva';
  const result = validateProjectData(JSON.parse(JSON.stringify(p)));
  if (!result.ok) throw Error(result.error);
  expect(result.warnings).toEqual([]);
  expect(result.project).toEqual(p);
  const sim = buildSim(p);
  for (const tr of sim.trains) tr.throttle = 0.18;
  for (let i = 0; i < 7200; i++) sim.step();
  for (const tr of sim.trains) {
    expect(tr.odometer).toBeGreaterThan(200);
    expect(tr.derailed).toBe(false);
  }
});

it('completa o cartão de passageiros no Porto e permite repetir', () => {
  const p = createRegion('porto');
  p.trains[0].routeId = p.routes[0].id;
  const sim = buildSim(p);
  const card = new OperationCard();
  card.reset(true);
  for (let i = 0; i < 18000 && !card.done; i++) {
    sim.step();
    card.update(sim, sim.trains[0]);
  }
  expect(card.done).toBe(true);
  expect(sim.trains[0].delivered).toBeGreaterThan(0);
  card.reset();
  expect(card.step).toBe(0);
});

it('preserva o instantâneo durante gravações e mostra as linhas na miniatura', async () => {
  const store = new ProjectStore(new MemoryKV());
  const p = createRegion('porto');
  const saving = store.save(p);
  p.trains[0].name = 'Alterado durante gravação';
  await saving;
  expect((await store.load())?.project.trains[0].name).toBe('Litorâneo');
  await store.backup(p, 'Teste');
  const [entry] = await store.backups();
  expect(entry.preview?.match(/M/g)).toHaveLength(2);
  expect((await store.loadBackup(entry.key))?.region).toBe('porto');
});
