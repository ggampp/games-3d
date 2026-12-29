import { describe, expect, it } from 'vitest';
import { PARADO, Veiculo } from '../src/drive/veiculo.ts';
import { ficha } from '../src/drive/carros.ts';
import { niteroi } from './mapa.ts';

const cid = niteroi();

describe('calçadas, atalhos e rampas', () => {
  it('quem sobe na calçada fica em cima dela, até por cima de um túnel', () => {
    let ruim = 0, n = 0;
    for (const v of cid.vias) for (const c of cid.calcadas(v)) { if (c.quina || c.e - c.s < 4) continue; const p = cid.ponto(v, (c.s + c.e) / 2, c.lado * (v.meia + c.larg / 2 + 0.4)), h = cid.chao(p.x, p.z, p.y + 0.4).y; n++; if (h < p.y - 0.15) ruim++; }
    expect(n).toBeGreaterThan(20000); expect(ruim / n).toBeLessThan(0.002);
  });
  it('todo atalho dá para atravessar de carro nos dois sentidos, sem bater', () => {
    expect(cid.mapa.atalhos!.length).toBeGreaterThan(15);
    for (const [ax, az, bx, bz] of cid.mapa.atalhos!) for (const [x0, z0, x1, z1] of [[ax, az, bx, bz], [bx, bz, ax, az]]) {
      const v = new Veiculo(ficha('fubica')), d = Math.hypot(x1 - x0, z1 - z0), nome = `${x0},${z0} -> ${x1},${z1}`;
      v.coloca(x0, cid.chao(x0, z0, 200).y, z0, Math.atan2(x1 - x0, z1 - z0), 22); let forca = 0, t = 0;
      for (; t < 12 && Math.hypot(v.x - x0, v.z - z0) < d; t += 1 / 60) { v.passo(1 / 60, { ...PARADO, acel: 1 }, cid); for (const q of v.toques) if (q.tipo === 'parede') forca = Math.max(forca, q.forca); expect(v.chao.tipo, nome).not.toBe('agua'); }
      expect(forca, nome).toBeLessThan(1); expect(t, nome).toBeLessThan(10);
    }
  });
  it('todo atalho tem portão e seta nas duas pontas, e nada mais no caminho', () => {
    for (const [ax, az, bx, bz] of cid.mapa.atalhos!) {
      for (const [x, z] of [[ax, az], [bx, bz]]) { const l = cid.objetos.filter((o) => Math.hypot(o.x - x, o.z - z) < 14); expect(l.filter((o) => o.tipo === 'portao').length, `${x},${z}`).toBeGreaterThan(1); expect(l.some((o) => o.tipo === 'seta'), `seta ${x},${z}`).toBe(true); }
      const d = Math.hypot(bx - ax, bz - az), sx = (bx - ax) / d, sz = (bz - az) / d;
      for (const o of cid.objetos) { const f = (o.x - ax) * sx + (o.z - az) * sz, l = Math.abs((o.x - ax) * sz - (o.z - az) * sx); if (f > 0 && f < d && l < 3) expect(['portao', 'seta'], `${o.tipo} em ${ax},${az}`).toContain(o.tipo); }
    }
  });
  it('toda rampa tem os losangos azuis na entrada', () => { for (const r of cid.rampas) expect(cid.objetos.filter((o) => o.tipo === 'salto' && Math.hypot(o.x - r.x, o.z - r.z) < 5).length).toBe(2); });
});
