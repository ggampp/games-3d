import * as THREE from 'three';
import type { Blocos } from './blocos.ts';

// Plantas e peças de calçada montadas por partes, a partir das fichas de originais/fichas. Cada forma se repete milhares de vezes: conta-se face por face.
const cor = (h: number, k = 1) => new THREE.Color(h).multiplyScalar(k), BRANCO = 0xffffff, VOLTA = Math.PI * 2;

/** Onde cada pintura está em folhagem.webp, em pontos: u0, u1, v0, v1. Os números vêm de scripts/prepara_folhagem.py. */
const L = (x0: number, x1: number, y0: number, y1: number) => [x0 / 2048, x1 / 2048, y0 / 1024, y1 / 1024];
const LUGAR = { andar: L(10, 1014, 674, 1010), casca: L(676, 1008, 12, 644), oiti: L(1036, 1526, 10, 316), ipe: L(1546, 2038, 10, 322), coqueiro: L(1036, 2038, 334, 746), revistas: L(1040, 1420, 764, 1010), cardapio: L(1440, 1620, 764, 984), arte: L(1640, 1770, 764, 1010), onibus: L(1790, 2020, 764, 1010) };
/** Tampas vistas do alto: centro e raio. A do ipê é o miolo da copa florida. */
const TOPO = { folha: [328 / 2048, 328 / 1024, 318 / 2048, 318 / 1024], flor: [1792 / 2048, 150 / 1024, 110 / 2048, 110 / 1024] };
/** O que `camada` quer dizer no material da rua (texturas.ts): pintura, tampa (escura por baixo), pintura sem a cor do exemplar, cor lisa sem e com a cor do exemplar. */
const PINTURA = 0, TAMPA = 1, FIRME = 3, LISO = 4, TINGE = 5;

/** A face recém-posta passa a receber luz como se olhasse para cima. */
const paraCima = (b: Blocos, n: number) => { for (let i = b.nor.length - n * 3; i < b.nor.length; i += 3) { b.nor[i] *= 0.25; b.nor[i + 2] *= 0.25; b.nor[i + 1] = 0.95; } };
/** Quadro com uma pintura: cantos de baixo (p, q) e de cima (r, s), da esquerda para a direita. */
const quadro = (b: Blocos, p: number[], q: number[], r: number[], s: number[], [u0, u1, v0, v1]: number[], k = 1, k1 = k) => b.quad(p, q, r, s, cor(BRANCO, k), [u0, v1, u1, v1, u1, v0, u0, v0], cor(BRANCO, k1));

/** Folhas em pé, cruzadas no eixo da árvore: dão a grossura da copa a quem olha da rua. */
function cruzadas(b: Blocos, x: number, z: number, y0: number, y1: number, r: number, n: number, giro: number, l: number[], k: number) {
  for (let i = 0; i < n; i++) { const a = giro + (i / n) * Math.PI, s = Math.sin(a) * r, c = Math.cos(a) * r; quadro(b, [x - s, y0, z - c], [x + s, y0, z + c], [x + s, y1, z + c], [x - s, y1, z - c], i % 2 ? [l[1], l[0], l[2], l[3]] : l, k * 0.92, k * 1.06); paraCima(b, 4); }
}
function tampa(b: Blocos, x: number, z: number, y0: number, y1: number, r: number, gomos: number, giro: number, [u, v, ru, rv]: number[], k: number) {
  const P = (i: number) => { const a = giro + (i / gomos) * VOLTA; return [x + Math.sin(a) * r, y0, z + Math.cos(a) * r]; }, T = (i: number) => { const a = (i / gomos) * VOLTA; return [u + Math.sin(a) * ru, v + Math.cos(a) * rv]; }, c = cor(BRANCO, k);
  b.camada = TAMPA; for (let i = 0; i < gomos; i++) { const q = b.uv.length; b.tri([x, y1, z], P(i), P(i + 1), c); b.uv.splice(q, 6, u, v, ...T(i), ...T(i + 1)); paraCima(b, 3); } b.camada = PINTURA;
}
/** Um andar da amendoeira: a tampa de borda caída e as folhas em pé. */
function andar(b: Blocos, x: number, y: number, z: number, r: number, alto: number, giro: number, gomos: number, folhas: number, k: number) {
  tampa(b, x, z, y + alto * 0.12, y + alto * 0.78, r, gomos, giro, TOPO.folha, k); cruzadas(b, x, z, y - alto * 0.32, y + alto, r * 1.06, folhas, giro + 0.35, LUGAR.andar, k);
}
/** Tronco de casca pintada, entre dois pontos do eixo. */
function tronco(b: Blocos, p: number[], q: number[], r0: number, r1: number, n: number, k0 = 0.85, k1 = 0.62) {
  const [u0, u1, v0, v1] = LUGAR.casca, P = (o: number[], i: number, r: number) => { const a = (i / n) * VOLTA; return [o[0] + Math.sin(a) * r, o[1], o[2] + Math.cos(a) * r]; }, u = (i: number) => u0 + (u1 - u0) * (i / n), h = v1 - (v1 - v0) * Math.min(1, (q[1] - p[1]) / 5), ant = b.camada; b.camada = FIRME;
  for (let i = 0; i < n; i++) b.quad(P(p, i, r0), P(p, i + 1, r0), P(q, i + 1, r1), P(q, i, r1), cor(BRANCO, k0), [u(i), v1, u(i + 1), v1, u(i + 1), h, u(i), h], cor(BRANCO, k1));
  b.camada = ant;
}
const galho = (b: Blocos, y0: number, y1: number, r: number, a: number, w = 0.11) => { const s = Math.sin(a), c = Math.cos(a), [u, , v0, v1] = LUGAR.casca, ant = b.camada; b.camada = FIRME; b.quad([c * w, y0, -s * w], [-c * w, y0, s * w], [s * r - c * 0.04, y1, c * r + s * 0.04], [s * r + c * 0.04, y1, c * r - s * 0.04], cor(BRANCO, 0.6), [u, v1, u + 0.04, v1, u + 0.04, v0, u, v0], cor(BRANCO, 0.42)); b.camada = ant; };

/** Amendoeira da praia: tronco reto com pé largo, dois andares largos, um menor e a coroa. */
export function amendoeira(b: Blocos, longe: boolean) {
  if (longe) { tronco(b, [0, 0, 0], [0, 5, 0], 0.27, 0.14, 3); andar(b, 0, 3.4, 0, 3.05, 1.45, 0, 6, 2, 0.88); andar(b, 0, 4.75, 0, 2.5, 1.3, 0.5, 6, 2, 1); andar(b, 0, 5.85, 0, 1.3, 1.25, 1, 3, 2, 1.08); return; }
  tronco(b, [0, 0, 0], [0, 0.4, 0], 0.42, 0.25, 5); tronco(b, [0, 0.4, 0], [0, 5.6, 0], 0.25, 0.11, 5);
  for (let i = 0; i < 4; i++) galho(b, 2.4, 3.55, 2, i * 1.571 + 0.3); for (let i = 0; i < 3; i++) galho(b, 3.9, 4.9, 1.6, i * 2.094 + 0.9);
  andar(b, 0.1, 3.4, 0, 3.05, 1.45, 0, 8, 3, 0.88); andar(b, -0.1, 4.75, 0.1, 2.5, 1.3, 0.5, 7, 2, 1); andar(b, 0, 5.85, 0, 1.4, 1.35, 1, 5, 2, 1.08);
}
/** Oiti: tronco curto que se abre em quatro e copa fechada, em cúpula. */
export function oiti(b: Blocos, longe: boolean) {
  if (longe) { tronco(b, [0, 0, 0], [0, 2.9, 0], 0.24, 0.17, 3); cruzadas(b, 0, 0, 2.2, 6.1, 2.45, 2, 0.4, LUGAR.oiti, 0.98); tampa(b, 0, 0, 3.7, 5.7, 2, 5, 0, TOPO.folha, 0.95); return; }
  tronco(b, [0, 0, 0], [0, 2.3, 0], 0.27, 0.18, 5); for (let i = 0; i < 4; i++) galho(b, 1.9, 3.3, 1.3, i * 1.571 + 0.5, 0.12);
  cruzadas(b, 0, 0, 2.2, 6.1, 2.45, 3, 0.2, LUGAR.oiti, 0.98); tampa(b, 0, 0, 3.6, 5.75, 2.15, 7, 0, TOPO.folha, 0.95); tampa(b, 0, 0, 2.75, 3.4, 2, 6, 0.5, TOPO.folha, 0.62);
}
/** Ipê e flamboyant floridos: só as flores levam a cor do exemplar, o tronco não. */
export function ipe(b: Blocos, longe: boolean) {
  tronco(b, [0, 0, 0], [0.05, longe ? 3.4 : 2, 0], 0.19, 0.12, longe ? 3 : 5); if (!longe) for (let i = 0; i < 5; i++) galho(b, 1.8, 3.5, 1.35, i * 1.257 + 0.2, 0.08);
  cruzadas(b, 0, 0, 2.5, 5.95, 2.55, longe ? 2 : 3, 0.7, LUGAR.ipe, 1); tampa(b, 0, 0, 3.8, 5.5, 2, longe ? 5 : 7, 0, TOPO.flor, 0.95);
}
/** Coqueiro: tronco levemente torto e folhas arqueadas, cada uma em dois lances. */
export function coqueiro(b: Blocos, longe: boolean) {
  const T = [0.45, 7.6, 0], n = longe ? 6 : 9, [u0, u1, v0, v1] = LUGAR.coqueiro, um = u0 + (u1 - u0) * 0.52;
  if (longe) tronco(b, [0, 0, 0], T, 0.2, 0.12, 3, 1.1, 0.95); else { tronco(b, [0, 0, 0], [0.12, 3.8, 0], 0.24, 0.15, 5, 1.15, 1); tronco(b, [0.12, 3.8, 0], T, 0.15, 0.11, 5, 1.05, 0.85); b.camada = LISO; b.bola(T[0], T[1] - 0.22, 0, 0.32, 0x9a9a3c, 0.26, 5, 2); b.camada = PINTURA; }
  for (let i = 0; i < n; i++) {
    const a = (i / n) * VOLTA + (i % 2) * 0.2, s = Math.sin(a), c = Math.cos(a), sobe = i % 3 === 0 ? 0.75 : i % 3 === 1 ? 0.35 : 0.05, P = (r: number, l: number, y: number) => [T[0] + s * r + c * l, T[1] + y, c * r - s * l], w = 0.78;
    b.quad(P(0, w, 0), P(0, -w, 0), P(1.8, -w, 0.5 + sobe), P(1.8, w, 0.5 + sobe), cor(BRANCO, 0.75), [u0, v1, u0, v0, um, v0, um, v1], cor(BRANCO, 1)); paraCima(b, 4);
    b.quad(P(1.8, w, 0.5 + sobe), P(1.8, -w, 0.5 + sobe), P(3.5, -w, sobe * 1.3 - 0.95), P(3.5, w, sobe * 1.3 - 0.95), cor(BRANCO, 1), [um, v1, um, v0, u1, v0, u1, v1], cor(BRANCO, 1.12)); paraCima(b, 4);
  }
}

/** Poste de concreto, com braço de aço curvo e luminária para o lado +x. De rua: cruzeta com isoladores, caixa de luz e cartazes. De via expressa: só o braço. */
export function poste(b: Blocos, rua: boolean) {
  const CONC = 0xb8b4a8, MAD = 0x7a5a3a, ACO = 0x3f5a4a, LOUCA = 0xe6ded0;
  b.cilindro(0, 0, 0, 0.26, 0.19, 0.5, CONC, 5, false); b.cilindro(0, 0.5, 0, 0.18, 0.11, rua ? 7.9 : 7.1, CONC, 5, false);
  // Braço em três lances, de seção triangular.
  const B = rua ? [[0.1, 6.5], [0.7, 7.15], [1.45, 7.75], [2.25, 8.02]] : [[0, 7.5], [0.35, 7.95], [1.1, 8.15], [2.25, 8.05]], aco = cor(ACO), claro = cor(ACO, 1.5);
  for (let i = 0; i < 3; i++) { const [x0, y0] = B[i], [x1, y1] = B[i + 1], r = 0.045; b.quad([x0, y0 - r, -r], [x1, y1 - r, -r], [x1, y1 + r, 0], [x0, y0 + r, 0], aco, undefined, claro); b.quad([x1, y1 - r, r], [x0, y0 - r, r], [x0, y0 + r, 0], [x1, y1 + r, 0], aco, undefined, claro); }
  b.caixa(2.55, 7.96, 0, 0.8, 0.14, 0.32, ACO, 0, 0, 0x5c7a68, 0.8); b.quad([2.2, 7.955, -0.14], [2.92, 7.955, -0.14], [2.92, 7.955, 0.14], [2.2, 7.955, 0.14], 0xfff1c4);
  if (!rua) return;
  b.caixa(0, 7.42, 0.14, 1.5, 0.15, 0.13, MAD); b.caixa(0, 6.72, 0.15, 0.7, 0.1, 0.1, MAD); for (const x of [-0.6, 0.6]) b.cilindro(x, 7.57, 0.14, 0.09, 0.045, 0.3, LOUCA, 3, false);
  b.caixa(0, 1.7, -0.21, 0.3, 0.5, 0.16, 0x77827f);
  for (const [a, y, w, h, c] of [[0.55, 0.95, 0.24, 0.42, 0x8fb0bd], [1.5, 0.8, 0.22, 0.34, 0xe0b23c]] as const) { const s = Math.sin(a), k = Math.cos(a), r = 0.19; b.quad([s * r - k * w / 2, y, k * r + s * w / 2], [s * r + k * w / 2, y, k * r - s * w / 2], [s * r * 0.95 + k * w / 2, y + h, k * r * 0.95 - s * w / 2], [s * r * 0.95 - k * w / 2, y + h, k * r * 0.95 + s * w / 2], c); }
}

/** Quiosque de praia: balcão de oito lados com faixa, quatro esteios, cobertura listrada de borda em bicos, cardápio, cocos e banquetas. */
export function quiosque(b: Blocos) {
  const CLARO = 0xede8da, AGUA = 0x3a9b8f, P = (i: number, n: number, r: number, y: number) => { const a = (i / n) * VOLTA; return [Math.sin(a) * r, y, Math.cos(a) * r]; };
  b.camada = LISO; b.cilindro(0, 0, 0, 1.24, 1.24, 1.05, CLARO, 8, false); b.cilindro(0, 0.38, 0, 1.26, 1.26, 0.42, AGUA, 8, false); b.cilindro(0, 0.33, 0, 1.262, 1.262, 0.05, 0xe3b93c, 8, false); b.cilindro(0, 1.05, 0, 1.42, 1.42, 0.09, CLARO, 8);
  for (let i = 0; i < 4; i++) { const [x, , z] = P(i + 0.5, 4, 1.18, 0); b.cilindro(x, 1.1, z, 0.06, 0.06, 1.4, CLARO, 3, false); }
  // Cobertura: um triângulo por listra e, na borda, o bico que cai.
  const N = 16; for (let i = 0; i < N; i++) { const c = cor(i % 2 ? CLARO : AGUA), p = P(i, N, 2.05, 2.5), q = P(i + 1, N, 2.05, 2.5), m = P(i + 0.5, N, 2.07, 2.24); b.tri([0, 3.5, 0], p, q, c, cor(i % 2 ? CLARO : AGUA, 0.88), cor(i % 2 ? CLARO : AGUA, 0.88)); b.tri(p, m, q, c); }
  for (const [x, z, h] of [[0.86, 0.62, 1.27], [0.62, 0.86, 1.27], [0.68, 0.68, 1.46]]) b.bola(x, h, z, 0.16, 0x7f9a35, 0.15, 5, 3);
  for (const a of [1.2, 2]) { const x = Math.sin(a) * 1.75, z = Math.cos(a) * 1.75; b.cilindro(x, 0, z, 0.17, 0.06, 0.62, 0x2f5d50, 3, false); b.cilindro(x, 0.62, z, 0.2, 0.2, 0.09, AGUA, 6); }
  b.camada = FIRME; quadro(b, [0.95, 1.14, -0.95], [0.35, 1.14, -1.2], [0.33, 1.95, -1.12], [0.92, 1.95, -0.88], LUGAR.cardapio);
}

/** Banca de jornal: chapa verde, teto curvo, toldo, revistas no fundo e dos lados e balcão com pilhas de jornal. A frente é +x, o lado da rua. */
export function banca(b: Blocos) {
  const VERDE = 0x37766a, ESC = 0x275a50, R = LUGAR.revistas, zs = 1.65;
  b.camada = LISO; b.caixa(-0.55, 0, 0, 1.3, 2.3, 3.3, VERDE); b.caixa(0.45, 0, 0, 0.75, 0.85, 3.3, VERDE); b.caixa(0.5, 0.85, 0, 0.95, 0.06, 3.3, 0xe8e0c8); for (const z of [-1.6, 1.6]) b.caixa(0.45, 0.9, z, 0.7, 1.4, 0.08, VERDE);
  const C = [[-1.32, 2.28], [-0.75, 2.58], [0, 2.66], [0.6, 2.5], [0.95, 2.3]]; for (let i = 0; i < 4; i++) { const [x0, y0] = C[i], [x1, y1] = C[i + 1]; b.quad([x0, y0, zs + 0.1], [x1, y1, zs + 0.1], [x1, y1, -zs - 0.1], [x0, y0, -zs - 0.1], i % 2 ? VERDE : 0x3f8375); }
  for (const z of [-zs - 0.1, zs + 0.1]) { b.tri([-1.32, 2.28, z], [-0.75, 2.58, z], [0.95, 2.3, z], cor(ESC)); b.tri([-0.75, 2.58, z], [0, 2.66, z], [0.95, 2.3, z], cor(ESC)); }
  for (let i = 0; i < 6; i++) { const z0 = -1.6 + i * 0.533, z1 = z0 + 0.533, c = i % 2 ? 0xc65a3a : 0xe8e0c8; b.quad([0.9, 2.33, z1], [0.9, 2.33, z0], [1.7, 2.05, z0], [1.7, 2.05, z1], c); b.tri([1.7, 2.05, z1], [1.72, 1.86, (z0 + z1) / 2], [1.7, 2.05, z0], cor(c, 0.9)); }
  for (const z of [-1.1, -0.45, 0.2, 0.85]) b.caixa(0.62, 0.91, z, 0.42, 0.13, 0.5, 0xc9c5b8);
  b.camada = FIRME; for (const z of [-1.55, 0]) quadro(b, [0.11, 0.9, z + 1.55], [0.11, 0.9, z], [0.11, 2.28, z], [0.11, 2.28, z + 1.55], R);
  quadro(b, [-1, 0.95, zs + 0.02], [0.1, 0.95, zs + 0.02], [0.1, 1.95, zs + 0.02], [-1, 1.95, zs + 0.02], R); quadro(b, [0.1, 0.95, -zs - 0.02], [-1, 0.95, -zs - 0.02], [-1, 1.95, -zs - 0.02], [0.1, 1.95, -zs - 0.02], R);
}

/** Orelhão: concha em ovo com a boca para +x, telefone com visor azul e poste. Só a concha leva a cor do exemplar. */
export function orelhao(b: Blocos) {
  const n = 9, m = 5, P = (i: number, j: number) => {
    // A boca corta o ovo de viés: em cima avança, embaixo recua.
    const h = -1.05 + (j / m) * 2.62, y = Math.sin(h), abre = 0.72 + 0.62 * (1 - j / m), a = Math.PI * 1.5 - (Math.PI - abre) + (i / n) * 2 * (Math.PI - abre); return [Math.sin(a) * 0.6 * Math.cos(h) - 0.02 + y * 0.12, 1.42 + y * 0.68, Math.cos(a) * 0.55 * Math.cos(h)]; };
  b.camada = TINGE; for (let i = 0; i < n; i++) for (let j = 0; j < m; j++) b.quad(P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1), cor(BRANCO, 0.78 + j * 0.05), undefined, cor(BRANCO, 0.83 + j * 0.05));
  b.camada = LISO; b.cilindro(-0.2, 0, 0, 0.17, 0.07, 0.12, 0x3f4f4a, 5, false); b.cilindro(-0.2, 0.12, 0, 0.055, 0.05, 0.95, 0x3f4f4a, 5, false);
  b.caixa(-0.3, 1.12, 0, 0.2, 0.52, 0.34, 0x9a9d99); b.quad([-0.195, 1.46, 0.13], [-0.195, 1.46, -0.13], [-0.195, 1.6, -0.13], [-0.195, 1.6, 0.13], 0x2f6fb3); b.caixa(-0.17, 1.2, 0.11, 0.05, 0.3, 0.06, 0x20262b); b.caixa(-0.18, 1.02, 0, 0.26, 0.03, 0.42, 0x8a8d8b);
}

/** Ponto de ônibus: teto curvo de fibra, dois esteios, banco de ripas, painel pintado no fundo e placa azul. A frente é +x. */
export function ponto(b: Blocos) {
  const ACO = 0x3f4f4a, FIBRA = 0x8b5a3b, MAD = 0xa67a4a, Z = 2.35;
  b.camada = LISO; for (const z of [-1.95, 1.95]) b.cilindro(-0.72, 0, z, 0.08, 0.07, 2.4, ACO, 4, false);
  const C = [[-1, 2.36], [-0.5, 2.6], [0.15, 2.62], [0.8, 2.36]]; for (let i = 0; i < 3; i++) { const [x0, y0] = C[i], [x1, y1] = C[i + 1]; b.quad([x0, y0, Z], [x1, y1, Z], [x1, y1, -Z], [x0, y0, -Z], cor(FIBRA, 0.9 + i * 0.1)); }
  for (const z of [-Z, Z]) { b.quad([-1, 2.36, z], [0.8, 2.36, z], [0.15, 2.62, z], [-0.5, 2.6, z], cor(FIBRA, 0.7)); b.caixa(-0.1, 2.32, z * 0.83, 1.7, 0.07, 0.07, ACO); }
  for (const x of [-0.28, -0.44, -0.6]) b.caixa(x, 0.45, 0, 0.13, 0.05, 3.2, MAD); b.caixa(-0.72, 0.72, 0, 0.05, 0.13, 3.2, MAD); b.caixa(-0.72, 0.9, 0, 0.05, 0.1, 3.2, MAD); for (const z of [-1.2, 1.2]) b.caixa(-0.46, 0, z, 0.36, 0.45, 0.1, ACO);
  b.cilindro(0.75, 0, 2.6, 0.045, 0.045, 2.2, ACO, 3, false); b.caixa(0.75, 2.1, 2.6, 0.05, 0.68, 0.6, 0x2a5a9e); b.caixa(-0.1, 0.35, -2.2, 0.95, 1.75, 0.1, ACO);
  b.camada = FIRME; for (const [x, s] of [[0.78, 1], [0.72, -1]]) quadro(b, [x, 2.12, 2.6 + 0.28 * s], [x, 2.12, 2.6 - 0.28 * s], [x, 2.76, 2.6 - 0.28 * s], [x, 2.76, 2.6 + 0.28 * s], LUGAR.onibus);
  for (const [z, s] of [[-2.14, 1], [-2.26, -1]]) quadro(b, [-0.1 - 0.42 * s, 0.42, z], [-0.1 + 0.42 * s, 0.42, z], [-0.1 + 0.42 * s, 2.03, z], [-0.1 - 0.42 * s, 2.03, z], LUGAR.arte);
}
