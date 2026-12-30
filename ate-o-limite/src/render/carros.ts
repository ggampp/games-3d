import * as THREE from 'three';
import type { Quat, V3 } from '../core/util.ts';
import { ARRANCADA, Dano } from '../crash/dano.ts';
import { entranhas } from './entranhas.ts';
import { larguraRoda, malha, molde, moldeLonge, P, rodaDeAco } from '../crash/forma.ts';
import { TODOS, type Ficha } from '../drive/carros.ts';
import type { Unidade } from '../traffic/trafego.ts';

/** Ruído de três dimensões, para riscos e vincos. Só é calculado onde o carro está batido. */
const RUIDO = `float nH(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z); }
float nR(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(nH(i), nH(i + vec3(1, 0, 0)), f.x), mix(nH(i + vec3(0, 1, 0)), nH(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(nH(i + vec3(0, 0, 1)), nH(i + vec3(1, 0, 1)), f.x), mix(nH(i + vec3(0, 1, 1)), nH(i + vec3(1, 1, 1)), f.x), f.y), f.z); }`;
/**
 * Estrago por ponto (`vG`, de Dano.prepara). Na lataria: amassado, tinta perdida e se é tinta. No vidro trincado: 1, 1 e o lugar dentro da teia.
 * A tinta sai em riscos e placas, com um fio de fundo cinza em volta do metal; os vincos entram como relevo.
 */
const ESTRAGO = `#include <color_fragment>
 float vd = length(vViewPosition), lata = 0.0, vinco = 0.0, teia = 0.0; bool vidro = vRm.y > 0.7 && vRm.x < 0.13;
 if (vidro) { if (vG.x > 0.5) {
   vec2 u = (vG.zw - 0.5) * 2.6; float r = length(u), an = atan(u.y, u.x) * 2.0690 + r * 0.35, c = mod(floor(an) + 13.0, 13.0), j = nH(vec3(c, 3.0, 7.0)), w = 0.0018 + vd * 0.0006;
   float raio = 1.0 - smoothstep(w, w * 2.2, abs(fract(an) - 0.25 - 0.5 * j) * r * 0.4833), rr = r * (6.5 + 3.0 * j) + j * 3.0, anel = (1.0 - smoothstep(w, w * 2.2, abs(fract(rr) - 0.5) / (6.5 + 3.0 * j))) * step(0.35, nH(vec3(c, floor(rr), 1.0)) + 0.25 * step(r, 0.45));
   teia = max(max(raio, anel) * (1.0 - smoothstep(0.75, 1.5, r)), 1.0 - smoothstep(0.02, 0.09, r)); teia = max(teia, 0.12 * nH(vec3(c, floor(rr + 0.5), 5.0)) * (1.0 - smoothstep(0.3, 1.0, r))); diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.74, 0.83, 0.87), teia); } }
 else if (vG.x + vG.y > 0.012) {
   float a = nR(vO * 8.0), b = nR(vO * 27.0 + 7.0), f = nR(vO * vec3(11.0, 64.0, 6.0) + 3.0), m = a * 0.3 + b * 0.25 + f * 0.45, t = mix(0.16, 0.76, vG.y), k = nR(vO * 6.5 + 3.0), crista = 1.0 - abs(k * 2.0 - 1.0);
   lata = smoothstep(m - 0.035, m + 0.035, t); float fundo = smoothstep(m - 0.1, m - 0.04, t) - lata, tinta = vG.w;
   diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.2, 0.2, 0.205), fundo * 0.75 * tinta); lata *= mix(0.3, 1.0, tinta); diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.44, 0.455, 0.48) * (0.6 + 0.7 * b), lata);
   vinco = vG.x * (crista * crista * 0.8 + b * 0.25); diffuseColor.rgb *= 1.0 - 0.42 * vG.x * (1.0 - crista * 0.75);
 }`;
const RELEVO = `#include <normal_fragment_begin>
 { float hx = dFdx(vinco), hy = dFdy(vinco); vec3 sx = dFdx(-vViewPosition), sy = dFdy(-vViewPosition); if (vinco > 0.0) { vec3 r1 = cross(sy, normal), r2 = cross(normal, sx); float d = dot(sx, r1) * faceDirection; normal = normalize(abs(d) * normal - sign(d) * 0.045 * (1.0 - smoothstep(12.0, 42.0, vd)) * (hx * r1 + hy * r2)); } }`;

/** Tinta por instância: `pinta` diz quais vértices recebem a cor do carro (vidro e pneu ficam de fora). */
function material() {
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1, metalness: 1, side: THREE.DoubleSide, envMapIntensity: 1 });
  m.onBeforeCompile = (s) => {
    s.vertexShader = s.vertexShader.replace('#include <common>', 'attribute float pinta;\nattribute vec3 tinta;\nattribute vec4 gasto;\nattribute vec2 rm;\nvarying vec4 vG;\nvarying vec2 vRm;\nvarying vec3 vO;\n#include <common>').replace('#include <color_vertex>', 'vColor = vec4(1.0);\nvG = gasto; vRm = rm; vO = position;\n#ifdef USE_INSTANCING\n vColor.rgb = color * mix(vec3(1.0), tinta, pinta);\n#else\n vColor.rgb = color;\n#endif');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `varying vec4 vG;\nvarying vec2 vRm;\nvarying vec3 vO;\n#include <common>\n${RUIDO}`).replace('#include <color_fragment>', ESTRAGO)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = vidro ? mix(vRm.x, 0.7, teia) : mix(vRm.x + vG.x * 0.12, 0.42, lata);').replace('#include <metalnessmap_fragment>', 'float metalnessFactor = vidro ? vRm.y * (1.0 - teia) : mix(vRm.y, 0.5, lata);')
      .replace('#include <normal_fragment_begin>', RELEVO)
      .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\n totalEmissiveRadiance += max(vColor.rgb - vec3(0.98), vec3(0.0)) * 1.6 * (vidro ? 1.0 : 1.0 - vG.x * 0.85);\n // Vidro: dois riscos de luz na diagonal, como num desenho.\n if (vidro) { float f = fract(dot(vO, vec3(0.8, 1.5, 0.55)) * 0.62 + 0.1); totalEmissiveRadiance += vec3(0.5, 0.68, 0.8) * (0.05 + 0.16 * (smoothstep(0.3, 0.31, f) - smoothstep(0.47, 0.48, f)) + 0.1 * (smoothstep(0.52, 0.53, f) - smoothstep(0.57, 0.58, f))) * (1.0 - vG.x * 0.55) + vec3(0.16, 0.19, 0.2) * teia; }');
  };
  return m;
}
export const matCarro = material();
/** Cor do aro de cada carro, clareada porque a liga do modelo é cinza. */
const AROS = TODOS.map((f) => (f.aro === undefined ? new THREE.Color(1, 1, 1) : new THREE.Color(f.aro).multiplyScalar(1.45)));

/** Rodas do trânsito: aço com calota pequena, calota de plástico e liga raiada. */
const LEVES = ['roda_leve', 'roda_calota', 'roda_raiada'] as const, leveDe = (f: { aros?: string }) => (f.aros === 'calota' ? 1 : f.aros === 'raiada' ? 2 : 0);
/** Todo carro da rua batido usa a roda de aço, ônibus e caminhão também. */
const deAco = (f: Ficha) => rodaDeAco(f) || f.id.startsWith('t_');
/** Roda de raio 1 e largura 1. A leve só tem detalhe do lado de fora (+x). */
function geoRoda(id: 'roda' | 'roda_fusca' | (typeof LEVES)[number] = 'roda') {
  const m = malha(id)!, g = new THREE.BufferGeometry(), N = m.peca.length;
  g.setAttribute('position', new THREE.BufferAttribute(m.pos, 3)); g.setAttribute('normal', new THREE.BufferAttribute(m.nor, 3)); g.setAttribute('color', new THREE.BufferAttribute(m.cor, 3)); g.setIndex(new THREE.BufferAttribute(m.idx, 1));
  g.setAttribute('rm', new THREE.BufferAttribute(m.rm, 2)); g.setAttribute('gasto', new THREE.BufferAttribute(new Uint8Array(N * 4), 4, true));
  g.setAttribute('pinta', new THREE.BufferAttribute(m.liga, 1));
  return g;
}

/** Um carro com lataria própria, que amassa. */
export class CarroMalha {
  obj: THREE.Mesh;
  private pos: THREE.BufferAttribute; private nor: THREE.BufferAttribute; private am: THREE.BufferAttribute; private dentro: THREE.Mesh | null = null; private vista = 0;
  private versao = -1;
  readonly fi: number; cor: number;
  constructor(fi: number, cor: number) {
    this.fi = fi; this.cor = cor;
    const m = molde(TODOS[fi]), g = new THREE.BufferGeometry();
    this.pos = new THREE.BufferAttribute(m.pos.slice(), 3); this.pos.setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('position', this.pos);
    g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(m.cor.length), 3));
    this.nor = new THREE.BufferAttribute(m.nor.slice(), 3); this.am = new THREE.BufferAttribute(new Uint8Array(m.peca.length * 4), 4, true);
    g.setAttribute('normal', this.nor); g.setAttribute('gasto', this.am); g.setAttribute('rm', new THREE.BufferAttribute(m.rm, 2));
    g.setIndex(new THREE.BufferAttribute(m.idx, 1));
    g.boundingSphere = new THREE.Sphere(new THREE.Vector3(0, m.alt / 2, 0), m.l + 1.2);
    this.obj = new THREE.Mesh(g, matCarro);
    this.obj.matrixAutoUpdate = false; this.obj.castShadow = this.obj.receiveShadow = true;
    this.pinta(cor);
  }
  pinta(cor: number, freio = false) {
    if (cor !== this.cor && this.dentro) this.vista = -1; this.cor = cor;
    const m = molde(TODOS[this.fi]), c = new THREE.Color(cor), a = this.obj.geometry.attributes.color as THREE.BufferAttribute, o = a.array as Float32Array;
    for (let v = 0; v < m.pinta.length; v++) { const p = m.pinta[v], k = freio && (m.peca[v] === P.lanternaE || m.peca[v] === P.lanternaD) ? 2.4 : 1; o[v * 3] = m.cor[v * 3] * (p ? c.r : 1) * k; o[v * 3 + 1] = m.cor[v * 3 + 1] * (p ? c.g : 1) * k; o[v * 3 + 2] = m.cor[v * 3 + 2] * (p ? c.b : 1) * k; }
    a.needsUpdate = true;
  }
  forma(d: Dano, t = 0, vel = 0) {
    const solta = d.temPendurada;
    if (d.versao === this.versao && !solta) return;
    this.versao = d.versao;
    d.escreve(this.pos.array as Float32Array, solta ? Math.sin(t * 23) * Math.min(0.28, Math.abs(vel) * 0.006) : 0, this.nor.array as Float32Array, this.am.array as Uint8Array);
    this.pos.needsUpdate = this.nor.needsUpdate = this.am.needsUpdate = true;
    // Motor, estepe e estrutura: uma malha só, que existe quando há o que ver.
    const k = d.aVista; if (k === this.vista) return; this.vista = k;
    if (!k) { if (this.dentro) this.dentro.visible = false; return; }
    if (!this.dentro) { this.dentro = new THREE.Mesh(entranhas(this.fi, this.cor, k), matCarro); this.dentro.matrixAutoUpdate = false; this.dentro.receiveShadow = true; this.obj.add(this.dentro); }
    this.dentro.geometry = entranhas(this.fi, this.cor, k); this.dentro.visible = true;
  }
  solta() { this.obj.geometry.dispose(); this.obj.removeFromParent(); }
}

const geosPeca = new Map<string, THREE.BufferGeometry>();
/** Só os triângulos de uma peça, centrados nela, para virar um objeto solto na pista. */
export function geoPeca(fi: number, cor: number, peca: number): THREE.BufferGeometry {
  const k = `${fi}|${cor}|${peca}`;
  let g = geosPeca.get(k);
  if (g) return g;
  const m = molde(TODOS[fi]), c = new THREE.Color(cor);
  if (peca >= 100) {
    const f = TODOS[fi], ar = AROS[fi]; g = geoRoda(deAco(f) ? 'roda_fusca' : 'roda').scale(larguraRoda(f), f.roda, f.roda);
    const k = g.attributes.color as THREE.BufferAttribute, l = g.attributes.pinta as THREE.BufferAttribute;
    for (let i = 0; i < l.count; i++) if (l.getX(i)) k.setXYZ(i, k.getX(i) * ar.r, k.getY(i) * ar.g, k.getZ(i) * ar.b);
  }
  else {
    const lo = [9, 9, 9], hi = [-9, -9, -9], onde: number[] = [];
    for (let i = 0; i < m.peca.length; i++) if (m.peca[i] === peca) { onde.push(i); for (let q = 0; q < 3; q++) { lo[q] = Math.min(lo[q], m.pos[i * 3 + q]); hi[q] = Math.max(hi[q], m.pos[i * 3 + q]); } }
    // Quem se solta levou pancada: sai amassada e raspada, sempre do mesmo jeito. Só os pontos dela entram na conta.
    const o = lo.map((v, i) => (v + hi[i]) / 2), s = Math.hypot(o[0] / m.w, o[2] / m.l) || 1, N = onde.length, novo = new Map(onde.map((v, i) => [v, i])), idx: number[] = [];
    for (let i = 0; i < m.idx.length; i += 3) if (m.peca[m.idx[i]] === peca) for (let q = 0; q < 3; q++) idx.push(novo.get(m.idx[i + q])!);
    const pega = (a: Float32Array, n: number) => { const r = new Float32Array(N * n); onde.forEach((v, i) => { for (let q = 0; q < n; q++) r[i * n + q] = a[v * n + q]; }); return r; };
    const so = { ...m, pos: pega(m.pos, 3), nor: pega(m.nor, 3), cor: pega(m.cor, 3), pinta: pega(m.pinta, 1), rm: pega(m.rm, 2), peca: new Uint8Array(N).fill(peca), idx: new Uint16Array(idx) }, d = new Dano(so), pos = new Float32Array(N * 3), nor = new Float32Array(N * 3), gasto = new Uint8Array(N * 4), tom = so.cor;
    d.aplica({ x: o[0] + (hi[0] - lo[0]) * 0.3, y: o[1], z: o[2] + (hi[2] - lo[2]) * 0.3 * Math.sign(o[2] || 1), dx: -o[0] / m.w / s * 0.8, dy: -0.35, dz: -o[2] / m.l / s * 0.8, f: 21, sem: peca * 7 + 1 }); d.pecas.fill(0); d.escreve(pos, 0, nor, gasto);
    for (let i = 0; i < N; i++) for (let q = 0; q < 3; q++) { pos[i * 3 + q] -= o[q]; if (so.pinta[i]) tom[i * 3 + q] *= [c.r, c.g, c.b][q]; }
    g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('normal', new THREE.BufferAttribute(nor, 3)); g.setAttribute('color', new THREE.BufferAttribute(tom, 3)); g.setAttribute('rm', new THREE.BufferAttribute(so.rm, 2)); g.setAttribute('gasto', new THREE.BufferAttribute(gasto, 4, true)); g.setIndex(idx);
  }
  if (geosPeca.size > 260) geosPeca.clear();
  geosPeca.set(k, g);
  return g;
}

export interface VistaCarro { id: number; fi: number; cor: number; p: V3; q: Quat; dano: Dano; vira: number; giro: number; v: number; freio: boolean }
export interface VistaPeca { id: number; fi: number; cor: number; peca: number; p: V3; q: Quat }

const LONGE = 1000, MAXR = 400, MAXB = 120;
/** Desenha todos os carros: os inteiros do trânsito em cópias leves, os outros com malha própria. */
export class Frota {
  raiz = new THREE.Group();
  private carros = new Map<number, { m: CarroMalha; visto: number; freio: boolean }>();
  private pecas = new Map<number, { m: THREE.Mesh; visto: number }>();
  private trans: (THREE.InstancedMesh | null)[] = []; private vultos = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), VULTO, 260); private nv = 0;
  private rodas: THREE.InstancedMesh; private leves: THREE.InstancedMesh[]; private nl = [0, 0, 0]; private calotas: THREE.InstancedMesh; private nc = 0;
  private sombra: THREE.InstancedMesh;
  private nr = 0; private ns = 0; private q = 0;
  private M = new THREE.Matrix4(); private A = new THREE.Matrix4(); private B = new THREE.Matrix4(); private Q = new THREE.Quaternion(); private E = new THREE.Euler(); private V = new THREE.Vector3(); private U = new THREE.Vector3(1, 1, 1);
  private cont: number[] = [];

  constructor() {
    const lote = (g: THREE.BufferGeometry, n: number) => { g.setAttribute('tinta', new THREE.InstancedBufferAttribute(new Float32Array(n * 3).fill(1), 3)); return new THREE.InstancedMesh(g, matCarro, n); };
    this.rodas = lote(geoRoda(), MAXB); this.leves = LEVES.map((r) => lote(geoRoda(r), MAXR)); this.calotas = lote(geoRoda('roda_fusca'), MAXB);
    const c = document.createElement('canvas'); c.width = c.height = 64;
    const g = c.getContext('2d')!, r = g.createRadialGradient(32, 32, 8, 32, 32, 32); r.addColorStop(0, 'rgba(10,12,30,.62)'); r.addColorStop(0.6, 'rgba(10,12,30,.4)'); r.addColorStop(1, 'rgba(10,12,30,0)'); g.fillStyle = r; g.fillRect(0, 0, 64, 64);
    this.sombra = new THREE.InstancedMesh(new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(c), transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -8 }), 170);
    for (const m of [this.rodas, ...this.leves, this.calotas, this.sombra]) { m.frustumCulled = false; m.instanceMatrix.setUsage(THREE.DynamicDrawUsage); this.raiz.add(m); }
    this.sombra.renderOrder = 1;
    this.vultos.frustumCulled = false; this.vultos.castShadow = true; this.vultos.instanceMatrix.setUsage(THREE.DynamicDrawUsage); this.raiz.add(this.vultos);
  }
  /** Um exemplar vazio do que só aparece na rua (carro do trânsito) e uma batida de mentira no carro da pessoa, para tudo se preparar antes. */
  ensaia(fi: number, cor: number) { this.lote(0, false); const d = new Dano(molde(TODOS[fi])); d.aplica({ x: 0.3, y: 0.5, z: d.m.l, dx: 0, dy: 0, dz: -1, f: 30, sem: 1 }); d.escreve(new Float32Array(d.pos.length), 0, new Float32Array(d.pos.length), new Uint8Array(d.m.peca.length * 4)); entranhas(fi, cor, 15); geoPeca(fi, cor, P.capo); }
  inicio() { this.q++; this.nr = 0; this.nl.fill(0); this.nc = 0; this.nv = 0; this.ns = 0; this.cont = []; }

  private roda(fi: number, i: number, giro: number, vira: number, leve = false, torta = 0) {
    const f = TODOS[fi], fusca = deAco(f), tipo = leveDe(f);
    if (leve ? this.nl[tipo] >= MAXR : (fusca ? this.nc : this.nr) >= MAXB) return;
    const r = molde(f).rodas[i], moto = f.forma === 'moto';
    // A leve do lado direito vai virada, para o detalhe ficar para fora; por isso gira ao contrário.
    const dir = leve && r[0] < 0;
    // Torta: a ponta de cima cai para dentro, a roda abre ou fecha e bambeia ao girar.
    const lado = Math.sign(r[0]), cai = torta ? lado * torta * (0.34 + 0.05 * Math.sin(giro)) : 0, abre = torta ? lado * torta * ((i % 2 ? 0.3 : -0.24) + 0.06 * Math.cos(giro)) : 0;
    this.A.makeRotationFromEuler(this.E.set(dir ? -giro : giro, (i < (moto ? 1 : 2) ? -vira * 0.36 : 0) + abre + (dir ? Math.PI : 0), cai, 'YZX')).scale(this.V.set(larguraRoda(f), f.roda, f.roda));
    this.A.setPosition(r[0] + lado * torta * 0.04, r[1] + torta * 0.03, r[2] - (i < 2 ? 1 : -1) * torta * 0.07);
    this.B.multiplyMatrices(this.M, this.A);
    if (leve) this.leves[tipo].setMatrixAt(this.nl[tipo]++, this.B); else if (fusca) this.calotas.setMatrixAt(this.nc++, this.B); else { const c = AROS[fi]; (this.rodas.geometry.attributes.tinta as THREE.InstancedBufferAttribute).setXYZ(this.nr, c.r, c.g, c.b); this.rodas.setMatrixAt(this.nr++, this.B); }
  }
  chao(x: number, y: number, z: number, yaw: number, fi: number, alto: number) {
    if (this.ns >= 170) return;
    const f = TODOS[fi], k = Math.max(0, 1 - alto / 9);
    this.A.compose(this.V.set(x, y + 0.15, z), this.Q.setFromEuler(this.E.set(0, yaw, 0)), new THREE.Vector3(f.larg * 1.5 * (0.5 + k * 0.5), 1, f.comp * 1.26 * (0.5 + k * 0.5)));
    if (k > 0) this.sombra.setMatrixAt(this.ns++, this.A);
  }

  /** `cam` decide a forma: detalhada até 75 m, simples dali em diante. */
  transito(l: Unidade[], t: number, cam: THREE.Vector3) {
    for (const u of l) {
      const dist = Math.hypot(u.x - cam.x, u.z - cam.z), longe = dist > 75, k0 = u.f + (longe ? LONGE : 0), m = this.lote(u.f, longe), i = this.cont[k0] ?? 0;
      if (i >= 96) continue;
      this.cont[k0] = i + 1;
      this.M.compose(this.V.set(u.x, u.y, u.z), this.Q.setFromEuler(this.E.set(u.pitch, u.yaw, 0, 'YXZ')), this.U);
      m.setMatrixAt(i, this.M);
      const c = COR.set(u.cor), a = m.geometry.attributes.tinta as THREE.InstancedBufferAttribute;
      a.setXYZ(i, c.r, c.g, c.b);
      // A sombra sai de umas caixas invisíveis, as mesmas para todos os modelos: o carro inteiro no mapa de sombra custaria caro.
      if (dist < 130) for (const q of caixasDe(u.f)) if (this.nv < 260) this.vultos.setMatrixAt(this.nv++, this.B.multiplyMatrices(this.M, q));
      // Além disso a roda tem dois ou três pontos na tela.
      if (dist < 150) for (let k = 0; k < molde(TODOS[u.f]).rodas.length; k++) this.roda(u.f, k, (t * u.v) / TODOS[u.f].roda, 0, true);
      this.chao(u.x, u.y, u.z, u.yaw, u.f, 0);
    }
  }
  private lote(fi: number, longe: boolean) {
    const k = fi + (longe ? LONGE : 0); let m = this.trans[k];
    if (m) return m;
    const q = longe ? moldeLonge(TODOS[fi]) : molde(TODOS[fi]), g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(q.pos, 3)); g.setAttribute('color', new THREE.BufferAttribute(q.cor, 3)); g.setAttribute('pinta', new THREE.BufferAttribute(q.pinta, 1)); g.setAttribute('normal', new THREE.BufferAttribute(q.nor, 3)); g.setAttribute('rm', new THREE.BufferAttribute(q.rm, 2)); g.setAttribute('gasto', new THREE.BufferAttribute(new Uint8Array(q.peca.length * 4), 4, true)); g.setIndex(new THREE.BufferAttribute(q.idx, 1));
    g.setAttribute('tinta', new THREE.InstancedBufferAttribute(new Float32Array(96 * 3), 3));
    m = new THREE.InstancedMesh(g, matCarro, 96); m.frustumCulled = false; m.receiveShadow = true; m.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.trans[k] = m; this.raiz.add(m);
    return m;
  }

  carro(v: VistaCarro, t: number) {
    let c = this.carros.get(v.id);
    if (c && (c.m.fi !== v.fi)) { c.m.solta(); c = undefined; }
    if (!c) { c = { m: new CarroMalha(v.fi, v.cor), visto: 0, freio: false }; this.carros.set(v.id, c); this.raiz.add(c.m.obj); }
    if (c.m.cor !== v.cor || c.freio !== v.freio) { c.m.pinta(v.cor, v.freio); c.freio = v.freio; }
    c.visto = this.q;
    c.m.forma(v.dano, t, v.v);
    this.M.compose(this.V.set(...v.p), this.Q.set(...v.q), this.U);
    c.m.obj.matrix.copy(this.M); c.m.obj.matrixWorldNeedsUpdate = true; c.m.obj.visible = true;
    for (let i = 0; i < v.dano.rodas.length; i++) if (v.dano.rodas[i]) this.roda(v.fi, i, v.giro, v.vira, false, v.dano.tortas[i]);
  }
  peca(v: VistaPeca) {
    let c = this.pecas.get(v.id);
    if (!c) { const m = new THREE.Mesh(geoPeca(v.fi, v.cor, v.peca), matCarro); m.matrixAutoUpdate = false; m.castShadow = m.receiveShadow = true; c = { m, visto: 0 }; this.pecas.set(v.id, c); this.raiz.add(m); }
    c.visto = this.q;
    this.M.compose(this.V.set(...v.p), this.Q.set(...v.q), this.U);
    c.m.matrix.copy(this.M); c.m.matrixWorldNeedsUpdate = true;
  }
  /** Esconde o carro indicado (câmera do capô). */
  some(id: number) { const c = this.carros.get(id); if (c) c.m.obj.visible = false; }
  fim() {
    for (const [id, c] of this.carros) if (c.visto !== this.q) { c.m.solta(); this.carros.delete(id); }
    for (const [id, c] of this.pecas) if (c.visto !== this.q) { c.m.removeFromParent(); this.pecas.delete(id); }
    this.trans.forEach((m, i) => { if (!m) return; m.count = this.cont[i] ?? 0; m.visible = m.count > 0; m.instanceMatrix.needsUpdate = true; (m.geometry.attributes.tinta as THREE.BufferAttribute).needsUpdate = true; });
    this.rodas.count = this.nr; this.rodas.instanceMatrix.needsUpdate = (this.rodas.geometry.attributes.tinta as THREE.BufferAttribute).needsUpdate = true;
    this.calotas.count = this.nc; this.calotas.instanceMatrix.needsUpdate = true;
    this.leves.forEach((m, i) => { m.count = this.nl[i]; m.visible = m.count > 0; m.instanceMatrix.needsUpdate = true; });
    this.vultos.count = this.nv; this.vultos.instanceMatrix.needsUpdate = true;
    this.sombra.count = this.ns; this.sombra.instanceMatrix.needsUpdate = true;
  }
}
const COR = new THREE.Color(), VULTO = new THREE.MeshBasicMaterial({ colorWrite: false, depthWrite: false });
const CAIXAS: THREE.Matrix4[][] = [];
/** Caixas que resumem o carro para a sombra: corpo, cabine e carga. Cada uma é um cubo de lado 1 esticado. */
function caixasDe(fi: number) {
  if (CAIXAS[fi]) return CAIXAS[fi];
  const f = TODOS[fi], m = molde(f), l: THREE.Matrix4[] = [], cx = (ps: number[]) => { const a = [9, 9, 9], z = [-9, -9, -9]; for (let i = 0; i < m.peca.length; i++) if (ps.includes(m.peca[i])) for (let q = 0; q < 3; q++) { a[q] = Math.min(a[q], m.pos[i * 3 + q]); z[q] = Math.max(z[q], m.pos[i * 3 + q]); } return [a, z]; };
  const poe = (y0: number, y1: number, z0: number, z1: number, w: number) => { if (y1 > y0 && z1 > z0) l.push(new THREE.Matrix4().makeScale(w, y1 - y0, z1 - z0).setPosition(0, (y0 + y1) / 2, (z0 + z1) / 2)); }, volta = ([a, z]: number[][], w: number) => { const k = (z[2] - a[2]) * 0.05; if (z[0] > a[0]) poe(a[1], a[1] + (z[1] - a[1]) * 0.96, a[2] + k, z[2] - k, w); };
  const c = (f.comp / 2) * (f.comp > 7 ? 0.9 : 0.94); poe(m.soleira + 0.05, m.cinto * 0.92, -c, c, f.larg * 0.9); volta(cx([P.vidroE, P.vidroD, P.parabrisa, P.vidroT]), f.larg * (f.comp > 7 ? 0.86 : 0.78));
  if (f.forma === 'caminhao' || f.forma === 'tanque') volta(cx([P.malas]), f.larg * 0.92);
  return (CAIXAS[fi] = l);
}
export { ARRANCADA };
