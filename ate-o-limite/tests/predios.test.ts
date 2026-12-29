import { existsSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { FAMOSOS, MOLDES } from '../src/city/edificios.ts';
import modelos from '../src/render/edificios.json';
import { niteroi } from './mapa.ts';

const cid = niteroi();
const cantos = (m: { x: number; z: number; yaw: number; w: number; d: number }) => [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5], [0, 0.5], [0, -0.5], [0.5, 0], [-0.5, 0]].map(([l, f]) => [m.x + l * m.w * Math.cos(m.yaw) + f * m.d * Math.sin(m.yaw), m.z - l * m.w * Math.sin(m.yaw) + f * m.d * Math.cos(m.yaw)]);

describe('prédios de verdade', () => {
  it('todo ponto famoso está a menos de 60 m do lugar real, uma vez só', () => {
    for (const f of FAMOSOS) { const l = cid.modelos.filter((m) => m.m === f.m); expect(l.length, f.nome).toBe(1); expect(Math.hypot(l[0].x - f.x, l[0].z - f.z), f.nome).toBeLessThan(60); expect(l[0].sx, f.nome).toBeGreaterThan(0.6); }
  });
  it('nenhum modelo invade a pista', () => {
    const ruins = cid.modelos.filter((m) => !['escola', 'hospital', 'hotel', 'shopping'].includes(m.m) && m.y > 0 && cantos(m).some(([x, z]) => !cid.livre(x, z, 2.5))).map((m) => `${m.m} ${m.nome} ${m.x.toFixed(0)},${m.z.toFixed(0)}`);
    expect(ruins).toEqual([]);
  });
  it('há de todos os tipos, e todo modelo existe', () => {
    for (const t of Object.keys(MOLDES)) expect(cid.modelos.filter((m) => m.m === t).length, t).toBeGreaterThan(5);
    for (const m of cid.modelos) expect(m.m in modelos, m.m).toBe(true); expect(existsSync('modelos/predios/_base.sculta')).toBe(true);
  });
  it('os contornos fecham do lado certo e respeitam a rua', () => {
    const l = cid.predios.filter((p) => p.forma); expect(l.length).toBeGreaterThan(10000);
    for (const p of l) { const F = p.forma!; let a = 0; for (let i = 0; i < F.length; i += 2) { const j = (i + 2) % F.length; a += F[i] * F[j + 1] - F[j] * F[i + 1]; } expect(a).toBeGreaterThan(0); }
    let ruim = 0; for (const p of l) for (let i = 0; i < p.forma!.length; i += 2) if (!cid.livre(p.x + p.forma![i], p.z + p.forma![i + 1], 4.4)) { ruim++; break; } expect(ruim / l.length).toBeLessThan(0.003);
  });
  it('as torres do Centro têm altura de verdade', () => { const h = cid.predios.filter((p) => p.x < -6000 && p.x > -7500 && p.z > 1500 && p.z < 3300).map((p) => p.h); expect(Math.max(...h)).toBeGreaterThan(90); expect(h.filter((v) => v < 15).length).toBeGreaterThan(300); });
});
