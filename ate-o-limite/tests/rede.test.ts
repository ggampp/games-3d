import { describe, expect, it } from 'vitest';
import { quatYPR, Rng } from '../src/core/util.ts';
import { BYTES, escreve, escreveChoques, le, leChoques, Vizinho, type Pose } from '../src/rede/pose.ts';
import { nomes } from '../src/rede/sala.ts';
import { Dano } from '../src/crash/dano.ts';
import { molde } from '../src/crash/forma.ts';
import { TODOS } from '../src/drive/carros.ts';

const pose = (t: number, x: number, o: Partial<Pose> = {}): Pose => ({ t, p: [x, 5, 0], q: quatYPR(Math.PI / 2, 0, 0), v: 30, vira: 0, freio: false, turbo: false, batido: false, derrapa: false, onde: 'rua', eco: 0, falta: 0, ...o });

describe('posição pela rede', () => {
  it('os amassados chegam quase iguais e dão a mesma lataria', () => {
    const m = molde(TODOS[0]), a = new Dano(m), b = new Dano(m), R = new Rng(3); for (let i = 0; i < 6; i++) a.aplica({ x: R.range(-m.w, m.w), y: R.range(0.3, 1), z: R.range(-m.l, m.l), dx: 0, dy: 0, dz: i % 2 ? 1 : -1, f: R.range(4, 40), sem: R.int(1e6) });
    for (const c of leChoques(escreveChoques(a.choques))) b.aplica(c); expect([...b.pecas]).toEqual([...a.pecas]); let pior = 0; a.pos.forEach((v, i) => { pior = Math.max(pior, Math.abs(v - b.pos[i])); }); expect(pior).toBeLessThan(0.02);
  });
  it('vai e volta sem perder o que importa', () => {
    const a = pose(123456, -8123.45, { v: -7.5, vira: -0.5, freio: true, derrapa: true, onde: 'corrida', eco: 84, falta: 12345 }), b = new Uint8Array(BYTES + 1); expect(escreve(a).byteLength).toBe(BYTES); b[0] = 7; b.set(new Uint8Array(escreve(a)), 1);
    const [[id, c]] = le(b.buffer); expect(id).toBe(7); expect(c.t).toBe(123456); expect(c.p[0]).toBeCloseTo(-8123.45, 2); expect(c.v).toBeCloseTo(-7.5, 2); expect(c.vira).toBeCloseTo(-0.5, 1); a.q.forEach((v, i) => expect(Math.abs(c.q[i])).toBeCloseTo(Math.abs(v), 2));
    expect([c.freio, c.turbo, c.batido, c.derrapa, c.onde, c.eco, c.falta]).toEqual([true, false, false, true, 'corrida', 84, 12345]);
  });
  it('pacote cortado no meio não derruba', () => { expect(le(new ArrayBuffer(10))).toEqual([]); expect(le(new ArrayBuffer(BYTES + 1 + 9)).length).toBe(1); });
});

/** Um carro a 40 m/s numa curva aberta, visto por uma rede com atraso, variação e perda. `atras`: quantos segundos ele parece atrasado; `fora`: erro para o lado; `tranco`: salto entre dois quadros além do esperado. */
function viagem(atraso: number, varia: number, perde: number, palpite: boolean) {
  const R = new Rng(5), v = new Vizinho(), chega: [number, Pose][] = [], V = 40, raio = 160, em = (s: number): [number, number, number] => { const a = (s * V) / raio; return [Math.sin(a) * raio, Math.cos(a) * raio, Math.PI / 2 + a]; }; let ult = 0;
  for (let t = 0; t < 14000; t += 50) { if (R.next() < perde) continue; const [x, z, h] = em(t / 1000); ult = Math.max(ult, t + atraso + R.next() * varia); chega.push([ult, pose(777000 + t, x, { p: [x, 5, z], q: quatYPR(h, 0, 0), v: V, eco: atraso / 2 - 12 })]); } // a conexão entrega sempre em ordem
  let u: number[] | null = null, tranco = 0, atras = 0, fora = 0, n = 0;
  for (let agora = 0; agora < 14000; agora += 1000 / 60) {
    while (chega.length && chega[0][0] <= agora) { const c = chega.shift()!; v.recebe(c[1], c[0]); } const p = v.em(agora, palpite ? atraso / 2 - 12 : -1); if (!p || agora < 3000) { if (p) u = p.p; continue; }
    tranco = Math.max(tranco, Math.abs(Math.hypot(p.p[0] - u![0], p.p[2] - u![2]) - V / 60)); u = p.p; const [x, z] = em(agora / 1000), a = (agora / 1000) * V / raio, dx = x - p.p[0], dz = z - p.p[2]; atras += (dx * Math.cos(a) - dz * Math.sin(a)) / V; fora = Math.max(fora, Math.abs(Math.hypot(p.p[0], p.p[2]) - raio)); n++;
  }
  return { tranco, atras: atras / n, fora };
}
describe('o carro do outro', () => {
  it('sem palpite, anda liso e atrasado', () => { const r = viagem(20, 10, 0, false); expect(r.tranco).toBeLessThan(0.08); expect(r.atras).toBeGreaterThan(0.08); });
  it('com palpite, está onde deve estar, até na curva', () => { const r = viagem(40, 15, 0, true); expect(Math.abs(r.atras)).toBeLessThan(0.03); expect(r.fora).toBeLessThan(0.5); expect(r.tranco).toBeLessThan(0.12); });
  it('continua aceitável com 80 ms de atraso, variação e perda', () => { const r = viagem(80, 60, 0.03, true); expect(Math.abs(r.atras)).toBeLessThan(0.06); expect(r.fora).toBeLessThan(1.6); expect(r.tranco).toBeLessThan(0.5); });
  it('quem voltou para a pista aparece lá, sem atravessar a cidade', () => { const v = new Vizinho(); for (let i = 0; i < 20; i++) v.recebe(pose(i * 50, i < 10 ? i : 500 + i), i * 50); for (let t = 400; t < 900; t += 10) { const x = v.em(t)!.p[0]; expect(x < 12 || x > 500, String(x)).toBe(true); } });
  it('sem notícia, o carro para perto de onde estava', () => { const v = new Vizinho(); for (let i = 0; i < 40; i++) v.recebe(pose(i * 50, i * 1.5), i * 50); let x = 0; for (let t = 1950; t < 6000; t += 16) x = v.em(t, 20)!.p[0]; expect(x).toBeGreaterThan(58); expect(x).toBeLessThan(66); expect(v.em(90000, 20)!.p[0]).toBeCloseTo(x, 1); });
  it('página recarregada do outro lado recomeça a contagem', () => { const v = new Vizinho(); for (let i = 0; i < 20; i++) v.recebe(pose(900000 + i * 50, 0), i * 50); for (let i = 0; i < 20; i++) v.recebe(pose(100 + i * 50, 300 + i), 1000 + i * 50); expect(v.em(2000)!.p[0]).toBeGreaterThan(300); });
});
it('nomes repetidos ganham número', () => { expect([...nomes([{ id: 3, nome: 'ana' }, { id: 1, nome: 'ana' }, { id: 2, nome: 'bia' }])]).toEqual([[1, 'ana'], [2, 'bia'], [3, 'ana 2']]); });
