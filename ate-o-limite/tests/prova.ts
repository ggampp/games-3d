import { beforeAll, describe, expect, it } from 'vitest';
import { appendFileSync } from 'node:fs';
import type { Cidade } from '../src/city/cidade.ts';
import { iniciaFisica } from '../src/crash/destrocos.ts';
import { ficha } from '../src/drive/carros.ts';
import { MISSOES } from '../src/missions/dados.ts';
import { Partida } from '../src/missions/partida.ts';
import { Mundo } from '../src/sim/mundo.ts';
import { Robo } from '../src/sim/robo.ts';
import { niteroi } from './mapa.ts';

const DT = 1 / 60;
/** O robô joga a missão e devolve o resultado. Tenta de novo se perder, como qualquer pessoa. */
export function joga(cid: Cidade, n: number, tentativa: number) {
  const m = MISSOES.find((q) => q.n === n)!, carro = ['marreta', 'relampago', 'cometa'][tentativa % 3], w = new Mundo(cid, ficha(carro), 0xffffff);
  w.semeia(tentativa);
  const p = new Partida(w, m, m.carro ? undefined : { f: carro, cor: 0xffffff }), r = new Robo(w, p);
  let t = 0, max = 0;
  const t0 = performance.now();
  for (; t < 420 && !p.motor.fim; t += DT) {
    w.ev.length = 0;
    w.tempo(DT);
    w.passo(DT, r.comando(DT));
    if (w.jogador.batido && w.acabouBatida && w.modo === 'normal') w.volta(false);
    p.passo(DT);
    max = Math.max(max, w.jogador.v.v);
    if (!Number.isFinite(w.jogador.v.x + w.jogador.v.y)) throw new Error('posição inválida');
  }
  const M = p.motor;
  return { estrelas: M.estrelas, linha: `${String(n).padStart(2)} ${m.nome.padEnd(22)} ${m.tipo.padEnd(11)} ${M.estrelas}* ${M.motivo.padEnd(26)} t=${M.t.toFixed(0)}s comp=${p.comp.toFixed(0)}m metas=${M.metas.join('/')} batidas=${M.batidas} max=${(max * 3.6).toFixed(0)} tent=${tentativa + 1} ${((performance.now() - t0) / (t / DT)).toFixed(2)}ms/passo` };
}

export function provaMissoes(k: number) {
  describe(`missões ${k}`, () => {
    let cid: Cidade;
    beforeAll(async () => { await iniciaFisica(); cid = niteroi(); });
    for (const m of MISSOES.filter((q) => q.n % 8 === k)) it(`${m.n} ${m.nome}: o robô vence`, () => {
      let r = joga(cid, m.n, 0);
      for (let i = 1; i < 9 && r.estrelas < 1; i++) { if (process.env.RELATO) appendFileSync(process.env.RELATO, `   ${r.linha}\n`); r = joga(cid, m.n, i); }
      if (process.env.RELATO) appendFileSync(process.env.RELATO, `${r.linha}\n`);
      expect(r.estrelas, r.linha).toBeGreaterThan(0);
    }, 120000);
  });
}
