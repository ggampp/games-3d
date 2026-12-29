import { describe, expect, it } from 'vitest';
import { Cidade, nos } from '../src/city/cidade.ts';

const t0 = performance.now();
export const cidade = new Cidade();
const tempo = performance.now() - t0;

describe('cidade', () => {
  it('monta rápido e completa', () => {
    const km = cidade.vias.reduce((s, v) => s + v.len, 0) / 1000;
    console.log(`montagem ${tempo.toFixed(0)} ms, ${km.toFixed(1)} km, ${cidade.vias.length} vias, ${cidade.predios.length} prédios, ${cidade.objetos.length} objetos, ${cidade.paredes.length} paredes, ${cidade.buracos.size} buracos`);
    expect(km).toBeGreaterThan(30);
    expect(cidade.predios.length).toBeGreaterThan(500);
    expect([cidade.placas, cidade.portoes, cidade.saltos, cidade.servicos.length]).toEqual([40, 100, 20, 14]);
  });

  it('todo cruzamento é alcançável a partir da Praça Mauá', () => {
    for (const id in nos) if (id !== 'vargas5') expect(cidade.rota('vargas5', id).length, id).toBeGreaterThan(0);
  });

  it('a pista é contínua: sem degrau nem buraco em nenhuma rua', () => {
    const ruins: string[] = [];
    for (const v of cidade.vias) {
      let y = v.py[0];
      for (let s = 0; s <= v.len; s += 3) for (const l of [0, -v.meia * 0.7, v.meia * 0.7]) {
        const p = cidade.ponto(v, s, l), c = cidade.chao(p.x, p.z, y + 0.6);
        if (c.tipo === 'rampa') continue;
        if (c.tipo === 'agua' || Math.abs(c.y - p.y) > 1.6) ruins.push(`${v.nome} (${v.a}) s=${s} l=${l.toFixed(0)}: ${c.tipo} ${c.y.toFixed(1)} x ${p.y.toFixed(1)}`);
        if (l === 0) y = p.y;
      }
    }
    expect(ruins.slice(0, 12)).toEqual([]);
  });

  it('nenhuma parede sólida nem prédio invade a pista', () => {
    const ruins: string[] = [];
    for (const v of cidade.vias) for (let s = 6; s < v.len - 6; s += 5) for (const l of [0, -v.meia + 2, v.meia - 2]) {
      const p = cidade.ponto(v, s, l);
      cidade.gradePar.near(p.x, p.z, 2, (w) => {
        if (p.y + 1 < w.y0 || p.y + 0.6 > w.y1) return;
        const ex = w.bx - w.ax, ez = w.bz - w.az, t = Math.max(0, Math.min(1, ((p.x - w.ax) * ex + (p.z - w.az) * ez) / (ex * ex + ez * ez)));
        if (Math.hypot(p.x - w.ax - ex * t, p.z - w.az - ez * t) < 1.2) ruins.push(`${v.nome} (${v.a}) s=${s} l=${l.toFixed(0)}`);
      });
    }
    expect(ruins.slice(0, 12)).toEqual([]);
  });

  it('as ruas não têm subida impossível', () => {
    for (const v of cidade.vias) for (let k = 1; k < v.px.length; k++) expect(Math.abs(v.py[k] - v.py[k - 1]) / (v.s[k] - v.s[k - 1]), v.nome).toBeLessThan(0.36);
  });
});
