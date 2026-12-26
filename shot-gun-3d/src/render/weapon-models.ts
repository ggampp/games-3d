import * as THREE from 'three';
import type { WeaponId } from '../weapons/catalog.ts';

/**
 * Modelos das armas em voxel, gerados em código no mesmo estilo de blocos da
 * vila. Cada arma é desenhada numa grade de "voxels de arma" de `U` metros:
 * cano para −Z, cima +Y, direita +X. Só as faces expostas viram geometria.
 *
 * Peças que se mexem (telha, alavanca, canos, pistão) são modelos à parte com
 * origem no próprio pivô, para o viewmodel animar.
 */
export const U = 0.015;

type Kind = 'metal' | 'wood' | 'glow';
const PAINT = {
  steel: { c: 0x7a8592, k: 'metal' },
  dark: { c: 0x464c57, k: 'metal' },
  black: { c: 0x26282d, k: 'metal' },
  brass: { c: 0xc89a3c, k: 'metal' },
  copper: { c: 0xb0643a, k: 'metal' },
  wood: { c: 0x7a4626, k: 'wood' },
  woodL: { c: 0xa8683a, k: 'wood' },
  woodD: { c: 0x55301a, k: 'wood' },
  red: { c: 0xc0281e, k: 'wood' },
  tape: { c: 0x6a5236, k: 'wood' },
  fuse: { c: 0xd9b55a, k: 'wood' },
  rope: { c: 0xc9a86a, k: 'wood' },
  glow: { c: 0x5ad8ff, k: 'glow' },
  spark: { c: 0xffc04a, k: 'glow' },
} as const satisfies Record<string, { c: number; k: Kind }>;
type Paint = keyof typeof PAINT;

const MATS: Record<Kind, THREE.Material> = {
  // Sem mapa de ambiente, metalness alto fica preto: metal "fosco" como os voxels de aço da vila.
  metal: new THREE.MeshStandardMaterial({ vertexColors: true, metalness: 0.25, roughness: 0.5, flatShading: true }),
  wood: new THREE.MeshStandardMaterial({ vertexColors: true, metalness: 0.02, roughness: 0.85, flatShading: true }),
  // Cor > 1 passa do limiar do bloom: brilha sem precisar de luz.
  glow: new THREE.MeshBasicMaterial({ vertexColors: true, color: new THREE.Color(2.2, 2.2, 2.2) }),
};

/** Eixos (U, V) de cada face, com U × V = normal: a ordem dos cantos sai anti-horária. */
const FACES: { n: [number, number, number]; u: [number, number, number]; v: [number, number, number] }[] = [
  { n: [1, 0, 0], u: [0, 1, 0], v: [0, 0, 1] },
  { n: [-1, 0, 0], u: [0, 0, 1], v: [0, 1, 0] },
  { n: [0, 1, 0], u: [0, 0, 1], v: [1, 0, 0] },
  { n: [0, -1, 0], u: [1, 0, 0], v: [0, 0, 1] },
  { n: [0, 0, 1], u: [1, 0, 0], v: [0, 1, 0] },
  { n: [0, 0, -1], u: [0, 1, 0], v: [1, 0, 0] },
];
const CORNERS: [number, number][] = [[-1, -1], [1, -1], [1, 1], [-1, 1]];

function key(x: number, y: number, z: number): string {
  return `${x},${y},${z}`;
}

/** Variação leve de tom por voxel (determinística), como nos chunks da vila. */
function shade(x: number, y: number, z: number): number {
  const h = Math.sin(x * 12.9898 + y * 78.233 + z * 37.719) * 43758.5453;
  return 0.92 + (h - Math.floor(h)) * 0.14;
}

class Vox {
  private cells = new Map<string, { x: number; y: number; z: number; p: Paint }>();

  set(x: number, y: number, z: number, p: Paint): this {
    this.cells.set(key(x, y, z), { x, y, z, p });
    return this;
  }

  del(x: number, y: number, z: number): this {
    this.cells.delete(key(x, y, z));
    return this;
  }

  /** Caixa com cantos inclusivos. */
  box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, p: Paint): this {
    for (let x = Math.min(x0, x1); x <= Math.max(x0, x1); x++) {
      for (let y = Math.min(y0, y1); y <= Math.max(y0, y1); y++) {
        for (let z = Math.min(z0, z1); z <= Math.max(z0, z1); z++) this.set(x, y, z, p);
      }
    }
    return this;
  }

  /** Disco/cilindro ao longo de Z (canos, aros). */
  cylZ(cx: number, cy: number, r: number, z0: number, z1: number, p: Paint): this {
    const n = Math.ceil(r);
    for (let x = -n; x <= n; x++) {
      for (let y = -n; y <= n; y++) {
        if (x * x + y * y > r * r) continue;
        for (let z = z0; z <= z1; z++) this.set(cx + x, cy + y, z, p);
      }
    }
    return this;
  }

  /** Disco/cilindro ao longo de X (tambor, carretel). */
  cylX(x0: number, x1: number, cy: number, cz: number, r: number, p: Paint): this {
    const n = Math.ceil(r);
    for (let y = -n; y <= n; y++) {
      for (let z = -n; z <= n; z++) {
        if (y * y + z * z > r * r) continue;
        for (let x = x0; x <= x1; x++) this.set(x, cy + y, cz + z, p);
      }
    }
    return this;
  }

  /** Cabo inclinado para trás: uma fatia por camada, de `yTop` até `yBot`. */
  grip(yTop: number, yBot: number, z0: number, depth: number, slope: number, p: Paint, half = 1): this {
    for (let y = yTop; y >= yBot; y--) {
      const off = Math.floor((yTop - y) * slope);
      this.box(-half, y, z0 + off, half, y, z0 + off + depth, p);
    }
    return this;
  }

  /** Coronha: pulso fino que cai e alarga até a soleira (a linha de cima também desce). */
  stock(z0: number, z1: number, top: number, wristBot: number, drop: number, p: Paint, topDrop = 0.28): this {
    for (let z = z0; z <= z1; z++) {
      const bot = wristBot - Math.max(0, Math.round((z - z0 - 3) * drop));
      const t = top - Math.max(0, Math.round((z - z0 - 2) * topDrop));
      this.box(-1, bot, z, 1, t, z, p);
    }
    return this;
  }

  /** Base da coronha na última fatia (z1): uma fatia escura na mesma silhueta. */
  buttPlate(z0: number, z1: number, top: number, wristBot: number, drop: number, p: Paint, topDrop = 0.28): this {
    const bot = wristBot - Math.max(0, Math.round((z1 - z0 - 3) * drop));
    const t = top - Math.max(0, Math.round((z1 - z0 - 2) * topDrop));
    return this.box(-1, bot, z1 + 1, 1, t, z1 + 1, p);
  }

  build(name: string): THREE.Group {
    const g = new THREE.Group();
    g.name = name;
    const buf: Record<Kind, { pos: number[]; nor: number[]; col: number[]; idx: number[] }> = {
      metal: { pos: [], nor: [], col: [], idx: [] },
      wood: { pos: [], nor: [], col: [], idx: [] },
      glow: { pos: [], nor: [], col: [], idx: [] },
    };
    const color = new THREE.Color();
    const h = U / 2;
    for (const c of this.cells.values()) {
      const paint = PAINT[c.p];
      const b = buf[paint.k];
      color.setHex(paint.c).multiplyScalar(shade(c.x, c.y, c.z));
      for (const f of FACES) {
        if (this.cells.has(key(c.x + f.n[0], c.y + f.n[1], c.z + f.n[2]))) continue;
        const base = b.pos.length / 3;
        for (const [du, dv] of CORNERS) {
          b.pos.push(
            c.x * U + (f.n[0] + f.u[0] * du + f.v[0] * dv) * h,
            c.y * U + (f.n[1] + f.u[1] * du + f.v[1] * dv) * h,
            c.z * U + (f.n[2] + f.u[2] * du + f.v[2] * dv) * h,
          );
          b.nor.push(...f.n);
          b.col.push(color.r, color.g, color.b);
        }
        b.idx.push(base, base + 1, base + 2, base, base + 2, base + 3);
      }
    }
    for (const k of Object.keys(buf) as Kind[]) {
      const b = buf[k];
      if (b.idx.length === 0) continue;
      const geo = new THREE.BufferGeometry();
      geo.setAttribute('position', new THREE.Float32BufferAttribute(b.pos, 3));
      geo.setAttribute('normal', new THREE.Float32BufferAttribute(b.nor, 3));
      geo.setAttribute('color', new THREE.Float32BufferAttribute(b.col, 3));
      geo.setIndex(b.idx);
      geo.computeBoundingSphere();
      const mesh = new THREE.Mesh(geo, MATS[k]);
      mesh.name = `${name}:${k}`;
      g.add(mesh);
    }
    return g;
  }
}

export type PartName = 'pump' | 'lever' | 'spin' | 'plunger';

export interface WeaponModel {
  root: THREE.Group;
  parts: Partial<Record<PartName, THREE.Group>>;
}

/** Peça móvel: modelo próprio posicionado no pivô (em voxels). */
function attach(m: WeaponModel, name: PartName, v: Vox, px: number, py: number, pz: number): void {
  const g = v.build(name);
  g.position.set(px * U, py * U, pz * U);
  m.root.add(g);
  m.parts[name] = g;
}

function revolver(): WeaponModel {
  const v = new Vox();
  v.box(0, 6, -13, 0, 7, -3, 'steel');
  v.set(0, 8, -12, 'steel');
  v.box(0, 5, -11, 0, 5, -4, 'dark');
  // tambor com caneluras
  v.box(-1, 4, -2, 1, 7, 2, 'steel');
  v.box(-1, 5, -1, -1, 6, 1, 'dark');
  v.box(1, 5, -1, 1, 6, 1, 'dark');
  // armação, cão e guarda-mato
  v.box(0, 8, -3, 0, 8, 4, 'dark');
  v.box(-1, 3, 3, 1, 7, 4, 'dark');
  v.box(0, 3, -3, 0, 3, 2, 'dark');
  v.set(0, 8, 5, 'steel').set(0, 9, 5, 'steel').set(0, 9, 6, 'steel');
  v.box(0, 1, -1, 0, 1, 3, 'brass');
  v.set(0, 2, -1, 'brass');
  v.set(0, 2, 1, 'steel');
  // cabo de madeira com tampa de aço
  v.grip(2, -7, 3, 3, 0.5, 'woodL');
  v.box(-1, -8, 8, 1, -8, 11, 'steel');
  return { root: v.build('revolver'), parts: {} };
}

function shotgun(): WeaponModel {
  const v = new Vox();
  v.box(0, 4, -21, 0, 4, -2, 'steel');
  v.box(0, 2, -17, 0, 3, -2, 'dark');
  v.set(0, 3, -20, 'dark').set(0, 3, -19, 'dark');
  v.set(0, 5, -21, 'brass');
  // caixa da culatra
  v.box(-1, 1, -2, 1, 5, 5, 'dark');
  v.set(1, 4, 1, 'brass').set(1, 4, 2, 'brass');
  // guarda-mato e gatilho
  v.box(0, -1, 1, 0, 0, 1, 'dark');
  v.box(0, -1, 5, 0, 0, 5, 'dark');
  v.box(0, -2, 1, 0, -2, 5, 'dark');
  v.box(0, -1, 3, 0, 0, 3, 'steel');
  // coronha e soleira
  v.stock(6, 20, 3, 1, 0.5, 'wood');
  v.buttPlate(6, 20, 3, 1, 0.5, 'black');
  const m: WeaponModel = { root: v.build('shotgun'), parts: {} };
  // telha (anda para trás ao bombear)
  const pump = new Vox().box(-1, 1, -14, 1, 3, -8, 'woodL');
  for (const z of [-13, -11, -9]) pump.set(-1, 2, z, 'woodD').set(1, 2, z, 'woodD');
  attach(m, 'pump', pump, 0, 0, 0);
  return m;
}

function rifle(): WeaponModel {
  const v = new Vox();
  v.box(0, 4, -24, 0, 4, -2, 'steel');
  v.box(0, 3, -19, 0, 3, -2, 'dark');
  v.set(0, 5, -23, 'brass').set(0, 5, -9, 'steel');
  v.box(-1, 3, -20, 1, 4, -20, 'dark');
  // telha de madeira em volta do tubo
  v.box(-1, 1, -11, 1, 2, -3, 'woodL');
  v.box(-1, 3, -11, -1, 3, -3, 'woodL');
  v.box(1, 3, -11, 1, 3, -3, 'woodL');
  // culatra de latão ("Yellow Boy")
  v.box(-1, 1, -2, 1, 5, 5, 'brass');
  v.set(1, 3, 2, 'dark').set(-1, 3, 2, 'dark').set(1, 2, 0, 'dark');
  v.set(0, 0, 4, 'steel');
  v.stock(6, 22, 3, 1, 0.45, 'wood');
  v.buttPlate(6, 22, 3, 1, 0.45, 'brass');
  const m: WeaponModel = { root: v.build('rifle'), parts: {} };
  // alavanca: pivô na frente da culatra, a parte de trás desce
  const lever = new Vox();
  lever.box(0, -3, 0, 0, 0, 0, 'steel');
  lever.box(0, -3, 1, 0, -3, 7, 'steel');
  lever.box(0, -2, 7, 0, -1, 7, 'steel');
  attach(m, 'lever', lever, 0, 0, 1);
  return m;
}

function dynamite(): WeaponModel {
  const v = new Vox();
  v.box(-2, -6, 0, -1, 5, 1, 'red');
  v.box(0, -6, 0, 1, 5, 1, 'red');
  v.box(-1, -6, -2, 0, 5, -1, 'red');
  v.box(-2, -3, -2, 1, -3, 1, 'tape');
  v.box(-2, 2, -2, 1, 2, 1, 'tape');
  v.set(0, 6, 0, 'fuse').set(0, 7, 0, 'fuse').set(1, 8, 0, 'fuse').set(1, 9, -1, 'fuse');
  v.set(1, 10, -1, 'spark');
  return { root: v.build('dynamite'), parts: {} };
}

function rayGun(): WeaponModel {
  const v = new Vox();
  v.grip(1, -7, 3, 3, 0.45, 'woodD');
  // corpo de latão com cantos chanfrados
  v.box(-2, 2, -3, 2, 7, 7, 'brass');
  for (let z = -3; z <= 7; z++) for (const x of [-2, 2]) v.del(x, 2, z).del(x, 7, z);
  // tanque de vidro brilhante em cima
  v.box(-1, 8, 0, 1, 9, 4, 'glow');
  v.box(-1, 8, -1, 1, 9, -1, 'brass');
  v.box(-1, 8, 5, 1, 9, 5, 'brass');
  // bobinas e cano
  v.box(-1, 3, -14, 1, 5, -3, 'copper');
  for (const z of [-5, -7, -9]) v.box(-2, 2, z, 2, 6, z, 'copper');
  for (const z of [-6, -8]) v.box(-2, 3, z, 2, 5, z, 'glow');
  v.box(-1, 3, -15, 1, 5, -15, 'glow');
  v.box(0, 6, -15, 0, 6, -13, 'steel');
  v.box(0, 2, -15, 0, 2, -13, 'steel');
  for (const z of [1, 3, 5]) v.box(-3, 4, z, -3, 6, z, 'steel').box(3, 4, z, 3, 6, z, 'steel');
  v.box(0, 0, 1, 0, 0, 3, 'dark');
  v.set(0, 1, 1, 'dark').set(0, 1, 2, 'steel');
  return { root: v.build('raygun'), parts: {} };
}

/** Metralhadora de manivela portátil (Gatling de mão) com seis canos que giram. */
function gatling(): WeaponModel {
  const v = new Vox();
  v.box(-3, 1, -6, 3, 8, 4, 'dark');
  for (let z = -6; z <= 4; z++) for (const x of [-3, 3]) v.del(x, 1, z).del(x, 8, z);
  v.cylZ(0, 5, 3.6, -6, -5, 'brass');
  v.box(0, 1, -14, 0, 1, -7, 'dark');
  // tambor de munição embaixo
  v.cylX(-1, 1, -2, -1, 3, 'brass');
  v.cylX(-2, -2, -2, -1, 3, 'dark');
  v.cylX(2, 2, -2, -1, 3, 'dark');
  // alça de transporte
  v.box(0, 10, -4, 0, 10, 2, 'steel');
  v.set(0, 9, -4, 'steel').set(0, 9, 2, 'steel');
  // cabo, guarda-mato, coronha curta
  v.grip(0, -7, 5, 2, 0.45, 'woodD');
  v.set(0, 0, 4, 'steel');
  v.box(0, -2, 2, 0, -2, 4, 'dark');
  v.box(-1, 3, 5, 1, 6, 10, 'wood');
  v.box(-1, 2, 11, 1, 6, 11, 'black');
  // manivela do lado direito
  v.box(4, 5, -1, 5, 5, -1, 'brass');
  v.box(5, 6, -1, 5, 8, -1, 'woodD');
  // empunhadura vertical da frente
  v.box(-1, -6, -11, 1, 0, -9, 'woodD');
  const m: WeaponModel = { root: v.build('gatling'), parts: {} };
  const spin = new Vox();
  for (const [dx, dy] of [[0, 2], [0, -2], [2, 1], [2, -1], [-2, 1], [-2, -1]]) spin.box(dx, dy, -24, dx, dy, -6, 'steel');
  spin.box(0, 0, -24, 0, 0, -6, 'black');
  spin.cylZ(0, 0, 3.2, -22, -22, 'dark');
  spin.cylZ(0, 0, 3.2, -13, -13, 'dark');
  attach(m, 'spin', spin, 0, 5, 0);
  return m;
}

function grapple(): WeaponModel {
  const v = new Vox();
  v.box(-1, 2, -14, 1, 4, 1, 'dark');
  v.box(-1, 2, -14, 1, 4, -14, 'brass');
  v.box(0, 3, -17, 0, 3, -15, 'steel');
  v.box(0, 4, -18, 0, 6, -18, 'steel').set(0, 6, -17, 'steel');
  v.box(0, 0, -18, 0, 2, -18, 'steel').set(0, 0, -17, 'steel');
  v.box(-3, 3, -18, -1, 3, -18, 'steel').set(-3, 3, -17, 'steel');
  v.box(1, 3, -18, 3, 3, -18, 'steel').set(3, 3, -17, 'steel');
  // carretel de corda no lado direito
  v.cylX(2, 2, 3, -4, 2.6, 'brass');
  v.cylX(3, 3, 3, -4, 1.9, 'rope');
  v.cylX(4, 4, 3, -4, 2.6, 'brass');
  v.box(-1, 0, 1, 1, 5, 6, 'steel');
  v.grip(-1, -7, 3, 3, 0.45, 'wood');
  v.box(0, -2, 0, 0, -2, 2, 'dark');
  v.set(0, -1, 0, 'dark').set(0, -1, 1, 'steel');
  return { root: v.build('grapple'), parts: {} };
}

function detonator(): WeaponModel {
  const v = new Vox();
  v.box(-6, -5, -4, 6, 2, 4, 'woodL');
  v.box(-6, -5, -4, 6, -5, 4, 'woodD');
  v.box(-6, 2, -4, 6, 2, 4, 'woodD');
  for (const [x, z] of [[-6, -4], [6, -4], [-6, 4], [6, 4]]) v.box(x, -5, z, x, 2, z, 'woodD');
  v.box(-3, -3, 4, 3, 0, 4, 'red');
  v.set(-4, 3, -2, 'brass').set(4, 3, -2, 'brass');
  v.box(-4, 3, -3, -4, 3, -4, 'red').box(4, 3, -3, 4, 3, -4, 'red');
  const m: WeaponModel = { root: v.build('detonator'), parts: {} };
  const plunger = new Vox();
  plunger.box(0, 0, 0, 0, 6, 0, 'steel');
  plunger.box(-4, 7, 0, 4, 7, 0, 'woodD');
  plunger.set(-5, 7, 0, 'brass').set(5, 7, 0, 'brass');
  attach(m, 'plunger', plunger, 0, 3, 0);
  return m;
}

const BUILDERS: Record<WeaponId, () => WeaponModel> = {
  bullet: revolver,
  shotgun,
  rifle,
  bomb: dynamite,
  laser: rayGun,
  machinegun: gatling,
  hook: grapple,
  detonator,
};

export function buildWeaponModel(id: WeaponId): WeaponModel {
  const m = BUILDERS[id]();
  m.root.name = `vm:${id}`;
  return m;
}
