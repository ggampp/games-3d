import { Cidade } from '../src/city/cidade.ts';
import atalhos from '../src/city/atalhos.json';
import dados from '../src/city/niteroi.json';
import epoca from '../src/city/epoca.json';
import predios from '../src/city/predios.json';
import type { Planta, Tipo } from '../src/city/ruas.ts';

export const niteroi = () => new Cidade({ ...(dados as unknown as Planta), ...(predios as unknown as Pick<Planta, 'predios'>), atalhos, epoca });

/**
 * Pista de prova: uma avenida reta e plana de 3 km, uma ponte de 3 km sobre o mar com uma crista no meio
 * e um quarteirão com uma rua de mão única. Serve para medir o carro sem depender do mapa do jogo.
 */
export function pista() {
  const grade = [-600, -600, 400, 130], [tx0, tz0, nx, nz] = grade, nos = [[0, 0, 4], [3000, 0, 4], [0, 500, 4], [3000, 500, 4], [1500, 0, 4], [1500, -300, 4], [1800, -300, 4], [1800, 0, 4]], trechos: Planta['trechos'] = [];
  const liga = (a: number, b: number, tipo: Tipo, nome: string, faixas: number, meia: number, mao = 0, y = (_: number) => 4) => {
    const [ax, az] = nos[a], [bx, bz] = nos[b], n = Math.round(Math.hypot(bx - ax, bz - az) / 8);
    trechos.push({ a, b, tipo, nome, faixas, meia, mao, alto: 0, pts: Array.from({ length: n + 1 }, (_, i) => [ax + ((bx - ax) * i) / n, az + ((bz - az) * i) / n, y(i / n)]) });
  };
  liga(0, 4, 'expressa', 'Reta', 3, 13); liga(4, 7, 'expressa', 'Reta', 3, 13); liga(7, 1, 'expressa', 'Reta', 3, 13);
  // Sobe 6%, dobra em 24 m e desce.
  liga(2, 3, 'ponte', 'Ponte', 4, 17, 0, (u) => { const d = Math.abs(u - 0.5) * 3000; return Math.max(4, d < 12 ? 32 - (d * d * 0.06) / 24 : 31.64 - (d - 12) * 0.06); });
  liga(0, 2, 'avenida', 'Beira', 2, 9.5); liga(1, 3, 'avenida', 'Outra Beira', 2, 9.5);
  liga(4, 5, 'rua', 'Lateral', 1, 6.5); liga(6, 5, 'avenida', 'Contramão', 2, 7, 1); liga(6, 7, 'rua', 'Volta', 1, 6.5);
  const h = new Int16Array((nx + 1) * (nz + 1));
  for (let j = 0; j <= nz; j++) for (let i = 0; i <= nx; i++) { const x = tx0 + i * 12, z = tz0 + j * 12; h[j * (nx + 1) + i] = (z > 200 && x > 60 && x < 2940 ? -8 : 3.65) * 20; }
  const b64 = (b: ArrayBuffer) => Buffer.from(b).toString('base64');
  return new Cidade({ longe: { cel: 96, nx: 2, nz: 2, h: b64(new Uint16Array(4).buffer) }, nome: 'pista', credito: '', nos, grade, lugares: { a: 0, b: 1, ponte: 2, fim: 3, esquina: 4, alto: 5, saida: 6, volta: 7 }, trechos, alturas: b64(h.buffer), verde: b64(new Uint8Array(Math.ceil(nx / 8) * nz).buffer), predios: [] });
}
