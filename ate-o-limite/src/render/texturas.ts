import * as THREE from 'three';

/** Camadas do chão, na ordem da pilha `chao.webp` mais um. Zero é cor lisa. `TERRENO` mistura areia, grama, mata, pedra e calçada pelos pesos do vértice. */
export const ASFALTO = 1, ONDA = 2, PEDRA = 3, TERRENO = 4, CONCRETO = 5, CARTAZ = 6;
/** Camadas dos prédios, na ordem de `fachadas.webp` mais um. */
export const LOJA = 5;

const uChao = { chao: { value: null as THREE.DataArrayTexture | null }, media: { value: Array.from({ length: 9 }, () => new THREE.Vector3(1, 1, 1)) }, pronto: { value: 0 } };
const uFach = { fachadas: { value: null as THREE.DataArrayTexture | null }, pronto: { value: 0 }, noite: { value: 0 } };
/** Para medir no navegador o peso de cada parte. */
export const prova = { uChao, uFach };
export const luzNoite = (sim: boolean) => { uFach.noite.value = sim ? 1 : 0; };

/** Abre a imagem empilhada como camadas de uma textura só: a cidade inteira segue num desenho por quarteirão. */
async function pilha(url: string, lado: number, n: number) {
  const im = new Image(); im.src = url; await im.decode();
  const c = document.createElement('canvas'); c.width = lado; c.height = lado * n;
  const g = c.getContext('2d', { willReadFrequently: true })!; g.drawImage(im, 0, 0);
  const d = new Uint8Array(g.getImageData(0, 0, lado, lado * n).data.buffer), t = new THREE.DataArrayTexture(d, lado, lado, n);
  t.format = THREE.RGBAFormat; t.type = THREE.UnsignedByteType; t.colorSpace = THREE.SRGBColorSpace; t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.minFilter = THREE.LinearMipmapLinearFilter; t.magFilter = THREE.LinearFilter; t.generateMipmaps = true; t.anisotropy = 4; t.needsUpdate = true;
  return { t, d };
}
const vazia = () => { const t = new THREE.DataArrayTexture(new Uint8Array(4).fill(255), 1, 1, 1); t.needsUpdate = true; return t; };

/** Carrega as duas pilhas. Enquanto não chegam, ou se falharem, a cidade aparece com as cores lisas. */
export async function carregaTexturas() {
  const base = import.meta.env.BASE_URL + 'texturas/';
  await Promise.all([
    pilha(base + 'chao.webp', 512, 9).then(({ t, d }) => {
      const lin = (v: number) => ((v / 255 + 0.055) / 1.055) ** 2.4, q = 512 * 512;
      // Cor média de cada camada: o chão usa a textura como variação em volta da cor do lugar.
      for (let k = 0; k < 9; k++) { let r = 0, g = 0, b = 0, s = 0; for (let i = k * q; i < (k + 1) * q; i += 37) { r += lin(d[i * 4]); g += lin(d[i * 4 + 1]); b += lin(d[i * 4 + 2]); s++; } uChao.media.value[k].set(r / s, g / s, b / s); }
      uChao.chao.value = t; uChao.pronto.value = 1;
    }),
    pilha(base + 'fachadas.webp', 1024, 5).then(({ t }) => { uFach.fachadas.value = t; uFach.pronto.value = 1; }),
  ]).catch((e) => console.warn('texturas:', e));
}

const VERT = `attribute float camada; attribute vec4 pesos; flat varying float vCam; varying vec4 vPes; varying vec2 vTx; varying vec3 vMundo;\n#include <common>`;
const VERT2 = `#include <project_vertex>
 vCam = camada; vPes = pesos; vTx = uv; vec4 mu = vec4(transformed, 1.0);
#ifdef USE_INSTANCING
 mu = instanceMatrix * mu; if (camada > 5.5) { float q = mod(floor(abs(instanceMatrix[3].x) * 0.37 + abs(instanceMatrix[3].z) * 0.21), 4.0); vTx = (uv + vec2(mod(q, 2.0), floor(q / 2.0))) * 0.5; }
#endif
 vMundo = (modelMatrix * mu).xyz;`;

export function texturizaChao(m: THREE.MeshLambertMaterial) {
  uChao.chao.value ??= vazia();
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uChao);
    s.vertexShader = s.vertexShader.replace('#include <common>', VERT).replace('#include <project_vertex>', VERT2);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `flat varying float vCam; varying vec4 vPes; varying vec2 vTx; varying vec3 vMundo;
uniform sampler2DArray chao; uniform vec3 media[9]; uniform float pronto;
#include <common>
vec3 tx(int k, vec2 u, vec2 dx, vec2 dy, float e) { return textureGrad(chao, vec3(u / e, float(k)), dx / e, dy / e).rgb / media[k]; }`)
      .replace('#include <color_fragment>', `#include <color_fragment>
 { vec2 w = vMundo.xz, dx = dFdx(w), dy = dFdy(w), a = dFdx(vTx), b = dFdy(vTx); vec3 px = dFdx(vMundo), py = dFdy(vMundo); int k = pronto > 0.5 ? int(vCam + 0.5) : 0;
 if (k == 1) diffuseColor.rgb *= mix(vec3(1.0), tx(0, w, dx, dy, 15.0), 0.9);
 else if (k == 2) diffuseColor.rgb = tx(1, vTx, a, b, 4.4) * media[1];
 else if (k == 3) diffuseColor.rgb *= tx(2, vTx, a, b, 4.4);
 else if (k == 4) {
  vec3 d = vec3(0.0); float g = max(0.0, 1.0 - vPes.x - vPes.y - vPes.z - vPes.w);
  if (g > 0.01) d += g * tx(4, w, dx, dy, 7.0);
  if (vPes.x > 0.01) d += vPes.x * tx(3, w, dx, dy, 9.0);
  if (vPes.y > 0.01) d += vPes.y * tx(5, w, dx, dy, 34.0);
  if (vPes.z > 0.01) d += vPes.z * tx(6, vec2(vMundo.x + vMundo.z, vMundo.y * 1.3), vec2(px.x + px.z, px.y * 1.3), vec2(py.x + py.z, py.y * 1.3), 26.0);
  if (vPes.w > 0.01) d += vPes.w * tx(2, w, dx, dy, 6.0);
  diffuseColor.rgb *= d; }
 else if (k == 5) { bool chato = abs(normalize(cross(px, py)).y) > 0.7; vec2 u = chato ? w : vec2(vMundo.x + vMundo.z, vMundo.y), ux = chato ? dx : vec2(px.x + px.z, px.y), uy = chato ? dy : vec2(py.x + py.z, py.y); diffuseColor.rgb *= tx(7, u, ux, uy, 7.0); }
 else if (k == 6) diffuseColor.rgb = textureGrad(chao, vec3(vTx, 8.0), a, b).rgb; }`);
  };
  return m;
}

export function texturizaPredio(m: THREE.MeshLambertMaterial) {
  uFach.fachadas.value ??= vazia();
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uFach);
    s.vertexShader = s.vertexShader.replace('#include <common>', 'attribute float camada; flat varying float vCam; varying vec2 vTx;\n#include <common>').replace('#include <project_vertex>', '#include <project_vertex>\n vCam = camada; vTx = uv;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', 'flat varying float vCam; varying vec2 vTx; uniform sampler2DArray fachadas; uniform float pronto, noite;\n#include <common>')
      .replace('#include <color_fragment>', `#include <color_fragment>
 vec3 aceso = vec3(0.0); { vec2 a = dFdx(vTx), b = dFdy(vTx); int k = pronto > 0.5 ? int(vCam + 0.5) : 0;
 if (k > 0) {
  vec3 t = textureGrad(fachadas, vec3(vTx.x, -vTx.y, float(k - 1)), vec2(a.x, -a.y), vec2(b.x, -b.y)).rgb;
  // A cor do prédio pinta só a parede: vidro, grade e veneziana ficam com a cor deles.
  float parede = k == 5 ? 0.0 : smoothstep(0.42, 0.72, min(t.r, t.b)); diffuseColor.rgb = t * mix(vec3(1.0), diffuseColor.rgb * 1.08, parede);
  if (noite > 0.5) {
   if (k == 5) aceso = t * vec3(0.9, 0.7, 0.42) * smoothstep(0.27, 0.2, fract(vTx.y * 2.0) * 0.5 - 0.07);
   else { vec2 c = floor(vTx * 4.0), f = fract(vTx * 4.0); f.y = 1.0 - f.y; float h = fract(sin(dot(c, vec2(12.99, 78.23)) + float(k)) * 43758.5);
    float vidro = k == 1 ? step(abs(f.x - 0.51), 0.24) * step(abs(f.y - 0.35), 0.2) * step(t.r, 0.3) : k == 2 ? step(t.r * 1.15, t.b) : k == 3 ? step(abs(f.x - 0.5), 0.12) * step(t.r * 1.2, t.b) : step(t.g + 0.08, t.b);
    aceso = vidro * step(h, 0.42) * mix(vec3(1.0, 0.72, 0.36), vec3(1.0, 0.86, 0.6), fract(h * 9.0)) * 0.95; }
  } } }`)
      .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\n totalEmissiveRadiance += aceso;');
  };
  return m;
}

/** Sombra do sol: o mapa acompanha a câmera, então a borda dele some aos poucos em vez de cortar a rua. Uma amostra (que a placa já suaviza entre quatro pontos) basta no estilo do jogo. */
export function ajustaSombra() {
  const C = THREE.ShaderChunk as Record<string, string>, k = 'shadowmap_pars_fragment', antes = C[k];
  C[k] = antes.replace(/shadow = \(\s*texture\([\s\S]*?\) \* 0\.2;/, `shadow = texture( shadowMap, shadowCoord.xyz );
				vec2 borda = abs( shadowCoord.xy - 0.5 ) * 2.0; shadow = mix( shadow, 1.0, smoothstep( 0.78, 0.98, max( borda.x, borda.y ) ) );`);
  if (C[k] === antes) console.warn('sombra: o trecho do Three.js mudou');
}
