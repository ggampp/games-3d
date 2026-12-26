// Malha do relevo com cores por vértice, lâmina d'água e a bancada de marcenaria
// (moldura, tampo, cavaletes) que sustenta a maquete.

import * as THREE from 'three';
import { clamp, fbm, lerp, smoothstep, valueNoise } from '../core/math';
import { Rect, Terrain, WATER_LEVEL } from '../world/terrain';

const C = {
  grassA: new THREE.Color(0x6f9a47),
  grassB: new THREE.Color(0x86ab55),
  grassDry: new THREE.Color(0xa7ac62),
  dirt: new THREE.Color(0x9a7a55),
  rock: new THREE.Color(0x8a8378),
  mud: new THREE.Color(0x6e5f48),
  bed: new THREE.Color(0x8d8273),
  deep: new THREE.Color(0x4f5a46),
};

export const BENCH_BASE = -5.5;

export class TerrainView {
  readonly group = new THREE.Group();
  private mesh: THREE.Mesh;
  private geo: THREE.BufferGeometry;
  private skirt: THREE.Mesh;
  private noise = valueNoise(91);
  private water: THREE.Mesh;
  private tmp = new THREE.Color();

  constructor(private terrain: Terrain, private region = 'serra-do-cafe') {
    const { cols, rows } = terrain;
    const geo = new THREE.BufferGeometry();
    const n = cols * rows;
    const pos = new Float32Array(n * 3);
    const col = new Float32Array(n * 3);
    for (let iz = 0; iz < rows; iz += 1) {
      for (let ix = 0; ix < cols; ix += 1) {
        const i = terrain.idx(ix, iz) * 3;
        pos[i] = terrain.gx(ix);
        pos[i + 2] = terrain.gz(iz);
      }
    }
    const idx: number[] = [];
    for (let iz = 0; iz < rows - 1; iz += 1) {
      for (let ix = 0; ix < cols - 1; ix += 1) {
        const a = terrain.idx(ix, iz);
        const b = a + 1;
        const c = a + cols;
        const d = c + 1;
        idx.push(a, c, b, b, c, d);
      }
    }
    geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
    geo.setIndex(idx);
    this.geo = geo;
    this.mesh = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.96, metalness: 0 }));
    this.mesh.receiveShadow = true;
    this.mesh.name = 'terreno';
    this.group.add(this.mesh);

    // Saia: fecha a lateral do relevo até a moldura da bancada.
    this.skirt = new THREE.Mesh(
      new THREE.BufferGeometry(),
      new THREE.MeshStandardMaterial({ color: 0x7b6046, roughness: 0.95, side: THREE.DoubleSide }),
    );
    this.skirt.receiveShadow = true;
    this.group.add(this.skirt);

    const waterGeo = new THREE.PlaneGeometry(terrain.halfW * 2 - 1, terrain.halfD * 2 - 1);
    waterGeo.rotateX(-Math.PI / 2);
    this.water = new THREE.Mesh(
      waterGeo,
      new THREE.MeshStandardMaterial({
        color: 0x2f7f86,
        roughness: 0.22,
        metalness: 0,
        transparent: true,
        opacity: 0.86,
        envMapIntensity: 0.35,
      }),
    );
    this.water.position.y = WATER_LEVEL;
    this.water.receiveShadow = true;
    this.group.add(this.water);

    this.group.add(buildBench(terrain));
    this.update();
  }

  get ground(): THREE.Mesh {
    return this.mesh;
  }

  /** Reaplica alturas e cores (em todo o relevo ou só num retângulo de células). */
  update(rect?: Rect): void {
    const t = this.terrain;
    const pos = this.geo.getAttribute('position') as THREE.BufferAttribute;
    const col = this.geo.getAttribute('color') as THREE.BufferAttribute;
    const x0 = rect ? Math.max(0, rect.x0 - 8) : 0;
    const x1 = rect ? Math.min(t.cols - 1, rect.x1 + 8) : t.cols - 1;
    const z0 = rect ? Math.max(0, rect.z0 - 8) : 0;
    const z1 = rect ? Math.min(t.rows - 1, rect.z1 + 8) : t.rows - 1;
    const h = (ix: number, iz: number): number => t.final[t.idx(clamp(ix, 0, t.cols - 1), clamp(iz, 0, t.rows - 1))];
    for (let iz = z0; iz <= z1; iz += 1) {
      for (let ix = x0; ix <= x1; ix += 1) {
        const i = t.idx(ix, iz);
        const y = t.final[i];
        pos.setY(i, y);
        const x = t.gx(ix);
        const z = t.gz(iz);
        const slope = Math.hypot(h(ix + 1, iz) - h(ix - 1, iz), h(ix, iz + 1) - h(ix, iz - 1)) / (2 * t.cell);
        const n1 = fbm(this.noise, x * 0.05, z * 0.05, 3);
        const n2 = this.noise(x * 0.31, z * 0.31);
        const c = this.tmp.copy(C.grassA).lerp(C.grassB, smoothstep((n1 - 0.35) / 0.3));
        c.lerp(C.grassDry, smoothstep((y - 9) / 14) * 0.6 + (n2 > 0.72 ? 0.18 : 0));
        if (this.region === 'chapada') c.copy(C.dirt).lerp(C.grassDry, n1 * 0.6).multiplyScalar(1.18);
        if (this.region === 'porto' && z > 83) c.lerp(C.grassDry, smoothstep((z - 83) / 15));
        c.lerp(C.dirt, smoothstep((slope - 0.42) / 0.3) * 0.8);
        c.lerp(C.rock, smoothstep((slope - 0.8) / 0.35));
        // Margem e leito do rio.
        const wet = 1 - smoothstep((y - WATER_LEVEL) / 0.9);
        c.lerp(C.mud, wet * 0.85);
        c.lerp(C.deep, smoothstep((WATER_LEVEL - y) / 1.2));
        // Faixa de terra batida ao lado do lastro.
        c.lerp(C.bed, smoothstep((t.bed[i] - 0.55) / 0.4) * 0.75);
        const shade = lerp(0.92, 1.06, n2);
        col.setXYZ(i, c.r * shade, c.g * shade, c.b * shade);
      }
    }
    pos.needsUpdate = true;
    col.needsUpdate = true;
    this.geo.computeVertexNormals();
    this.geo.computeBoundingSphere();
    this.geo.computeBoundingBox();
    this.updateSkirt();
  }

  private updateSkirt(): void {
    const t = this.terrain;
    const pts: number[] = [];
    const idx: number[] = [];
    const push = (x: number, z: number, y: number): void => {
      pts.push(x, y, z, x, BENCH_BASE, z);
    };
    const ring: [number, number][] = [];
    for (let ix = 0; ix < t.cols; ix += 1) ring.push([ix, 0]);
    for (let iz = 1; iz < t.rows; iz += 1) ring.push([t.cols - 1, iz]);
    for (let ix = t.cols - 2; ix >= 0; ix -= 1) ring.push([ix, t.rows - 1]);
    for (let iz = t.rows - 2; iz >= 0; iz -= 1) ring.push([0, iz]);
    for (const [ix, iz] of ring) push(t.gx(ix), t.gz(iz), t.final[t.idx(ix, iz)]);
    const n = ring.length;
    for (let i = 0; i < n; i += 1) {
      const a = i * 2;
      const b = ((i + 1) % n) * 2;
      idx.push(a, a + 1, b, b, a + 1, b + 1);
    }
    const geo = this.skirt.geometry;
    geo.setAttribute('position', new THREE.Float32BufferAttribute(pts, 3));
    geo.setIndex(idx);
    geo.computeVertexNormals();
  }

  dispose(): void {
    this.geo.dispose();
    (this.mesh.material as THREE.Material).dispose();
    this.skirt.geometry.dispose();
    (this.skirt.material as THREE.Material).dispose();
    this.water.geometry.dispose();
    (this.water.material as THREE.Material).dispose();
  }
}

function woodTexture(base: string, grain: string, repeatX: number, repeatY: number): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = 512;
  canvas.height = 512;
  const ctx = canvas.getContext('2d')!;
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, 512, 512);
  let seed = 7;
  const rand = (): number => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };
  for (let i = 0; i < 260; i += 1) {
    ctx.strokeStyle = grain;
    ctx.globalAlpha = 0.05 + rand() * 0.12;
    ctx.lineWidth = 0.6 + rand() * 2.2;
    const y = rand() * 512;
    ctx.beginPath();
    ctx.moveTo(0, y);
    ctx.bezierCurveTo(170, y + (rand() - 0.5) * 14, 340, y + (rand() - 0.5) * 14, 512, y + (rand() - 0.5) * 6);
    ctx.stroke();
  }
  ctx.globalAlpha = 0.5;
  ctx.fillStyle = grain;
  for (let k = 1; k < 4; k += 1) ctx.fillRect(0, k * 128 - 1, 512, 2);
  ctx.globalAlpha = 1;
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(repeatX, repeatY);
  tex.anisotropy = 8;
  return tex;
}

/** Bancada de madeira clara: moldura com parafusos, tampo, cavaletes e a sala ao fundo. */
function buildBench(terrain: Terrain): THREE.Group {
  const g = new THREE.Group();
  const W = terrain.halfW * 2;
  const D = terrain.halfD * 2;
  const light = new THREE.MeshStandardMaterial({ map: woodTexture('#d9bb8c', '#8a6238', 6, 1), roughness: 0.62 });
  const top = new THREE.MeshStandardMaterial({ map: woodTexture('#cfae7d', '#7d5a34', 5, 4), roughness: 0.7 });
  const dark = new THREE.MeshStandardMaterial({ color: 0x7a5a3a, roughness: 0.8 });
  const brass = new THREE.MeshStandardMaterial({ color: 0xc9a45a, roughness: 0.35, metalness: 0.8 });

  const frameH = 12;
  const frameT = 5;
  const y = BENCH_BASE + frameH / 2 - 3;
  const sides: [number, number, number, number][] = [
    [W + frameT * 2, frameT, 0, D / 2 + frameT / 2],
    [W + frameT * 2, frameT, 0, -D / 2 - frameT / 2],
    [frameT, D, W / 2 + frameT / 2, 0],
    [frameT, D, -W / 2 - frameT / 2, 0],
  ];
  for (const [w, d, x, z] of sides) {
    const m = new THREE.Mesh(new THREE.BoxGeometry(w, frameH, d), light);
    m.position.set(x, y, z);
    m.castShadow = true;
    m.receiveShadow = true;
    g.add(m);
  }
  // Parafusos de latão ao longo da moldura frontal e traseira.
  const screwGeo = new THREE.CylinderGeometry(1.1, 1.1, 0.5, 12);
  screwGeo.rotateX(Math.PI / 2);
  for (let i = 0; i <= 8; i += 1) {
    for (const s of [1, -1]) {
      const screw = new THREE.Mesh(screwGeo, brass);
      screw.position.set(-W / 2 + (W / 8) * i, y + 1, s * (D / 2 + frameT + 0.2));
      g.add(screw);
    }
  }
  const slab = new THREE.Mesh(new THREE.BoxGeometry(W + 60, 6, D + 60), top);
  slab.position.y = BENCH_BASE - 3 - 3;
  slab.receiveShadow = true;
  slab.castShadow = true;
  g.add(slab);
  for (const sx of [-1, 1]) {
    for (const sz of [-1, 1]) {
      const leg = new THREE.Mesh(new THREE.BoxGeometry(14, 86, 14), dark);
      leg.position.set(sx * (W / 2 + 12), BENCH_BASE - 9 - 43, sz * (D / 2 + 12));
      leg.castShadow = true;
      g.add(leg);
    }
  }
  return g;
}
