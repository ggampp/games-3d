import { describe, expect, it } from 'vitest';
import { abrevia, placas } from '../src/city/placas.ts';
import { niteroi, pista } from './mapa.ts';

describe('placas de rua', () => {
  it('abrevia como numa placa', () => {
    expect(abrevia('Avenida Nossa Senhora de Copacabana', 32)).toBe('Av. N. Sra. de Copacabana'); expect(abrevia('Rua Barata Ribeiro')).toBe('R. Barata Ribeiro');
    expect(abrevia('Avenida Jornalista Alberto Francisco Torres', 26).length).toBeLessThanOrEqual(26);
  });
  it('mostra a transversal do lado certo, e só se a mão deixa entrar', () => {
    const c = pista(), v = c.vias.find((q) => q.nome === 'Reta')!, p = c.ponto(v, v.len - 100, 2);
    // A Lateral fica em z negativo: à esquerda de quem vai para +x, à direita de quem vem.
    const ida = placas(c, p.x, p.z, p.y, Math.PI / 2)!; expect(ida.rua).toBe('Reta'); expect(ida.esq).toBe('Lateral'); expect(ida.dir).toBe(''); expect(ida.dist).toBeCloseTo(100, 0);
    const q = c.ponto(c.vias.filter((k) => k.nome === 'Reta')[1], 200), volta = placas(c, q.x, q.z, q.y, -Math.PI / 2)!; expect(volta.dir).toBe('Lateral'); expect(volta.esq).toBe('');
    // A Contramão só vai da saída para o alto: de quem está no alto, não é opção.
    const l = c.vias.find((k) => k.nome === 'Lateral')!, r = c.ponto(l, l.len - 60), n = placas(c, r.x, r.z, r.y, Math.PI)!; expect([n.esq, n.dir]).not.toContain('Contramão');
  });
  it('em todo o mapa responde rápido e nunca repete a própria rua', () => {
    const c = niteroi(), t = performance.now(); let n = 0, tem = 0;
    for (const v of c.vias) for (const s of [0.3, 0.7]) { const p = c.ponto(v, v.len * s), q = placas(c, p.x, p.z, p.y, Math.atan2(p.dx, p.dz)); if (!q) continue; n++; if (q.esq || q.dir) tem++; expect(q.esq === q.rua || q.dir === q.rua, `${q.rua}`).toBe(false); }
    expect(tem / n).toBeGreaterThan(0.6); expect((performance.now() - t) / n).toBeLessThan(0.5);
  });
});
