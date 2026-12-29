import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { CenaMenu } from '../src/render/cenaMenu.ts';
import { indice } from '../src/drive/carros.ts';
import type { Palco } from '../src/render/palco.ts';
import { niteroi } from './mapa.ts';

/** Um palco de mentira, que só anota onde o carro e a câmera estiveram. */
function filma(carro: string, seg: number) {
  const cid = niteroi(), c = new CenaMenu(cid), carros: number[][] = [], camera: number[][] = [], nada = () => { /* fora */ };
  const pal = { frota: { inicio: nada, fim: nada, chao: nada, carro: (v: { id: number; p: number[] }) => { if (v.id === 60001) carros.push([...v.p]); } }, fx: { limpa: nada, marca: nada, semMarca: nada, fumaPneu: nada, faisca: nada }, fixa: (p: number[]) => camera.push([...p]) } as unknown as Palco;
  c.comeca(indice(carro), 0xffffff); let voltas = 0; c.recomeca = () => voltas++; for (let t = 0; t < seg; t += 1 / 30) c.passo(1 / 30, pal); return { cid, c, carros, camera, voltas };
}

describe('cena do menu', () => {
  it('o carro anda liso pela orla inteira, sempre em cima da pista, e recomeça', () => {
    const { cid, c, carros, voltas } = filma('fubica', c0 + 20); expect(c.comp).toBeGreaterThan(2000); expect(voltas).toBe(1); let fora = 0, pulos = 0;
    carros.forEach((p, i) => { if (cid.livre(p[0], p[2], -1)) fora++; if (i && Math.hypot(p[0] - carros[i - 1][0], p[2] - carros[i - 1][2]) > 1.2) pulos++; }); expect(fora).toBe(0); expect(pulos).toBe(1);
  });
  it('a câmera não entra em prédio nem no chão', () => {
    const { cid, camera, carros } = filma('fubica', 60); let ruim = 0; camera.forEach((q, i) => { if (q[1] < cid.chao(q[0], q[2], q[1] + 1).y + 0.3 || cid.alcance(carros[i][0], carros[i][2], q[0], q[2], q[1]) < 1) ruim++; }); expect(ruim).toBe(0);
  });
  it('a garagem fica ao lado do calçadão, com o mar na frente', () => { const { cid, c } = filma('fubica', 0.1), g = c.vaga(cid); expect(cid.livre(g.pos[0], g.pos[2], 0)).toBe(false); let mar = false; for (let d = 20; d < 260; d += 10) if (cid.terreno(g.pos[0] + g.v[0] * d, g.pos[2] + g.v[1] * d) < 0.5) mar = true; expect(mar).toBe(true); });
  it('a letra do jogo e a da tela de login são a mesma', () => { expect(readFileSync('src/ui/limite.woff2').equals(readFileSync('site/entrada/limite.woff2'))).toBe(true); });
});
const c0 = 2700 / 17;
