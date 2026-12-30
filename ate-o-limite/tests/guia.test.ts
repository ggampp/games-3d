import { describe, expect, it } from 'vitest';
import type { Cidade } from '../src/city/cidade.ts';
import { caminho, destinoClicado, destinoEm, destinoNo, Guia, type Caminho } from '../src/city/guia.ts';
import { Rng } from '../src/core/util.ts';
import { MISSOES } from '../src/missions/dados.ts';
import { niteroi, pista } from './mapa.ts';

const cid = niteroi(), reta = pista(), L = (x: number, z: number, rumo: number, y = 4) => ({ x, y, z, rumo }), LESTE = Math.PI / 2;
/** Metros na contramão no meio do caminho e nas pontas (largada ou destino logo depois da esquina errada). */
const contra = (c: Cidade, r: Caminho) => r.trechos.map((t, k) => ({ v: c.vias[t.via], t, ponta: k === 0 || k === r.trechos.length - 1 })).filter((q) => q.v.mao && !q.t.direto);
/** Ponto qualquer de uma rua, com o carro apontado para um sentido permitido. */
const sorteia = (R: Rng) => { const v = cid.vias[R.int(cid.vias.length)], s = R.range(0, v.len), p = cid.ponto(v, s), d = v.mao || R.next() < 0.5 ? 1 : -1; return { x: p.x, y: p.y, z: p.z, rumo: Math.atan2(p.dx * d, p.dz * d), via: v }; };

describe('caminho marcado no mapa', () => {
  it('o clique acha a rua certa e recusa o mar aberto', () => {
    const d = destinoEm(reta, 700, 30, 200)!;
    expect(d.nome).toBe('Reta'); expect(d.x).toBeCloseTo(700, 0); expect(d.z).toBeCloseTo(0, 1);
    expect(destinoEm(reta, 700, 250, 200)).toBeNull();
  });

  it('segue em frente, vira na esquina e avisa o lado certo', () => {
    const r = caminho(reta, L(200, 0, LESTE), destinoEm(reta, 1500, -200)!)!;
    expect(r.volta).toBe(false); expect(r.viradas.map((v) => [v.tipo, v.rua])).toEqual([['esquerda', 'Lateral']]); // indo a leste, o norte fica à esquerda
    expect(r.viradas[0].s).toBeGreaterThan(1270); expect(r.viradas[0].s).toBeLessThan(1310); expect(Math.abs(r.comp - 1500)).toBeLessThan(25);
    const o = caminho(reta, L(2800, 0, -LESTE), destinoEm(reta, 1500, -200)!)!; expect(o.viradas.map((v) => v.tipo)).toEqual(['direita']);
  });

  it('não entra na contramão quando há outro caminho', () => {
    // De "alto" para "saida" a rua direta é de mão única no outro sentido: dá a volta pela Reta.
    const r = caminho(reta, L(1500, -150, Math.PI), destinoNo(reta, 'saida'))!;
    expect(contra(reta, r)).toEqual([]); expect(r.trechos.some((t) => reta.vias[t.via].nome === 'Volta')).toBe(true);
    expect(caminho(reta, L(1800, -150, Math.PI), destinoEm(reta, 1650, -300)!)!.trechos.some((t) => reta.vias[t.via].nome === 'Contramão')).toBe(true);
  });

  it('destino logo atrás pede meia-volta; destino adiante, não', () => {
    expect(caminho(reta, L(700, 0, LESTE), destinoEm(reta, 300, 0)!)!.volta).toBe(true);
    expect(caminho(reta, L(700, 0, LESTE), destinoEm(reta, 1100, 0)!)!.volta).toBe(false);
  });

  it('em Niterói liga dois pontos quaisquer, inteiro, na pista e na mão certa', () => {
    // Metros na contramão na largada e na chegada: até uns 60 m é só a esquina errada, e a volta certa passaria de 2 km.
    const metros = (r: Caminho, s: number, a: { x: number; y: number; z: number }) => r.trechos.reduce((t, q, k) => { const v = cid.vias[q.via]; return t + (!v.mao || q.direto ? 0 : k === r.trechos.length - 1 ? v.len - s : k ? v.len : cid.viaPerto(a.x, a.z, a.y)!.s); }, 0);
    const R = new Rng(5), fora: string[] = [], naRua: string[] = []; let errado = 0, atalho = 0, n = 0, pior = 0;
    for (let i = 0; i < 300; i++) {
      const a = sorteia(R), b = sorteia(R), d = destinoClicado(cid, a, b.x, b.z)!, t0 = performance.now(), r = caminho(cid, a, d)!; pior = Math.max(pior, performance.now() - t0);
      expect(r, `${a.via.nome} a ${d.nome}`).not.toBeNull(); n++; const c = contra(cid, r); if (c.filter((q) => !q.ponta).reduce((t, q) => t + q.v.len, 0) > 60) { atalho++; for (const q of c) if (!['alca', 'rodovia', 'ponte'].includes(q.v.tipo)) naRua.push(`${q.v.nome} de ${a.via.nome} a ${d.nome}`); } else if (c.length && metros(r, d.s, a) > 60) errado++;
      for (let k = 1; k < r.p.length; k++) {
        const [x, y, z] = r.p[k], q = r.p[k - 1], salto = Math.hypot(x - q[0], z - q[2]); if (salto > 26) fora.push(`salto de ${salto.toFixed(0)} m em ${x.toFixed(0)},${z.toFixed(0)}`);
        const c = cid.chao(x, z, y + 1); if (c.tipo === 'agua' || Math.abs(c.y - y) > 1.6) fora.push(`${c.tipo} ${(c.y - y).toFixed(1)} m em ${x.toFixed(0)},${z.toFixed(0)}`);
      }
      const f = r.p[r.p.length - 1]; expect(Math.hypot(f[0] - d.x, f[2] - d.z)).toBeLessThan(cid.vias[d.via].meia);
    }
    console.log(`${n} caminhos, ${errado} com mais de 60 m de contramão na ponta, ${atalho} no meio, ${fora.length} pontos fora da pista, o mais demorado ${pior.toFixed(1)} ms`);
    expect(errado, 'contramão na ponta').toBeLessThan(6);
    // No meio, só onde a mão certa obrigaria a atravessar a baía e voltar.
    expect(naRua, 'contramão em rua comum').toEqual([]); expect(atalho, 'contramão no meio').toBeLessThan(7); // Conta lugares, e não passagens: com mais ruas, mais caminhos cruzam os mesmos viadutos e rampas.
    expect(new Set(fora).size, [...new Set(fora)].slice(0, 30).join('\n')).toBeLessThan(8);
  });

  it('na ponte, o clique vale para a pista do sentido em que se vai', () => {
    const p = cid.ponto(cid.via('Ponte Rio-Niterói', 'vaoleste'), 900), nit = cid.nos.barcas, rio = cid.nos.candelaria;
    for (const [n, oeste] of [[nit, true], [rio, false]] as const) { const d = destinoClicado(cid, { ...n, rumo: 0 }, p.x, p.z)!, r = caminho(cid, { ...n, rumo: 0 }, d)!, q = cid.ponto(cid.vias[d.via], d.s); expect(d.nome).toContain('Ponte'); expect(q.dx < 0).toBe(oeste); expect(r.comp).toBeLessThan(14000); }
  });

  it('acompanha o carro, refaz quando ele sai e termina no destino', () => {
    const g = new Guia(reta); g.marca(destinoEm(reta, 1500, -200)!);
    for (let x = 200; x < 1000; x += 1) g.passo(L(x, 5, LESTE), 60, 1 / 60);
    expect(g.refeitas).toBe(1); expect(g.falta).toBeGreaterThan(660); expect(g.falta).toBeLessThan(730); expect(g.prox?.tipo).toBe('esquerda');
    // Passou da esquina: o novo caminho aparece sozinho.
    for (let x = 1000; x < 1700; x += 1) g.passo(L(x, 5, LESTE), 60, 1 / 60);
    expect(g.refeitas).toBeGreaterThan(1); expect(g.falta).toBeLessThan(900);
  });

  it('nas missões, o caminho chega a cada ponto de passagem', () => {
    for (const m of MISSOES) for (const p of m.pontos) { const n = cid.nos[m.no], r = caminho(cid, { x: n.x, y: n.y, z: n.z, rumo: 0 }, destinoNo(cid, p))!, f = r.p[r.p.length - 1]; expect(Math.hypot(f[0] - cid.nos[p].x, f[2] - cid.nos[p].z), `${m.nome}: ${p}`).toBeLessThan(20); }
  });
});
