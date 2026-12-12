// Ensaios de aceite do plano que dependem só da simulação (T01–T05 e T10).
import { describe, expect, it } from 'vitest';
import { FixedClock, STEP } from '../src/core/clock';
import { dist, Vec3 } from '../src/core/math';
import { createDefaultProject, Project } from '../src/project/project';
import { buildSim } from '../src/project/runtime';
import { buildNetwork } from '../src/rail/network';
import { RAIL_LIMITS } from '../src/rail/layout';
import { Sim } from '../src/sim/sim';
import { createTrain, interiorNodes, moveTrain, placeTrain, poseBack, Train, vehicleOffsets } from '../src/sim/train';

function axles(sim: Sim, tr: Train): Vec3[] {
  const out: Vec3[] = [];
  for (const v of vehicleOffsets(tr)) {
    out.push(poseBack(sim.net, tr, v.front).pos, poseBack(sim.net, tr, v.rear).pos);
  }
  return out;
}

function flatProject(): Project {
  const project = createDefaultProject();
  // Circuito plano de 180 m de raio aproximado, para ensaios de frenagem.
  const points: Vec3[] = [];
  for (let i = 0; i < 16; i += 1) {
    const a = (i / 16) * Math.PI * 2;
    points.push({ x: Math.cos(a) * 150, y: 0, z: Math.sin(a) * 110 });
  }
  project.rail = { lines: [{ id: 'plana', name: 'Plana', points }], turnouts: [] };
  project.stops = [];
  project.trains = [{ ...project.trains[0], lineId: 'plana', anchor: { track: 'plana', at: 0.1 } }];
  return project;
}

describe('T01 · distância uniforme em curva com pontos irregulares', () => {
  // Pontos de controle muito desiguais, alguns quase colados.
  const points: Vec3[] = [
    { x: -120, y: 0, z: 60 },
    { x: -118, y: 0, z: 61 },
    { x: -40, y: 0, z: 70 },
    { x: 60, y: 0, z: 66 },
    { x: 61.5, y: 0, z: 65.8 },
    { x: 140, y: 0, z: 20 },
    { x: 120, y: 1.5, z: -60 },
    { x: 20, y: 2, z: -80 },
    { x: 18, y: 2, z: -80.2 },
    { x: -90, y: 0.5, z: -70 },
    { x: -150, y: 0, z: -10 },
  ];
  const net = buildNetwork({ lines: [{ id: 'l', name: 'L', points }], turnouts: [] });
  const L = net.lines.get('l')!.length;
  const speed = 14;

  function run(frameDt: number): { travelled: number[]; maxJump: number; steps: number } {
    const tr = createTrain('t', 'T', { loco: 'serra', cars: ['passageiros', 'passageiros'], livery: 'creme-vinho' }, 'l');
    placeTrain(net, tr, { seg: 'l:m0', s: 50 }, 1);
    const clock = new FixedClock();
    clock.paused = false;
    const travelled: number[] = [];
    let total = 0;
    let maxJump = 0;
    let prev = poseBack(net, tr, 0).pos;
    const totalSteps = Math.ceil((10 * L) / (speed * STEP));
    let steps = 0;
    while (steps < totalSteps) {
      const n = Math.min(clock.advance(frameDt), totalSteps - steps);
      for (let i = 0; i < n; i += 1) {
        total += moveTrain(net, tr, speed * STEP);
        const p = poseBack(net, tr, 0).pos;
        maxJump = Math.max(maxJump, Math.abs(dist(p, prev) - speed * STEP));
        prev = p;
        steps += 1;
        travelled.push(total);
      }
    }
    return { travelled, maxJump, steps };
  }

  it('dá a mesma distância a 30 e a 60 quadros por segundo, sem salto na emenda', () => {
    const a = run(1 / 60);
    const b = run(1 / 30);
    expect(a.steps).toBe(b.steps);
    for (const k of [100, 5000, a.steps - 1]) expect(Math.abs(a.travelled[k] - b.travelled[k])).toBeLessThan(0.1);
    expect(Math.abs(a.travelled[a.steps - 1] - a.steps * speed * STEP)).toBeLessThan(0.1);
    expect(a.travelled[a.steps - 1]).toBeGreaterThanOrEqual(10 * L - 0.5);
    // Deslocamento por passo constante, inclusive ao cruzar a emenda do circuito.
    expect(a.maxJump).toBeLessThan(0.004);
    expect(b.maxJump).toBeLessThan(0.004);
  });
});

describe('T02 · agulha bloqueada com o trem sobre ela', () => {
  it('recusa a mudança e leva todos os carros pela mesma ligação', () => {
    const sim = buildSim(createDefaultProject());
    const tr = sim.train('expresso')!;
    // Recoloca o trem antes de J1 e alinha a passagem.
    placeTrain(sim.net, tr, { seg: 'serra:m2', s: sim.net.segments.get('serra:m2')!.length - 5 }, 1);
    sim.command({ type: 'switch', node: 'passagem-b:in', state: 1 });
    sim.flush();
    const j1 = sim.net.nodes.get('passagem-b:in');
    expect(j1?.type === 'switch' && j1.state).toBe(1);

    const blocked: string[] = [];
    sim.events.on('switchBlocked', (e) => blocked.push(e.text));
    const used = new Set<string>();
    sim.command({ type: 'throttle', train: tr.id, value: 0.6 });
    let tried = false;
    for (let i = 0; i < 60 * 90; i += 1) {
      sim.step();
      for (const d of tr.path) used.add(d.seg);
      const last = tr.path[tr.path.length - 1];
      if (!tried && last.seg === 'passagem-b:t' && tr.headS > 30) {
        tried = true;
        expect(interiorNodes(sim.net, tr)).toContain('passagem-b:in');
        sim.command({ type: 'switch', node: 'passagem-b:in', state: 0 });
        sim.flush();
        expect(j1?.type === 'switch' && j1.state).toBe(1);
      }
      if (tried && !tr.path.some((d) => d.seg === 'passagem-b:t') && tr.path.length === 1) break;
    }
    expect(tried).toBe(true);
    expect(blocked.length).toBe(1);
    expect(blocked[0]).toContain('bloqueada');
    // O trecho direto entre J1 e J2 nunca foi ocupado.
    expect(used.has('passagem-b:t')).toBe(true);
    expect(used.has('serra:m0')).toBe(false);
    // Depois que a cauda saiu, a agulha volta a aceitar comando.
    expect(sim.lockedBy('passagem-b:in')).toBeNull();
    sim.command({ type: 'switch', node: 'passagem-b:in', state: 0 });
    sim.flush();
    expect(j1?.type === 'switch' && j1.state).toBe(0);
  });
});

describe('T03 · ramal: entrar, parar antes do batente e sair de ré', () => {
  it('nenhum eixo passa do batente nem troca de trecho aos saltos', () => {
    const sim = buildSim(createDefaultProject());
    const tr = sim.train('expresso')!;
    const ramal = sim.net.segments.get('ramal-armazem:t')!;
    const batente = sim.net.nodes.get('ramal-armazem:end')!.pos;
    sim.command({ type: 'switch', node: 'ramal-armazem:in', state: 1 });
    sim.command({ type: 'throttle', train: tr.id, value: 0.7 });
    let reached = false;
    sim.events.on('bufferReached', () => {
      reached = true;
    });

    let prev = axles(sim, tr);
    let maxStep = 0;
    const check = (): void => {
      const now = axles(sim, tr);
      for (let i = 0; i < now.length; i += 1) maxStep = Math.max(maxStep, dist(now[i], prev[i]));
      prev = now;
      const last = tr.path[tr.path.length - 1];
      if (last.seg === ramal.id) expect(tr.headS).toBeLessThanOrEqual(ramal.length - RAIL_LIMITS.bufferMargin + 0.05);
    };

    for (let i = 0; i < 60 * 120 && !reached; i += 1) {
      sim.step();
      check();
    }
    expect(reached).toBe(true);
    expect(tr.v).toBe(0);
    const head = poseBack(sim.net, tr, 0).pos;
    expect(dist(head, batente)).toBeGreaterThan(RAIL_LIMITS.bufferMargin - 0.1);
    expect(dist(head, batente)).toBeLessThan(RAIL_LIMITS.bufferMargin + 0.3);
    // O trem coube inteiro no ramal: a agulha já está livre e pode voltar para a linha.
    expect(sim.lockedBy('ramal-armazem:in')).toBeNull();

    // Inverter exige regulador zerado.
    const texts: string[] = [];
    sim.events.on('reverser', (e) => texts.push(e.text));
    sim.command({ type: 'reverser', train: tr.id, value: -1 });
    sim.flush();
    expect(tr.reverser).toBe(1);
    sim.command({ type: 'throttle', train: tr.id, value: 0 });
    sim.command({ type: 'reverser', train: tr.id, value: -1 });
    sim.command({ type: 'throttle', train: tr.id, value: 0.5 });
    sim.flush();
    expect(tr.reverser).toBe(-1);

    // Recuo parcial, nova inversão ainda sobre a agulha, depois sai de vez.
    let over = 0;
    for (let i = 0; i < 60 * 60 && over < 90; i += 1) {
      sim.step();
      check();
      if (interiorNodes(sim.net, tr).includes('ramal-armazem:in')) over += 1;
    }
    expect(over).toBe(90);
    expect(tr.v).toBeLessThan(0);
    sim.command({ type: 'throttle', train: tr.id, value: 0 });
    sim.command({ type: 'brake', train: tr.id, value: 1 });
    for (let i = 0; i < 60 * 30 && tr.v !== 0; i += 1) {
      sim.step();
      check();
    }
    expect(tr.v).toBe(0);
    expect(sim.lockedBy('ramal-armazem:in')).toBe(tr);
    sim.command({ type: 'brake', train: tr.id, value: 0 });
    sim.command({ type: 'reverser', train: tr.id, value: 1 });
    sim.command({ type: 'throttle', train: tr.id, value: 0.4 });
    for (let i = 0; i < 60 * 8; i += 1) {
      sim.step();
      check();
    }
    expect(tr.v).toBeGreaterThanOrEqual(0);
    sim.command({ type: 'throttle', train: tr.id, value: 0 });
    sim.command({ type: 'brake', train: tr.id, value: 1 });
    for (let i = 0; i < 60 * 40 && tr.v !== 0; i += 1) {
      sim.step();
      check();
    }
    sim.command({ type: 'brake', train: tr.id, value: 0 });
    sim.command({ type: 'reverser', train: tr.id, value: -1 });
    sim.command({ type: 'throttle', train: tr.id, value: 0.6 });
    for (let i = 0; i < 60 * 120; i += 1) {
      sim.step();
      check();
      if (!tr.path.some((d) => d.seg === ramal.id)) break;
    }
    expect(tr.path.some((d) => d.seg === ramal.id)).toBe(false);
    // Agulha liberada depois que a cauda (aqui, a cabeça em recuo) saiu.
    for (let i = 0; i < 60 * 20 && sim.lockedBy('ramal-armazem:in'); i += 1) sim.step();
    expect(sim.lockedBy('ramal-armazem:in')).toBeNull();
    // Nenhum eixo andou mais que a velocidade máxima permite num passo.
    expect(maxStep).toBeLessThan(tr.loco.maxSpeed * STEP + 0.02);
  });
});

describe('T04 · parada programada a 100 m, a 36 km/h', () => {
  it('para a menos de 1 m do alvo e espera 8 s simulados', () => {
    const project = flatProject();
    const sim = buildSim(project);
    const tr = sim.train('expresso')!;
    const L = sim.net.lines.get('plana')!.length;
    // Leva o trem a 36 km/h e mantém.
    tr.v = 10;
    sim.command({ type: 'throttle', train: tr.id, value: 0.2 });
    sim.command({ type: 'assist', train: tr.id, value: true });
    sim.flush();
    const headS = tr.headS;
    const seg = sim.net.segments.get(tr.path[tr.path.length - 1].seg)!;
    const at = ((seg.lineS0 + headS + 100) % L) / L;
    sim.setStops([{ id: 'p1', name: 'Parada', kind: 'parada', anchor: { track: 'plana', at }, wait: 8 }]);
    const target = sim.net.segments.get(sim.stops[0].pos.seg)!.path.pointAt(sim.stops[0].pos.s);

    let arrivedAt = -1;
    let departedAt = -1;
    let error = NaN;
    sim.events.on('stopArrived', (e) => {
      arrivedAt = sim.steps;
      error = e.error;
    });
    sim.events.on('stopDeparted', () => {
      departedAt = sim.steps;
    });

    const clock = new FixedClock();
    clock.paused = false;
    let pausedOnce = false;
    for (let frame = 0; frame < 60 * 80 && departedAt < 0; frame += 1) {
      // Pausa de 3 s reais no meio da espera: a contagem não anda.
      if (arrivedAt >= 0 && !pausedOnce && sim.steps > arrivedAt + 120) {
        pausedOnce = true;
        clock.paused = true;
        for (let k = 0; k < 180; k += 1) expect(clock.advance(1 / 60)).toBe(0);
        clock.paused = false;
      }
      const n = clock.advance(1 / 60);
      for (let i = 0; i < n; i += 1) sim.step();
    }
    expect(arrivedAt).toBeGreaterThan(0);
    expect(pausedOnce).toBe(true);
    expect(Math.abs(error)).toBeLessThan(1);
    expect(dist(poseBack(sim.net, tr, 0).pos, target)).toBeLessThan(1);
    expect(Math.abs(departedAt - arrivedAt - 8 * 60)).toBeLessThanOrEqual(1);
    // Partida automática retoma o regulador.
    expect(tr.throttle).toBeGreaterThan(0);
  });

  it('o freio manual durante a espera cancela a partida automática', () => {
    const sim = buildSim(flatProject());
    const tr = sim.train('expresso')!;
    const L = sim.net.lines.get('plana')!.length;
    tr.v = 8;
    sim.command({ type: 'throttle', train: tr.id, value: 0.2 });
    sim.command({ type: 'assist', train: tr.id, value: true });
    sim.flush();
    const seg = sim.net.segments.get(tr.path[tr.path.length - 1].seg)!;
    sim.setStops([
      { id: 'p1', name: 'Parada', kind: 'parada', anchor: { track: 'plana', at: ((seg.lineS0 + tr.headS + 90) % L) / L }, wait: 8 },
    ]);
    let auto: boolean | null = null;
    sim.events.on('stopArrived', () => sim.command({ type: 'brake', train: tr.id, value: 0.5 }));
    sim.events.on('stopDeparted', (e) => {
      auto = e.auto;
    });
    for (let i = 0; i < 60 * 60 && auto === null; i += 1) sim.step();
    expect(auto).toBe(false);
    expect(tr.throttle).toBe(0);
    expect(tr.v).toBe(0);
  });
});

describe('T05 · dois trens com comandos independentes', () => {
  it('frear um não afeta o outro e pausar preserva posições e velocidades', () => {
    const sim = buildSim(createDefaultProject());
    const a = sim.train('expresso')!;
    const b = sim.train('misto')!;
    sim.command({ type: 'throttle', train: a.id, value: 0.8 });
    sim.command({ type: 'throttle', train: b.id, value: 0.3 });
    for (let i = 0; i < 60 * 15; i += 1) sim.step();
    expect(a.throttle).toBe(0.8);
    expect(b.throttle).toBe(0.3);
    expect(a.v).toBeGreaterThan(b.v);
    expect(b.v).toBeGreaterThan(0.5);

    sim.command({ type: 'throttle', train: a.id, value: 0 });
    sim.command({ type: 'brake', train: a.id, value: 1 });
    const vb = b.v;
    for (let i = 0; i < 60 * 30 && a.v > 0; i += 1) sim.step();
    expect(a.v).toBe(0);
    expect(b.v).toBeGreaterThanOrEqual(vb - 0.01);
    expect(b.brake).toBe(0);

    // Pausa: nenhum passo é executado, nada muda.
    const clock = new FixedClock();
    clock.paused = true;
    const snap = JSON.stringify([a.path, a.headS, a.v, b.path, b.headS, b.v]);
    for (let k = 0; k < 600; k += 1) {
      const n = clock.advance(1 / 60);
      for (let i = 0; i < n; i += 1) sim.step();
    }
    expect(JSON.stringify([a.path, a.headS, a.v, b.path, b.headS, b.v])).toBe(snap);
    // Ao retomar, o segundo trem segue com a mesma velocidade.
    clock.paused = false;
    const n = clock.advance(1 / 60);
    expect(n).toBe(1);
  });
});

describe('T10 · relógio com aba oculta e tempo acelerado', () => {
  it('descarta o intervalo oculto e dobra os passos em 2×', () => {
    const clock = new FixedClock();
    clock.paused = false;
    clock.scale = 2;
    let steps = 0;
    for (let k = 0; k < 60; k += 1) steps += clock.advance(1 / 60);
    expect(steps).toBe(120);
    // Aba volta depois de 40 s: nenhum avanço oculto.
    expect(clock.advance(40)).toBe(0);
    expect(clock.advance(1 / 60)).toBe(2);
    clock.scale = 0.5;
    steps = 0;
    for (let k = 0; k < 60; k += 1) steps += clock.advance(1 / 60);
    expect(steps).toBe(30);
  });
});
