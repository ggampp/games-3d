// Edição pelo mapa: tamanho do terreno e estações ligadas à via.
import { describe, expect, it } from 'vitest';
import { accommodatePoint, anchorStation, benchIssue, checkRail, syncStations } from '../src/editor/ops';
import { cloneProject, createDefaultProject } from '../src/project/project';
import { buildSim } from '../src/project/runtime';
import { exportProject, parseProject } from '../src/project/validate';
import { pointOf, resolveAnchor } from '../src/rail/network';
import { validateLayout } from '../src/rail/validate';
import { OBJECT_BY_ID, placementIssue } from '../src/world/objects';
import { Terrain, WATER_LEVEL, resizeTerrain } from '../src/world/terrain';

describe('tamanho do terreno', () => {
  it('aumenta a partir do centro mantendo o relevo e sem espalhar a água', () => {
    const project = createDefaultProject();
    const old = new Terrain(project.bench.width, project.bench.depth);
    expect(old.load(project.terrain)).toBe(true);
    const next = resizeTerrain(old, 600, 400, project.seed);
    expect([next.cols, next.rows, next.halfW, next.halfD]).toEqual([301, 201, 300, 200]);
    // O que já existia fica igual, inclusive o lago.
    for (const [x, z] of [[0, 0], [-36, -6], [150, 100], [-190, -140], [120, -60]]) {
      expect(next.baseAt(x, z)).toBeCloseTo(old.baseAt(x, z), 5);
    }
    // A área nova nasce seca, mesmo ao lado do rio que saía pela borda norte.
    let wet = 0;
    for (let x = -296; x <= 296; x += 8) {
      for (let z = -196; z <= 196; z += 8) {
        if ((Math.abs(x) > 204 || Math.abs(z) > 154) && next.baseAt(x, z) < WATER_LEVEL) wet += 1;
      }
    }
    expect(wet).toBe(0);
    // Diminuir corta as bordas e preserva o miolo.
    const small = resizeTerrain(old, 300, 200, project.seed);
    expect(small.baseAt(-36, -6)).toBeCloseTo(old.baseAt(-36, -6), 5);
    expect(small.cols).toBe(151);
  });

  it('recusa diminuir quando via ou peça ficaria de fora e aceita aumentar', () => {
    const project = createDefaultProject();
    expect(benchIssue(project, { width: 600, depth: 400 })).toBeNull();
    expect(benchIssue(project, { width: 600, depth: 450 })).toContain('de 200 a 600 m');
    expect(benchIssue(project, { width: 300, depth: 200 })).toContain('fora do terreno');
    expect(benchIssue(project, { width: 900, depth: 400 })).toContain('de 200 a 800 m');
    // Sem vias perto da borda, o aviso passa a ser das peças.
    const only = cloneProject(project);
    only.rail.lines = [only.rail.lines[1]];
    only.rail.turnouts = [];
    expect(benchIssue(only, { width: 300, depth: 200 })).toMatch(/peças? .*fora do terreno/);
  });

  it('salva e reabre um projeto com outro tamanho de terreno', () => {
    const project = createDefaultProject();
    const terrain = new Terrain(400, 300);
    terrain.load(project.terrain);
    project.bench = { width: 600, depth: 400 };
    project.terrain = resizeTerrain(terrain, 600, 400, project.seed).serialize();
    project.rail.lines[0].points[3].x = 250;
    const res = parseProject(exportProject(project));
    expect(res.ok).toBe(true);
    if (res.ok) {
      expect(res.project.bench).toEqual({ width: 600, depth: 400 });
      const reopened = new Terrain(600, 400);
      expect(reopened.load(res.project.terrain)).toBe(true);
    }
    // O relevo precisa ter o tamanho declarado.
    const broken = JSON.parse(exportProject(project));
    broken.bench = { width: 400, depth: 300 };
    expect(parseProject(JSON.stringify(broken)).ok).toBe(false);
    // Arquivo antigo, sem o campo, vale 400 × 300 m.
    const legacy = JSON.parse(exportProject(createDefaultProject()));
    delete legacy.bench;
    const old = parseProject(JSON.stringify(legacy));
    expect(old.ok && old.project.bench).toEqual({ width: 400, depth: 300 });
  });

  it('valida a via contra os limites do terreno em uso', () => {
    const project = createDefaultProject();
    expect(validateLayout(project.rail, { width: 400, depth: 300 })).toEqual([]);
    const issues = validateLayout(project.rail, { width: 300, depth: 300 });
    expect(issues.some((i) => i.code === 'limite')).toBe(true);
    const sim = buildSim(project);
    const big = new Terrain(600, 400);
    const moved = cloneProject(project.rail);
    moved.lines[0].points[5].x = 230;
    expect(checkRail(sim, moved).issues.some((i) => i.code === 'limite')).toBe(true);
    expect(checkRail(sim, moved, big).issues.some((i) => i.code === 'limite')).toBe(false);
  });
});

describe('estações ligadas à via', () => {
  it('a peça Estação ganha parada e plataforma, que a acompanham e somem com ela', () => {
    const project = createDefaultProject();
    const sim = buildSim(project);
    const terrain = new Terrain();
    terrain.load(project.terrain);
    terrain.conform(sim.net);
    const type = OBJECT_BY_ID.get('estacao')!;
    // Ao norte da Linha do Vale, do lado de fora do laço.
    expect(placementIssue(type, -60, -74, 1, sim.net, terrain)).toBeNull();
    project.objects.push({ id: 'nova', type: 'estacao', x: -60, z: -74, rot: 0, scale: 1 });
    const before = project.stops.length;
    expect(syncStations(project, sim.net)).toBe(true);
    expect(project.stops.length).toBe(before + 1);
    const stop = project.stops.find((s) => s.objectId === 'nova')!;
    expect(stop.kind).toBe('estacao');
    expect(stop.anchor.track).toBe('vale');
    // A plataforma fica do lado do prédio.
    const p = pointOf(sim.net, resolveAnchor(sim.net, stop.anchor)!);
    expect(Math.hypot(p.x + 60, p.z + 74)).toBeLessThan(45);
    expect(stop.side).toBe(-1);
    // A estação original adota a parada que já existia, sem duplicar.
    const serra = project.objects.find((o) => o.type === 'estacao' && o.id !== 'nova')!;
    expect(project.stops.find((s) => s.id === 'estacao-serra')!.objectId).toBe(serra.id);
    expect(syncStations(project, sim.net)).toBe(false);

    // Mover a peça leva a parada junto.
    const at = stop.anchor.at;
    project.objects.find((o) => o.id === 'nova')!.x = -25;
    anchorStation(project, sim.net, 'nova');
    expect(project.stops.find((s) => s.objectId === 'nova')!.anchor.at).not.toBeCloseTo(at, 3);

    // Longe da via, a parada sai; apagar a peça também a remove.
    project.objects.find((o) => o.id === 'nova')!.z = -140;
    project.objects.find((o) => o.id === 'nova')!.x = 150;
    anchorStation(project, sim.net, 'nova');
    expect(project.stops.some((s) => s.objectId === 'nova')).toBe(false);
    project.objects = project.objects.filter((o) => o.id !== serra.id);
    expect(syncStations(project, sim.net)).toBe(true);
    expect(project.stops.some((s) => s.id === 'estacao-serra')).toBe(false);
  });

  it('o catálogo inclui o automóvel', () => {
    expect(OBJECT_BY_ID.get('carro')?.name).toBe('Automóvel');
    const project = createDefaultProject();
    project.objects.push({ id: 'c1', type: 'carro', x: 70, z: 62, rot: 0, scale: 1 });
    expect(parseProject(exportProject(project)).ok).toBe(true);
  });
});

describe('pontos vizinhos acompanham um ponto movido', () => {
  const bench = { width: 400, depth: 300 };

  it('em planta: a curva que ficaria apertada passa a caber, e só os vizinhos mudam', () => {
    const project = createDefaultProject();
    const sim = buildSim(project);
    const rail = cloneProject(project.rail);
    const vale = rail.lines[1];
    vale.points[3].x += 8;
    vale.points[3].z += 2;
    const target = { ...vale.points[3] };
    // Sozinho, o ponto movido deixa a curva abaixo do raio mínimo.
    expect(checkRail(sim, rail).issues.some((i) => i.code === 'raio')).toBe(true);
    const res = accommodatePoint(rail, { owner: 'linha', id: 'vale', index: 3 }, bench, 'planta', project.rail.lines[1].points[3]);
    expect(res.ok).toBe(true);
    expect(res.adjusted).toBeGreaterThan(0);
    expect(checkRail(sim, rail).reason).toBeNull();
    // Os vizinhos foram no mesmo sentido do ponto movido (para leste).
    expect(vale.points[2].x).toBeGreaterThan(project.rail.lines[1].points[2].x);
    expect(vale.points[4].x).toBeGreaterThan(project.rail.lines[1].points[4].x);
    // O ponto do jogador não sai do lugar; os pontos distantes também não.
    expect(vale.points[3]).toEqual(target);
    expect(vale.points[8]).toEqual(project.rail.lines[1].points[8]);
    // A outra linha não é tocada.
    expect(rail.lines[0]).toEqual(project.rail.lines[0]);
  });

  it('não mexe em nada quando o movimento já cabe', () => {
    const project = createDefaultProject();
    const rail = cloneProject(project.rail);
    rail.lines[1].points[1].x += 3;
    rail.lines[1].points[1].z += 4;
    const copy = cloneProject(rail);
    expect(accommodatePoint(rail, { owner: 'linha', id: 'vale', index: 1 }, bench, 'planta', project.rail.lines[1].points[1])).toEqual({ ok: true, adjusted: 0 });
    expect(rail).toEqual(copy);
  });

  it('devolve os vizinhos ao lugar quando nem com ajuda o movimento cabe', () => {
    const project = createDefaultProject();
    const rail = cloneProject(project.rail);
    // Atravessa o laço inteiro: não há ajuste de vizinhos que salve.
    rail.lines[1].points[3] = { x: -150, y: 0, z: -4 };
    const res = accommodatePoint(rail, { owner: 'linha', id: 'vale', index: 3 }, bench, 'planta', project.rail.lines[1].points[3]);
    expect(res.ok).toBe(false);
    rail.lines[1].points.forEach((p, i) => {
      if (i !== 3) expect(p).toEqual(project.rail.lines[1].points[i]);
    });
  });

  it('em altura: subir um ponto suaviza a rampa pelos vizinhos', () => {
    const project = createDefaultProject();
    const sim = buildSim(project);
    const rail = cloneProject(project.rail);
    // Um ponto da reta norte, longe dos desvios.
    rail.lines[0].points[9].y = 5;
    expect(checkRail(sim, rail).issues.some((i) => i.code === 'rampa')).toBe(true);
    const res = accommodatePoint(rail, { owner: 'linha', id: 'serra', index: 9 }, bench, 'altura', project.rail.lines[0].points[9]);
    expect(res.ok).toBe(true);
    expect(res.adjusted).toBeGreaterThan(0);
    expect(rail.lines[0].points[9].y).toBe(5);
    expect(checkRail(sim, rail).issues.some((i) => i.code === 'rampa')).toBe(false);
    // Em altura, a planta não muda.
    rail.lines[0].points.forEach((p, i) => {
      expect([p.x, p.z]).toEqual([project.rail.lines[0].points[i].x, project.rail.lines[0].points[i].z]);
    });
  });

  it('vale também para os pontos de um ramal', () => {
    const project = createDefaultProject();
    const sim = buildSim(project);
    const rail = cloneProject(project.rail);
    const ramal = rail.turnouts[1];
    ramal.points![2] = { x: 150, y: 0, z: 44 };
    const before = checkRail(sim, rail).issues.filter((i) => i.code === 'raio').length;
    const res = accommodatePoint(rail, { owner: 'ramal', id: ramal.id, index: 2 }, bench, 'planta', project.rail.turnouts[1].points![2]);
    if (before > 0) expect(res.ok ? checkRail(sim, rail).issues.some((i) => i.code === 'raio') : true).toBe(!res.ok);
    expect(ramal.points![2]).toEqual({ x: 150, y: 0, z: 44 });
  });
});
