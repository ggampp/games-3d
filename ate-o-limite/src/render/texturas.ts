import * as THREE from 'three';
import { aparelho, perfil } from '../core/aparelho.ts';
import { BEIRA, uMar, VAIVEM } from './mar.ts';

export * from './camadas.ts';

/** Camadas da pilha do chão. */
const NC = 13;
const uChao = { chao: { value: null as THREE.DataArrayTexture | null }, media: { value: Array.from({ length: NC }, () => new THREE.Vector3(1, 1, 1)) }, pronto: { value: 0 } };
const uFach = { fachadas: { value: null as THREE.DataArrayTexture | null }, pronto: { value: 0 }, noite: { value: 0 } };
/** Para medir no navegador o peso de cada parte. */
export const prova = { uChao, uFach };
/** Luz de ilustração, igual para o chão e os prédios: cor da sombra e do brilho de borda, e o inverso da força do sol. `muda` em palco.ts escolhe por clima. */
const uEstilo = { corSombra: { value: new THREE.Vector3(1, 1, 1) }, corRim: { value: new THREE.Color() }, luzSol: { value: 1 } };
export function estilo(clima: 'tarde' | 'dia' | 'noite' | 'neblina', sol: THREE.Color, forca: number) {
  const [s, r, k] = ({ tarde: [[0.9, 0.92, 1.12], 0xffd28f, 0.3], dia: [[0.88, 0.95, 1.1], 0xfff8e6, 0.2], noite: [[0.92, 0.95, 1.07], 0x7aa2ff, 0.16], neblina: [[0.96, 1, 1.04], 0xdce4e6, 0.05] } as const)[clima];
  uEstilo.corSombra.value.set(s[0], s[1], s[2]); uEstilo.corRim.value.set(r).multiplyScalar(k); uEstilo.luzSol.value = Math.PI / Math.max(0.01, sol.g * forca);
}
const ESTILO_DEF = 'uniform vec3 corSombra, corRim; uniform float luzSol;\n#include <common>';
/**
 * `k` é quanto sol chega ao ponto, de 0 a 1, sem a cor do material: assim asfalto escuro e parede clara recebem a mesma rampa.
 * Só somas e multiplicações, num canal só: a versão com degraus suaves custava 2,2 ms por quadro na UHD 770.
 */
/**
 * Brilho de borda, só no que está em pé: no chão, visto de lado, ele acenderia a pista até o horizonte.
 * Sai nos cantos das formas e viaja numa folga dos dados que já iam para a tela: ponto a ponto custava quase 2 ms.
 */
const BORDA = 'float bu = dot(transformedNormal, viewMatrix[1].xyz), bf = 1.0 - abs(dot(normalize(transformedNormal), normalize(mvPosition.xyz))); float borda = bf * bf * bf * max(0.0, 1.0 - 1.6 * bu * bu);';
const ESTILO = `#include <lights_fragment_end>
 { float k = min(reflectedLight.directDiffuse.g * luzSol / max(diffuseColor.g, 0.02), 1.0);
 reflectedLight.directDiffuse *= 0.68 + k * (1.62 - 1.32 * k);
 reflectedLight.indirectDiffuse *= mix(corSombra, vec3(1.0), min(k * 2.2, 1.0));
 reflectedLight.directDiffuse += corRim * diffuseColor.rgb * (BORDA * (0.35 + 0.65 * k)); }`;
export const luzNoite = (sim: boolean) => { uFach.noite.value = sim ? 1 : 0; };

/** Abre a imagem empilhada como camadas de uma textura só: a cidade inteira segue num desenho por quarteirão. */
async function pilha(url: string, de: number, n: number, lado = de) {
  const im = new Image(); im.src = url; await im.decode();
  const c = document.createElement('canvas'); c.width = lado; c.height = lado * n;
  const g = c.getContext('2d', { willReadFrequently: true })!; for (let k = 0; k < n; k++) g.drawImage(im, 0, k * de, de, de, 0, k * lado, lado, lado);
  const d = new Uint8Array(g.getImageData(0, 0, lado, lado * n).data.buffer), t = new THREE.DataArrayTexture(d, lado, lado, n);
  t.format = THREE.RGBAFormat; t.type = THREE.UnsignedByteType; t.colorSpace = THREE.SRGBColorSpace; t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.minFilter = THREE.LinearMipmapLinearFilter; t.magFilter = THREE.LinearFilter; t.generateMipmaps = true; t.anisotropy = aparelho === 'pc' ? 4 : 2; t.needsUpdate = true;
  // Depois que a placa recebeu, a cópia na memória só ocupa lugar. Se a placa perder tudo, a página recarrega (ver palco.ts).
  if (aparelho !== 'pc') t.onUpdate = () => { t.image.data = null; };
  return { t, d };
}
const vazia = () => { const t = new THREE.DataArrayTexture(new Uint8Array(4).fill(255), 1, 1, 1); t.needsUpdate = true; return t; };

/** Carrega as duas pilhas. Enquanto não chegam, ou se falharem, a cidade aparece com as cores lisas. */
export async function carregaTexturas() {
  const base = import.meta.env.BASE_URL + 'texturas/';
  await Promise.all([
    pilha(base + 'chao.webp', 512, NC).then(({ t, d }) => {
      const lin = (v: number) => ((v / 255 + 0.055) / 1.055) ** 2.4, q = 512 * 512;
      // Cor média de cada camada: o chão usa a textura como variação em volta da cor do lugar.
      for (let k = 0; k < NC; k++) { let r = 0, g = 0, b = 0, s = 0; for (let i = k * q; i < (k + 1) * q; i += 37) { r += lin(d[i * 4]); g += lin(d[i * 4 + 1]); b += lin(d[i * 4 + 2]); s++; } uChao.media.value[k].set(r / s, g / s, b / s); }
      uChao.chao.value = t; uChao.pronto.value = 1;
    }),
    pilha(base + 'fachadas.webp', 1024, 11, perfil.fachada).then(({ t }) => { uFach.fachadas.value = t; uFach.pronto.value = 1; }),
  ]).catch((e) => console.warn('texturas:', e));
}

const VERT = `attribute float camada; attribute vec4 pesos; flat varying float vCam; varying vec4 vPes; varying vec2 vTx; varying vec4 vMb;\n#include <common>`;
const VERT2 = `#include <project_vertex>
 vCam = camada; vPes = pesos; vTx = uv; vec4 mu = vec4(transformed, 1.0);
#ifdef USE_INSTANCING
 mu = instanceMatrix * mu; if (camada > 5.5 && camada < 6.5) { float q = mod(floor(abs(instanceMatrix[3].x) * 0.37 + abs(instanceMatrix[3].z) * 0.21), 4.0); vTx = (uv + vec2(mod(q, 2.0), floor(q / 2.0))) * 0.5; }
#endif
 ${BORDA}
 vMb = vec4((modelMatrix * mu).xyz, borda);`;

export function texturizaChao(m: THREE.MeshLambertMaterial) {
  uChao.chao.value ??= vazia();
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uChao, uEstilo, uMar); s.fragmentShader = s.fragmentShader.replace('#include <common>', ESTILO_DEF).replace('#include <lights_fragment_end>', ESTILO);
    s.vertexShader = s.vertexShader.replace('#include <common>', VERT).replace('#include <project_vertex>', VERT2);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `flat varying float vCam; varying vec4 vPes; varying vec2 vTx; varying vec4 vMb;
#define vMundo vMb.xyz
#define BORDA vMb.w
uniform sampler2DArray chao; uniform vec3 media[${NC}]; uniform float pronto;
#include <common>
${BEIRA}
vec3 tx(int k, vec2 u, vec2 dx, vec2 dy, float e) { return textureGrad(chao, vec3(u / e, float(k)), dx / e, dy / e).rgb / media[k]; }`)
      .replace('#include <color_fragment>', `#include <color_fragment>
 { vec2 w = vMundo.xz, dx = dFdx(w), dy = dFdy(w), a = dFdx(vTx), b = dFdy(vTx); vec3 px = dFdx(vMundo), py = dFdy(vMundo), no = abs(normalize(cross(px, py)));
 // Em pé, a textura corre pelo lado que a parede mostra: projetada do alto, ela esticaria.
 bool porX = no.z > no.x; vec2 pu = vec2(porX ? vMundo.x : vMundo.z, vMundo.y), pa = vec2(porX ? px.x : px.z, px.y), pb = vec2(porX ? py.x : py.z, py.y); int k = pronto > 0.5 ? int(vCam + 0.5) : 0;
 // Ondas largas de tom no chão: quebram a repetição nas retas compridas.
 if (k == 1 || k == 4) diffuseColor.rgb *= 0.95 + 0.06 * sin(w.x * 0.037 + sin(w.y * 0.029)) * cos(w.y * 0.041 - w.x * 0.019);
 if (k == 1) diffuseColor.rgb *= mix(vec3(1.0), tx(0, w, dx, dy, 19.0), 0.4);
 else if (k == 2) diffuseColor.rgb = tx(1, vTx, a, b, 4.4) * media[1];
 else if (k == 3) diffuseColor.rgb *= tx(2, vTx, a, b, 4.4);
 else if (k == 4) {
  if (no.y < 0.6) { w = pu; dx = pa; dy = pb; }
  vec3 d = vec3(0.0); float g = max(0.0, 1.0 - vPes.x - vPes.y - vPes.z - vPes.w);
  if (g > 0.01) d += g * tx(4, w, dx, dy, 7.0);
  if (vPes.x > 0.01) d += vPes.x * tx(3, w, dx, dy, 9.0);
  if (vPes.y > 0.01) { vec3 m = mix(tx(5, w, dx, dy, 30.0), tx(5, w.yx, dx.yx, dy.yx, 143.0), 0.45); d += vPes.y * mix(vec3(dot(m, vec3(0.3, 0.5, 0.2))), m, 0.3); }
  if (vPes.z > 0.01) d += vPes.z * mix(vec3(1.0), tx(6, pu, pa, pb, 30.0), 0.7);
  if (vPes.w > 0.01) d += vPes.w * tx(2, w, dx, dy, 6.0);
  diffuseColor.rgb *= d; }
 else if (k == 7) diffuseColor.rgb *= tx(9, vTx, a, b, 4.0);
 else if (k == 8) diffuseColor.rgb *= tx(10, w, dx, dy, 12.0);
 else if (k == 9) diffuseColor.rgb *= tx(11, vTx, a, b, 1.0);
 else if (k == 10 || k == 5) { bool chato = no.y > 0.7; vec2 u = chato ? w : pu, ux = chato ? dx : pa, uy = chato ? dy : pb; diffuseColor.rgb *= k == 5 ? tx(7, u, ux, uy, 7.0) : tx(12, u, ux, uy, 3.4); }
 else if (k == 6) diffuseColor.rgb = textureGrad(chao, vec3(vTx, 8.0), a, b).rgb;${VAIVEM} }`);
  };
  return m;
}

/**
 * Pinturas das fichas (`folhagem.webp`): folhagem recortada e painéis, com a mesma luz de ilustração do resto. `camada`: 0 pintura; 1 tampa vista do alto, que por baixo fica na sombra; 3 pintura sem a cor do exemplar; 4 cor lisa sem ela; 5 cor lisa com ela.
 * Folha vista quase de perfil some, para não virar um risco. As folhas em pé recebem a luz como se olhassem para cima, dos dois lados: senão metade da copa sairia preta.
 */
export function materialFolhagem() {
  const t = new THREE.TextureLoader().load(import.meta.env.BASE_URL + 'texturas/folhagem.webp'); t.colorSpace = THREE.SRGBColorSpace; t.flipY = false; t.anisotropy = aparelho === 'pc' ? 4 : 1;
  const m = new THREE.MeshLambertMaterial({ map: t, vertexColors: true, side: THREE.DoubleSide, alphaTest: 0.42 });
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uEstilo);
    s.vertexShader = s.vertexShader.replace('#include <common>', 'attribute float camada; varying float vDisco;\n#include <common>').replace('#include <project_vertex>', '#include <project_vertex>\n vDisco = camada;').replace('#include <color_vertex>', '#include <color_vertex>\n if (camada > 2.5 && camada < 4.5) vColor.rgb = color.rgb;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', 'varying float vDisco;\n#define BORDA 0.0\n' + ESTILO_DEF).replace('#include <lights_fragment_end>', ESTILO)
      .replace('#include <map_fragment>', 'if (vDisco < 3.5) {\n#include <map_fragment>\n}').replace('#include <alphatest_fragment>', '#include <alphatest_fragment>\n if (vDisco < 1.5) { vec3 fn = normalize(cross(dFdx(vViewPosition), dFdy(vViewPosition))); if (abs(dot(fn, normalize(vViewPosition))) < 0.17) discard; if (vDisco > 0.5 && !gl_FrontFacing) diffuseColor.rgb *= 0.5; } else if (vDisco > 4.5 && gl_FrontFacing) diffuseColor.rgb *= 0.58;').replace('#include <normal_fragment_begin>', '#undef DOUBLE_SIDED\n#include <normal_fragment_begin>');
  };
  return m;
}

export function texturizaPredio(m: THREE.MeshLambertMaterial) {
  uFach.fachadas.value ??= vazia();
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uFach, uEstilo); s.fragmentShader = s.fragmentShader.replace('#include <common>', ESTILO_DEF).replace('#include <lights_fragment_end>', ESTILO);
    s.vertexShader = s.vertexShader.replace('#include <common>', 'attribute float camada; flat varying float vCam; varying vec3 vTb;\n#include <common>').replace('#include <project_vertex>', `#include <project_vertex>\n ${BORDA}\n vCam = camada; vTb = vec3(uv, borda);`);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', 'flat varying float vCam; varying vec3 vTb;\n#define vTx vTb.xy\n#define BORDA vTb.z\nuniform sampler2DArray fachadas; uniform float pronto, noite;\n#include <common>')
      .replace('#include <color_fragment>', `#include <color_fragment>
 vec3 aceso = vec3(0.0); { vec2 a = dFdx(vTx), b = dFdy(vTx); int k = pronto > 0.5 ? int(vCam + 0.5) : 0;
 if (k == 6 || k == 7) aceso = k == 7 ? diffuseColor.rgb * mix(0.25, 0.9, noite) : noite * vec3(0.6, 0.3, 0.07);
 else if (k > 0) {
  vec3 t = textureGrad(fachadas, vec3(vTx.x, -vTx.y, float(k > 7 ? k - 3 : k - 1)), vec2(a.x, -a.y), vec2(b.x, -b.y)).rgb;
  // A cor do prédio pinta só a parede: vidro, grade e veneziana ficam com a cor deles.
  float parede = k == 5 ? 0.0 : k > 7 ? smoothstep(0.26, 0.46, min(t.r, t.b)) : smoothstep(0.42, 0.72, min(t.r, t.b)); diffuseColor.rgb = t * mix(vec3(1.0), diffuseColor.rgb * 1.08, parede);
  if (noite > 0.5) {
   if (k == 5) aceso = t * vec3(0.9, 0.7, 0.42) * smoothstep(0.27, 0.2, fract(vTx.y * 2.0) * 0.5 - 0.07);
   else { vec2 c = floor(vTx * 4.0), f = fract(vTx * 4.0); f.y = 1.0 - f.y; float h = fract(sin(dot(c, vec2(12.99, 78.23)) + float(k)) * 43758.5);
    float vidro = k > 7 ? step(t.r * 1.45, t.b) : k == 1 ? step(abs(f.x - 0.51), 0.24) * step(abs(f.y - 0.35), 0.2) * step(t.r, 0.3) : k == 2 ? step(t.r * 1.15, t.b) : k == 3 ? step(abs(f.x - 0.5), 0.12) * step(t.r * 1.2, t.b) : step(t.g + 0.08, t.b);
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
