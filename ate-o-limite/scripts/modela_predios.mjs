// Constrói os prédios especiais e os pontos famosos com o Sculta e grava src/render/edificios.json.
// Uso: npm run predios [-- nome nome ...]   Fontes em modelos/predios/*.sculta; prévias em artifacts/predios/. Refaz só o que mudou.
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { availableParallelism } from 'node:os';
import { BufferAttribute, BufferGeometry, Color, DoubleSide, Matrix4, Quaternion, Ray, Vector3 } from 'three';
import { MeshBVH } from 'three-mesh-bvh';
const SCULTA = 'sculta-3d@0.6.0', D = 'modelos/predios', T = 'artifacts/predios', SAIDA = 'src/render/edificios.json', VINCO = Math.cos((33 * Math.PI) / 180);
mkdirSync(T, { recursive: true });
const nomes = readdirSync(D).filter((f) => f.endsWith('.sculta') && !f.startsWith('_')).map((f) => f.slice(0, -7)).sort(), fonte = (n) => readFileSync(`${D}/_base.sculta`, 'utf8') + '\n' + readFileSync(`${D}/${n}.sculta`, 'utf8');
const carimbo = (n) => createHash('sha1').update(fonte(n) + readFileSync(process.argv[1], 'utf8')).digest('hex'), pronto = (n) => { try { return JSON.parse(readFileSync(`${T}/${n}.json`, 'utf8')).carimbo === carimbo(n); } catch { return false; } };
const roda = (cmd, args, shell) => new Promise((ok) => { let o = ''; const f = spawn(cmd, args, { shell }); f.stdout.on('data', (d) => (o += d)); f.stderr.on('data', (d) => (o += d)); f.on('close', (c) => ok([c, o])); });

function triangulos(n) {
  const b = readFileSync(`${T}/${n}.glb`), l = b.readUInt32LE(12), j = JSON.parse(b.subarray(20, 20 + l)), bin = b.subarray(28 + l), tris = [];
  const le = (i) => { const a = j.accessors[i], v = j.bufferViews[a.bufferView], o = bin.byteOffset + (v.byteOffset ?? 0) + (a.byteOffset ?? 0), q = a.count * (a.type === 'VEC3' ? 3 : 1), A = { 5126: Float32Array, 5125: Uint32Array, 5123: Uint16Array, 5121: Uint8Array }[a.componentType]; return new A(bin.buffer.slice(o, o + q * A.BYTES_PER_ELEMENT)); };
  const desce = (i, pai) => { const no = j.nodes[i], m = no.matrix ? new Matrix4().fromArray(no.matrix) : new Matrix4().compose(new Vector3(...(no.translation ?? [0, 0, 0])), new Quaternion(...(no.rotation ?? [0, 0, 0, 1])), new Vector3(...(no.scale ?? [1, 1, 1]))), M = pai.clone().multiply(m);
    if (no.mesh !== undefined) for (const p of j.meshes[no.mesh].primitives) { const pos = le(p.attributes.POSITION), idx = le(p.indices), mat = j.materials[p.material]; for (let k = 0; k < idx.length; k += 3) { const v = [0, 1, 2].map((q) => new Vector3().fromArray(pos, idx[k + q] * 3).applyMatrix4(M)); if (M.determinant() < 0) v.reverse(); tris.push({ v, mat: mat.name, cor: mat.pbrMetallicRoughness.baseColorFactor }); } }
    for (const c of no.children ?? []) desce(c, M); };
  for (const i of j.scenes[j.scene ?? 0].nodes) desce(i, new Matrix4());
  return tris;
}
/** Em triângulo grande olham-se mais pontos: numa parede cheia de janelas, sete podiam cair todos atrás delas. */
const MAIS = []; for (let i = 0; i < 9; i++) for (let j = 0; j < 9 - i; j++) MAIS.push([0.03 + i * 0.11, 0.03 + j * 0.11]);
const AM = [[0.34, 0.33], [0.06, 0.06], [0.88, 0.06], [0.06, 0.88], [0.47, 0.06], [0.06, 0.47], [0.47, 0.47]], DIRS = Array.from({ length: 24 }, (_, i) => { const y = 1 - (i + 0.5) / 24, r = Math.sqrt(1 - y * y), a = i * 2.39996; return new Vector3(Math.cos(a) * r, y, Math.sin(a) * r); });
/** Tira o que nunca se vê e mede a sombra de contato, que vai pintada na cor. */
function luz(tris) {
  const g = new BufferGeometry(); g.setAttribute('position', new BufferAttribute(new Float32Array(tris.flatMap((t) => t.v.flatMap((v) => [v.x, v.y, v.z]))), 3));
  const bvh = new MeshBVH(g), ray = new Ray(), up = new Vector3(0, 1, 0), d = new Vector3(), n = new Vector3(), e = new Vector3(), c = new Vector3(), base = new Vector3(), lado = new Vector3();
  return tris.filter((t) => {
    const [A, B, C] = t.v; n.subVectors(B, A).cross(e.subVectors(C, A)); const area = n.length(); if (area < 1e-6) return false; n.divideScalar(area); if (n.y < -0.9 && A.y < 0.05) return false;
    const pts = area > 8 ? MAIS : AM; lado.crossVectors(Math.abs(n.y) > 0.9 ? new Vector3(1, 0, 0) : up, n).normalize(); base.crossVectors(n, lado); let livre = 0, soma = 0;
    for (const [u, v] of pts) { c.copy(A).multiplyScalar(1 - u - v).addScaledVector(B, u).addScaledVector(C, v).addScaledVector(n, 0.012);
      for (const h of DIRS) { d.copy(n).multiplyScalar(h.y).addScaledVector(lado, h.x).addScaledVector(base, h.z); ray.origin.copy(c); ray.direction.copy(d); const hit = bvh.raycastFirst(ray, DoubleSide), k = hit ? hit.distance : 99; if (!hit) livre++; const chao = d.y < -0.05 && c.y / -d.y < 4 ? 0.6 : 1; soma += h.y * Math.min(1, k / 2.6) * chao; } }
    t.ao = soma / (pts.length * DIRS.reduce((s, h) => s + h.y, 0)); t.n = n.clone(); t.area = area; return livre > 0;
  });
}
function monta(tris) {
  const K = (v) => `${Math.round(v.x * 100)},${Math.round(v.y * 100)},${Math.round(v.z * 100)}`, por = new Map(), ao = new Map(), V = new Map(), pos = [], nor = [], cor = [], vid = [], idx = [], n = new Vector3(), c = new Color(), topo = Math.max(...tris.flatMap((t) => t.v.map((v) => v.y)));
  for (const t of tris) for (const v of t.v) { const k = `${t.mat}|${K(v)}`; (por.get(k) ?? por.set(k, []).get(k)).push(t); const a = ao.get(k) ?? [0, 0]; a[0] += t.ao * t.area; a[1] += t.area; ao.set(k, a); }
  for (const t of tris) { const tri = t.v.map((v) => { const k = `${t.mat}|${K(v)}`; n.set(0, 0, 0); for (const o of por.get(k)) if (o.n.dot(t.n) > VINCO) n.addScaledVector(o.n, o.area); n.normalize(); const q = `${k}|${Math.round(n.x * 9)},${Math.round(n.y * 9)},${Math.round(n.z * 9)}`; let i = V.get(q);
    if (i === undefined) { i = pos.length / 3; V.set(q, i); pos.push(Math.round(v.x * 100), Math.round(v.y * 100), Math.round(v.z * 100)); nor.push(...[n.x, n.y, n.z].map((u) => Math.round(u * 127))); const a = ao.get(k), s = t.mat === 'luz' ? 1 : (0.5 + 0.5 * Math.min(1, (a[0] / a[1]) * 1.25)) * (0.88 + 0.14 * Math.min(1, v.y / Math.min(12, topo))); c.setRGB(...t.cor.slice(0, 3)).multiplyScalar(s).convertLinearToSRGB(); cor.push(...[c.r, c.g, c.b].map((u) => Math.round(Math.min(1, u) * 255))); vid.push(t.mat === 'vidro' ? 1 : t.mat === 'luz' ? 2 : 0); } return i; });
    if (tri[0] !== tri[1] && tri[1] !== tri[2] && tri[0] !== tri[2]) idx.push(...tri); }
  const lim = [0, 1, 2].map((k) => { let a = 1e9, b = -1e9; for (let i = k; i < pos.length; i += 3) { a = Math.min(a, pos[i]); b = Math.max(b, pos[i]); } return [a / 100, b / 100]; }), b = (A, l) => Buffer.from(new A(l).buffer).toString('base64');
  return { lim, pos: b(Int16Array, pos), nor: b(Int8Array, nor), cor: b(Uint8Array, cor), vid: b(Uint8Array, vid), idx: b(Uint16Array, idx) };
}
const args = process.argv.slice(2);
if (args[0] === '--um') {
  const n = args[1]; writeFileSync(`${T}/${n}.sculta`, fonte(n));
  const [c, o] = await roda('npx', ['-y', SCULTA, 'eval', '--scene', '--no-strict', '--view', 'quad', '--size', '900', '--out', `${T}/${n}.glb`, '--render', `${T}/${n}.png`, `${T}/${n}.sculta`], true);
  if (c || !existsSync(`${T}/${n}.glb`)) { console.log(n, 'ERRO', o.slice(-900)); process.exit(1); }
  const bruto = triangulos(n), m = monta(luz(bruto)); writeFileSync(`${T}/${n}.json`, JSON.stringify({ carimbo: carimbo(n), m }));
  console.log(n.padEnd(15), `${bruto.length} -> ${Buffer.from(m.idx, 'base64').length / 6} triângulos, ${m.lim.map(([a, b]) => `${a}..${b}`).join(' × ')}`);
} else {
  const fila = nomes.filter((n) => (args.length ? args.includes(n) : !pronto(n)));
  await Promise.all(Array.from({ length: Math.max(2, Math.min(8, availableParallelism() - 2)) }, async () => { for (let n; (n = fila.shift()); ) process.stdout.write((await roda(process.execPath, [process.argv[1], '--um', n], false))[1]); }));
  const s = {}; for (const n of nomes) if (existsSync(`${T}/${n}.json`)) s[n] = JSON.parse(readFileSync(`${T}/${n}.json`, 'utf8')).m; else console.log('sem modelo:', n);
  writeFileSync(SAIDA, JSON.stringify(s)); console.log(SAIDA, Object.keys(s).length, 'prédios', (readFileSync(SAIDA).length / 1e6).toFixed(2), 'MB');
}
