import { describe, expect, it } from 'vitest';
import { gaitPose } from './enemies.ts';

describe('ciclo de marcha dos bandidos', () => {
  it('pernas em oposição e joelhos só dobram para trás', () => {
    for (let p = 0; p < Math.PI * 2; p += 0.13) {
      const g = gaitPose(p, 0.7);
      expect(g.thighL).toBeCloseTo(-g.thighR, 8);
      expect(g.kneeL).toBeGreaterThanOrEqual(0);
      expect(g.kneeR).toBeGreaterThanOrEqual(0);
      expect(g.elbowL).toBeLessThanOrEqual(0);
      expect(g.elbowR).toBeLessThanOrEqual(0);
    }
  });

  it('o joelho dobra no balanço da perna, alternando os lados', () => {
    const a = gaitPose(Math.PI, 0.7); // perna esquerda no meio do balanço
    const b = gaitPose(0, 0.7); // perna direita no meio do balanço
    expect(a.kneeL).toBeGreaterThan(a.kneeR + 0.3);
    expect(b.kneeR).toBeGreaterThan(b.kneeL + 0.3);
  });

  it('braços balançam contra as pernas e parado não há balanço', () => {
    const g = gaitPose(Math.PI / 2, 0.7);
    expect(Math.sign(g.armR)).toBe(Math.sign(g.thighL));
    expect(Math.sign(g.armL)).toBe(Math.sign(g.thighR));
    const still = gaitPose(Math.PI / 2, 0);
    expect(still.thighL).toBe(0);
    expect(still.bob).toBe(0);
    expect(still.sway).toBe(0);
  });
});
