// Curvas da via: Catmull-Rom centrípeta com amostragem adaptativa e tabela de
// comprimento acumulado. A mesma linha central serve ao mapa, à malha e aos veículos.

import { Vec3, add, dist, distXZ, lerp3, norm, scale, sub } from '../core/math';

export class Polyline {
  readonly pts: Vec3[];
  readonly cum: number[];
  readonly length: number;

  constructor(pts: Vec3[]) {
    // Remove pontos coincidentes para manter a tabela estritamente crescente.
    const clean: Vec3[] = [];
    for (const p of pts) {
      const last = clean[clean.length - 1];
      if (!last || dist(last, p) > 1e-6) clean.push(p);
    }
    if (clean.length < 2) {
      const p = clean[0] ?? { x: 0, y: 0, z: 0 };
      clean.length = 0;
      clean.push(p, { x: p.x + 1e-3, y: p.y, z: p.z });
    }
    this.pts = clean;
    this.cum = new Array(clean.length);
    this.cum[0] = 0;
    for (let i = 1; i < clean.length; i += 1) this.cum[i] = this.cum[i - 1] + dist(clean[i - 1], clean[i]);
    this.length = this.cum[clean.length - 1];
  }

  /** Índice i tal que cum[i] <= s < cum[i+1] (busca binária). */
  private index(s: number): number {
    const cum = this.cum;
    let lo = 0;
    let hi = cum.length - 2;
    if (s <= 0) return 0;
    if (s >= this.length) return hi;
    while (lo < hi) {
      const mid = (lo + hi + 1) >> 1;
      if (cum[mid] <= s) lo = mid;
      else hi = mid - 1;
    }
    return lo;
  }

  /** Ponto na distância s. Fora de [0, length] extrapola em linha reta pela tangente da ponta. */
  pointAt(s: number): Vec3 {
    const i = this.index(s);
    const a = this.pts[i];
    const b = this.pts[i + 1];
    const span = this.cum[i + 1] - this.cum[i];
    return lerp3(a, b, (s - this.cum[i]) / span);
  }

  tangentAt(s: number): Vec3 {
    const i = this.index(s);
    return norm(sub(this.pts[i + 1], this.pts[i]));
  }

  /** Recorte entre s0 e s1 (s0 < s1), preservando a forma. */
  slice(s0: number, s1: number): Polyline {
    const a = Math.max(0, s0);
    const b = Math.min(this.length, s1);
    const out: Vec3[] = [this.pointAt(a)];
    for (let i = 0; i < this.pts.length; i += 1) {
      if (this.cum[i] > a + 1e-6 && this.cum[i] < b - 1e-6) out.push(this.pts[i]);
    }
    out.push(this.pointAt(b));
    return new Polyline(out);
  }

  /** Recorte de um circuito fechado; s1 pode ultrapassar o comprimento e dar a volta. */
  sliceWrapped(s0: number, s1: number): Polyline {
    const L = this.length;
    if (s1 <= L + 1e-9) return this.slice(s0, Math.min(s1, L));
    const first = this.slice(s0, L);
    const second = this.slice(0, s1 - L);
    return new Polyline([...first.pts, ...second.pts.slice(1)]);
  }

  /** Ponto mais próximo em planta (XZ). */
  nearest(p: Vec3): { s: number; d: number; point: Vec3 } {
    let best = { s: 0, d: Infinity, point: this.pts[0] };
    for (let i = 0; i < this.pts.length - 1; i += 1) {
      const a = this.pts[i];
      const b = this.pts[i + 1];
      const dx = b.x - a.x;
      const dz = b.z - a.z;
      const l2 = dx * dx + dz * dz;
      let t = l2 > 0 ? ((p.x - a.x) * dx + (p.z - a.z) * dz) / l2 : 0;
      t = t < 0 ? 0 : t > 1 ? 1 : t;
      const q = lerp3(a, b, t);
      const d = distXZ(q, p);
      if (d < best.d) best = { s: this.cum[i] + (this.cum[i + 1] - this.cum[i]) * t, d, point: q };
    }
    return best;
  }

  /** Reamostra em passos regulares (inclui as duas pontas). */
  resample(step: number): Vec3[] {
    const n = Math.max(1, Math.ceil(this.length / step));
    const out: Vec3[] = [];
    for (let i = 0; i <= n; i += 1) out.push(this.pointAt((this.length * i) / n));
    return out;
  }
}

function crPoint(p0: Vec3, p1: Vec3, p2: Vec3, p3: Vec3, u: number): Vec3 {
  // Barry–Goldman com parametrização centrípeta (alfa = 0,5).
  const knot = (a: Vec3, b: Vec3): number => Math.max(Math.sqrt(dist(a, b)), 1e-4);
  const t0 = 0;
  const t1 = t0 + knot(p0, p1);
  const t2 = t1 + knot(p1, p2);
  const t3 = t2 + knot(p2, p3);
  const t = t1 + (t2 - t1) * u;
  const mix = (a: Vec3, b: Vec3, ta: number, tb: number): Vec3 => lerp3(a, b, (t - ta) / (tb - ta));
  const a1 = mix(p0, p1, t0, t1);
  const a2 = mix(p1, p2, t1, t2);
  const a3 = mix(p2, p3, t2, t3);
  const b1 = mix(a1, a2, t0, t2);
  const b2 = mix(a2, a3, t1, t3);
  return mix(b1, b2, t1, t2);
}

function hermitePoint(p0: Vec3, m0: Vec3, p1: Vec3, m1: Vec3, u: number): Vec3 {
  const u2 = u * u;
  const u3 = u2 * u;
  const h00 = 2 * u3 - 3 * u2 + 1;
  const h10 = u3 - 2 * u2 + u;
  const h01 = -2 * u3 + 3 * u2;
  const h11 = u3 - u2;
  return add(add(scale(p0, h00), scale(m0, h10)), add(scale(p1, h01), scale(m1, h11)));
}

/** Subdivide um trecho paramétrico até a flecha ficar abaixo da tolerância. */
function adaptive(fn: (u: number) => Vec3, out: Vec3[], tol = 0.015, maxChord = 3): void {
  const rec = (u0: number, a: Vec3, u1: number, b: Vec3, depth: number): void => {
    const um = (u0 + u1) / 2;
    const m = fn(um);
    const chord = dist(a, b);
    const mid = lerp3(a, b, 0.5);
    if (depth < 12 && (chord > maxChord || dist(m, mid) > tol)) {
      rec(u0, a, um, m, depth + 1);
      rec(um, m, u1, b, depth + 1);
    } else {
      out.push(b);
    }
  };
  const a = fn(0);
  const b = fn(1);
  if (out.length === 0) out.push(a);
  // Parte em quatro antes de testar a flecha, para não aceitar trechos em S por engano.
  let prevU = 0;
  let prev = a;
  for (let k = 1; k <= 4; k += 1) {
    const u = k / 4;
    const p = k === 4 ? b : fn(u);
    rec(prevU, prev, u, p, 0);
    prevU = u;
    prev = p;
  }
}

/** Circuito fechado por pontos de controle. O último ponto da amostra repete o primeiro. */
export function sampleClosed(points: Vec3[]): Polyline {
  const n = points.length;
  const out: Vec3[] = [];
  for (let i = 0; i < n; i += 1) {
    const p0 = points[(i - 1 + n) % n];
    const p1 = points[i];
    const p2 = points[(i + 1) % n];
    const p3 = points[(i + 2) % n];
    adaptive((u) => crPoint(p0, p1, p2, p3, u), out);
  }
  return new Polyline(out);
}

/** Curva aberta por pontos de controle (prévia de um circuito em desenho). */
export function sampleOpen(points: Vec3[]): Polyline {
  const n = points.length;
  if (n < 2) return new Polyline(points);
  const ext = [add(points[0], sub(points[0], points[1])), ...points, add(points[n - 1], sub(points[n - 1], points[n - 2]))];
  const out: Vec3[] = [];
  for (let i = 1; i < ext.length - 2; i += 1) {
    adaptive((u) => crPoint(ext[i - 1], ext[i], ext[i + 1], ext[i + 2], u), out);
  }
  return new Polyline(out);
}

/**
 * Spline de Hermite que parte de `start` com tangente imposta e passa pelos pontos dados.
 * Usada nos ramais, que precisam sair tangentes à linha principal.
 */
export function sampleHermite(start: Vec3, startDir: Vec3, points: Vec3[]): Polyline {
  const pts = [start, ...points];
  const dirs: Vec3[] = [norm(startDir)];
  for (let i = 1; i < pts.length; i += 1) {
    const next = pts[i + 1];
    dirs.push(next ? norm(sub(next, pts[i - 1])) : norm(sub(pts[i], pts[i - 1])));
  }
  const out: Vec3[] = [];
  for (let i = 0; i < pts.length - 1; i += 1) {
    const chord = dist(pts[i], pts[i + 1]);
    const m0 = scale(dirs[i], chord);
    const m1 = scale(dirs[i + 1], chord);
    adaptive((u) => hermitePoint(pts[i], m0, pts[i + 1], m1, u), out);
  }
  return new Polyline(out);
}

/** Menor raio de curva em planta, medido por três pontos espaçados ao longo da via. */
export function minRadius(path: Polyline, closed: boolean, span = 6): { radius: number; s: number } {
  const L = path.length;
  let best = { radius: Infinity, s: 0 };
  if (L < span * 2) return best;
  const at = (s: number): Vec3 => (closed ? path.pointAt(((s % L) + L) % L) : path.pointAt(s));
  const from = closed ? 0 : span;
  const to = closed ? L : L - span;
  for (let s = from; s <= to; s += 2) {
    const a = at(s - span);
    const b = at(s);
    const c = at(s + span);
    const ab = distXZ(a, b);
    const bc = distXZ(b, c);
    const ca = distXZ(c, a);
    const area2 = Math.abs((b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x));
    const r = area2 < 1e-9 ? Infinity : (ab * bc * ca) / (2 * area2);
    if (r < best.radius) best = { radius: r, s };
  }
  return best;
}

/** Maior inclinação (|dy/ds|) medida em janelas de `span` metros. */
export function maxGrade(path: Polyline, closed: boolean, span = 10): { grade: number; s: number } {
  const L = path.length;
  let best = { grade: 0, s: 0 };
  if (L < span) return best;
  const to = closed ? L : L - span;
  for (let s = 0; s <= to; s += 2) {
    const a = path.pointAt(s);
    const b = path.pointAt(closed ? (s + span) % L : s + span);
    const g = Math.abs(b.y - a.y) / span;
    if (g > best.grade) best = { grade: g, s };
  }
  return best;
}
