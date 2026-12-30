import { beforeAll, describe, expect, it } from 'vitest';
import { iniciaFisica } from '../src/crash/destrocos.ts';
import { ficha } from '../src/drive/carros.ts';
import { MISSOES } from '../src/missions/dados.ts';
import { Mundo } from '../src/sim/mundo.ts';
import { Robo } from '../src/sim/robo.ts';
import { niteroi } from './mapa.ts';

const cid = niteroi(), DT = 1 / 60;
beforeAll(iniciaFisica);

describe('Niterói real', () => {
  it('toda rua faz parte de um circuito e tem saída; só rua de bairro pode ser sem saída', () => {
    for (const id in cid.nos) { const l = cid.ligacoes[id]; if (l.length === 1 && cid.vias[l[0].via].tipo === 'local') continue; expect(l.length, id).toBeGreaterThan(1); expect(l.some((q) => !cid.vias[q.via].mao || cid.vias[q.via].a === id), `${id} sem saída`).toBe(true); }
  });

  it('de qualquer cruzamento se chega a qualquer outro, sem subida impossível', () => {
    for (const id in cid.nos) if (id !== 'ponte') expect(cid.rota('ponte', id).length, id).toBeGreaterThan(0);
    for (const v of cid.vias) for (let k = 1; k < v.px.length; k++) expect(Math.abs(v.py[k] - v.py[k - 1]) / (v.s[k] - v.s[k - 1]), v.nome).toBeLessThan(0.2);
  });

  it('o chão é a própria pista em todas as faixas, sem morro atravessado', () => {
    const morro: string[] = [], boca: string[] = []; let n = 0;
    for (const v of cid.vias) for (let s = 3; s < v.len - 3; s += 5) for (const l of [-0.8, 0, 0.8]) {
      const p = cid.ponto(v, s, l * v.meia), c = cid.chao(p.x, p.z, p.y + 0.3); n++;
      if (c.tipo === 'rampa' || (c.tipo === 'pista' && Math.abs(c.y - p.y) <= 0.75)) continue;
      (c.tipo === 'pista' ? boca : morro).push(`${v.nome} ${v.tipo} s=${s} l=${l}: pista ${p.y.toFixed(1)} chão ${c.y.toFixed(1)} ${c.tipo}`);
    }
    expect(morro.length, morro.slice(0, 12).join('\n')).toBe(0);
    // Só na boca dos viadutos, onde a alça ainda está colada na avenida, uma pista cobre a beirada da outra.
    expect(boca.length / n, boca.slice(0, 12).join('\n')).toBeLessThan(0.004);
  });

  it('nenhuma parede ou prédio no meio de uma pista', () => {
    const ruins = new Set<string>();
    for (const v of cid.vias) for (let s = 4; s < v.len - 4; s += 4) for (const l of [-0.55, 0, 0.55]) {
      const p = cid.ponto(v, s, l * v.meia);
      for (const w of cid.gradePar.at(p.x, p.z)) {
        if (p.y + 1.4 < w.y0 || p.y + 0.35 > w.y1) continue;
        const ex = w.bx - w.ax, ez = w.bz - w.az, t = Math.max(0, Math.min(1, ((p.x - w.ax) * ex + (p.z - w.az) * ez) / (ex * ex + ez * ez)));
        if (Math.hypot(p.x - w.ax - ex * t, p.z - w.az - ez * t) < 1) ruins.add(`${v.nome} ${v.tipo}${v.alto ? ' alto' : ''} em ${p.x.toFixed(0)},${p.z.toFixed(0)} quebra=${w.quebra} parede ${w.y0.toFixed(1)}..${w.y1.toFixed(1)} pista ${p.y.toFixed(1)}`);
      }
    }
    expect(ruins.size, [...ruins].slice(0, 12).join('\n')).toBe(0);
  });

  it('todo lugar das missões existe e se liga aos outros', () => {
    for (const m of MISSOES) { const seq = [m.no, ...m.pontos]; for (const n of seq) expect(cid.nos[n], `${m.nome}: ${n}`).toBeDefined(); for (let i = 1; i < seq.length; i++) expect(cid.rota(seq[i - 1], seq[i]).length, `${m.nome}: ${seq[i - 1]} a ${seq[i]}`).toBeGreaterThan(0); }
  });

  it('por baixo dos viadutos passa um ônibus', () => {
    let pior = 99, onde = '';
    for (const v of cid.vias) if (v.alto) for (let s = 40; s < v.len - 40; s += 6) {
      const p = cid.ponto(v, s);
      for (const g of cid.gradeSeg.at(p.x, p.z)) { if (g.via === v.i) continue; const t = Math.max(0, Math.min(g.len, (p.x - g.ax) * g.dx + (p.z - g.az) * g.dz)); if (Math.hypot(p.x - g.ax - g.dx * t, p.z - g.az - g.dz * t) > g.meia) continue; const d = p.y - (g.ay + ((g.by - g.ay) * t) / g.len); if (d > 1.5 && d < pior) { pior = d; onde = `${v.nome} sobre ${cid.vias[g.via].nome} em ${p.x.toFixed(0)},${p.z.toFixed(0)}`; } }
    }
    expect(pior, onde).toBeGreaterThan(4.6);
  });

  it('o robô passeia sem cair, travar ou sair do mapa', () => {
    const linhas: string[] = []; let agua = 0, parado = 0, km = 0, t = 0;
    for (let n = 0; n < 4; n++) {
      const w = new Mundo(cid, ficha('fubica'), 1), v0 = cid.inicio(); w.semeia(n);
      w.largada(w.jogador, v0.a, { via: v0.i, direto: true }, 0, 20); w.abasteceTudo();
      const r = new Robo(w, null); let px = w.jogador.v.x, pz = w.jogador.v.z, lento = 0;
      for (let i = 0; i < 60 * 100; i++) {
        w.ev.length = 0; w.tempo(DT); w.passo(DT, r.comando(DT)); const j = w.jogador, v = j.v; t += DT;
        for (const e of w.ev) if (e.t === 'agua') { agua++; linhas.push(`água em ${v.x.toFixed(0)},${v.z.toFixed(0)}`); }
        if (j.batido && w.acabouBatida) w.volta(false);
        expect(Number.isFinite(v.x + v.y + v.z)).toBe(true); expect(v.y).toBeGreaterThan(-12);
        km += Math.min(3, Math.hypot(v.x - px, v.z - pz)) / 1000; px = v.x; pz = v.z;
        lento = !j.batido && Math.abs(v.v) < 1.5 ? lento + DT : 0; if (lento > 6) { parado++; linhas.push(`parado em ${v.x.toFixed(0)},${v.z.toFixed(0)}`); lento = -999; }
      }
    }
    const media = (km / t) * 3600;
    expect(parado, linhas.join('\n')).toBe(0); expect(agua, linhas.join('\n')).toBeLessThan(4); expect(media, `média ${media.toFixed(0)} km/h, água ${agua}`).toBeGreaterThan(90);
  }, 60000);

  it('o trânsito respeita a mão e não some aos saltos', () => {
    const w = new Mundo(cid, ficha('fubica'), 1), v0 = cid.vias.find((v) => v.nome.includes('Jansen'))!; w.largada(w.jogador, v0.a, { via: v0.i, direto: true }, 0, 0); w.jogador.protegido = 1e9; w.abasteceTudo();
    const antes = new Map<number, [number, number]>(); let salto = 0, contra = 0;
    for (let i = 0; i < 60 * 180; i++) {
      w.ev.length = 0; w.passo(DT, { acel: 0, freio: 0, vira: 0, mao: false, turbo: false, gira: 0, tomba: 0 });
      for (const u of w.traf.unidades) { const a = antes.get(u.id); if (a) salto = Math.max(salto, Math.hypot(u.x - a[0], u.z - a[1])); antes.set(u.id, [u.x, u.z]); if (!u.curva && cid.vias[u.via].mao && !u.ida) contra++; }
    }
    expect(contra).toBe(0); expect(salto).toBeLessThan(6); expect(w.traf.unidades.length).toBeGreaterThan(30);
  }, 60000);
});
