import * as THREE from 'three';
import { larguraRoda, molde, P, vaos, type Cofre } from '../crash/forma.ts';
import { TODOS, type Ficha } from '../drive/carros.ts';

/** O que aparece por baixo da lataria quando ela abre ou cai: motor, estepe, bagageiro, estrutura das portas e cubo das rodas. */
type C3 = [number, number, number];
const FERRO: C3 = [0.11, 0.115, 0.125], ALUM: C3 = [0.4, 0.42, 0.45], PRETO: C3 = [0.012, 0.012, 0.014], CHAPA: C3 = [0.17, 0.17, 0.165], BORRACHA: C3 = [0.01, 0.01, 0.011], VERMELHO: C3 = [0.5, 0.025, 0.015], AMARELO: C3 = [0.75, 0.45, 0.03], PLASTICO: C3 = [0.62, 0.62, 0.55], CARPETE: C3 = [0.035, 0.032, 0.032], BANCO: C3 = [0.06, 0.045, 0.04];

class Oficina {
  pos: number[] = []; nor: number[] = []; cor: number[] = []; rm: number[] = []; gasto: number[] = []; idx: number[] = [];
  /** Cor da chapa de dentro: a do carro, mais escura e já marcada. */
  private chapa: C3; constructor(c: THREE.Color) { this.chapa = [c.r * 0.5 + 0.012, c.g * 0.5 + 0.012, c.b * 0.5 + 0.012]; }
  /** Leva o ponto do desenho para o lugar no carro. */
  leva: (x: number, y: number, z: number) => C3 = (x, y, z) => [x, y, z];
  private face(q: C3[], cor: C3, r: number, m: number) {
    const p = q.map((v) => this.leva(...v)), b = this.pos.length / 3, [A, B, , D] = p, u = [B[0] - A[0], B[1] - A[1], B[2] - A[2]], v = [D[0] - A[0], D[1] - A[1], D[2] - A[2]];
    let n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]; const l = Math.hypot(...n) || 1; n = n.map((k) => k / l);
    for (const k of p) { this.pos.push(...k); this.nor.push(n[0], n[1], n[2]); this.cor.push(...(cor === CHAPA ? this.chapa : cor)); this.rm.push(r, m); this.gasto.push(...(cor === CHAPA ? [105, 62, 0, 255] : [0, 40, 0, 0])); } this.idx.push(b, b + 1, b + 2, b, b + 2, b + 3);
  }
  caixa(x: number, y: number, z: number, w: number, h: number, l: number, cor: C3, r = 0.6, m = 0.1) {
    const a = x - w / 2, b = x + w / 2, c = y, d = y + h, e = z - l / 2, f = z + l / 2;
    this.face([[a, d, f], [b, d, f], [b, d, e], [a, d, e]], cor, r, m); this.face([[a, c, f], [b, c, f], [b, d, f], [a, d, f]], cor, r, m); this.face([[b, c, e], [a, c, e], [a, d, e], [b, d, e]], cor, r, m);
    this.face([[b, c, f], [b, c, e], [b, d, e], [b, d, f]], cor, r, m); this.face([[a, c, e], [a, c, f], [a, d, f], [a, d, e]], cor, r, m);
  }
  /** Cilindro ao longo de um eixo, a partir do centro da base. */
  cano(x: number, y: number, z: number, eixo: 'x' | 'y' | 'z', raio: number, comp: number, cor: C3, r = 0.5, m = 0.3, n = 10, dentro = 0) {
    const pt = (a: number, t: number, q: number): C3 => { const s = Math.sin(a) * q, c = Math.cos(a) * q; return eixo === 'y' ? [x + s, y + t, z + c] : eixo === 'x' ? [x + t, y + c, z + s] : [x + c, y + s, z + t]; };
    for (let i = 0; i < n; i++) { const a = (i / n) * 6.2832, b = ((i + 1) / n) * 6.2832; this.face([pt(a, 0, raio), pt(b, 0, raio), pt(b, comp, raio), pt(a, comp, raio)], cor, r, m); this.face([pt(a, comp, raio), pt(b, comp, raio), pt(b, comp, dentro), pt(a, comp, dentro)], cor, r, m); this.face([pt(b, 0, raio), pt(a, 0, raio), pt(a, 0, dentro), pt(b, 0, dentro)], cor, r, m); }
  }
  /** Pneu com aro, deitado (`y`) ou de lado. */
  pneu(x: number, y: number, z: number, eixo: 'x' | 'y' | 'z', raio: number, larg: number) { this.cano(x, y, z, eixo, raio, larg, BORRACHA, 0.85, 0, 16, raio * 0.6); const k = larg * 0.55; this.cano(x + (eixo === 'x' ? larg - k : 0), y + (eixo === 'y' ? larg - k : 0), z + (eixo === 'z' ? larg - k : 0), eixo, raio * 0.61, k * 0.7, ALUM, 0.45, 0.4, 12); }
  pronto() {
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(this.pos), 3)); g.setAttribute('normal', new THREE.BufferAttribute(new Float32Array(this.nor), 3)); g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(this.cor), 3)); g.setAttribute('rm', new THREE.BufferAttribute(new Float32Array(this.rm), 2)); g.setAttribute('gasto', new THREE.BufferAttribute(new Uint8Array(this.gasto), 4, true)); g.setIndex(this.idx); g.computeBoundingSphere(); return g;
  }
}
/** Motor atrás: Fusca, buggy, Brasília e Kombi. */
const MOTOR_ATRAS = (f: Ficha) => f.forma === 'fusca' || f.forma === 'buggy' || /brasilia|kombi|lotacao/.test(f.modelo ?? f.id);

/** Põe o desenho num vão: x de -1 a 1, y de 0 (assoalho) a 1 (tampa) e z de 0 (cabine) a 1 (ponta do carro). `amassa` encolhe a ponta. */
function noVao(o: Oficina, c: Cofre, piso: number, frente: boolean, amassa: number) {
  const L = c.b - c.a;
  o.leva = (x, y, z) => { const k = z * (1 - amassa * 0.11 * z), Z = frente ? c.a + k * L : c.b - k * L, t = (Z - c.a) / L, teto = c.ha + (c.hb - c.ha) * t; const torto = Math.sin(z * 8 + y * 4 + x * 2) * (0.012 + amassa * 0.012); return [(frente ? 1 : -1) * x * c.w * (1 - amassa * 0.02 * z) + torto, piso + y * (teto - piso) * (1 - amassa * 0.05 * z), Z]; };
}
/** Chapa interna do para-lama: baixa na ponta e em gomos, com uma longarina reforçada em cima e outra embaixo. */
function lateral(o: Oficina, s: number, x: number, h: number) { for (let i = 0; i < 6; i++) { const z = (i + 0.5) / 6, y = h * (0.98 - 0.3 * z * z); o.caixa(s * (x + (i % 2 ? 0.012 : -0.012)), 0, z, 0.045, y, 0.168, CHAPA, 0.55, 0.2); o.caixa(s * x, y - 0.03, z, 0.11, 0.09, 0.168, CHAPA, 0.5, 0.25); } o.caixa(s * (x - 0.05), 0.02, 0.5, 0.16, 0.16, 1, CHAPA, 0.55, 0.25); }
function paredes(o: Oficina) { for (const s of [1, -1]) { lateral(o, s, 0.93, 0.84); o.cano(s * 0.74, 0.35, 0.42, 'y', 0.15, 0.6, CHAPA, 0.5, 0.3); o.cano(s * 0.74, 0.95, 0.42, 'y', 0.05, 0.06, ALUM, 0.4, 0.6, 6); } o.caixa(0, 0, 0.02, 2, 0.98, 0.04, CHAPA, 0.6, 0.2); o.caixa(0, 0, 0.5, 1.9, 0.03, 1, PRETO, 0.8, 0); }
function motorNaFrente(o: Oficina) {
  paredes(o);
  o.caixa(-0.05, 0.05, 0.42, 0.5, 0.5, 0.5, FERRO, 0.55, 0.4); o.caixa(-0.05, 0.55, 0.42, 0.34, 0.16, 0.46, VERMELHO, 0.4, 0.3); for (let i = 0; i < 4; i++) o.cano(-0.05, 0.71, 0.26 + i * 0.105, 'y', 0.035, 0.07, PRETO, 0.6, 0, 6);
  o.cano(0.26, 0.6, 0.34, 'y', 0.2, 0.2, PRETO, 0.5, 0.1, 14); o.cano(0.26, 0.8, 0.34, 'y', 0.04, 0.05, ALUM, 0.3, 0.8, 6); o.cano(0.26, 0.45, 0.34, 'y', 0.07, 0.18, ALUM, 0.4, 0.6, 8);
  for (let i = 0; i < 4; i++) o.cano(-0.5, 0.36, 0.24 + i * 0.11, 'x', 0.035, 0.24, [0.22, 0.12, 0.07], 0.6, 0.4, 6); o.cano(-0.52, 0.16, 0.2, 'y', 0.05, 0.24, [0.2, 0.11, 0.07], 0.6, 0.4, 6);
  o.caixa(0, 0.12, 0.9, 1.3, 0.72, 0.06, PRETO, 0.5, 0.3); for (let i = 0; i < 9; i++) o.caixa(-0.56 + i * 0.14, 0.16, 0.862, 0.05, 0.62, 0.02, ALUM, 0.45, 0.6); o.caixa(0, 0.84, 0.9, 1.36, 0.08, 0.1, ALUM, 0.4, 0.6);
  o.cano(-0.05, 0.42, 0.7, 'z', 0.17, 0.05, PLASTICO, 0.5, 0, 12); o.cano(-0.05, 0.42, 0.67, 'z', 0.1, 0.04, ALUM, 0.4, 0.6, 10); o.cano(-0.3, 0.32, 0.67, 'z', 0.07, 0.04, ALUM, 0.4, 0.6, 8);
  o.caixa(0.58, 0.18, 0.72, 0.32, 0.44, 0.2, PRETO, 0.5, 0); o.caixa(0.58, 0.62, 0.72, 0.32, 0.05, 0.2, AMARELO, 0.5, 0); for (const s of [1, -1]) o.cano(0.58 + s * 0.1, 0.67, 0.72, 'y', 0.025, 0.05, ALUM, 0.4, 0.7, 6);
  o.caixa(-0.62, 0.3, 0.74, 0.22, 0.34, 0.16, PLASTICO, 0.4, 0); o.cano(-0.62, 0.64, 0.74, 'y', 0.05, 0.06, PRETO, 0.5, 0, 8);
  o.cano(-0.32, 0.72, 0.6, 'z', 0.045, 0.3, BORRACHA, 0.7, 0, 7); o.cano(0.12, 0.24, 0.62, 'z', 0.045, 0.28, BORRACHA, 0.7, 0, 7); o.cano(-0.6, 0.78, 0.12, 'x', 0.02, 1.1, BORRACHA, 0.7, 0, 5);
}
function motorAtras(o: Oficina) { // boxer refrigerado a ar: capela da ventoinha, dínamo e polias
  o.caixa(0, 0, 0.5, 1.9, 0.04, 1, PRETO, 0.8, 0); o.caixa(0, 0, 0.03, 1.9, 0.95, 0.05, CHAPA, 0.6, 0.2); for (const s of [1, -1]) lateral(o, s, 0.92, 0.62);
  o.caixa(0, 0.12, 0.42, 0.52, 0.42, 0.5, FERRO, 0.5, 0.45); for (const s of [1, -1]) { o.caixa(s * 0.52, 0.18, 0.42, 0.42, 0.26, 0.44, ALUM, 0.5, 0.5); for (let i = 0; i < 4; i++) o.caixa(s * (0.38 + i * 0.09), 0.15, 0.42, 0.02, 0.32, 0.5, FERRO, 0.5, 0.4); o.cano(s * 0.3, 0.08, 0.7, 'z', 0.05, 0.26, [0.22, 0.12, 0.07], 0.6, 0.4, 7); }
  o.caixa(0, 0.52, 0.28, 0.98, 0.38, 0.2, PRETO, 0.35, 0.2); o.cano(0, 0.7, 0.2, 'z', 0.24, 0.22, PRETO, 0.35, 0.2, 16); o.cano(0, 0.72, 0.42, 'z', 0.1, 0.24, FERRO, 0.4, 0.5, 12);
  o.cano(0, 0.72, 0.66, 'z', 0.12, 0.05, ALUM, 0.35, 0.7, 12); o.cano(0.02, 0.32, 0.68, 'z', 0.18, 0.05, ALUM, 0.35, 0.7, 14); for (const s of [1, -1]) o.caixa(s * 0.14, 0.34, 0.7, 0.025, 0.38, 0.03, BORRACHA, 0.7, 0);
  o.cano(0.3, 0.6, 0.56, 'y', 0.16, 0.2, PRETO, 0.4, 0.2, 12); o.cano(0.3, 0.8, 0.56, 'y', 0.05, 0.05, ALUM, 0.3, 0.8, 6); o.cano(-0.36, 0.56, 0.52, 'y', 0.07, 0.3, ALUM, 0.4, 0.6, 8); o.caixa(0, 0.14, 0.9, 1.5, 0.12, 0.08, CHAPA, 0.5, 0.3);
}
function estepeNaFrente(o: Oficina) { // Fusca: estepe em pé na ponta, tanque atrás dele
  o.caixa(0, 0, 0.5, 1.8, 0.05, 1, CHAPA, 0.6, 0.2); o.caixa(0, 0, 0.03, 1.8, 0.95, 0.05, CHAPA, 0.6, 0.2); for (const s of [1, -1]) lateral(o, s, 0.88, 0.62);
  o.caixa(0, 0.1, 0.3, 1.5, 0.46, 0.42, [0.09, 0.09, 0.1], 0.45, 0.4); o.cano(0.35, 0.56, 0.3, 'y', 0.09, 0.08, ALUM, 0.4, 0.7, 10); o.pneu(0, 0.44, 0.66, 'z', 0.42, 0.16); o.caixa(-0.62, 0.05, 0.62, 0.3, 0.3, 0.18, VERMELHO, 0.5, 0.2);
}
function bagageiro(o: Oficina) { o.caixa(0, 0, 0.5, 1.9, 0.12, 1, CARPETE, 0.95, 0); for (const s of [1, -1]) lateral(o, s, 0.92, 0.6); o.caixa(0, 0, 0.03, 1.9, 0.98, 0.05, CARPETE, 0.95, 0); o.pneu(-0.35, 0.12, 0.5, 'y', 0.4, 0.22); o.caixa(0.5, 0.12, 0.42, 0.4, 0.26, 0.2, VERMELHO, 0.5, 0.2); o.cano(0.3, 0.14, 0.72, 'x', 0.035, 0.45, ALUM, 0.4, 0.7, 6); }
/** Picape e caminhão: sem a caçamba, sobra o chassi. */
function chassi(o: Oficina) { for (const s of [1, -1]) o.caixa(s * 0.5, 0.05, 0.5, 0.12, 0.26, 1, FERRO, 0.6, 0.3); for (let i = 0; i < 5; i++) o.caixa(0, 0.08, 0.06 + i * 0.22, 1, 0.18, 0.035, FERRO, 0.6, 0.3); o.cano(0, 0.12, 0, 'z', 0.05, 0.62, ALUM, 0.5, 0.5, 8); o.cano(-0.8, 0.02, 0.62, 'x', 0.07, 1.6, FERRO, 0.5, 0.4, 8); o.cano(0, 0.02, 0.6, 'z', 0.16, 0.06, FERRO, 0.5, 0.4, 10); o.caixa(0.76, 0.02, 0.3, 0.32, 0.34, 0.26, PRETO, 0.4, 0.3); }

const prontas = new Map<string, THREE.BufferGeometry>();
/** `k` vem de `Dano.aVista`. */
export function entranhas(fi: number, cor: number, k: number): THREE.BufferGeometry {
  const id = `${fi}|${cor}|${k}`; let g = prontas.get(id); if (g) return g;
  const f = TODOS[fi], m = molde(f), V = vaos(m), o = new Oficina(new THREE.Color(cor)), tras = MOTOR_ATRAS(f), aF = (k >> 8) & 3, aT = (k >> 10) & 3;
  if (k & 1 && V.capo) { noVao(o, V.capo, V.piso, true, aF); if (tras) estepeNaFrente(o); else motorNaFrente(o); }
  if (k & 2 && V.malas) { noVao(o, V.malas, V.piso, false, aT); if (tras) motorAtras(o); else if (f.forma === 'picape' || f.forma === 'caminhao' || f.forma === 'tanque') chassi(o); else bagageiro(o); }
  o.leva = (x, y, z) => [x, y, z];
  // Vão da porta: soleira, colunas, travessa e o banco.
  for (const [bit, s] of [[4, 1], [8, -1]]) if (k & bit) {
    const porta = s > 0 ? P.portaE : P.portaD; let a = 9, b = -9; for (let v = 0; v < m.peca.length; v++) if (m.peca[v] === porta) { a = Math.min(a, m.pos[v * 3 + 2]); b = Math.max(b, m.pos[v * 3 + 2]); }
    if (b - a < 0.4) continue; const x = s * (V.dentro + 0.03), y = m.soleira, h = m.cinto - y, c = (a + b) / 2, l = b - a;
    o.caixa(x, y + 0.02, c, 0.1, 0.12, l, CHAPA, 0.55, 0.25); for (const z of [a + 0.05, b - 0.05]) o.caixa(x, y, z, 0.08, h, 0.09, CHAPA, 0.55, 0.25); o.caixa(x, y + h * 0.55, c, 0.05, 0.07, l, ALUM, 0.5, 0.4);
    o.caixa(x - s * 0.015, y + 0.14, c - l * 0.08, 0.06, h * 0.32, l * 0.5, BANCO, 0.9, 0); o.caixa(x - s * 0.015, y + 0.14, c - l * 0.3, 0.06, h * 0.8, l * 0.16, BANCO, 0.9, 0);
  }
  // Roda arrancada: disco de freio, cubo e amortecedor.
  m.rodas.forEach(([x, y, z], i) => { if (!(k & (16 << i))) return; const s = Math.sign(x) || 1, X = x + s * larguraRoda(f) * 0.05; o.cano(X - (s > 0 ? 0.03 : 0), y, z, 'x', f.roda * 0.5, 0.03, [0.25, 0.22, 0.2], 0.45, 0.7, 14); o.cano(X - (s > 0 ? 0 : 0.06), y, z, 'x', f.roda * 0.2, 0.06, FERRO, 0.5, 0.5, 8); o.cano(x - s * 0.1, y, z - 0.02, 'y', 0.045, f.roda * 1.2, FERRO, 0.5, 0.4, 7); o.caixa(x - s * 0.24, y - 0.05, z, 0.34, 0.06, 0.08, FERRO, 0.6, 0.3); });
  g = o.pronto(); if (prontas.size > 90) { const [v, q] = prontas.entries().next().value!; prontas.delete(v); q.dispose(); } prontas.set(id, g); return g;
}
