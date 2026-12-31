// Relevo em árvore de quadrantes: 4 m por célula perto da câmera, 32 m no horizonte.
// Cortes e aterros entram na altura; as bocas de túnel são recortadas no fragmento.

import * as THREE from 'three';
import { clamp, smoothstep } from '../../core/math';
import { HALF, World } from '../gera';
import { BED_DROP, Rails, conform } from '../malha';

const N = 64;
const ROOT = 2048;
const LEAF = 256;
export const MAX_PORTALS = 8;

interface Tile {
  key: string;
  x: number;
  z: number;
  size: number;
  mesh: THREE.Mesh | null;
  dirty: boolean;
  used: number;
  minY: number;
  maxY: number;
}

export interface Portal {
  x: number;
  y: number;
  z: number;
  /** Direção para fora do túnel. */
  dx: number;
  dz: number;
}

function sharedIndex(): THREE.BufferAttribute {
  const idx: number[] = [];
  const w = N + 1;
  for (let j = 0; j < N; j += 1) for (let i = 0; i < N; i += 1) {
    const a = j * w + i;
    if ((i + j) % 2) idx.push(a, a + w, a + 1, a + 1, a + w, a + w + 1);
    else idx.push(a, a + w, a + w + 1, a, a + w + 1, a + 1);
  }
  // Saia: esconde as frestas entre níveis.
  const base = w * w;
  const rim = (k: number, i: number): number => (k === 0 ? i : k === 1 ? i * w + N : k === 2 ? N * w + (N - i) : (N - i) * w);
  for (let k = 0; k < 4; k += 1) for (let i = 0; i < N; i += 1) {
    const a = rim(k, i);
    const b = rim(k, i + 1);
    const c = base + k * w + i;
    idx.push(a, b, c, b, c + 1, c);
  }
  return new THREE.BufferAttribute(new Uint16Array(idx), 1);
}

export class Ground {
  readonly group = new THREE.Group();
  readonly material: THREE.MeshLambertMaterial;
  private tiles = new Map<string, Tile>();
  private index = sharedIndex();
  private frame = 0;
  private queue: Tile[] = [];
  private portals: Portal[] = [];
  private uPortals = { value: Array.from({ length: MAX_PORTALS }, () => new THREE.Vector4(0, -9999, 0, 0)) };
  private uPortalN = { value: 0 };
  /** Alcance do detalhe; menor em qualidade econômica. */
  detail = 1;
  building = 0;

  constructor(private world: World, private rails: Rails, paint: THREE.Texture, tex: { grass: THREE.Texture; earth: THREE.Texture; rock: THREE.Texture }) {
    const uniforms = { uPaint: { value: paint }, uGrass: { value: tex.grass }, uEarth: { value: tex.earth }, uRock: { value: tex.rock }, uPortals: this.uPortals, uPortalN: this.uPortalN };
    this.material = new THREE.MeshLambertMaterial({ color: 0xffffff });
    this.material.onBeforeCompile = (sh) => {
      Object.assign(sh.uniforms, uniforms);
      sh.vertexShader = sh.vertexShader
        .replace('#include <common>', '#include <common>\nattribute float work;\nvarying vec3 vPos;\nvarying float vWork;\nvarying float vUp;')
        .replace('#include <begin_vertex>', '#include <begin_vertex>\nvPos = (modelMatrix * vec4(position, 1.0)).xyz; vWork = work; vUp = normal.y;');
      sh.fragmentShader = sh.fragmentShader
        .replace('#include <common>', `#include <common>
          uniform sampler2D uPaint; uniform sampler2D uGrass; uniform sampler2D uEarth; uniform sampler2D uRock;
          uniform vec4 uPortals[${MAX_PORTALS}]; uniform int uPortalN;
          varying vec3 vPos; varying float vWork; varying float vUp;`)
        .replace('#include <map_fragment>', `
          for (int i = 0; i < ${MAX_PORTALS}; i++) {
            if (i >= uPortalN) break;
            vec4 p = uPortals[i];
            vec2 dir = vec2(cos(p.w), sin(p.w));
            vec2 q = vPos.xz - p.xz;
            float along = dot(q, dir);
            float side = abs(q.x * dir.y - q.y * dir.x);
            float up = vPos.y - p.y;
            if (along < 7.0 && along > -26.0 && side < 5.1 && up > -0.5 && up < 7.7) discard;
          }
          vec3 paint = texture2D(uPaint, vPos.xz / ${(HALF * 2).toFixed(1)} + 0.5).rgb;
          float dist = length(vViewPosition);
          float near = 1.0 - smoothstep(60.0, 520.0, dist);
          float mid = 1.0 - smoothstep(500.0, 2600.0, dist);
          vec3 g = texture2D(uGrass, vPos.xz / 5.5).rgb;
          vec3 gBig = texture2D(uGrass, vPos.xz / 71.0).rgb;
          float gl = dot(g, vec3(0.333));
          float gb = dot(gBig, vec3(0.333));
          vec3 col = paint * mix(1.0, 0.62 + gb * 1.05, mid * 0.75) * mix(1.0, 0.45 + gl * 1.5, near * 0.8);
          float steep = smoothstep(0.86, 0.7, vUp);
          float cliff = smoothstep(0.74, 0.55, vUp);
          vec3 earth = mix(texture2D(uEarth, vPos.xz / 11.0 + vPos.y / 9.0).rgb, vec3(0.42, 0.33, 0.24), 0.42);
          vec3 rock = texture2D(uRock, vec2(vPos.x + vPos.z, vPos.y * 1.3) / 17.0).rgb;
          col = mix(col, mix(vec3(0.56, 0.42, 0.28), earth, 0.7), steep * 0.55 * step(1.0, vPos.y));
          col = mix(col, rock * 1.05, cliff * 0.85);
          col = mix(col, earth * vec3(1.0, 0.95, 0.88), clamp(vWork, 0.0, 1.0));
          diffuseColor.rgb = col * 1.22;`);
    };
    this.material.customProgramCacheKey = () => 'chao';
    this.group.name = 'chao';
  }

  setPortals(p: Portal[]): void {
    this.portals = p;
  }

  /** Marca para refazer o que toca a caixa. */
  invalidate(x0: number, z0: number, x1: number, z1: number): void {
    for (const t of this.tiles.values()) if (t.mesh && t.x - t.size / 2 < x1 + 50 && t.x + t.size / 2 > x0 - 50 && t.z - t.size / 2 < z1 + 50 && t.z + t.size / 2 > z0 - 50) t.dirty = true;
  }

  private tile(x: number, z: number, size: number): Tile {
    const key = `${size}:${x}:${z}`;
    let t = this.tiles.get(key);
    if (!t) {
      t = { key, x, z, size, mesh: null, dirty: true, used: 0, minY: -20, maxY: 360 };
      this.tiles.set(key, t);
    }
    t.used = this.frame;
    return t;
  }

  private build(t: Tile): void {
    const cell = t.size / N;
    const w = N + 1;
    const x0 = t.x - t.size / 2;
    const z0 = t.z - t.size / 2;
    const extra = cell > 4 ? cell * 0.8 : 0;
    const segs = this.rails.segsNear(x0 - cell, z0 - cell, x0 + t.size + cell, z0 + t.size + cell);
    const gw = w + 2;
    const H = new Float32Array(gw * gw);
    const total = w * w + 4 * w;
    const pos = new Float32Array(total * 3);
    const nor = new Float32Array(total * 3);
    const work = new Float32Array(total);
    let minY = 1e9;
    let maxY = -1e9;
    for (let j = 0; j < gw; j += 1) for (let i = 0; i < gw; i += 1) {
      const x = x0 + (i - 1) * cell;
      const z = z0 + (j - 1) * cell;
      const h0 = this.world.height(x, z);
      const h = segs.length ? conform(h0, x, z, segs, extra) : h0;
      H[j * gw + i] = h;
      if (i > 0 && j > 0 && i <= w && j <= w && Math.abs(h - h0) > 0.25) work[(j - 1) * w + i - 1] = Math.min(0.66, Math.abs(h - h0) * 0.22);
    }
    for (let j = 0; j < w; j += 1) for (let i = 0; i < w; i += 1) {
      const k = (j + 1) * gw + i + 1;
      const o = (j * w + i) * 3;
      const h = H[k];
      pos[o] = i * cell - t.size / 2;
      pos[o + 1] = h;
      pos[o + 2] = j * cell - t.size / 2;
      const nx = H[k - 1] - H[k + 1];
      const nz = H[k - gw] - H[k + gw];
      const l = 1 / Math.hypot(nx, 2 * cell, nz);
      nor[o] = nx * l;
      nor[o + 1] = 2 * cell * l;
      nor[o + 2] = nz * l;
      if (h < minY) minY = h;
      if (h > maxY) maxY = h;
    }
    const rim = (k: number, i: number): number => (k === 0 ? i : k === 1 ? i * w + N : k === 2 ? N * w + (N - i) : (N - i) * w);
    const drop = cell * 1.6 + 1;
    for (let k = 0; k < 4; k += 1) for (let i = 0; i < w; i += 1) {
      const a = rim(k, i) * 3;
      const b = (w * w + k * w + i) * 3;
      pos[b] = pos[a];
      pos[b + 1] = pos[a + 1] - drop;
      pos[b + 2] = pos[a + 2];
      nor[b] = nor[a];
      nor[b + 1] = nor[a + 1];
      nor[b + 2] = nor[a + 2];
      work[b / 3] = work[a / 3];
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    geo.setAttribute('normal', new THREE.BufferAttribute(nor, 3));
    geo.setAttribute('work', new THREE.BufferAttribute(work, 1));
    geo.setIndex(this.index);
    geo.boundingSphere = new THREE.Sphere(new THREE.Vector3(0, (minY + maxY) / 2, 0), Math.hypot(t.size * 0.7072, (maxY - minY) / 2 + drop));
    t.minY = minY;
    t.maxY = maxY;
    if (t.mesh) {
      t.mesh.geometry.dispose();
      t.mesh.geometry = geo;
    } else {
      t.mesh = new THREE.Mesh(geo, this.material);
      t.mesh.position.set(t.x, 0, t.z);
      t.mesh.receiveShadow = true;
      t.mesh.matrixAutoUpdate = false;
      t.mesh.updateMatrix();
      t.mesh.visible = false;
      this.group.add(t.mesh);
    }
    t.dirty = false;
  }

  private want(t: Tile): boolean {
    if (t.mesh && !t.dirty) return true;
    this.queue.push(t);
    return t.mesh !== null;
  }

  private select(x: number, z: number, size: number, cam: THREE.Vector3, show: Set<Tile>): boolean {
    const t = this.tile(x, z, size);
    const ready = this.want(t);
    const dx = Math.max(0, Math.abs(cam.x - x) - size / 2);
    const dz = Math.max(0, Math.abs(cam.z - z) - size / 2);
    const dy = Math.max(0, cam.y - t.maxY);
    const d = Math.hypot(dx, dz, dy);
    if (size > LEAF && d < size * 0.92 * this.detail && Math.abs(x) < HALF + 1 && Math.abs(z) < HALF + 1) {
      const q = size / 4;
      const kids: Set<Tile> = new Set();
      let all = true;
      for (const [sx, sz] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) if (!this.select(x + sx * q, z + sz * q, size / 2, cam, kids)) all = false;
      if (all) {
        for (const k of kids) show.add(k);
        return true;
      }
    }
    if (ready) show.add(t);
    return ready;
  }

  /** Escolhe os níveis e constrói até `budget` ms de relevo novo. */
  update(cam: THREE.Vector3, budget = 5): void {
    this.frame += 1;
    this.queue.length = 0;
    const show = new Set<Tile>();
    const R = 3.5 * ROOT;
    for (let x = -R + ROOT / 2; x < R; x += ROOT) for (let z = -R + ROOT / 2; z < R; z += ROOT) this.select(x, z, ROOT, cam, show);
    for (const t of this.tiles.values()) if (t.mesh) t.mesh.visible = show.has(t);
    // Primeiro o que está sujo e visível, depois os grandes, depois os próximos.
    this.queue.sort((a, b) => (b.mesh ? 1 : 0) - (a.mesh ? 1 : 0) || (a.mesh ? Math.hypot(a.x - cam.x, a.z - cam.z) - Math.hypot(b.x - cam.x, b.z - cam.z) : b.size - a.size || Math.hypot(a.x - cam.x, a.z - cam.z) - Math.hypot(b.x - cam.x, b.z - cam.z)));
    this.building = this.queue.length;
    const t0 = performance.now();
    for (const t of this.queue) {
      this.build(t);
      if (performance.now() - t0 > budget) break;
    }
    if (this.tiles.size > 340 && this.frame % 60 === 0) {
      for (const t of [...this.tiles.values()].sort((a, b) => a.used - b.used)) {
        if (this.tiles.size <= 300 || this.frame - t.used < 300 || t.size === ROOT) break;
        if (t.mesh) {
          this.group.remove(t.mesh);
          t.mesh.geometry.dispose();
        }
        this.tiles.delete(t.key);
      }
    }
    const near = this.portals
      .map((p) => ({ p, d: Math.hypot(p.x - cam.x, p.z - cam.z) }))
      .sort((a, b) => a.d - b.d)
      .slice(0, MAX_PORTALS);
    this.uPortalN.value = near.length;
    near.forEach(({ p }, i) => this.uPortals.value[i].set(p.x, p.y, p.z, Math.atan2(p.dz, p.dx)));
  }

  /** Ponto do chão sob o raio, por marcha na altura. */
  pick(ray: THREE.Ray, max = 9000): THREE.Vector3 | null {
    const p = new THREE.Vector3();
    let t = 0;
    let prev = 0;
    for (let i = 0; i < 900 && t < max; i += 1) {
      ray.at(t, p);
      const h = Math.max(0, this.height(p.x, p.z));
      const gap = p.y - h;
      if (gap <= 0) {
        let a = prev;
        let b = t;
        for (let k = 0; k < 18; k += 1) {
          const m = (a + b) / 2;
          ray.at(m, p);
          if (p.y > Math.max(0, this.height(p.x, p.z))) a = m;
          else b = m;
        }
        return ray.at(b, p);
      }
      prev = t;
      t += clamp(gap * 0.6, 1.2, 160);
    }
    return null;
  }

  height(x: number, z: number): number {
    return this.rails.ground(x, z);
  }
}

/** Pinta o uso do solo num canvas, em fatias. A mesma imagem vira o mapa. */
export function* paintLand(world: World, size: number): Generator<number, HTMLCanvasElement> {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = size;
  const ctx = canvas.getContext('2d')!;
  const c = { r: 0, g: 0, b: 0 };
  const rows = 32;
  for (let j = 0; j < size; j += rows) {
    const h = Math.min(rows, size - j);
    const img = ctx.createImageData(size, h);
    for (let y = 0; y < h; y += 1) for (let i = 0; i < size; i += 1) {
      world.paint(((i + 0.5) / size - 0.5) * HALF * 2, ((j + y + 0.5) / size - 0.5) * HALF * 2, c);
      const k = (y * size + i) * 4;
      img.data[k] = c.r;
      img.data[k + 1] = c.g;
      img.data[k + 2] = c.b;
      img.data[k + 3] = 255;
    }
    ctx.putImageData(img, 0, j);
    yield j / size;
  }
  return canvas;
}

/** Mapa com sombra de relevo e água, para a tela de mapa e o cartão do jogo salvo. */
export function shadeMap(world: World, land: HTMLCanvasElement, size: number): HTMLCanvasElement {
  const out = document.createElement('canvas');
  out.width = out.height = size;
  const ctx = out.getContext('2d')!;
  ctx.drawImage(land, 0, 0, size, size);
  const img = ctx.getImageData(0, 0, size, size);
  const step = (HALF * 2) / size;
  for (let j = 0; j < size; j += 1) for (let i = 0; i < size; i += 1) {
    const x = (i + 0.5) * step - HALF;
    const z = (j + 0.5) * step - HALF;
    const h = world.heightFast(x, z);
    const k = (j * size + i) * 4;
    if (h < 0) {
      const d = smoothstep(-h / 9);
      img.data[k] = 76 - d * 34;
      img.data[k + 1] = 140 - d * 38;
      img.data[k + 2] = 146 - d * 26;
      continue;
    }
    const s = clamp(1 + (h - world.heightFast(x - 22, z - 22)) * 0.03, 0.55, 1.35);
    for (let q = 0; q < 3; q += 1) img.data[k + q] = clamp(img.data[k + q] * s, 0, 255);
  }
  ctx.putImageData(img, 0, 0);
  return out;
}

export { BED_DROP };
