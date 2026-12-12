// Validação do traçado: raio, rampa, limites da bancada, cruzamentos sem ligação
// e sobreposição de desvios. Cada problema traz texto, não só cor.

import { Vec3, distXZ, mod } from '../core/math';
import { Polyline, maxGrade, minRadius, sampleClosed } from './curve';
import { Bench, RAIL_LIMITS, RailLayout, Turnout } from './layout';
import { passingPath, spurPath } from './network';

export interface RailIssue {
  code: 'pontos' | 'raio' | 'rampa' | 'limite' | 'cruzamento' | 'proximidade' | 'desvio' | 'comprimento';
  message: string;
  pos?: Vec3;
  track?: string;
}

function segIntersect(a: Vec3, b: Vec3, c: Vec3, d: Vec3): Vec3 | null {
  const rx = b.x - a.x;
  const rz = b.z - a.z;
  const sx = d.x - c.x;
  const sz = d.z - c.z;
  const den = rx * sz - rz * sx;
  if (Math.abs(den) < 1e-9) return null;
  const t = ((c.x - a.x) * sz - (c.z - a.z) * sx) / den;
  const u = ((c.x - a.x) * rz - (c.z - a.z) * rx) / den;
  if (t <= 0 || t >= 1 || u <= 0 || u >= 1) return null;
  return { x: a.x + rx * t, y: a.y, z: a.z + rz * t };
}

interface Sampled {
  id: string;
  name: string;
  pts: Vec3[];
  closed: boolean;
  /** Zonas (pontos + raio) onde proximidade e cruzamento são esperados: as agulhas. */
  joints: { p: Vec3; r: number }[];
}

function nearJoint(p: Vec3, a: Sampled, b: Sampled): boolean {
  for (const j of a.joints) if (distXZ(p, j.p) < j.r) return true;
  for (const j of b.joints) if (distXZ(p, j.p) < j.r) return true;
  return false;
}

export function inBench(p: Vec3, margin = 8, bench: Bench = RAIL_LIMITS.bench): boolean {
  const hw = bench.width / 2 - margin;
  const hd = bench.depth / 2 - margin;
  return Math.abs(p.x) <= hw && Math.abs(p.z) <= hd;
}

/** Faixa ocupada por um desvio ao longo do circuito, em metros (pode passar de L). */
export function turnoutRange(t: Turnout, L: number): [number, number] {
  const s0 = mod(t.at, 1) * L;
  return [s0, s0 + (t.kind === 'passagem' ? t.length : 18)];
}

export function validateLayout(layout: RailLayout, bench: Bench = RAIL_LIMITS.bench): RailIssue[] {
  const issues: RailIssue[] = [];
  const sampled: Sampled[] = [];
  const fmt = (n: number): string => n.toFixed(0);

  for (const line of layout.lines) {
    const distinct = line.points.filter((p, i) => line.points.findIndex((q) => distXZ(p, q) < 2) === i);
    if (distinct.length < 4) {
      issues.push({
        code: 'pontos',
        message: `${line.name}: um circuito precisa de pelo menos quatro pontos distintos.`,
        track: line.id,
      });
      continue;
    }
    const loop = sampleClosed(line.points);
    const L = loop.length;
    const r = minRadius(loop, true);
    if (r.radius < RAIL_LIMITS.minRadius) {
      issues.push({
        code: 'raio',
        message: `${line.name}: curva com raio de ${fmt(r.radius)} m (mínimo ${RAIL_LIMITS.minRadius} m).`,
        pos: loop.pointAt(r.s),
        track: line.id,
      });
    }
    const g = maxGrade(loop, true);
    if (g.grade > RAIL_LIMITS.maxGrade + 1e-4) {
      issues.push({
        code: 'rampa',
        message: `${line.name}: rampa de ${(g.grade * 100).toFixed(1)}% (máximo ${RAIL_LIMITS.maxGrade * 100}%).`,
        pos: loop.pointAt(g.s),
        track: line.id,
      });
    }
    const out = line.points.find((p) => !inBench(p, 8, bench));
    if (out) {
      issues.push({ code: 'limite', message: `${line.name}: ponto fora da bancada.`, pos: out, track: line.id });
    }
    const lineSample: Sampled = { id: line.id, name: line.name, pts: loop.resample(4), closed: true, joints: [] };
    sampled.push(lineSample);

    const turnouts = layout.turnouts.filter((t) => t.lineId === line.id);
    for (const t of turnouts) {
      const sA = mod(t.at, 1) * L;
      if (t.kind === 'passagem') {
        if (t.length < RAIL_LIMITS.minPassingLength || t.length > Math.min(RAIL_LIMITS.maxPassingLength, L * 0.45)) {
          issues.push({
            code: 'desvio',
            message: `${t.name}: a passagem deve ter entre ${RAIL_LIMITS.minPassingLength} e ${fmt(
              Math.min(RAIL_LIMITS.maxPassingLength, L * 0.45),
            )} m.`,
            pos: loop.pointAt(sA),
            track: t.id,
          });
          continue;
        }
        const path = passingPath(loop, sA, t);
        const pr = minRadius(path, false);
        if (pr.radius < RAIL_LIMITS.minRadius) {
          issues.push({
            code: 'raio',
            message: `${t.name}: a via de passagem fica com raio de ${fmt(pr.radius)} m neste trecho.`,
            pos: path.pointAt(pr.s),
            track: t.id,
          });
        }
        const off = path.pts.find((p) => !inBench(p, 5, bench));
        if (off) issues.push({ code: 'limite', message: `${t.name}: via de passagem fora da bancada.`, pos: off, track: t.id });
        const a = loop.pointAt(sA);
        const b = loop.pointAt(mod(sA + t.length, L));
        lineSample.joints.push({ p: a, r: 48 }, { p: b, r: 48 });
        sampled.push({ id: t.id, name: t.name, pts: path.resample(4), closed: false, joints: [{ p: a, r: 48 }, { p: b, r: 48 }] });
      } else {
        const path = spurPath(loop, sA, t);
        if (path.length < RAIL_LIMITS.minSpurLength || path.length > RAIL_LIMITS.maxSpurLength) {
          issues.push({
            code: 'desvio',
            message: `${t.name}: o ramal tem ${fmt(path.length)} m (entre ${RAIL_LIMITS.minSpurLength} e ${RAIL_LIMITS.maxSpurLength} m).`,
            pos: path.pointAt(path.length),
            track: t.id,
          });
        }
        const pr = minRadius(path, false);
        if (pr.radius < RAIL_LIMITS.minRadius) {
          issues.push({
            code: 'raio',
            message: `${t.name}: curva do ramal com raio de ${fmt(pr.radius)} m (mínimo ${RAIL_LIMITS.minRadius} m).`,
            pos: path.pointAt(pr.s),
            track: t.id,
          });
        }
        const sg = maxGrade(path, false);
        if (sg.grade > RAIL_LIMITS.maxGrade + 1e-4) {
          issues.push({
            code: 'rampa',
            message: `${t.name}: rampa de ${(sg.grade * 100).toFixed(1)}% no ramal.`,
            pos: path.pointAt(sg.s),
            track: t.id,
          });
        }
        const off = path.pts.find((p) => !inBench(p, 5, bench));
        if (off) issues.push({ code: 'limite', message: `${t.name}: ramal fora da bancada.`, pos: off, track: t.id });
        const a = loop.pointAt(sA);
        lineSample.joints.push({ p: a, r: 55 });
        sampled.push({ id: t.id, name: t.name, pts: path.resample(4), closed: false, joints: [{ p: a, r: 55 }] });
      }
    }

    // Sobreposição entre desvios do mesmo circuito.
    const ranges = turnouts.map((t) => ({ t, r: turnoutRange(t, L) }));
    for (let i = 0; i < ranges.length; i += 1) {
      for (let j = i + 1; j < ranges.length; j += 1) {
        const gap = RAIL_LIMITS.minJunctionGap;
        const [a0, a1] = ranges[i].r;
        const [b0, b1] = ranges[j].r;
        const overlap = (x0: number, x1: number, y0: number, y1: number): boolean => x0 - gap < y1 && y0 - gap < x1;
        if (overlap(a0, a1, b0, b1) || overlap(a0, a1, b0 + L, b1 + L) || overlap(a0 + L, a1 + L, b0, b1)) {
          issues.push({
            code: 'desvio',
            message: `${ranges[j].t.name} se sobrepõe a ${ranges[i].t.name}. Deixe ${gap} m livres entre as agulhas.`,
            pos: loop.pointAt(mod(b0, L)),
            track: ranges[j].t.id,
          });
        }
      }
    }
  }

  // Cruzamentos em nível e vias coladas sem ligação.
  for (let i = 0; i < sampled.length; i += 1) {
    for (let j = i; j < sampled.length; j += 1) {
      const A = sampled[i];
      const B = sampled[j];
      let crossing: Vec3 | null = null;
      let close: Vec3 | null = null;
      const na = A.pts.length - 1;
      const nb = B.pts.length - 1;
      for (let x = 0; x < na && !crossing; x += 1) {
        for (let y = i === j ? x + 2 : 0; y < nb; y += 1) {
          if (i === j && A.closed && x === 0 && y === nb - 1) continue;
          const hit = segIntersect(A.pts[x], A.pts[x + 1], B.pts[y], B.pts[y + 1]);
          if (hit && !nearJoint(hit, A, B)) {
            crossing = hit;
            break;
          }
          if (!close && i !== j && distXZ(A.pts[x], B.pts[y]) < 5.2 && !nearJoint(A.pts[x], A, B)) close = A.pts[x];
        }
      }
      if (crossing) {
        issues.push({
          code: 'cruzamento',
          message:
            i === j ? `${A.name}: a via cruza a si mesma.` : `${A.name} cruza ${B.name} sem ligação. Cruzamentos em nível não são aceitos.`,
          pos: crossing,
          track: B.id,
        });
      } else if (close) {
        issues.push({
          code: 'proximidade',
          message: `${A.name} e ${B.name} ficam a menos de 5 m uma da outra sem ligação.`,
          pos: close,
          track: B.id,
        });
      }
    }
  }
  return issues;
}

export function loopOf(layout: RailLayout, lineId: string): Polyline | null {
  const line = layout.lines.find((l) => l.id === lineId);
  return line && line.points.length >= 3 ? sampleClosed(line.points) : null;
}
