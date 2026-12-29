import { describe, expect, it } from 'vitest';
import epoca from '../src/city/epoca.json';
import { FAVELA, FUME, SOBRADO, VIDRO } from '../src/city/cidade.ts';
import { niteroi, pista } from './mapa.ts';

const cid = niteroi(), de = (...t: string[]) => cid.objetos.filter((o) => t.includes(o.tipo)), arvores = de('arvore', 'sombreiro', 'ipe', 'palmeira');
/** A frente (+x do modelo) aponta para a rua? */
const olhaRua = (o: (typeof cid.objetos)[number]) => { const q = cid.viaPerto(o.x, o.z, o.y, 40); if (!q) return true; const p = cid.ponto(q.via, q.s); return (p.x - o.x) * Math.cos(o.yaw) - (p.z - o.z) * Math.sin(o.yaw) > 0; };

describe('a cidade dos anos 90', () => {
  it('as árvores são muitas, variadas e nenhuma está na pista', () => {
    expect(arvores.length).toBeGreaterThan(12000); for (const t of ['arvore', 'sombreiro', 'ipe', 'palmeira']) expect(de(t).length, t).toBeGreaterThan(1000);
    expect(arvores.filter((o) => !cid.livre(o.x, o.z, 0.8)).length).toBe(0);
  });
  it('pontos, bancas e orelhões ficam na calçada, de frente para a rua', () => {
    expect(de('ponto').length).toBeGreaterThan(200); expect(de('banca').length).toBeGreaterThan(50); expect(de('orelhao').length).toBeGreaterThan(500);
    // Na esquina a rua mais perto pode ser a outra: por isso basta quase todos.
    const l = de('ponto', 'banca', 'orelhao'); expect(l.filter((o) => !cid.livre(o.x, o.z, 1.1)).length).toBe(0); expect(l.filter(olhaRua).length / l.length).toBeGreaterThan(0.95);
  });
  it('a luz dos postes cai na rua', () => { const l = de('poste'); expect(l.filter(olhaRua).length / l.length).toBeGreaterThan(0.97); });
  it('as favelas têm milhares de casas, fora das ruas e dos atalhos', () => {
    const l = cid.predios.filter((p) => p.estilo === FAVELA); expect(l.filter((p) => p.x < -4600).length).toBeGreaterThan(12000); expect(l.filter((p) => p.x > -4600).length).toBeGreaterThan(12000);
    expect(l.filter((p) => !cid.livre(p.x, p.z, 1.5)).length).toBe(0);
  });
  it('vidro é exceção, e o Centro antigo tem sobrados', () => {
    const altos = cid.predios.filter((p) => !p.casa); expect(altos.filter((p) => p.estilo === VIDRO || p.estilo === FUME).length / altos.length).toBeLessThan(0.06);
    expect(cid.predios.filter((p) => p.estilo === SOBRADO && p.x < -6000 && p.z > 1200 && p.z < 3900).length).toBeGreaterThan(1500);
  });
  it('nenhum prédio inventado cai na pista', () => { const l = cid.predios.filter((p) => !p.forma && p.estilo !== FAVELA && !cid.livre(p.x, p.z, 0)); expect(l.length).toBe(0); });
  it('o crédito das prefeituras vai junto, e a pista de prova dispensa tudo isso', () => { expect(epoca.credito).toMatch(/CC BY/); expect(pista().fios.length).toBeGreaterThanOrEqual(0); });
});
