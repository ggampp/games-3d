// Simplifica uma malha (posições + índices em binário) com o meshoptimizer.
// Uso: node simplifica.mjs entrada.pos entrada.idx saida.idx alvoTriangulos
// O colapso do Blender trava em malhas feitas de muitas peças soltas; o Prune daqui resolve.
import { readFileSync, writeFileSync } from 'node:fs';
import { MeshoptSimplifier as S } from 'meshoptimizer';

const [, , fp, fi, fo, alvo] = process.argv;
await S.ready;
S.useExperimentalFeatures = true;
const le = (f, T) => { const b = readFileSync(f); return new T(b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength)); };
const pos = le(fp, Float32Array);
const idx = le(fi, Uint32Array);
const meta = Number(alvo) * 3;
// O Prune apaga peças menores que o erro permitido: subir o erro aos poucos evita que ele leve tudo.
let saida = idx, erro = 0;
for (const e of [0.002, 0.004, 0.007, 0.01, 0.014, 0.02, 0.027, 0.035, 0.045, 0.06, 0.08]) {
  const [n, x] = S.simplify(idx, pos, 3, meta, e, ['Prune']);
  if (process.env.DEPURA) console.log('  tenta', e, n.length / 3, x.toFixed(4));
  if (n.length < meta * 0.6) break;
  saida = n; erro = x;
  if (n.length <= meta * 1.02) break;
}
writeFileSync(fo, Buffer.from(saida.buffer, saida.byteOffset, saida.byteLength));
console.log('MESHOPT', idx.length / 3, '->', saida.length / 3, 'erro', erro.toFixed(4));
