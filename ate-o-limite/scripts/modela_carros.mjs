// Constrói os carros com o Sculta e grava src/crash/modelos.json.
// Uso: npm run carros [-- id id ...]     Fontes em modelos/*.sculta; prévias em artifacts/carros/.
// Cada carro = medidas (<id>.sculta) + molde comum (_carro, _pesado...) + detalhes próprios (<id>_extra.sculta).
import { execFileSync, spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { availableParallelism } from 'node:os';
import { BufferAttribute, BufferGeometry, DoubleSide, Matrix4, Quaternion, Ray, Vector3 } from 'three';
import { MeshBVH } from 'three-mesh-bvh';

const SCULTA = 'sculta-3d@0.6.0', SAIDA = 'src/crash/modelos.json', T = 'artifacts/carros';
/** id do carro: [moldes, maior aresta em metros, troca de materiais, grupos de peças opcionais que nunca aparecem juntos] */
export const FROTA = JSON.parse(readFileSync('modelos/frota.json', 'utf8'));
const PECAS = ['miolo', 'parachoqueF', 'parachoqueT', 'capo', 'malas', 'portaE', 'portaD', 'paralamaE', 'paralamaD', 'lateralE', 'lateralD', 'teto', 'parabrisa', 'vidroT', 'vidroE', 'vidroD', 'farolE', 'farolD', 'lanternaE', 'lanternaD'];
const VINCO = Math.cos((33 * Math.PI) / 180);
mkdirSync(T, { recursive: true });

const fonteDe = (id) => ['_base', id, ...FROTA[id][0], id + '_extra'].map((f) => `modelos/${f}.sculta`).filter((f) => existsSync(f)).map((f) => readFileSync(f, 'utf8')).join('\n');
/** Muda quando muda a fonte do carro, a ficha dele ou este conversor: só então vale refazer. */
const carimbo = (id) => createHash('sha1').update(fonteDe(id) + JSON.stringify(FROTA[id]) + readFileSync(process.argv[1], 'utf8')).digest('hex');
const pronto = (id) => { try { return JSON.parse(readFileSync(`${T}/${id}.json`, 'utf8')).carimbo === carimbo(id); } catch { return false; } };

function sculta(id, troca = {}) {
  const fonte = fonteDe(id);
  writeFileSync(`${T}/${id}.sculta`, fonte);
  const o = execFileSync('npx', ['-y', SCULTA, 'eval', '--scene', '--no-strict', '--view', 'quad', '--size', '1000', '--out', `${T}/${id}.glb`, '--render', `${T}/${id}.png`, `${T}/${id}.sculta`], { shell: true, encoding: 'utf8', maxBuffer: 5e7 });
  const ruins = o.split('\n').filter((l) => /WT=/.test(l) && !/WT=ok NM=0/.test(l));
  if (ruins.length) console.log('  malha aberta:', ruins.map((l) => l.slice(0, 70)).join(' | '));
  const b = readFileSync(`${T}/${id}.glb`), n = b.readUInt32LE(12), j = JSON.parse(b.subarray(20, 20 + n)), bin = b.subarray(28 + n);
  const le = (i) => { const a = j.accessors[i], v = j.bufferViews[a.bufferView], o = bin.byteOffset + (v.byteOffset ?? 0) + (a.byteOffset ?? 0), q = a.count * (a.type === 'VEC3' ? 3 : 1); const c = bin.buffer.slice(o, o + q * (a.componentType === 5123 ? 2 : 4)); return a.componentType === 5126 ? new Float32Array(c) : a.componentType === 5123 ? new Uint16Array(c) : new Uint32Array(c); };
  const tris = [];
  // Peças iguais ou espelhadas saem como uma malha só, com a posição guardada no nó.
  const nos = [], desce = (i, pai) => { const no = j.nodes[i], m = no.matrix ? new Matrix4().fromArray(no.matrix) : new Matrix4().compose(new Vector3(...(no.translation ?? [0, 0, 0])), new Quaternion(...(no.rotation ?? [0, 0, 0, 1])), new Vector3(...(no.scale ?? [1, 1, 1]))); m.premultiply(pai); if (no.mesh !== undefined) nos.push([no, m]); for (const f of no.children ?? []) desce(f, m); };
  for (const i of j.scenes[j.scene ?? 0].nodes) desce(i, new Matrix4());
  for (const [no, M] of nos) for (const p of j.meshes[no.mesh].primitives) {
    const pos = le(p.attributes.POSITION), idx = le(p.indices), bruto = j.materials[p.material], m = troca[bruto.name] ? { ...(j.materials.find((q) => q.name === troca[bruto.name]) ?? bruto), name: troca[bruto.name] } : bruto;
    const peca = PECAS.indexOf(no.name.split('_')[0]);
    if (peca < 0 && !id.startsWith('roda')) throw new Error(`${id}: peça desconhecida ${no.name}`);
    for (let i = 0; i < idx.length; i += 3) {
      const v = [0, 1, 2].map((k) => new Vector3().fromArray(pos, idx[i + k] * 3).applyMatrix4(M)); if (M.determinant() < 0) v.reverse();
      tris.push({ v, peca: Math.max(0, peca), mat: m.name, m });
    }
  }
  return tris;
}

const chave = (v) => `${Math.round(v.x * 2000)},${Math.round(v.y * 2000)},${Math.round(v.z * 2000)}`;
/** Divide arestas longas pelo meio, para a lataria ter onde dobrar. A mesma aresta divide igual dos dois lados. */
function divide(tris, max) {
  for (let volta = 0; volta < 5; volta++) {
    const out = []; let mexeu = false;
    for (const t of tris) {
      const [a, b, c] = t.v, L = [[a, b], [b, c], [c, a]].map(([p, q]) => p.distanceTo(q)), lim = t.peca === 0 ? 9 : max, m = L.map((l) => l > lim);
      if (!m.some(Boolean)) { out.push(t); continue; }
      mexeu = true;
      const M = [[a, b], [b, c], [c, a]].map(([p, q]) => p.clone().add(q).multiplyScalar(0.5)), poe = (...v) => out.push({ ...t, v }), n = m.filter(Boolean).length;
      if (n === 3) { poe(a, M[0], M[2]); poe(M[0], b, M[1]); poe(M[2], M[1], c); poe(M[0], M[1], M[2]); }
      else if (n === 1) { const k = m.indexOf(true), p = t.v[k], q = t.v[(k + 1) % 3], r = t.v[(k + 2) % 3]; poe(p, M[k], r); poe(M[k], q, r); }
      else { const k = m.indexOf(false), p = t.v[k], q = t.v[(k + 1) % 3], r = t.v[(k + 2) % 3], m1 = M[(k + 1) % 3], m2 = M[(k + 2) % 3]; poe(m1, r, m2); poe(p, q, m1); poe(p, m1, m2); }
    }
    tris = out;
    if (!mexeu) break;
  }
  return tris;
}

const AMOSTRAS = [[0.34, 0.33], [0.12, 0.12], [0.76, 0.12], [0.12, 0.76]];
/** Vidros, luzes e abas somem em parte na lataria: olham-se mais pontos, até rente às bordas, para não faltar um pedaço à vista. */
const FINAS = [[0.34, 0.33], [0.03, 0.03], [0.94, 0.03], [0.03, 0.94], [0.48, 0.03], [0.03, 0.48], [0.48, 0.48], [0.2, 0.2], [0.6, 0.2], [0.2, 0.6]];
const DIRS = Array.from({ length: 28 }, (_, i) => { const y = 1 - (i + 0.5) / 28, r = Math.sqrt(1 - y * y), a = i * 2.39996; return new Vector3(Math.cos(a) * r, y, Math.sin(a) * r); });
/** Tira o que nunca se vê e mede a sombra de contato (0 a 1) em cada triângulo. */
function luz(tris) {
  const g = new BufferGeometry(); g.setAttribute('position', new BufferAttribute(new Float32Array(tris.flatMap((t) => t.v.flatMap((v) => [v.x, v.y, v.z]))), 3));
  const bvh = new MeshBVH(g), ray = new Ray(), q = new Vector3(), up = new Vector3(0, 1, 0), d = new Vector3(), n = new Vector3(), e = new Vector3(), c = new Vector3();
  const base = new Vector3(), lado = new Vector3();
  return tris.filter((t) => {
    const [A, B, C] = t.v; n.subVectors(B, A).cross(e.subVectors(C, A)); const area = n.length(); if (area < 1e-9) return false; n.divideScalar(area);
    if (t.mat === 'letra' && Math.abs(n.z) < 0.8) return false; // letra da placa: só a face, sem a beirada
    lado.crossVectors(Math.abs(n.y) > 0.9 ? new Vector3(1, 0, 0) : up, n).normalize(); base.crossVectors(n, lado);
    let livre = 0, soma = 0;
    const am = t.peca >= 12 || (area >= 0.003 && t.peca) ? FINAS : area < 0.003 ? AMOSTRAS.slice(0, 1) : AMOSTRAS;
    for (const [u, v] of am) {
      c.copy(A).multiplyScalar(1 - u - v).addScaledVector(B, u).addScaledVector(C, v).addScaledVector(n, 0.003);
      for (const h of DIRS) {
        d.copy(n).multiplyScalar(h.y).addScaledVector(lado, h.x).addScaledVector(base, h.z); ray.origin.copy(c); ray.direction.copy(d);
        const hit = bvh.raycastFirst(ray, DoubleSide), k = hit ? hit.distance : 99;
        if (!hit) livre++;
        const chao = d.y < -0.05 ? (c.y / -d.y < 0.9 ? 0.45 : 0.75) : 1; // o asfalto também escurece por baixo
        soma += h.y * (k > 0.55 ? chao : (k / 0.55) * chao);
      }
    }
    t.ao = soma / (am.length * DIRS.reduce((s, h) => s + h.y, 0)); t.n = n.clone(); t.area = area; void q;
    return t.peca === 0 ? livre > 0 || n.y > -0.7 : livre > (t.peca >= 12 ? 0 : area < 0.003 ? 1 : 12);
  });
}

/** Peças opcionais (material op_...) não podem esconder as do carro nem as de outro grupo: cada grupo é olhado à parte. */
function luzPorGrupo(tris, grupos) {
  const op = tris.filter((t) => t.mat.startsWith('op_')); if (!op.length) return luz(tris);
  const base = tris.filter((t) => !t.mat.startsWith('op_')), gs = grupos ?? [[...new Set(op.map((t) => t.mat))]];
  const extras = gs.flatMap((g) => luz([...base, ...op.filter((t) => g.includes(t.mat))]).filter((t) => t.mat.startsWith('op_')).map((t) => ({ ...t })));
  return [...luz(base), ...extras];
}

const CLASSE = {}; const TABELA = [];
const classe = (m) => { if (!(m.name in CLASSE)) { const p = m.pbrMetallicRoughness; CLASSE[m.name] = TABELA.length; TABELA.push({ nome: m.name, cor: p.baseColorFactor.slice(0, 3).map((v) => +v.toFixed(4)), r: +p.roughnessFactor.toFixed(3), m: +p.metallicFactor.toFixed(3) }); } return CLASSE[m.name]; };

function monta(tris) {
  const por = new Map(), ao = new Map();
  for (const t of tris) for (const v of t.v) { const k = `${t.peca}|${t.mat}|${chave(v)}`; (por.get(k) ?? por.set(k, []).get(k)).push(t); const a = ao.get(k) ?? [0, 0]; a[0] += t.ao * t.area; a[1] += t.area; ao.set(k, a); }
  const V = new Map(), pos = [], nor = [], som = [], cls = [], pec = [], idx = [], n = new Vector3();
  for (const t of tris) for (const v of t.v) {
    const k = `${t.peca}|${t.mat}|${chave(v)}`; n.set(0, 0, 0);
    for (const o of por.get(k)) if (o.n.dot(t.n) > VINCO) n.addScaledVector(o.n, o.area);
    n.normalize(); const q = `${k}|${Math.round(n.x * 11)},${Math.round(n.y * 11)},${Math.round(n.z * 11)}`;
    let i = V.get(q);
    if (i === undefined) { i = pos.length / 3; V.set(q, i); pos.push(...[v.x, v.y, v.z].map((c) => Math.round(c * 2000))); nor.push(...[n.x, n.y, n.z].map((c) => Math.round(c * 127))); const a = ao.get(k); som.push(Math.round(Math.min(1, a[0] / a[1]) * 255)); cls.push(classe(t.m)); pec.push(t.peca); }
    idx.push(i);
  }
  const limpo = []; for (let i = 0; i < idx.length; i += 3) if (idx[i] !== idx[i + 1] && idx[i + 1] !== idx[i + 2] && idx[i] !== idx[i + 2]) limpo.push(idx[i], idx[i + 1], idx[i + 2]);
  if (pos.length / 3 > 65535) throw new Error('vértices demais');
  const b = (A, l) => Buffer.from(new A(l).buffer).toString('base64');
  return { v: pos.length / 3, t: limpo.length / 3, pos: b(Int16Array, pos), nor: b(Int8Array, nor), ao: b(Uint8Array, som), cls: b(Uint8Array, cls), peca: b(Uint8Array, pec), idx: b(Uint16Array, limpo) };
}

// Cada carro num processo próprio; no fim as partes são juntadas, sempre na mesma ordem.
const args = process.argv.slice(2);
if (args[0] === '--um') {
  const id = args[1], [, aresta, troca, grupos] = FROTA[id], t0 = performance.now(), bruto = sculta(id, troca), t = luzPorGrupo(divide(bruto, aresta), grupos), m = monta(t);
  writeFileSync(`${T}/${id}.json`, JSON.stringify({ carimbo: carimbo(id), classes: TABELA, m }));
  const lim = (k) => t.flatMap((q) => q.v.map((v) => v[k])).reduce(([a, b], v) => [Math.min(a, v), Math.max(b, v)], [9, -9]).map((v) => v.toFixed(2)).join('..'), por = {};
  for (const q of t) por[q.peca] = (por[q.peca] ?? 0) + 1;
  console.log(id.padEnd(13), `${bruto.length} -> ${m.t} triângulos, x ${lim('x')} y ${lim('y')} z ${lim('z')}, ${((performance.now() - t0) / 1000).toFixed(0)} s`, process.env.V ? Object.entries(por).map(([k, v]) => `${PECAS[k]} ${v}`).join(', ') : '');
} else {
  const fila = Object.keys(FROTA).filter((id) => (args.length ? args.includes(id) : !pronto(id)));
  await Promise.all(Array.from({ length: Math.max(2, Math.min(8, availableParallelism() - 2, 6)) }, async () => { for (let id; (id = fila.shift()); ) await new Promise((ok) => { const f = spawn(process.execPath, [process.argv[1], '--um', id], { stdio: 'inherit' }); f.on('exit', (c) => { if (c) { console.log('FALHOU', id); process.exitCode = 1; } ok(); }); }); }));
  // SEM_JUNTAR=1: só refaz as partes, para olhar as prévias sem recarregar o jogo que estiver aberto.
  if (process.env.SEM_JUNTAR) process.exit();
  const classes = [], modelos = {};
  for (const id of Object.keys(FROTA)) {
    if (!existsSync(`${T}/${id}.json`)) { console.log('sem modelo:', id); continue; }
    const p = JSON.parse(readFileSync(`${T}/${id}.json`, 'utf8')), de = p.classes.map((c) => { const k = JSON.stringify(c); let i = classes.findIndex((q) => JSON.stringify(q) === k); if (i < 0) i = classes.push(c) - 1; return i; });
    p.m.cls = Buffer.from(Buffer.from(p.m.cls, 'base64').map((c) => de[c])).toString('base64');
    modelos[id] = p.m;
  }
  writeFileSync(SAIDA, JSON.stringify({ classes, modelos }));
  console.log(SAIDA, Object.keys(modelos).length, 'modelos', (readFileSync(SAIDA).length / 1e6).toFixed(2), 'MB');
}
