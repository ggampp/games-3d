import * as THREE from 'three';
import { CEL, type Cidade } from '../city/cidade.ts';
import { aparelho, perfil } from '../core/aparelho.ts';

/**
 * O mar e a beira da praia. A água é um plano parado: a cor, as ondas que chegam e a espuma saem de um mapa com a distância até a terra,
 * e o chão usa o mesmo mapa e o mesmo relógio para a água subir na areia.
 * O bordado da espuma, o fluxo das ondas rumo à costa e o vai e vem com a areia que seca são adaptados do Ultra Water
 * (https://github.com/IanCadle/Ultra-Water), Copyright (c) 2026 Humpalumps, licença MIT; `hash22` é de Dave Hoskins, também MIT (ver public/licencas.txt).
 */

/** Até onde vale a conta da distância, em quadrados do terreno e em metros. */
const FAIXA = 10, LONGE = FAIXA * CEL;
const C = (h: number) => new THREE.Color(h);

/** A água em volta é de lagoa? Olha 100 m para cada lado: um canto apertado da praia, sozinho, pareceria lagoa. */
function deLagoa(cid: Cidade, i: number, j: number) {
  const W = cid.aguas(), n = cid.tnx, m = cid.tnz; let l = 0; for (let b = Math.max(0, j - 8); b <= Math.min(m - 1, j + 8); b++) for (let a = Math.max(0, i - 8); a <= Math.min(n - 1, i + 8); a++) { const w = W[b * n + a]; l += w === 2 ? 1 : w === 1 ? -1 : 0; } return l > 0;
}

/**
 * Por ponto do terreno: metros até a linha da água (positivo no mar) e a força das ondas, de 0 a 1.
 * Lagoa não tem onda; dentro da baía elas são pequenas; de frente para o oceano, grandes.
 */
export function costa(cid: Cidade) {
  const n = cid.tnx, m = cid.tnz, L = n + 1, H = m + 1, A = cid.alturas, W = cid.aguas(), dist = new Float32Array(L * H).fill(LONGE), forca = new Float32Array(L * H);
  // Mar aberto: de quantas direções do sul se chega ali vindo da borda do mapa, sem terra no caminho.
  const P = 4, cn = Math.ceil(n / P), cm = Math.ceil(m / P), agua = new Uint8Array(cn * cm); let expo = new Float32Array(cn * cm);
  for (let j = 0; j < cm; j++) for (let i = 0; i < cn; i++) agua[j * cn + i] = W[Math.min(m - 1, j * P + 2) * n + Math.min(n - 1, i * P + 2)] === 1 ? 1 : 0;
  for (const [a, b] of [[0, 1], [1, 1], [-1, 1], [1, 2], [-1, 2]]) {
    const livre = new Uint8Array(cn * cm);
    for (let j = cm - 1; j >= 0; j--) for (let i = 0; i < cn; i++) { const k = j * cn + i, u = i + a, w = j + b; if (agua[k] && (w >= cm || u < 0 || u >= cn || (livre[w * cn + u] && (b === 1 || agua[(j + 1) * cn + i])))) { livre[k] = 1; expo[k] += 0.2; } }
  }
  for (let v = 0; v < 2; v++) { const q = new Float32Array(cn * cm); for (let j = 0; j < cm; j++) for (let i = 0; i < cn; i++) { let s = 0, t = 0; for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) { const u = i + a, w = j + b; if (u >= 0 && w >= 0 && u < cn && w < cm && agua[w * cn + u]) { s += expo[w * cn + u]; t++; } } q[j * cn + i] = t ? s / t : 0; } expo = q; }
  // A linha da água, em pedacinhos retos, um ou dois por quadrado do terreno.
  const seg: number[] = [];
  for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) {
    const k = j * L + i, seco = A[k] >= 0; if (seco === A[k + 1] >= 0 && seco === A[k + L] >= 0 && seco === A[k + L + 1] >= 0) continue;
    const h = [A[k], A[k + 1], A[k + L + 1], A[k + L]];
    const c: number[] = []; for (let e = 0; e < 4; e++) { const a = h[e], b = h[(e + 1) & 3]; if (a < 0 === b < 0) continue; const f = a / (a - b); c.push(...[[i + f, j], [i + 1, j + f], [i + 1 - f, j + 1], [i, j + 1 - f]][e]); }
    const x = !deLagoa(cid, i, j) ? 0.28 + 0.72 * Math.min(1, 1.5 * expo[Math.min(cm - 1, (j / P) | 0) * cn + Math.min(cn - 1, (i / P) | 0)]) : 0;
    for (let q = 0; q + 3 < c.length; q += 4) seg.push(c[q], c[q + 1], c[q + 2], c[q + 3], x);
  }
  // Cada ponto guarda o pedaço mais perto. Perto da linha compara com todos; daí para fora, herda dos vizinhos.
  const dono = new Int32Array(L * H).fill(-1), d2 = new Float32Array(L * H).fill(FAIXA * FAIXA);
  const tenta = (k: number, x: number, y: number, s: number) => { const ax = seg[s], ay = seg[s + 1], bx = seg[s + 2] - ax, by = seg[s + 3] - ay, f = Math.max(0, Math.min(1, ((x - ax) * bx + (y - ay) * by) / (bx * bx + by * by || 1))), u = x - ax - bx * f, w = y - ay - by * f, d = Math.fround(u * u + w * w); if (d < d2[k]) { d2[k] = d; dono[k] = s; return true; } return false; };
  let borda: number[] = [];
  for (let s = 0; s < seg.length; s += 5) { const i = Math.floor(Math.min(seg[s], seg[s + 2])), j = Math.floor(Math.min(seg[s + 1], seg[s + 3])); for (let b = -1; b <= 2; b++) for (let a = -1; a <= 2; a++) { const u = i + a, w = j + b; if (u >= 0 && w >= 0 && u <= n && w <= m && tenta(w * L + u, u, w, s)) borda.push(w * L + u); } }
  while (borda.length) { const prox: number[] = []; for (const k of borda) { const i = k % L, j = (k / L) | 0, s = dono[k]; for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) { const u = i + a, w = j + b; if ((a || b) && u >= 0 && w >= 0 && u <= n && w <= m && tenta(w * L + u, u, w, s)) prox.push(w * L + u); } } borda = prox; }
  for (let k = 0; k < dist.length; k++) { const s = dono[k]; if (s >= 0) { dist[k] = Math.sqrt(d2[k]) * CEL; forca[k] = seg[s + 4]; } if (A[k] >= 0) dist[k] = -dist[k]; }
  return { dist, forca, largura: L, altura: H };
}

/** Compartilhado entre a água e o chão. `cx`: canto do mapa e o inverso do tamanho dele. */
export const uMar = { costa: { value: null as THREE.Texture | null }, espuma: { value: null as THREE.Texture | null }, cx: { value: new THREE.Vector4(0, 0, 1, 1) }, tm: { value: 0 } };
const nada = () => { const t = new THREE.DataTexture(new Uint8Array([0, 0, 128, 128]), 1, 1); t.needsUpdate = true; return t; };

/** Trechos usados nos dois desenhos. Uma onda leva 7 s para chegar, e a praia inteira não recebe a mesma ao mesmo tempo. */
export const BEIRA = `uniform sampler2D costa, espuma; uniform vec4 cx; uniform float tm;
vec2 beira(vec2 p) { return textureLod(costa, (p - cx.xy) * cx.zw, 0.0).rg; }
float vez(vec2 p) { return tm / 7.0 + 0.35 * sin(p.x * 0.0113 + 1.7 * sin(p.y * 0.0071)) + 0.35 * sin(p.y * 0.0131 - p.x * 0.0047); }
`;

/** No chão, depois da textura: a água sobe na areia, volta com uma beira de espuma e deixa o molhado, que seca até a onda seguinte. */
export const VAIVEM = `
 if (k == 4 && vMundo.y < 1.6 && vPes.x > 0.05) { vec2 bm = beira(w);
  if (bm.y > 0.01) {
   float q = vez(w), s = fract(q), on = floor(q), R = mix(0.32, 1.3, bm.y) * (0.78 + 0.22 * sin(on * 2.4 + w.x * 0.03 + w.y * 0.021)) + 0.05 * sin(w.x * 0.31 + on) + 0.05 * sin(w.y * 0.37 - on);
   float sobe = R * (s < 0.3 ? sin(s * 5.236) : cos((s - 0.3) * 2.244)), y = vMundo.y, fio = sobe - y, larga = 0.02 + 0.0009 * distance(cameraPosition, vMundo);
   // Quando a água deixou esta altura, e há quanto tempo.
   float foi = 0.3 + 0.4456 * acos(clamp(y / max(R, 0.05), 0.0, 1.0)), seca = s > foi ? s - foi : s + 1.0 - foi;
   float molha = y > R ? 0.45 * smoothstep(1.5 * R, R, y) : fio > 0.0 ? 1.0 : exp(-1.3 * seca), areia = min(1.0, vPes.x * 1.4);
   diffuseColor.rgb *= mix(vec3(1.0), vec3(0.60, 0.56, 0.52), molha * areia);
   float agua = smoothstep(0.0, 0.5, fio); diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.33, 0.62, 0.60), agua * 0.6 * areia);
   float renda = textureLod(espuma, w * 0.21, log2(1.0 + 0.25 * distance(cameraPosition, vMundo))).r, f = s < 0.35 ? 1.0 : 1.0 - smoothstep(0.35, 0.8, s);
   float beirada = smoothstep(-larga, larga, fio) * (1.0 - smoothstep(0.07, 0.24 + larga * 2.0, fio)) * (0.35 + 0.65 * f), rede = smoothstep(0.72, 1.0, renda + 0.35 * f) * smoothstep(0.0, 0.1, fio) * f * 0.75;
   diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.93, 0.95, 0.93), max(beirada * smoothstep(0.0, 0.35, renda + 0.2), rede) * areia); } }`;

/** Desenho que se repete, feito uma vez pela placa: R bordado da espuma, G bolhas, BA inclinação das ondinhas. */
const PINTA = `varying vec2 u;
vec2 h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
vec2 celas(vec2 p, float n) { vec2 i = floor(p), f = fract(p); float a = 8.0, b = 8.0; for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 g = vec2(x, y); float d = length(g + h2(mod(i + g, n)) - f); if (d < a) { b = a; a = d; } else if (d < b) b = d; } return vec2(a, b); }
void main() {
 vec2 a = celas(u * 9.0, 9.0), b = celas(u * 23.0 + 0.5, 23.0), c = celas(u * 61.0, 61.0);
 float r = (1.0 - smoothstep(0.0, 0.22, a.y - a.x)) * 0.55 + (1.0 - smoothstep(0.0, 0.16, b.y - b.x)) * 0.3 + smoothstep(0.55, 0.15, c.x) * 0.25 + (1.0 - a.x) * 0.25;
 vec2 s = vec2(0.0); for (int i = 0; i < 26; i++) { vec2 z = h2(vec2(float(i) * 3.7 + 1.3, float(i) * 1.9 + 7.1)); float k = 3.0 + 20.0 * pow(float(i) / 25.0, 1.4), g = (z.x - 0.5) * 2.6 + 0.6; vec2 v = floor(vec2(cos(g), sin(g)) * k + 0.5); s += normalize(v + 1e-4) * cos(6.2831853 * (dot(v, u) + z.y)); }
 gl_FragColor = vec4(clamp(r * 0.85, 0.0, 1.0), 0.5 * sqrt(clamp((a.y - a.x) * 2.2, 0.0, 1.0)) + 0.5 * sqrt(clamp((b.y - b.x) * 2.2, 0.0, 1.0)), clamp(0.5 + s / 22.0, 0.0, 1.0)); }`;
export function pintaEspuma(r: THREE.WebGLRenderer) {
  const lado = perfil.mar ? 512 : 256, rt = new THREE.WebGLRenderTarget(lado, lado, { wrapS: THREE.RepeatWrapping, wrapT: THREE.RepeatWrapping, minFilter: THREE.LinearMipmapLinearFilter, magFilter: THREE.LinearFilter, generateMipmaps: true, depthBuffer: false, anisotropy: perfil.mar ? 4 : 1 });
  const m = new THREE.ShaderMaterial({ vertexShader: 'varying vec2 u; void main() { u = uv; gl_Position = vec4(position.xy, 0.0, 1.0); }', fragmentShader: PINTA, depthTest: false, depthWrite: false }), q = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), m), c = new THREE.Scene(); q.frustumCulled = false; c.add(q);
  r.setRenderTarget(rt); r.render(c, new THREE.Camera()); r.setRenderTarget(null); m.dispose(); q.geometry.dispose(); uMar.espuma.value = rt.texture;
}

const AGUA = `varying vec3 w; varying float vL; uniform vec3 topo, ceu, baixo, fundo, raso, neb, sol, corSol, branco; uniform vec2 dist;
${BEIRA}
void main() {
 vec3 v = cameraPosition - w; float d = length(v); v /= d; vec2 p = w.xz, b = beira(p), fora = abs((p - cx.xy) * cx.zw - 0.5);
 if (max(fora.x, fora.y) > 0.5) b = vec2(${LONGE.toFixed(1)}, 0.0);
 float m = max(b.x, 0.0), mar = 1.0 - vL, pe = d / (max(v.y, 0.004) * 900.0); // pe: metros de água dentro de um ponto da tela
 // Ondinhas: as largas continuam visíveis ao longe; as finas somem sozinhas na distância.
 vec4 e1 = texture2D(espuma, p * 0.043 + tm * vec2(0.011, 0.017)); vec2 n = (e1.ba - 0.5) * 0.62;
#ifdef FINO
 n += (texture2D(espuma, p.yx * 0.171 - tm * vec2(0.031, 0.019)).ab - 0.5) * 0.5;
#endif
 float g1 = p.x * 0.071 + p.y * 0.113 + tm * 0.8, g2 = p.x * 0.127 - p.y * 0.049 - tm * 1.05, largo = 1.0 - smoothstep(1.5, 9.0, pe);
 n += (vec2(0.53, 0.85) * cos(g1 + 1.3 * sin(g2 * 0.31)) + vec2(0.93, -0.36) * cos(g2 + 1.1 * sin(g1 * 0.37))) * 0.05 * largo; n *= mix(1.0, 0.3, vL);
 // Manchas de vento, de centenas de metros.
 float vento = sin(p.x * 0.0061 + 1.9 * sin(p.y * 0.0043 + tm * 0.02)) * sin(p.y * 0.0083 - p.x * 0.0021);
 // Cor pela distância da terra, que aqui faz as vezes de fundura.
 float funda = smoothstep(2.0, 95.0, m + 14.0 * vento); vec3 c = mix(raso, fundo, sqrt(funda)); c = mix(c, vec3(0.022, 0.085, 0.06), vL * 0.9); c *= 1.0 + 0.10 * vento * mar;
 // Ondas que chegam: a frente corre para a terra, com a espuma ficando para trás.
 float espu = 0.0, zona = 85.0 * b.y;
 if (b.y > 0.01 && m < zona) {
  float q = m / mix(9.0, 21.0, b.y) + vez(p) + 0.045 * (sin(p.x * 0.17 + 1.3 * sin(p.y * 0.09)) + sin(p.y * 0.21 - p.x * 0.05)), on = floor(q), s = q - on, trecho = smoothstep(-0.5, 0.7, sin(p.x * 0.023 + on * 2.4) + sin(p.y * 0.027 - on * 1.7 + p.x * 0.008)), some = 1.0 - smoothstep(2.5, 9.0, pe / b.y);
  float quebra = smoothstep(zona, zona * 0.45, m) * trecho, frente = s, atras = exp(-s * 4.2);
  vec2 rumo = p * 0.11; float r = texture2D(espuma, rumo + vec2(tm * 0.012, 0.0)).r;
#ifdef FINO
  r = r * 0.65 + 0.35 * texture2D(espuma, p * 0.037 - tm * vec2(0.004, 0.006)).r;
#endif
  float forte = quebra * (0.24 + 1.05 * atras) * smoothstep(0.0, 0.05 + 0.04 * pe, s), cobre = smoothstep(1.02 - forte, 1.24 - forte, r + 0.12) * sqrt(forte);
  espu = mix(0.13 * smoothstep(zona, zona * 0.3, m), cobre, some);
  // A face da onda, logo à frente da espuma: mais clara e esverdeada, com um risco escuro embaixo.
  float face = smoothstep(0.72, 0.98, frente) * quebra * some; c = mix(c, raso * 1.12, face * 0.55); n += vec2(0.0, 0.16) * face; c *= 1.0 - 0.16 * smoothstep(0.60, 0.76, frente) * (1.0 - smoothstep(0.76, 0.9, frente)) * quebra * some;
  // Espuma do encontro com a terra, em pedaços.
  float junto = smoothstep(5.0 * b.y + 1.2, 0.0, m) * (0.45 + 0.4 * exp(-3.0 * fract(vez(p)))); espu = max(espu, smoothstep(1.0 - junto, 1.25 - junto, r + 0.1) * mix(0.35, 0.9, some)); }
 vec3 N = normalize(vec3(n.x, 1.0, n.y)); float f = 0.03 + 0.80 * pow(1.0 - max(dot(N, v), 0.0), 4.0); vec3 R = reflect(-v, N); float y = 0.13 + 0.8 * abs(R.y); // mar mexido reflete o céu mais do alto que o espelho
 vec3 alto = mix(mix(baixo, ceu, smoothstep(0.0, 0.2, y)), topo, smoothstep(0.15, 0.75, y)); c = mix(c, alto, f * mix(0.78, 0.45, vL));
 // Sol: um risco largo e macio e, por cima, faíscas.
 float h = max(dot(N, normalize(v + sol)), 0.0); c += corSol * (0.10 * pow(h, 60.0) + mix(0.9, 0.3, vL) * smoothstep(0.35, 0.9, pow(h, 700.0)));
 c = mix(c, branco, espu * mar);
 gl_FragColor = vec4(c, 1.0);
 #include <tonemapping_fragment>
 #include <colorspace_fragment>
 gl_FragColor.rgb = mix(gl_FragColor.rgb, linearToOutputTexel(vec4(neb, 1.0)).rgb, smoothstep(dist.x, dist.y, d));
#ifdef BEIRADA
 // Vista de lado, a água atravessada é mais comprida e esconde o fundo antes.
 gl_FragColor.a = max(1.0 - exp(-m * 0.24 / max(v.y, 0.06)) * (1.0 - smoothstep(9.0, 15.0, m)), espu * smoothstep(0.0, 0.8, m));
#endif
}`;

/** Duas malhas com o mesmo desenho: a do largo, que tapa tudo, e a da beira, que deixa ver a areia por baixo. */
export class Mar {
  raiz = new THREE.Group(); private mats: THREE.ShaderMaterial[];
  constructor(cid: Cidade) {
    const c = costa(cid), rg = new Uint16Array(c.dist.length * 2); for (let k = 0; k < c.dist.length; k++) { rg[k * 2] = THREE.DataUtils.toHalfFloat(c.dist[k]); rg[k * 2 + 1] = THREE.DataUtils.toHalfFloat(c.forca[k]); }
    const t = new THREE.DataTexture(rg, c.largura, c.altura, THREE.RGFormat, THREE.HalfFloatType); t.minFilter = t.magFilter = THREE.LinearFilter; t.needsUpdate = true; uMar.costa.value = t;
    if (aparelho !== 'pc') t.onUpdate = () => { t.image.data = null; }; // como em texturas.ts: a cópia na memória só ocupa lugar
    uMar.espuma.value ??= nada();
    // O ponto (i, j) do terreno cai no meio do ponto (i, j) da imagem.
    uMar.cx.value.set(cid.tx0 - CEL / 2, cid.tz0 - CEL / 2, 1 / (c.largura * CEL), 1 / (c.altura * CEL));
    const largo = { pos: [] as number[], lago: [] as number[] }, beira = { pos: [] as number[], lago: [] as number[] }, A = cid.alturas, P = 4, W = cid.aguas(), L = cid.tnx + 1;
    // A lagoa é água parada e escura. `lago` vale por faixa: 1 onde a maior parte da água do quadrado é de lagoa. Tipo: 0 seco, 1 mar, 2 lagoa, mais 2 se a terra está perto.
    const tipo = (i: number, j: number) => {
      let mar = false, perto = false, l = 0;
      for (let b = 0; b <= P; b++) for (let a = 0; a <= P; a++) { const k = Math.min(cid.tnz, j + b) * L + Math.min(cid.tnx, i + a); if (A[k] < 0.4) mar = true; if (c.dist[k] < 24) perto = true; if (a < P && b < P) { const w = W[Math.min(cid.tnz - 1, j + b) * cid.tnx + Math.min(cid.tnx - 1, i + a)]; l += w === 2 ? 1 : w === 1 ? -1 : 0; } }
      return mar ? (l > 0 && deLagoa(cid, i + 2, j + 2) ? 2 : 1) + (perto ? 2 : 0) : 0;
    };
    for (let j = 0; j < cid.tnz; j += P) for (let i = 0, ini = 0, antes = 0; i <= cid.tnx; i += P) {
      const q = i < cid.tnx ? tipo(i, j) : 0; if (q === antes) continue;
      if (antes) { const o = antes > 2 ? beira : largo, x = cid.tx0 + ini * CEL, x2 = cid.tx0 + i * CEL, z = cid.tz0 + j * CEL, e = z + P * CEL; o.pos.push(x, 0, z, x, 0, e, x2, 0, z, x2, 0, z, x, 0, e, x2, 0, e); for (let k = 0; k < 6; k++) o.lago.push(antes % 2 ? 0 : 1); }
      ini = i; antes = q;
    }
    // Mar até o horizonte.
    const F = 9000 + Math.max(cid.tnx, cid.tnz) * CEL, x0 = cid.tx0, z0 = cid.tz0, x1 = x0 + cid.tnx * CEL, z1 = z0 + cid.tnz * CEL;
    for (const [a, b, d, e] of [[-F, -F, F, z0], [-F, z1, F, F], [-F, z0, x0, z1], [x1, z0, F, z1]]) { largo.pos.push(a, -0.05, b, a, -0.05, e, d, -0.05, b, d, -0.05, b, a, -0.05, e, d, -0.05, e); for (let k = 0; k < 6; k++) largo.lago.push(0); }
    const u = { ...uMar, topo: { value: C(0x3f8fd0) }, ceu: { value: C(0x9fd3e6) }, baixo: { value: C(0xffd9a8) }, fundo: { value: C(0) }, raso: { value: C(0) }, neb: { value: C(0xffdcb8) }, sol: { value: new THREE.Vector3(0.5, 0.45, 0.3).normalize() }, corSol: { value: C(0xffffff) }, branco: { value: C(0xffffff) }, dist: { value: new THREE.Vector2(500, 2600) } };
    this.mats = [largo, beira].map((o, i) => {
      const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(o.pos, 3)); g.setAttribute('lago', new THREE.Float32BufferAttribute(o.lago, 1));
      const m = new THREE.ShaderMaterial({ uniforms: u, defines: { ...(perfil.mar ? { FINO: '' } : {}), ...(i ? { BEIRADA: '' } : {}) }, transparent: !!i, fragmentShader: AGUA, vertexShader: 'attribute float lago; varying float vL; varying vec3 w; void main() { vL = lago; w = position; gl_Position = projectionMatrix * viewMatrix * vec4(w, 1.0); }' });
      // A beira vem antes de fumaça, borrifo e fachos, que também são transparentes.
      const q = new THREE.Mesh(g, m); q.frustumCulled = false; q.matrixAutoUpdate = false; if (i) q.renderOrder = -1; this.raiz.add(q); return m;
    });
  }
  anda(t: number) { uMar.tm.value = t; }
  ambiente(noite: boolean, neblina: THREE.Color, perto: number, longe: number, ceu: { topo: number; meio: number; baixo: number; sol: number }, dir: THREE.Vector3, turvo: boolean) {
    const u = this.mats[0].uniforms; u.neb.value.copy(neblina); u.dist.value.set(perto, longe); u.topo.value.set(ceu.topo); u.ceu.value.set(ceu.meio); u.baixo.value.set(ceu.baixo); u.sol.value.copy(dir);
    u.corSol.value.set(ceu.sol).multiplyScalar(noite ? 0.35 : turvo ? 0 : 1.3); u.branco.value.set(noite ? 0x5f7192 : turvo ? 0xdfe6e4 : 0xf6fbf8); if (!noite && !turvo) u.branco.value.multiplyScalar(1.35);
    u.fundo.value.set(noite ? 0x08243c : turvo ? 0x5d8f96 : 0x0f6f93); u.raso.value.set(noite ? 0x164a63 : turvo ? 0x93bdb8 : 0x4fd0c4);
  }
}
