import { describe, expect, it } from 'vitest';
import { createDefaultProject } from '../src/project/project';
import { buildNetwork, resolveAnchor } from '../src/rail/network';
import { validateLayout } from '../src/rail/validate';
import { minRadius } from '../src/rail/curve';
import { consistLength } from '../src/sim/catalog';
import { Terrain, bridgeSpans } from '../src/world/terrain';

describe('maquete inicial', () => {
  const project = createDefaultProject();
  const net = buildNetwork(project.rail);

  it('segue as medidas propostas no plano', () => {
    const serra = net.lines.get('serra')!;
    const vale = net.lines.get('vale')!;
    const ramal = net.segments.get('ramal-armazem:t')!;
    const passagem = net.segments.get('passagem-b:t')!;
    const info = {
      serra: serra.length.toFixed(1),
      vale: vale.length.toFixed(1),
      ramal: ramal.length.toFixed(1),
      passagem: passagem.length.toFixed(1),
      raioSerra: minRadius(serra.loop, true).radius.toFixed(1),
      raioVale: minRadius(vale.loop, true).radius.toFixed(1),
      raioRamal: minRadius(ramal.path, false).radius.toFixed(1),
      j1: net.nodes.get('passagem-b:in')!.pos,
      j2: net.nodes.get('passagem-b:out')!.pos,
      j3: net.nodes.get('ramal-armazem:in')!.pos,
      batente: net.nodes.get('ramal-armazem:end')!.pos,
      estacoes: project.stops.map((s) => {
        const pos = resolveAnchor(net, s.anchor)!;
        return [s.id, net.segments.get(pos.seg)!.path.pointAt(pos.s)];
      }),
    };
    console.log(JSON.stringify(info, null, 1));
    expect(serra.length).toBeGreaterThan(820);
    expect(serra.length).toBeLessThan(980);
    expect(ramal.length).toBeGreaterThan(100);
    expect(ramal.length).toBeLessThan(150);
    expect(passagem.length).toBeGreaterThan(155);
    expect(consistLength(project.trains[0].consist)).toBeCloseTo(60, 0);
  });

  it('não tem problemas de validação', () => {
    const issues = validateLayout(project.rail);
    if (issues.length) console.log(issues);
    expect(issues).toEqual([]);
  });

  it('tem pontes só sobre o rio', () => {
    const terrain = new Terrain();
    expect(terrain.load(project.terrain)).toBe(true);
    terrain.conform(net);
    const spans = bridgeSpans(terrain, net);
    console.log(spans.map((s) => `${s.seg} ${s.from.toFixed(0)}–${s.to.toFixed(0)}`));
    expect(spans.length).toBeGreaterThanOrEqual(2);
    for (const s of spans) expect(s.to - s.from).toBeLessThan(70);
  });
});
