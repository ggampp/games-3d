// Carrega GLB e devolve peças prontas para instanciar: geometria já em metros, base em y = 0,
// material leve. Modelo que faltar vira uma caixa do tamanho certo, para o jogo nunca parar.

import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';

export interface Part {
  geo: THREE.BufferGeometry;
  mat: THREE.Material;
  name: string;
}
export interface Model {
  parts: Part[];
  size: THREE.Vector3;
  missing: boolean;
}
export interface Fit {
  /** Comprimento em Z, altura em Y ou maior lado em planta, em metros. Sem isso, usa a escala do arquivo. */
  length?: number;
  height?: number;
  plan?: number;
  yaw?: number;
  /** Mantém a origem do arquivo (peças de encaixe). */
  keep?: boolean;
  shiny?: boolean;
  fallback?: [number, number, number, number];
}

const loader = new GLTFLoader();
const cache = new Map<string, Promise<Model>>();
export const nightUniforms = { uNight: { value: 0 }, uTime: { value: 0 } };

/** Janelas acesas à noite: as partes escuras e azuladas da fachada ganham luz, por células sorteadas. */
export function litWindows(mat: THREE.MeshLambertMaterial): THREE.MeshLambertMaterial {
  mat.onBeforeCompile = (sh) => {
    sh.uniforms.uNight = nightUniforms.uNight;
    sh.vertexShader = sh.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vW;\nvarying vec3 vLocal;')
      .replace('#include <begin_vertex>', `#include <begin_vertex>
        vLocal = position;
        vW = vec3(0.0);
        #ifdef USE_INSTANCING
        vW = instanceMatrix[3].xyz;
        #endif`);
    sh.fragmentShader = sh.fragmentShader
      .replace('#include <common>', '#include <common>\nuniform float uNight;\nvarying vec3 vW;\nvarying vec3 vLocal;\nfloat hashW(vec3 p){return fract(sin(dot(p,vec3(12.98,78.23,37.71)))*43758.5453);}')
      .replace('#include <emissivemap_fragment>', `#include <emissivemap_fragment>
        if (uNight > 0.02 && vLocal.y > 0.6) {
          vec3 b = diffuseColor.rgb;
          float lum = dot(b, vec3(0.3, 0.59, 0.11));
          float win = smoothstep(0.15, 0.05, lum) + smoothstep(0.03, 0.14, b.b - b.r) * 0.7;
          vec3 cell = floor(vec3(vLocal.x / 2.6, vLocal.y / 3.0, vLocal.z / 2.6)) + floor(vW * 0.37);
          float on = step(0.7, hashW(cell)) * (0.55 + 0.45 * hashW(cell + 3.1));
          totalEmissiveRadiance += vec3(1.0, 0.56, 0.2) * clamp(win, 0.0, 1.0) * on * uNight * 0.95;
        }`);
  };
  mat.customProgramCacheKey = () => 'janelas';
  return mat;
}

function toLight(src: THREE.Material, shiny: boolean): THREE.Material {
  const s = src as THREE.MeshStandardMaterial;
  if (s.map) {
    s.map.anisotropy = 4;
    s.map.colorSpace = THREE.SRGBColorSpace;
  }
  const side = THREE.FrontSide;
  // Folhagem: o avesso já vem modelado; clareia para a copa não pesar no lado da sombra.
  if (s.alphaTest) return new THREE.MeshLambertMaterial({ name: s.name, map: s.map, color: new THREE.Color(1.5, 1.45, 1.35), side, alphaTest: 0.4 });
  if (/^vidro$/i.test(s.name)) return new THREE.MeshLambertMaterial({ name: s.name, color: 0xbfd8dc, transparent: true, opacity: 0.32, depthWrite: false, side: THREE.DoubleSide });
  if (shiny) return new THREE.MeshStandardMaterial({ name: s.name, map: s.map, color: s.color, roughness: 0.55, metalness: 0.08, side, envMapIntensity: 0.9, vertexColors: true });
  return new THREE.MeshLambertMaterial({ name: s.name, map: s.map, color: s.color, side, vertexColors: true, emissive: s.emissive ?? 0x000000, emissiveIntensity: s.emissiveMap ? 0 : 0.8 });
}

function fallback([w, h, d, color]: [number, number, number, number]): Model {
  const geo = new THREE.BoxGeometry(w, h, d);
  geo.translate(0, h / 2, 0);
  return { parts: [{ geo, mat: new THREE.MeshLambertMaterial({ color }), name: 'caixa' }], size: new THREE.Vector3(w, h, d), missing: true };
}

async function read(file: string, fit: Fit): Promise<Model> {
  let gltf;
  try {
    gltf = await loader.loadAsync(`./models/${file}.glb`);
  } catch {
    return fallback(fit.fallback ?? [2, 2, 2, 0x9a8a70]);
  }
  const root = gltf.scene;
  root.updateMatrixWorld(true);
  const groups = new Map<string, { mat: THREE.Material; name: string; geos: THREE.BufferGeometry[] }>();
  root.traverse((o) => {
    const m = o as THREE.Mesh;
    if (!m.isMesh) return;
    const mat = (Array.isArray(m.material) ? m.material[0] : m.material) as THREE.Material;
    const src = m.geometry;
    const geo = new THREE.BufferGeometry();
    // Só os atributos usados, para as geometrias poderem ser unidas.
    geo.setAttribute('position', src.getAttribute('position').clone());
    if (!src.getAttribute('normal')) src.computeVertexNormals();
    geo.setAttribute('normal', src.getAttribute('normal').clone());
    const uv = src.getAttribute('uv');
    geo.setAttribute('uv', uv ? uv.clone() : new THREE.BufferAttribute(new Float32Array(src.getAttribute('position').count * 2), 2));
    // Cor de vértice (sombra de contato, limo) quando o modelo traz; branco nas demais peças do grupo.
    const tint = src.getAttribute('color');
    const n = src.getAttribute('position').count;
    const rgb = new Float32Array(n * 3).fill(1);
    if (tint) for (let i = 0; i < n; i += 1) for (let c = 0; c < 3; c += 1) rgb[i * 3 + c] = tint.getComponent(i, c);
    geo.setAttribute('color', new THREE.BufferAttribute(rgb, 3));
    geo.setIndex(src.index ? src.index.clone() : [...Array(src.getAttribute('position').count).keys()]);
    for (const k of ['position', 'normal', 'uv'] as const) {
      const a = geo.getAttribute(k) as THREE.BufferAttribute;
      if (!(a.array instanceof Float32Array) || (a as unknown as { isInterleavedBufferAttribute?: boolean }).isInterleavedBufferAttribute) {
        const f = new Float32Array(a.count * a.itemSize);
        for (let i = 0; i < a.count; i += 1) for (let c = 0; c < a.itemSize; c += 1) f[i * a.itemSize + c] = a.getComponent(i, c);
        geo.setAttribute(k, new THREE.BufferAttribute(f, a.itemSize));
      }
    }
    geo.applyMatrix4(m.matrixWorld);
    const special = /^SM_?(verde|vermelho)|^(verde|vermelho)/i.test(o.name) ? o.name : '';
    const key = mat.uuid + special;
    const g = groups.get(key) ?? { mat, name: special || mat.name, geos: [] };
    g.geos.push(geo);
    groups.set(key, g);
  });
  const parts: Part[] = [...groups.values()].map((g) => ({ geo: g.geos.length > 1 ? mergeGeometries(g.geos)! : g.geos[0], mat: toLight(g.mat, !!fit.shiny), name: g.name }));
  if (!parts.length) return fallback(fit.fallback ?? [2, 2, 2, 0x9a8a70]);
  const box = new THREE.Box3();
  const measure = (): THREE.Vector3 => {
    box.makeEmpty();
    for (const p of parts) {
      p.geo.computeBoundingBox();
      box.union(p.geo.boundingBox!);
    }
    return box.getSize(new THREE.Vector3());
  };
  let size = measure();
  const m = new THREE.Matrix4();
  if (fit.length && size.x > size.z * 1.05) for (const p of parts) p.geo.applyMatrix4(m.makeRotationY(Math.PI / 2));
  if (fit.yaw) for (const p of parts) p.geo.applyMatrix4(m.makeRotationY((fit.yaw * Math.PI) / 180));
  size = measure();
  const k = fit.length ? fit.length / size.z : fit.height ? fit.height / size.y : fit.plan ? fit.plan / Math.max(size.x, size.z) : 1;
  if (k !== 1) for (const p of parts) p.geo.scale(k, k, k);
  size = measure();
  if (!fit.keep) {
    const c = box.getCenter(new THREE.Vector3());
    for (const p of parts) p.geo.translate(-c.x, -box.min.y, -c.z);
  }
  for (const p of parts) p.geo.computeBoundingSphere();
  return { parts, size, missing: false };
}

export function model(file: string, fit: Fit = {}): Promise<Model> {
  let p = cache.get(file);
  if (!p) cache.set(file, (p = read(file, fit)));
  return p;
}

/** Malhas instanciadas de um modelo, uma por peça, com contagem dinâmica. */
export class Pool {
  readonly group = new THREE.Group();
  readonly meshes: THREE.InstancedMesh[] = [];
  count = 0;
  constructor(readonly src: Model, private cap: number, shadow = true) {
    for (const p of src.parts) {
      const im = new THREE.InstancedMesh(p.geo, p.mat, cap);
      im.count = 0;
      im.castShadow = shadow;
      im.receiveShadow = true;
      im.frustumCulled = false;
      im.name = p.name;
      this.meshes.push(im);
      this.group.add(im);
    }
  }
  begin(): void {
    this.count = 0;
  }
  add(m: THREE.Matrix4): void {
    if (this.count >= this.cap) return;
    for (const im of this.meshes) im.setMatrixAt(this.count, m);
    this.count += 1;
  }
  end(): void {
    for (const im of this.meshes) {
      im.count = this.count;
      im.visible = this.count > 0;
      im.instanceMatrix.clearUpdateRanges();
      im.instanceMatrix.addUpdateRange(0, this.count * 16);
      im.instanceMatrix.needsUpdate = true;
    }
  }
}
