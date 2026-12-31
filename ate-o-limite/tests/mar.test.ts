import { describe, expect, it } from 'vitest';
import { costa } from '../src/render/mar.ts';
import { niteroi, pista } from './mapa.ts';

const cid = niteroi(), m = costa(cid), em = (x: number, z: number) => Math.round((z - cid.tz0) / 12) * m.largura + Math.round((x - cid.tx0) / 12);
/** Anda da rua para a água e devolve o primeiro ponto molhado. */
const beira = (x: number, z: number, a: number, b: number) => { let d = 0; while (d < 700 && cid.terreno(x + a * d, z + b * d) > 0) d++; return [x + a * d, z + b * d]; };

describe('mapa da costa', () => {
  it('marca água com positivo e terra com negativo, no mapa inteiro', () => {
    let erros = 0; for (let k = 0; k < m.dist.length; k++) if (m.dist[k] !== 0 && m.dist[k] > 0 !== cid.alturas[k] < 0) erros++; expect(erros).toBe(0);
  });
  it('mede a distância até a linha da água', () => {
    const [x, z] = beira(1935, 3700, -1, 0); for (const d of [24, 48, 96]) { expect(m.dist[em(x - d, z)]).toBeGreaterThan(d - 16); expect(m.dist[em(x - d, z)]).toBeLessThan(d + 10); }
    expect(m.dist[em(x + 36, z)]).toBeLessThan(-15);
  });
  it('dá ondas grandes ao oceano, pequenas à baía e nenhuma à lagoa', () => {
    const f = (x: number, z: number, a: number, b: number) => { const [u, v] = beira(x, z, a, b); return m.forca[em(u + a * 12, v + b * 12)]; };
    expect(f(2900, 7700, 0, 1)).toBeGreaterThan(0.8); expect(f(-6900, 8900, 0.6, 0.8)).toBeGreaterThan(0.6);
    const sf = f(1935, 3700, -1, 0); expect(sf).toBeGreaterThan(0.2); expect(sf).toBeLessThan(0.6);
    let lagoa = 0, com = 0; for (let j = 0; j < cid.tnz; j += 3) for (let i = 0; i < cid.tnx; i += 3) { const x = cid.tx0 + i * 12, z = cid.tz0 + j * 12; if (x > 1500 && x < 3500 && z > 6300 && z < 7300 && cid.queAgua(x, z) === 2) { lagoa++; if (m.forca[em(x, z)] > 0) com++; } }
    expect(lagoa).toBeGreaterThan(50); expect(com / lagoa).toBeLessThan(0.05);
  });
  it('aceita mapa pequeno, sem lagoa', () => { const p = pista(), q = costa(p); expect(q.dist.length).toBe((p.tnx + 1) * (p.tnz + 1)); expect(q.dist.some((d) => d > 0)).toBe(true); });
});
