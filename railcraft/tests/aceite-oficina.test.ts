// Ensaios de aceite da oficina e dos arquivos (T06–T08).
import { describe, expect, it } from 'vitest';
import { dist } from '../src/core/math';
import { History } from '../src/editor/history';
import { applyRail, capture, checkRail, longestBridge, snapshotEntry, terrainEntry } from '../src/editor/ops';
import { cloneProject, createDefaultProject, FORMAT_VERSION } from '../src/project/project';
import { buildSim } from '../src/project/runtime';
import { exportProject, parseProject } from '../src/project/validate';
import { resolveAnchor } from '../src/rail/network';
import { poseBack } from '../src/sim/train';
import { MemoryKV, ProjectStore } from '../src/storage/store';
import { OBJECT_BY_ID, placementIssue, SceneObject } from '../src/world/objects';
import { MAX_BRIDGE_SPAN, Rect, Terrain, unionRect } from '../src/world/terrain';

describe('T06 · editar uma via ocupada', () => {
  it('recusa encurtar além do limite e desfaz uma edição válida preservando trem e estações', () => {
    const project = createDefaultProject();
    const sim = buildSim(project);
    const misto = sim.train('misto')!;
    const before = capture(project, sim);
    const headBefore = poseBack(sim.net, misto, 0).pos;

    // Encolher a Linha do Vale até não caber a composição: recusado com explicação.
    const tiny = cloneProject(project.rail);
    tiny.lines[1].points = [
      { x: -60, y: 0, z: 0 },
      { x: -50, y: 0, z: 0 },
      { x: -50, y: 0, z: 10 },
      { x: -60, y: 0, z: 10 },
    ];
    const refused = checkRail(sim, tiny);
    expect(refused.ok).toBe(false);
    expect(refused.issues.some((i) => i.code === 'comprimento' && i.message.includes('Via curta'))).toBe(true);
    // Cancelado: nada mudou.
    expect(project.rail).toEqual(before.rail);
    expect(dist(poseBack(sim.net, misto, 0).pos, headBefore)).toBe(0);

    // Edição válida: alonga uma curva da Linha do Vale.
    const edited = cloneProject(project.rail);
    edited.lines[1].points[1].x += 3;
    edited.lines[1].points[1].z += 4;
    const check = checkRail(sim, edited);
    expect(check.reason).toBeNull();
    const history = new History();
    applyRail(project, sim, edited);
    const after = capture(project, sim);
    history.push(snapshotEntry('Mover ponto', project, sim, before, after, () => {}));

    // Trem e estações continuam na rede nova; mapa (âncoras) e geometria coincidem.
    expect(sim.trains.length).toBe(2);
    expect(misto.path.length).toBeGreaterThan(0);
    expect(sim.stops.length).toBe(project.stops.length);
    for (const stop of sim.stops) {
      const again = resolveAnchor(sim.net, stop.anchor)!;
      expect(again.seg).toBe(stop.pos.seg);
      expect(again.s).toBeCloseTo(stop.pos.s, 6);
    }
    const headOnTrack = sim.net.segments.get(misto.path[misto.path.length - 1].seg)!.path.nearest(poseBack(sim.net, misto, 0).pos);
    expect(headOnTrack.d).toBeLessThan(0.01);

    // Desfazer devolve o traçado e as âncoras.
    expect(history.undo()).toBe('Mover ponto');
    expect(project.rail).toEqual(before.rail);
    expect(dist(poseBack(sim.net, misto, 0).pos, headBefore)).toBeLessThan(0.05);
    history.redo();
    expect(project.rail).toEqual(after.rail);
  });

  it('guarda no máximo 50 operações', () => {
    const history = new History();
    for (let i = 0; i < 70; i += 1) history.push({ label: `op ${i}`, undo: () => {}, redo: () => {} });
    expect(history.size).toBe(50);
    expect(history.undoLabel).toBe('op 69');
  });
});

describe('T07 · água sob a via, fileira de árvores e dois desfazer', () => {
  it('cria ponte válida, recusa vão grande demais e volta ao estado inicial', () => {
    const project = createDefaultProject();
    const sim = buildSim(project);
    const terrain = new Terrain();
    terrain.load(project.terrain);
    terrain.conform(sim.net);
    const initialBase = terrain.base.slice();
    const initialObjects = project.objects.length;
    const spansBefore = longestBridge(terrain, sim);
    const history = new History();

    // Gesto 1: pinta água atravessando a reta sul da Linha da Serra.
    const line = sim.net.lines.get('serra')!;
    const p = line.loop.pointAt(line.length * 0.6);
    let rect: Rect | null = null;
    const strokeBefore = terrain.base.slice();
    for (let k = -3; k <= 3; k += 1) rect = unionRect(rect, terrain.brush('agua', p.x, p.z + k * 4, 9, 1));
    const patchRect = rect!;
    const beforePatch = (() => {
      const t = new Terrain();
      t.base.set(strokeBefore);
      return t.copyRect(patchRect);
    })();
    terrain.conform(sim.net);
    const longest = longestBridge(terrain, sim);
    expect(longest).toBeGreaterThan(8);
    expect(longest).toBeLessThanOrEqual(MAX_BRIDGE_SPAN);
    expect(terrain.isWater(p.x, p.z)).toBe(true);
    history.push(
      terrainEntry('Pintar água', terrain, { rect: patchRect, before: beforePatch, after: terrain.copyRect(patchRect) }, () => terrain.conform(sim.net)),
    );

    // Gesto 2: planta uma fileira de árvores longe da via.
    const snapBefore = capture(project, sim);
    const type = OBJECT_BY_ID.get('arvore')!;
    const row: SceneObject[] = [];
    for (let i = 0; i < 5; i += 1) {
      const x = -20 + i * type.spacing;
      const z = 124;
      expect(placementIssue(type, x, z, 1, sim.net, terrain)).toBeNull();
      row.push({ id: `t${i}`, type: 'arvore', x, z, rot: 0, scale: 1 });
    }
    project.objects.push(...row);
    history.push(snapshotEntry('Plantar fileira', project, sim, snapBefore, capture(project, sim), () => {}));
    expect(project.objects.length).toBe(initialObjects + 5);
    // Em cima da via a peça é recusada com explicação.
    expect(placementIssue(type, p.x, p.z + 60, 1, sim.net, terrain) ?? placementIssue(type, -15, 86, 1, sim.net, terrain)).toContain('espaço do trem');

    // Desfaz os dois gestos.
    expect(history.undo()).toBe('Plantar fileira');
    expect(history.undo()).toBe('Pintar água');
    expect(project.objects.length).toBe(initialObjects);
    expect(Array.from(terrain.base)).toEqual(Array.from(initialBase));
    expect(longestBridge(terrain, sim)).toBeCloseTo(spansBefore, 6);

    // Um lago ao longo da via pediria uma ponte longa demais: aviso antes de confirmar.
    for (let s = 0; s < 120; s += 5) {
      const q = line.loop.pointAt(line.length * 0.55 + s);
      terrain.brush('agua', q.x, q.z, 10, 1);
    }
    terrain.conform(sim.net);
    expect(longestBridge(terrain, sim)).toBeGreaterThan(MAX_BRIDGE_SPAN);
  });
});

describe('T08 · exportar, importar e falhas de arquivo', () => {
  it('reabre um projeto equivalente depois de exportar', () => {
    const project = createDefaultProject();
    const res = parseProject(exportProject(project));
    expect(res.ok).toBe(true);
    if (res.ok) {
      expect(res.project).toEqual(project);
      const sim = buildSim(res.project);
      expect(sim.trains.length).toBe(2);
    }
  });

  it('rejeita JSON incompleto, versão futura e dados fora dos limites', () => {
    const text = exportProject(createDefaultProject());
    const cut = parseProject(text.slice(0, text.length / 2));
    expect(cut.ok).toBe(false);
    if (!cut.ok) expect(cut.error).toContain('incompleto');

    const future = JSON.parse(text);
    future.version = FORMAT_VERSION + 1;
    const fut = parseProject(JSON.stringify(future));
    expect(fut.ok).toBe(false);
    if (!fut.ok) expect(fut.error).toContain('versão mais nova');

    const noRail = JSON.parse(text);
    delete noRail.rail;
    expect(parseProject(JSON.stringify(noRail)).ok).toBe(false);

    const nan = JSON.parse(text);
    nan.rail.lines[0].points[0].x = null;
    expect(parseProject(JSON.stringify(nan)).ok).toBe(false);

    const dangling = JSON.parse(text);
    dangling.stops[0].anchor.track = 'nao-existe';
    const d = parseProject(JSON.stringify(dangling));
    expect(d.ok).toBe(false);
    if (!d.ok) expect(d.error).toContain('via inexistente');

    const many = JSON.parse(text);
    many.objects = Array.from({ length: 5000 }, (_, i) => ({ id: `o${i}`, type: 'rocha', x: 0, z: 0, rot: 0, scale: 1 }));
    expect(parseProject(JSON.stringify(many)).ok).toBe(false);
    expect(parseProject('x'.repeat(4_000_000)).ok).toBe(false);
  });

  it('nenhuma falha de gravação apaga o último salvamento', async () => {
    const kv = new MemoryKV();
    const store = new ProjectStore(kv);
    const first = createDefaultProject();
    first.name = 'Primeira';
    await store.save(first);
    const second = cloneProject(first);
    second.name = 'Segunda';
    await store.save(second);
    expect((await store.load())?.project.name).toBe('Segunda');

    // Falta de espaço: a gravação falha, mas o salvamento anterior continua lá.
    kv.full = true;
    const third = cloneProject(first);
    third.name = 'Terceira';
    await expect(store.save(third)).rejects.toThrow();
    kv.full = false;
    expect((await store.load())?.project.name).toBe('Segunda');

    // Salvamento atual corrompido: recupera a versão anterior.
    kv.data.set('maquete:atual', '{"format":"linha-da-serra","version":1}');
    const recovered = await store.load();
    expect(recovered?.source).toBe('anterior');
    expect(recovered?.project.name).toBe('Primeira');

    // Restaurar a maquete inicial preserva uma cópia do trabalho anterior.
    await store.backup(second, 'Antes de restaurar');
    const backups = await store.backups();
    expect(backups.length).toBe(1);
    expect((await store.loadBackup(backups[0].key))?.name).toBe('Segunda');
  });
});
