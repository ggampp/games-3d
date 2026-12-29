import { beforeAll, describe, expect, it } from 'vitest';
import { Cidade } from '../src/city/cidade.ts';
import { Rng, type Quat } from '../src/core/util.ts';
import { Dano } from '../src/crash/dano.ts';
import { iniciaFisica } from '../src/crash/destrocos.ts';
import { molde } from '../src/crash/forma.ts';
import { ficha, TODOS } from '../src/drive/carros.ts';
import { PARADO } from '../src/drive/veiculo.ts';
import { choquesAte, desempacota, empacota, Gravador, leQuadro, tamanho } from '../src/replay/fita.ts';
import { Mundo } from '../src/sim/mundo.ts';

const DT = 1 / 60;
let cid: Cidade;
beforeAll(async () => { await iniciaFisica(); cid = new Cidade(); });

describe('replay', () => {
  it('a rotação compactada erra menos de meio grau', () => {
    const R = new Rng(3);
    for (let i = 0; i < 2000; i++) {
      const q = [R.range(-1, 1), R.range(-1, 1), R.range(-1, 1), R.range(-1, 1)] as Quat, n = Math.hypot(...q);
      for (let k = 0; k < 4; k++) q[k] /= n;
      const d = desempacota(empacota(q)), dot = Math.abs(d[0] * q[0] + d[1] * q[1] + d[2] * q[2] + d[3] * q[3]);
      expect(2 * Math.acos(Math.min(1, dot)) * 57.3).toBeLessThan(0.5);
    }
  });

  it('repete posição e lataria iguais às da batida, indo e voltando', () => {
    const w = new Mundo(cid, ficha('marreta'), 0xffffff), g = new Gravador();
    w.limpa(); w.largada(w.jogador, 'vargas0', null, 0, 40);
    const via = cid.via('Avenida Presidente Vargas', 'vargas0'), p = cid.ponto(via, 30, -w.traf.lado(via, 0));
    w.jogador.v.coloca(p.x, p.y, p.z, Math.atan2(p.dx, p.dz), 50);
    const u = w.traf.poe(via, via.len - 150, false, 0, ficha('t_van'))!;
    u.v = 12;
    const fotos: { q: number; pos: Map<number, Float32Array>; p: Map<number, number[]> }[] = [];
    w.jogador.protegido = 0;
    let bateu = -1;
    for (let i = 0; i < 60 * 9; i++) {
      w.ev.length = 0;
      w.passo(DT, { ...PARADO, acel: 1, vira: w.jogador.batido ? 1 : 0 });
      if (w.ev.some((e) => e.t === 'batida' && e.id === w.jogador.id) && bateu < 0) bateu = i;
      g.grava(w);
      if (i % 40 === 0) fotos.push({ q: i, pos: new Map([...w.destrocos.values()].map((d) => [d.id, d.dano.pos.slice()])), p: new Map([...w.destrocos.values()].map((d) => [d.id, [...d.p]])) });
    }
    expect(bateu).toBeGreaterThan(0);
    const f = g.recorta(0, 9999, bateu, w.jogador.id, { quando: 0, lugar: '', prejuizo: 0, forca: 0, atingidos: 0, pecas: 0, voo: 0, carro: 0, titulo: '' });
    // De trás para a frente: voltar no tempo tem de recompor o carro.
    for (const k of [...fotos].reverse()) {
      const ch = choquesAte(f, k.q), quadro = leQuadro(f.quadros[k.q]);
      for (const [id, pos] of k.pos) {
        const a = f.atores.find((q) => q.id === id)!, d = new Dano(molde(TODOS[a.fi]));
        for (const c of ch.get(id) ?? []) d.aplica(c);
        expect(d.pos).toEqual(pos);
        const v = k.p.get(id)!, r = quadro.get(id)!.p;
        for (let i = 0; i < 3; i++) expect(Math.abs(v[i] - r[i])).toBeLessThan(0.001);
      }
    }
    expect(w.jogador.dano.choques.length).toBeGreaterThan(0);
    expect(tamanho(f) / f.quadros.length * 720).toBeLessThan(1.6e6);
  });

  it('a memória não cresce para sempre e guarda o estrago anterior', () => {
    const w = new Mundo(cid, ficha('marreta'), 0xffffff), g = new Gravador();
    w.limpa(); w.largada(w.jogador, 'vargas0', null, 0, 0);
    w.jogador.dano.limpa();
    w.passo(DT, PARADO); w.ev.length = 0;
    w.amassa(w.jogador, [w.jogador.v.x + 1, w.jogador.v.y + 0.5, w.jogador.v.z], [-1, 0, 0], 10);
    g.grava(w); w.ev.length = 0;
    for (let i = 0; i < 60 * 60; i++) g.grava(w);
    expect(g.n - g.inicio).toBeLessThan(46 * 60 + 301);
    const f = g.recorta(g.n - 100, g.n, g.n - 50, w.jogador.id, { quando: 0, lugar: '', prejuizo: 0, forca: 0, atingidos: 0, pecas: 0, voo: 0, carro: 0, titulo: '' });
    expect(f.atores.find((a) => a.id === w.jogador.id)!.antes.length).toBe(1);
  });
});
