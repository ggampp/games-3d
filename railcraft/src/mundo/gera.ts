// Geração do mundo aberto: relevo, serra, rio, litoral, cidades, mata e uso do solo.
// Tudo sai da semente; nada aqui depende do Three.js.

import { clamp, fbm, lerp, rng, smoothstep, valueNoise } from '../core/math';

export const HALF = 5120;
export const CELL = 16;
export const GRID = (HALF * 2) / CELL + 1;
export const WATER = 0;
/** Faixa interna em que se pode construir. */
export const BUILD_HALF = 4900;

export interface City {
  id: number;
  name: string;
  x: number;
  z: number;
  /** Altitude do platô urbano. */
  y: number;
  radius: number;
  /** 0 vila, 1 cidade, 2 cidade grande, 3 metrópole. */
  tier: 0 | 1 | 2 | 3;
  basePop: number;
  rot: number;
  motto: string;
}

export interface P2 {
  x: number;
  z: number;
}

interface CitySeed {
  x: number;
  z: number;
  r: number;
  tier: City['tier'];
  pop: number;
}

/** Posições-base em metros; a semente espelha, desloca e troca os nomes. */
const TEMPLATE: CitySeed[] = [
  { x: -1250, z: 1000, r: 240, tier: 0, pop: 9_000 },
  { x: 950, z: 1650, r: 270, tier: 0, pop: 14_000 },
  { x: 2950, z: 2750, r: 640, tier: 3, pop: 240_000 },
  { x: -3500, z: 2300, r: 390, tier: 1, pop: 46_000 },
  { x: 900, z: -3450, r: 540, tier: 2, pop: 128_000 },
  { x: -2700, z: -1950, r: 220, tier: 0, pop: 7_500 },
  { x: 3850, z: -700, r: 380, tier: 1, pop: 52_000 },
  { x: -1500, z: 3750, r: 230, tier: 0, pop: 11_000 },
];

const CAMPAIGN_NAMES = [
  ['Vila Esperança', 'Onde tudo começa'],
  ['Santa Rita do Rio', 'Do outro lado da ponte'],
  ['Porto Aurora', 'A capital à beira-mar'],
  ['Ribeirão das Flores', 'Terra de jardins e feira'],
  ['São Bento do Vale', 'A cidade atrás da serra'],
  ['Pedra Alta', 'A vila mais perto do céu'],
  ['Campos Dourados', 'Café, milho e gente trabalhadora'],
  ['Barra do Sal', 'Pescadores, areia e vento'],
];
const MORE_NAMES = [
  'Monte Claro da Serra', 'Porto das Garças', 'Vale do Ipê', 'Nova Alvorada', 'Rio Manso', 'Santo Antônio do Vale', 'Boa Vista do Norte',
  'Ponte Velha', 'Cachoeira Bonita', 'Bela Aurora', 'Lagoa Serena', 'Três Pinheiros', 'Capão Verde', 'Santa Clara do Mar', 'Córrego Fundo',
  'Serra Azul', 'Porto Feliz do Sul', 'Vila dos Ventos',
];

export const CAMPAIGN_SEED = 1927;

export type Progress = (fraction: number, text: string) => void;

function polyDist(pts: P2[], x: number, z: number): number {
  let best = Infinity;
  for (let i = 0; i < pts.length - 1; i += 1) {
    const a = pts[i];
    const b = pts[i + 1];
    const dx = b.x - a.x;
    const dz = b.z - a.z;
    const t = clamp(((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz || 1), 0, 1);
    const px = a.x + dx * t - x;
    const pz = a.z + dz * t - z;
    const d = px * px + pz * pz;
    if (d < best) best = d;
  }
  return Math.sqrt(best);
}

/** Suaviza uma poligonal em Catmull-Rom, com meandros de ruído. */
function meander(ctrl: P2[], noise: (x: number, z: number) => number, amp: number): P2[] {
  const out: P2[] = [];
  const at = (i: number): P2 => ctrl[clamp(i, 0, ctrl.length - 1)];
  for (let i = 0; i < ctrl.length - 1; i += 1) {
    const [p0, p1, p2, p3] = [at(i - 1), at(i), at(i + 1), at(i + 2)];
    const steps = Math.max(4, Math.ceil(Math.hypot(p2.x - p1.x, p2.z - p1.z) / 60));
    for (let k = 0; k < steps; k += 1) {
      const t = k / steps;
      const f = (a: number, b: number, c: number, d: number): number =>
        0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t);
      const x = f(p0.x, p1.x, p2.x, p3.x);
      const z = f(p0.z, p1.z, p2.z, p3.z);
      out.push({ x: x + (noise(x / 420, z / 420) - 0.5) * amp, z: z + (noise(x / 420 + 91, z / 420 + 17) - 0.5) * amp });
    }
  }
  out.push(ctrl[ctrl.length - 1]);
  return out;
}

/** Distância aproximada à poligonal, tabelada numa grade de 80 m. */
function distField(pts: P2[]): (x: number, z: number) => number {
  const S = 80;
  const span = HALF + 480;
  const n = Math.ceil((span * 2) / S) + 1;
  const t = new Float32Array(n * n);
  for (let j = 0; j < n; j += 1) for (let i = 0; i < n; i += 1) t[j * n + i] = polyDist(pts, i * S - span, j * S - span);
  return (x, z) => {
    const fx = clamp((x + span) / S, 0, n - 1.001);
    const fz = clamp((z + span) / S, 0, n - 1.001);
    const ix = Math.floor(fx);
    const iz = Math.floor(fz);
    const i = iz * n + ix;
    const u = fx - ix;
    const a = t[i] + (t[i + 1] - t[i]) * u;
    const b = t[i + n] + (t[i + n + 1] - t[i + n]) * u;
    return a + (b - a) * (fz - iz);
  };
}

export class World {
  readonly cities: City[] = [];
  readonly grid = new Float32Array(GRID * GRID);
  readonly river: P2[];
  readonly roads: P2[][] = [];
  readonly seed: number;
  private ridgeDist: (x: number, z: number) => number;
  private coast: (x: number) => number;
  private n1: (x: number, z: number) => number;
  private n2: (x: number, z: number) => number;
  private n3: (x: number, z: number) => number;

  constructor(seed: number) {
    this.seed = seed;
    const rand = rng(seed);
    this.n1 = valueNoise(seed % 9973);
    this.n2 = valueNoise((seed * 7 + 13) % 9973);
    this.n3 = valueNoise((seed * 31 + 5) % 9973);
    const campaign = seed === CAMPAIGN_SEED;
    const mirror = !campaign && rand() < 0.5 ? -1 : 1;
    const jit = (a: number): number => (campaign ? 0 : (rand() - 0.5) * 2 * a);
    const pt = (x: number, z: number, j = 0): P2 => ({ x: mirror * x + jit(j), z: z + jit(j) });

    const ridge = meander([pt(-5600, -700, 150), pt(-3300, -900, 200), pt(-1200, -1000, 200), pt(800, -1500, 200), pt(2700, -2300, 200), pt(5600, -3300, 150)], this.n2, 500);
    this.ridgeDist = distField(ridge);
    this.river = meander([pt(-3150, 150, 120), pt(-2300, 250, 120), pt(-1300, 60, 100), pt(-350, 420, 80), pt(-150, 1400, 60), pt(60, 2500, 80), pt(480, 3500, 100), pt(620, 5400)], this.n3, 260);
    this.coast = (x) => 4330 + (this.n2(x / 900, 3.3) - 0.5) * 520;

    const pool = [...MORE_NAMES];
    TEMPLATE.forEach((t, id) => {
      const p = pt(t.x, t.z, 170);
      const flat = t.r * 1.12 + 70;
      // Afasta a cidade do rio, na direção oposta ao ponto mais próximo.
      for (let k = 0; k < 40; k += 1) {
        const d = polyDist(this.river, p.x, p.z);
        if (d > flat + 110) break;
        let near = this.river[0];
        for (const q of this.river) if (Math.hypot(q.x - p.x, q.z - p.z) < Math.hypot(near.x - p.x, near.z - p.z)) near = q;
        const l = Math.hypot(p.x - near.x, p.z - near.z) || 1;
        p.x += ((p.x - near.x) / l) * 25;
        p.z += ((p.z - near.z) / l) * 25;
      }
      p.z = Math.min(p.z, 4330 - 260 - flat);
      const name = campaign ? CAMPAIGN_NAMES[id] : [pool.splice(Math.floor(rand() * pool.length), 1)[0], CAMPAIGN_NAMES[id][1]];
      this.cities.push({
        id, name: name[0], motto: name[1], x: Math.round(p.x), z: Math.round(p.z), y: 0, radius: t.r, tier: t.tier,
        basePop: Math.round(t.pop * (campaign ? 1 : 0.85 + rand() * 0.3)), rot: rand() * 0.9 - 0.45,
      });
    });
  }

  /** Relevo bruto, antes dos platôs das cidades. */
  private raw(x: number, z: number): number {
    const hills = fbm(this.n1, x / 1300, z / 1300, 4);
    let h = 9 + 70 * Math.pow(hills, 1.7) + (fbm(this.n2, x / 340, z / 340, 3) - 0.5) * 13;
    const dr = this.ridgeDist(x, z);
    if (dr < 2200) {
      const r = Math.exp(-((dr / 660) ** 2));
      const crest = 1 - Math.abs(fbm(this.n3, x / 620, z / 620, 4) * 2 - 1);
      h += r * (95 + 175 * crest) + Math.exp(-((dr / 1200) ** 2)) * 26;
    }
    const toSea = this.coast(x) - z;
    h = lerp(h, 5 + h * 0.12, 1 - smoothstep((toSea - 60) / 1500));
    h = lerp(-16, h, smoothstep((toSea + 260) / 330));
    return h;
  }

  /** Calcula a grade de alturas. Dividido em fatias para a barra de progresso andar. */
  *build(): Generator<number> {
    const { grid } = this;
    for (let iz = 0; iz < GRID; iz += 1) {
      const z = iz * CELL - HALF;
      for (let ix = 0; ix < GRID; ix += 1) grid[iz * GRID + ix] = this.raw(ix * CELL - HALF, z);
      if (iz % 40 === 0) yield (iz / GRID) * 0.8;
    }
    for (const c of this.cities) {
      let sum = 0;
      let n = 0;
      for (let a = 0; a < 6.28; a += 0.4) for (const k of [0, 0.5, 1]) {
        sum += this.raw(c.x + Math.cos(a) * c.radius * k, c.z + Math.sin(a) * c.radius * k);
        n += 1;
      }
      c.y = Math.round(clamp(sum / n, 6.5, 150) * 10) / 10;
    }
    const wide = 46;
    const riverDist = distField(this.river);
    for (let iz = 0; iz < GRID; iz += 1) {
      const z = iz * CELL - HALF;
      for (let ix = 0; ix < GRID; ix += 1) {
        const x = ix * CELL - HALF;
        const i = iz * GRID + ix;
        let h = grid[i];
        for (const c of this.cities) {
          const d = Math.hypot(x - c.x, z - c.z);
          const flat = c.radius * 1.12 + 70;
          if (d < flat * 1.6 + 240) h = lerp(c.y, h, smoothstep((d - flat) / (flat * 0.6 + 240)));
        }
        const dr = riverDist(x, z) > 520 ? 1e9 : polyDist(this.river, x, z);
        if (dr < 420) {
          const w = wide + (this.n1(x / 260, z / 260) - 0.5) * 26;
          const bank = smoothstep((dr - w) / (90 + clamp(h * 2.4, 0, 260)));
          h = Math.min(h, dr < w ? -4.5 + 2.5 * smoothstep(dr / w - 0.3) : lerp(-1.6, h, bank));
        }
        grid[i] = h;
      }
      if (iz % 40 === 0) yield 0.8 + (iz / GRID) * 0.2;
    }
    this.buildRoads();
  }

  buildSync(): this {
    for (const _ of this.build()) void _;
    return this;
  }

  /** Aplaina um retângulo (centro, meias medidas e giro) na altura `y`, com barranco suave em volta. Não aterra rio nem mar. */
  level(x: number, z: number, hw: number, hd: number, rot: number, y: number): void {
    const c = Math.cos(rot);
    const s = Math.sin(rot);
    // Folga para a interpolação da grade de 16 m não ondular dentro da quadra.
    const flat = 24;
    const edge = 64;
    const R = Math.hypot(hw, hd) + flat + edge;
    const g = this.grid;
    for (let iz = Math.max(0, Math.floor((z - R + HALF) / CELL)); iz <= Math.min(GRID - 1, Math.ceil((z + R + HALF) / CELL)); iz += 1)
      for (let ix = Math.max(0, Math.floor((x - R + HALF) / CELL)); ix <= Math.min(GRID - 1, Math.ceil((x + R + HALF) / CELL)); ix += 1) {
        const dx = ix * CELL - HALF - x;
        const dz = iz * CELL - HALF - z;
        const d = Math.hypot(Math.max(0, Math.abs(dx * c - dz * s) - hw - flat), Math.max(0, Math.abs(dx * s + dz * c) - hd - flat));
        if (d >= edge) continue;
        const i = iz * GRID + ix;
        if (g[i] < 1.2) continue;
        g[i] = lerp(y, g[i], smoothstep(d / edge));
      }
  }

  private buildRoads(): void {
    const pairs = [[0, 1], [0, 3], [1, 2], [0, 7], [2, 6], [3, 7], [4, 6], [4, 5], [3, 5]];
    for (const [a, b] of pairs) {
      const A = this.cities[a];
      const B = this.cities[b];
      const pts: P2[] = [];
      const n = 40;
      const len = Math.hypot(B.x - A.x, B.z - A.z);
      const nx = -(B.z - A.z) / len;
      const nz = (B.x - A.x) / len;
      for (let i = 0; i <= n; i += 1) {
        const t = i / n;
        const x = lerp(A.x, B.x, t);
        const z = lerp(A.z, B.z, t);
        const off = Math.sin(t * Math.PI) * ((this.n3(x / 700 + a, z / 700) - 0.5) * 900 + (this.n1(x / 230, z / 230 + b) - 0.5) * 220);
        pts.push({ x: x + nx * off, z: z + nz * off });
      }
      this.roads.push(pts);
    }
  }

  /** Altura natural, com interpolação cúbica da grade. */
  height(x: number, z: number): number {
    const fx = clamp((x + HALF) / CELL, 0, GRID - 1.001);
    const fz = clamp((z + HALF) / CELL, 0, GRID - 1.001);
    const ix = Math.floor(fx);
    const iz = Math.floor(fz);
    const tx = fx - ix;
    const tz = fz - iz;
    const g = this.grid;
    let sum = 0;
    const wx0 = ((-0.5 * tx + 1) * tx - 0.5) * tx;
    const wx1 = (1.5 * tx - 2.5) * tx * tx + 1;
    const wx2 = ((-1.5 * tx + 2) * tx + 0.5) * tx;
    const wx3 = (0.5 * tx - 0.5) * tx * tx;
    const x0 = ix > 0 ? ix - 1 : 0;
    const x2 = ix + 1 < GRID ? ix + 1 : ix;
    const x3 = ix + 2 < GRID ? ix + 2 : GRID - 1;
    for (let k = 0; k < 4; k += 1) {
      const w =
        k === 0 ? ((-0.5 * tz + 1) * tz - 0.5) * tz : k === 1 ? (1.5 * tz - 2.5) * tz * tz + 1 : k === 2 ? ((-1.5 * tz + 2) * tz + 0.5) * tz : (0.5 * tz - 0.5) * tz * tz;
      const row = clamp(iz + k - 1, 0, GRID - 1) * GRID;
      sum += w * (g[row + x0] * wx0 + g[row + ix] * wx1 + g[row + x2] * wx2 + g[row + x3] * wx3);
    }
    return sum;
  }

  /** Altura rápida (bilinear), para pintura e mapa. */
  heightFast(x: number, z: number): number {
    const fx = clamp((x + HALF) / CELL, 0, GRID - 1.001);
    const fz = clamp((z + HALF) / CELL, 0, GRID - 1.001);
    const ix = Math.floor(fx);
    const iz = Math.floor(fz);
    const tx = fx - ix;
    const i = iz * GRID + ix;
    const g = this.grid;
    const a = g[i] + (g[i + 1] - g[i]) * tx;
    const b = g[i + GRID] + (g[i + GRID + 1] - g[i + GRID]) * tx;
    return a + (b - a) * (fz - iz);
  }

  cityAt(x: number, z: number, extra = 0): City | null {
    for (const c of this.cities) if (Math.hypot(x - c.x, z - c.z) < c.radius * 1.12 + 40 + extra) return c;
    return null;
  }

  /** Densidade da mata em [0, 1]. */
  forest(x: number, z: number): number {
    const h = this.heightFast(x, z);
    if (h < 1.6) return 0;
    let f = smoothstep((fbm(this.n2, x / 520 + 40, z / 520 + 11, 3) - 0.5) / 0.12);
    f = Math.max(f, smoothstep((h - 62) / 45) * 0.95);
    f *= 1 - smoothstep((h - 235) / 50) * 0.75;
    for (const c of this.cities) {
      const d = Math.hypot(x - c.x, z - c.z);
      f *= smoothstep((d - c.radius * 1.12 - 60) / 160);
    }
    f *= smoothstep((this.coast(x) - z - 90) / 120);
    return f;
  }

  /**
   * Cor do chão (0..255) no ponto, gravada em `out`: a mesma imagem serve ao relevo e ao mapa.
   */
  paint(x: number, z: number, out: { r: number; g: number; b: number }): void {
    const h = this.heightFast(x, z);
    const e = 14;
    const slope = Math.hypot(this.heightFast(x + e, z) - this.heightFast(x - e, z), this.heightFast(x, z + e) - this.heightFast(x, z - e)) / (2 * e);
    const n = fbm(this.n1, x / 170, z / 170, 3);
    const fine = this.n3(x / 23, z / 23);
    let r = lerp(118, 150, n);
    let g = lerp(150, 172, n);
    let b = lerp(72, 88, n);
    const f = this.forest(x, z);
    // Lavouras: retalhos de Voronoi com sulcos, só em terreno manso e aberto.
    if (f < 0.35 && slope < 0.13 && h > 3.5 && h < 80) {
      const S = 210;
      const cx = Math.floor(x / S);
      const cz = Math.floor(z / S);
      let best = 1e9;
      let second = 1e9;
      let kind = 0;
      let ang = 0;
      for (let i = -1; i <= 1; i += 1) for (let j = -1; j <= 1; j += 1) {
        const a = this.n1((cx + i) * 7.13 + 0.5, (cz + j) * 5.71);
        const c = this.n2((cx + i) * 3.37, (cz + j) * 9.13 + 0.5);
        const px = (cx + i + 0.15 + a * 0.7) * S - x;
        const pz = (cz + j + 0.15 + c * 0.7) * S - z;
        const d = px * px + pz * pz;
        if (d < best) {
          second = best;
          best = d;
          kind = (a * 977 + c * 577) % 1;
          ang = a * 3.1;
        } else if (d < second) second = d;
      }
      if (kind < 0.52 && fbm(this.n3, x / 1500, z / 1500, 2) > 0.4) {
        const edge = Math.sqrt(second) - Math.sqrt(best);
        const row = Math.sin((x * Math.cos(ang) + z * Math.sin(ang)) * 0.42) * 0.5 + 0.5;
        const pal = kind < 0.13 ? [196, 172, 92] : kind < 0.26 ? [92, 128, 56] : kind < 0.38 ? [164, 126, 84] : [146, 168, 74];
        const w = smoothstep((edge - 5) / 9) * (1 - f / 0.35) * 0.85;
        const sh = 0.86 + row * 0.18;
        r = lerp(r, pal[0] * sh, w);
        g = lerp(g, pal[1] * sh, w);
        b = lerp(b, pal[2] * sh, w);
      }
    }
    r = lerp(r, 70, f * 0.86);
    g = lerp(g, 100, f * 0.86);
    b = lerp(b, 50, f * 0.86);
    const dirt = smoothstep((slope - 0.42) / 0.3) * 0.75;
    r = lerp(r, 152, dirt);
    g = lerp(g, 122, dirt);
    b = lerp(b, 86, dirt);
    const rock = Math.max(smoothstep((slope - 0.68) / 0.3), smoothstep((h - 225) / 60) * 0.7);
    r = lerp(r, 142, rock);
    g = lerp(g, 134, rock);
    b = lerp(b, 122, rock);
    // Praia e margem.
    const sea = this.coast(x) - z;
    if (h < 5) {
      const sand = (1 - smoothstep((h - 2.2) / 2.2)) * (sea < 420 ? 1 : 0.55);
      r = lerp(r, sea < 420 ? 222 : 150, sand);
      g = lerp(g, sea < 420 ? 200 : 132, sand);
      b = lerp(b, sea < 420 ? 152 : 96, sand);
      const deep = smoothstep((0.2 - h) / 4);
      r = lerp(r, 62, deep);
      g = lerp(g, 96, deep);
      b = lerp(b, 88, deep);
    }
    // Estradas de terra entre as cidades.
    if (h > 0.6) for (const road of this.roads) {
      const d = polyDist2(road, x, z, 9);
      if (d < 9) {
        const w = 1 - smoothstep((d - 3) / 4.5);
        r = lerp(r, 190, w * 0.85);
        g = lerp(g, 160, w * 0.85);
        b = lerp(b, 116, w * 0.85);
      }
    }
    for (const c of this.cities) {
      const d = Math.hypot(x - c.x, z - c.z);
      if (d < c.radius * 1.3) {
        const w = (1 - smoothstep((d - c.radius * 0.95) / (c.radius * 0.3))) * 0.55;
        r = lerp(r, 158, w);
        g = lerp(g, 160, w);
        b = lerp(b, 112, w);
      }
    }
    const k = 0.93 + fine * 0.14;
    out.r = clamp(r * k, 0, 255);
    out.g = clamp(g * k, 0, 255);
    out.b = clamp(b * k, 0, 255);
  }
}

/** Distância à poligonal, com descarte rápido por caixa. */
function polyDist2(pts: P2[], x: number, z: number, reach: number): number {
  let best = 1e18;
  for (let i = 0; i < pts.length - 1; i += 1) {
    const a = pts[i];
    const b = pts[i + 1];
    if (x < Math.min(a.x, b.x) - reach || x > Math.max(a.x, b.x) + reach || z < Math.min(a.z, b.z) - reach || z > Math.max(a.z, b.z) + reach) continue;
    const dx = b.x - a.x;
    const dz = b.z - a.z;
    const t = clamp(((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz || 1), 0, 1);
    const px = a.x + dx * t - x;
    const pz = a.z + dz * t - z;
    best = Math.min(best, px * px + pz * pz);
  }
  return Math.sqrt(best);
}
