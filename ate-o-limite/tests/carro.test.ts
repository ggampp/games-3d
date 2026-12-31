import { embaloDe } from '../src/missions/partida.ts';
import { describe, expect, it } from 'vitest';
import { Rng } from '../src/core/util.ts';
import { Dano, FUNDO_MAX, INTEIRA } from '../src/crash/dano.ts';
import { larguraRoda, molde, P, PECAS, vaos } from '../src/crash/forma.ts';
import { CARROS, ficha, FREQUENCIA, TODOS, TRAFEGO } from '../src/drive/carros.ts';
import { PARADO, Veiculo, quebradas, type Comando } from '../src/drive/veiculo.ts';
import { pista } from './mapa.ts';

const cid = pista();
const DT = 1 / 60;
const anda = (v: Veiculo, c: Partial<Comando>, seg: number, f?: (t: number) => void) => { for (let t = 0; t < seg; t += DT) { v.passo(DT, { ...PARADO, ...c }, cid); f?.(t); } };
const naVia = (nome: string, a: string, s: number, id = 'fubica', vel = 0, lado = 0) => {
  const via = cid.via(nome, a), p = cid.ponto(via, s, lado), v = new Veiculo(ficha(id));
  v.coloca(p.x, p.y, p.z, Math.atan2(p.dx, p.dz), vel);
  return v;
};

describe('direção', () => {
  it('chega às velocidades do plano', () => {
    const v = naVia('Reta', 'a', 10);
    let t200 = 0;
    anda(v, { acel: 1 }, 14, (t) => { if (!t200 && v.kmh >= 190) t200 = t; });
    console.log(`190 km/h em ${t200.toFixed(1)} s, máxima ${v.kmh.toFixed(0)}`);
    expect(t200).toBeGreaterThan(2);
    expect(t200).toBeLessThan(9);
    const w = naVia('Reta', 'a', 10);
    let max = 0;
    anda(w, { acel: 1, turbo: true }, 12, () => { max = Math.max(max, w.kmh); });
    expect(max).toBeGreaterThan(280);
  });

  it('direita é direita: virar para a direita indo ao norte leva para o leste', () => {
    const v = new Veiculo(ficha('fubica'));
    const p = cid.ponto(cid.via('Reta', 'a'), 60);
    v.coloca(p.x, p.y, p.z, Math.PI, 20);
    anda(v, { vira: 1, acel: 1 }, 0.4);
    expect(v.x).toBeGreaterThan(p.x);
  });

  it('derrapa, mantém e sai', () => {
    const v = naVia('Reta', 'a', 100, 'pipa', 50);
    anda(v, { acel: 1, mao: true, vira: 1 }, 0.3);
    expect(v.derrapando).toBe(true);
    anda(v, { acel: 1, vira: 1 }, 0.4);
    expect(Math.abs(v.desvio)).toBeGreaterThan(0.4);
    anda(v, { acel: 1 }, 1.2);
    expect(v.derrapando).toBe(false);
  });

  it('nunca atravessa parede sólida, em qualquer ângulo, a 320 km/h', () => {
    const R = new Rng(9);
    for (let i = 0; i < 250; i++) {
      const b = cid.predios.de(R.int(cid.predios.length)), a = R.range(0, 6.283), d = 45, v = new Veiculo(ficha('cometa'));
      v.coloca(b.x + Math.sin(a) * d, b.y + 1, b.z + Math.cos(a) * d, a + Math.PI + R.range(-0.25, 0.25), 89);
      for (let t = 0; t < 1; t += DT) {
        v.passo(DT, PARADO, cid);
        const s = Math.sin(b.yaw), c = Math.cos(b.yaw), dx = v.x - b.x, dz = v.z - b.z;
        const dentro = Math.abs(dx * c - dz * s) < b.w / 2 - 0.4 && Math.abs(dx * s + dz * c) < b.d / 2 - 0.4 && v.y < b.y + b.h - 1;
        expect(dentro, `prédio ${i}`).toBe(false);
      }
    }
  });

  it('cruza a ponte inteira e decola na crista com turbo', () => {
    const v = naVia('Ponte', 'ponte', 5, 'cometa', 60);
    const via = cid.via('Ponte', 'ponte');
    let ar = 0;
    for (let i = 0; i < 60 * 45 && v.x < 2950; i++) {
      const q = cid.viaPerto(v.x, v.z, v.y)!, f = cid.ponto(via, Math.min(via.len, q.s + 30)), alvo = Math.atan2(f.x - v.x, f.z - v.z);
      const e = Math.atan2(Math.sin(alvo - v.rumo), Math.cos(alvo - v.rumo));
      v.passo(DT, { ...PARADO, acel: 1, turbo: true, vira: Math.max(-1, Math.min(1, -e * 4)) }, cid);
      if (!v.noChao) ar += DT;
      expect(v.y).toBeGreaterThan(3);
    }
    console.log(`crista: ${ar.toFixed(2)} s no ar`);
    expect(v.x).toBeGreaterThan(2940);
    expect(ar).toBeGreaterThan(0.3);
  });

  it('mureta da ponte cede numa pancada de frente e segura uma raspada', () => {
    quebradas.clear();
    const v = naVia('Ponte', 'ponte', 300, 'marreta', 50);
    v.rumo += 0.15;
    anda(v, { acel: 1 }, 1.2);
    expect(quebradas.size).toBe(0);
    const w = naVia('Ponte', 'ponte', 300, 'marreta', 50);
    w.rumo += 1.3;
    anda(w, { acel: 1 }, 3);
    expect(quebradas.size).toBeGreaterThan(0);
    expect(w.y).toBeLessThan(4);
    quebradas.clear();
  });
});

describe('destruição', () => {
  const m = molde(ficha('fubica'));
  it('todos os moldes são válidos', () => {
    for (const f of TODOS) {
      const q = molde(f);
      expect(q.pos.every(Number.isFinite), f.id).toBe(true);
      expect(Math.max(...q.idx)).toBeLessThan(q.pos.length / 3);
      expect(q.pos.length / 3, f.id).toBeLessThan(10500);
    }
    console.log('triângulos', TODOS.map((f) => `${f.id} ${molde(f).idx.length / 3}`).join(', '));
  });

  it('as rodas ficam por dentro da lataria em todos os carros fechados', () => {
    for (const f of TODOS) {
      if (f.forma === 'moto' || f.forma === 'buggy') continue; // roda à mostra de propósito
      const q = molde(f);
      for (const [x, y, z] of q.rodas) {
        let borda = 0; // até onde a lataria chega logo acima do pneu
        for (let i = 0; i < q.pos.length; i += 3) if (q.pos[i] * x > 0 && Math.abs(q.pos[i + 2] - z) < f.roda * 0.6 && q.pos[i + 1] > y + f.roda && q.pos[i + 1] < y + f.roda * 1.45) borda = Math.max(borda, Math.abs(q.pos[i]));
        expect(Math.abs(x) + larguraRoda(f) / 2, `${f.id} roda em ${z}`).toBeLessThan(borda - 0.01);
      }
    }
  });

  it('bater numa zona destrói aquela zona e deixa a oposta intacta', () => {
    for (const f of CARROS) for (let z = 0; z < 12; z++) {
      if (z === 4 || z === 7) continue;
      const d = new Dano(molde(f)), [x, y, zz] = d.centroZona(z), fil = Math.floor(z / 3), col = z % 3;
      const n = fil === 0 ? [0, -1] : fil === 3 ? [0, 1] : [col === 0 ? -1 : 1, 0];
      const px = fil === 0 || fil === 3 ? x : Math.sign(x) * d.m.w, pz = fil === 0 ? d.m.l : fil === 3 ? -d.m.l : zz;
      d.aplica({ x: px, y, z: pz, dx: n[0], dy: 0, dz: n[1], f: 24, sem: 5 });
      const oposta = (3 - fil) * 3 + (2 - col);
      expect(d.zonas[z], `${f.id} zona ${z}`).toBeGreaterThan(0.5);
      expect(d.zonas[z]).toBe(Math.max(...d.zonas));
      expect(d.zonas[oposta], `${f.id} zona ${z} oposta`).toBe(0);
    }
  });

  it('canto da frente esquerda: farol e para-choque sofrem, traseira direita não', () => {
    const d = new Dano(m);
    d.aplica({ x: m.w * 0.8, y: 0.5, z: m.l, dx: 0, dy: 0, dz: -1, f: 26, sem: 1 });
    expect(d.pecas[P.farolE]).toBeGreaterThan(INTEIRA);
    expect(d.pecas[P.parachoqueF]).toBeGreaterThan(INTEIRA);
    for (const p of [P.lanternaD, P.lateralD, P.parachoqueT, P.malas, P.farolD]) expect(d.pecas[p]).toBe(INTEIRA);
  });

  it('mil batidas sorteadas: nada passa do limite nem vira do avesso', () => {
    const R = new Rng(4), d = new Dano(m), out = new Float32Array(m.pos.length);
    for (let i = 0; i < 1000; i++) {
      const a = R.range(0, 6.283);
      d.aplica({ x: Math.sin(a) * m.w, y: R.range(0.2, 1.4), z: Math.cos(a) * m.l, dx: -Math.sin(a), dy: R.range(-0.3, 0.3), dz: -Math.cos(a), f: R.range(4, 70), sem: i });
      if (i % 50 === 0) d.escreve(out);
    }
    for (let i = 0; i < d.pos.length; i += 3) expect(Math.hypot(d.pos[i] - m.pos[i], d.pos[i + 1] - m.pos[i + 1], d.pos[i + 2] - m.pos[i + 2])).toBeLessThan(FUNDO_MAX * 1.45);
    expect(out.every(Number.isFinite)).toBe(true);
  });

  it('o mesmo choque dá sempre o mesmo amassado', () => {
    const a = new Dano(m), b = new Dano(m), c = { x: 0.5, y: 0.5, z: 2, dx: 0, dy: 0, dz: -1, f: 30, sem: 42 };
    a.aplica(c); b.aplica(c);
    expect(a.pos).toEqual(b.pos);
    a.limpa();
    expect(a.pos).toEqual(m.pos);
  });
});

describe('carros da rua', () => {
  it('a frequência cobre todos e soma 100', () => {
    expect(Object.keys(FREQUENCIA).sort()).toEqual(TRAFEGO.map((f) => f.id).sort());
    expect(Object.values(FREQUENCIA).reduce((s, v) => s + v, 0)).toBeCloseTo(100, 6);
  });
  it('todos têm as peças que caem na batida e cabem na própria ficha', () => {
    for (const f of TRAFEGO) {
      const m = molde(f), tem = new Set(m.peca);
      // Atrás da cabine do caminhão há a carga, não um vidro.
      expect(PECAS.filter((q, i) => !tem.has(i) && !(q === 'vidroT' && (f.forma === 'caminhao' || f.forma === 'tanque'))), f.id).toEqual([]);
      let l = 0, h = 0; for (let i = 0; i < m.peca.length; i++) { l = Math.max(l, Math.abs(m.pos[i * 3 + 2])); h = Math.max(h, m.pos[i * 3 + 1]); }
      expect(Math.abs(l - f.comp / 2), `${f.id} comprimento`).toBeLessThan(0.16); expect(Math.abs(h - f.alt), `${f.id} altura`).toBeLessThan(0.3);
      expect(Math.max(...m.idx), f.id).toBeLessThan(m.peca.length);
    }
  });
  it('peça opcional só aparece na pintura que a pede', () => {
    const n = (id: string) => molde(ficha(id)).peca.length;
    expect(n('t_ambulancia')).toBeGreaterThan(n('t_caravan')); expect(n('t_lotacao')).toBeGreaterThan(n('t_kombi')); expect(n('t_bombeiros')).not.toBe(n('t_1113'));
  });
});

describe('estrago à mostra', () => {
  const m = molde(ficha('fubica')), bate = (d: Dano, x: number, z: number, dx: number, dz: number, f: number, sem = 3) => d.aplica({ x: x * d.m.w, y: 0.55, z: z * d.m.l, dx, dy: 0, dz, f, sem });
  it('a tinta sai onde bateu e fica do outro lado', () => {
    const d = new Dano(m); bate(d, 0.4, 1, 0, -1, 40); let frente = 0, tras = 0; for (let v = 0; v < m.peca.length; v++) if (m.pos[v * 3 + 2] > m.l * 0.7) frente = Math.max(frente, d.lata[v]); else if (m.pos[v * 3 + 2] < -m.l * 0.3) tras = Math.max(tras, d.lata[v]);
    expect(frente).toBeGreaterThan(0.6); expect(tras).toBe(0); d.limpa(); expect(Math.max(...d.lata)).toBe(0);
  });
  it('pancada forte de frente trinca o para-brisa antes de quebrar; encostão não', () => {
    const d = new Dano(m); bate(d, 0.4, 1, 0, -1, 9); expect(d.pecas[P.parabrisa]).toBe(INTEIRA); bate(d, 0.4, 1, 0, -1, 30); expect(d.pecas[P.parabrisa]).toBe(1); expect(d.pecas[P.vidroT]).toBe(INTEIRA);
  });
  it('a roda entorta antes de cair, só do lado que bateu', () => {
    const d = new Dano(m); for (let i = 0; i < 40 && d.rodas[0]; i++) { bate(d, 0.95, 0.7, -0.8, -0.6, 14, i); if (d.rodas[0]) { if (i > 3) expect(d.tortas[0]).toBeGreaterThan(0); } } expect(d.rodas[0]).toBe(false); expect(d.tortas[0]).toBe(1); expect(d.tortas[3]).toBe(0); d.limpa(); expect(Math.max(...d.tortas)).toBe(0);
  });
  it('roda torta puxa para o lado dela, e dá para corrigir no volante', () => {
    const v = naVia('Reta', 'a', 60, 'fubica', 40), w = naVia('Reta', 'a', 60, 'fubica', 40), r = v.rumo; v.puxa = w.puxa = -0.07; anda(v, { acel: 1 }, 1); anda(w, { acel: 1, vira: 0.07 }, 1); expect(v.rumo - r).toBeGreaterThan(0.01); expect(Math.abs(w.rumo - r)).toBeLessThan((v.rumo - r) * 0.4);
  });
  it('todo carro fechado tem o que mostrar embaixo do capô ou da tampa, dentro do próprio tamanho', () => {
    for (const f of TODOS) { if (f.forma === 'moto') continue; const q = molde(f), v = vaos(q); expect(!!(v.capo ?? v.malas), f.id).toBe(true); for (const c of [v.capo, v.malas]) if (c) { expect(c.b, f.id).toBeLessThanOrEqual(q.l + 0.1); expect(c.a, f.id).toBeGreaterThanOrEqual(-q.l - 0.1); expect(c.w, f.id).toBeLessThanOrEqual(q.w); expect(Math.min(c.ha, c.hb) - v.piso, f.id).toBeGreaterThan(0.25); } }
  });
});

describe('ajuda para quem está atrás', () => {
  it('não vale para o líder nem de perto, e para em 8%', () => { expect(embaloDe(-500)).toBe(1); expect(embaloDe(20)).toBe(1); expect(embaloDe(160)).toBeCloseTo(1.04); expect(embaloDe(300)).toBeCloseTo(1.08); expect(embaloDe(1e6)).toBeCloseTo(1.08); });
});
