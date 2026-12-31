import { clamp, wrap, type Quat, type V3 } from '../core/util.ts';
import type { Choque } from '../crash/dano.ts';
import { desempacota, empacota } from '../replay/fita.ts';

/** O que os outros precisam saber do carro, em 28 bytes (o último fica de reserva). O servidor (site/servidor/sala.mjs) confere o tamanho e põe o número da pessoa na frente. */
export const BYTES = 28;
export type Onde = 'rua' | 'pausa' | 'missao' | 'fora' | 'corrida';
const ONDE: Onde[] = ['rua', 'pausa', 'missao', 'fora', 'corrida'];
/** `t`: relógio de quem mandou, em ms. `v`: velocidade em m/s. `eco`: quanto a pessoa demora até o servidor, em ms. `falta`: metros até a chegada da corrida. */
export interface Pose { t: number; p: V3; q: Quat; v: number; vira: number; freio: boolean; turbo: boolean; batido: boolean; derrapa: boolean; onde: Onde; eco: number; falta: number }

export function escreve(a: Pose): ArrayBuffer {
  const b = new ArrayBuffer(BYTES), d = new DataView(b);
  d.setUint32(0, a.t >>> 0, true); a.p.forEach((v, i) => d.setFloat32(4 + i * 4, v, true)); d.setUint32(16, empacota(a.q), true);
  d.setInt16(20, clamp(Math.round(a.v * 100), -32000, 32000), true); d.setInt8(22, Math.round(clamp(a.vira, -1, 1) * 127));
  d.setUint8(23, Number(a.freio) | (Number(a.turbo) << 1) | (Number(a.batido) << 2) | (Number(a.derrapa) << 3) | (ONDE.indexOf(a.onde) << 4));
  d.setUint8(24, clamp(Math.round(a.eco / 4), 0, 255)); d.setUint16(25, clamp(Math.round(a.falta), 0, 65535), true); return b;
}
/** Um pacote do servidor: várias poses, cada uma depois do número da pessoa. */
export function le(b: ArrayBuffer): [number, Pose][] {
  const d = new DataView(b), r: [number, Pose][] = [];
  for (let o = 0; o + BYTES < b.byteLength; o += BYTES + 1) {
    const n = d.getUint8(o), i = o + 1, f = d.getUint8(i + 23);
    r.push([n, { t: d.getUint32(i, true), p: [d.getFloat32(i + 4, true), d.getFloat32(i + 8, true), d.getFloat32(i + 12, true)], q: desempacota(d.getUint32(i + 16, true)), v: d.getInt16(i + 20, true) / 100, vira: d.getInt8(i + 22) / 127, freio: !!(f & 1), turbo: !!(f & 2), batido: !!(f & 4), derrapa: !!(f & 8), onde: ONDE[(f >> 4) & 7] ?? 'fora', eco: d.getUint8(i + 24) * 4, falta: d.getUint16(i + 25, true) }]);
  }
  return r;
}

/** Os amassados de um carro, 13 bytes cada. Refeitos na mesma ordem, dão a mesma lataria nas outras telas. Do jogo sai com ESTRAGO na frente; do servidor chega com ESTRAGO somado ao número da pessoa. */
export const ESTRAGO = 0x80, CHOQUE = 13, MAX_CHOQUES = 12;
export function escreveChoques(l: readonly Choque[]): ArrayBuffer {
  const b = new ArrayBuffer(1 + l.length * CHOQUE), d = new DataView(b); d.setUint8(0, ESTRAGO);
  l.forEach((c, i) => { const o = 1 + i * CHOQUE; [c.x, c.y, c.z].forEach((v, k) => d.setInt16(o + k * 2, Math.round(clamp(v, -30, 30) * 1000), true)); [c.dx, c.dy, c.dz].forEach((v, k) => d.setInt8(o + 6 + k, Math.round(clamp(v, -1, 1) * 127))); d.setUint8(o + 9, clamp(Math.round(c.f * 4), 0, 255)); d.setUint8(o + 10, c.sem & 255); d.setUint16(o + 11, (c.sem >> 8) & 65535, true); });
  return b;
}
export function leChoques(b: ArrayBuffer): Choque[] {
  const d = new DataView(b), r: Choque[] = [];
  for (let o = 1; o + CHOQUE <= b.byteLength; o += CHOQUE) { const x = [0, 1, 2].map((k) => d.getInt8(o + 6 + k) / 127), n = Math.hypot(...x) || 1; r.push({ x: d.getInt16(o, true) / 1000, y: d.getInt16(o + 2, true) / 1000, z: d.getInt16(o + 4, true) / 1000, dx: x[0] / n, dy: x[1] / n, dz: x[2] / n, f: d.getUint8(o + 9) / 4, sem: d.getUint8(o + 10) | (d.getUint16(o + 11, true) << 8) }); }
  return r;
}

/** O mesmo choque com as casas que cabem na rede: aplicado assim também em casa, dá a mesma lataria, peça por peça, em todas as telas. */
export const redondo = (c: Choque) => leChoques(escreveChoques([c]))[0];

/** Quanto se espera, no mínimo e no máximo, para ter sempre uma posição antes e outra depois, em ms. */
const MIN = 90, MAX = 320;
/** O máximo que se adivinha à frente, em segundos. */
const PALPITE = 0.4;

/**
 * O carro de outra pessoa. As posições chegam aos trancos e atrasadas. Primeiro elas são postas no ritmo em que saíram, um pouco atrás no tempo;
 * depois o carro é levado pela velocidade e pela curva que ele vinha fazendo até onde deve estar agora. Sem isso, dois carros
 * lado a lado se veriam cada um na frente do outro, e ninguém conseguiria fechar ninguém. Sem página e sem rede: dá para testar.
 */
export class Vizinho {
  private l: Pose[] = [];
  /** Diferença entre os relógios, tirada do pacote que chegou mais depressa, e quanto os outros atrasam em relação a ele. */
  private dif = Infinity; private treme = 60; private desvio = 0;
  /** Quanto as rodas já giraram, em radianos. */
  giro = 0; private antes = -1;
  /** Velocidade no mundo e giro da trajetória, amaciados, e quanto do palpite está valendo. */
  readonly vel: V3 = [0, 0, 0]; private curva = 0; private rumo = 0; private fe = 0;

  recebe(a: Pose, agora: number) {
    const u = this.l[this.l.length - 1];
    if (u && a.t <= u.t) { if (u.t - a.t < 10000) return; this.zera(); } // pacote repetido; ou a página da pessoa recarregou, e o relógio dela também
    else if (u && a.t - u.t > 5000) this.zera();
    const d = agora - a.t; this.dif = Math.min(d, this.dif === Infinity ? d : this.dif + 0.05); // o mínimo sobe devagar, para acompanhar um caminho que mudou
    const extra = d - this.dif; this.treme = extra > this.treme ? extra : this.treme + (extra - this.treme) * 0.02;
    this.l.push(a); if (this.l.length > 40) this.l.shift();
  }
  private zera() { this.l.length = 0; this.dif = Infinity; this.treme = 60; this.desvio = 0; this.antes = -1; this.para(); }
  private para() { this.vel.fill(0); this.curva = 0; this.fe = 0; }
  get ultima(): Pose | null { return this.l[this.l.length - 1] ?? null; }
  /** Há quantos segundos a última notícia saiu de lá. */
  idade(agora: number, eco: number) { const u = this.ultima; return u ? clamp(agora - this.dif - u.t + eco + u.eco + 25, 0, 2000) / 1000 : 0; }
  /** Quanto se espera para suavizar, em ms. */
  get atraso() { return clamp(this.treme + 55, MIN, MAX); }

  /** Como o carro está neste instante. `eco`: quanto nós demoramos até o servidor, em ms; negativo mostra o carro sem palpite. */
  em(agora: number, eco = -1): Pose | null {
    const l = this.l, u = l[l.length - 1]; if (!u) return null;
    // O atraso muda aos poucos: de uma vez, o carro daria um tranco.
    const alvo = this.atraso; this.desvio = this.desvio ? this.desvio + clamp(alvo - this.desvio, -0.4, 1.6) : alvo;
    const t = agora - this.dif - this.desvio, dt = this.antes < 0 ? 0 : clamp(agora - this.antes, 0, 100) / 1000; let r: Pose, a = l[l.length - 2] ?? u, b = u, calado = false, resto = 0;
    if (t <= l[0].t) { r = l[0]; a = b = l[0]; }
    else if (t >= u.t) { r = u; resto = t - u.t; calado = resto > 260; } // faltou notícia: o palpite leva mais um pouco e depois para
    else {
      let i = l.length - 1; while (l[i - 1].t > t) i--;
      a = l[i - 1]; b = l[i]; const k = (t - a.t) / (b.t - a.t);
      if (salto(a, b)) r = k < 1 ? a : b;
      else { const s = a.q[0] * b.q[0] + a.q[1] * b.q[1] + a.q[2] * b.q[2] + a.q[3] * b.q[3] < 0 ? -1 : 1, q = a.q.map((v, j) => v + (b.q[j] * s - v) * k) as Quat, n = Math.hypot(...q) || 1; r = { ...b, t, p: a.p.map((v, j) => v + (b.p[j] - v) * k) as V3, q: q.map((v) => v / n) as Quat, v: a.v + (b.v - a.v) * k, vira: a.vira + (b.vira - a.vira) * k }; }
    }
    this.antes = agora; this.giro = (this.giro + (r.v * dt) / 0.31) % (Math.PI * 200);
    // Velocidade e curva de agora, entre as duas posições em volta.
    const reto = a === b || salto(a, b) || (r.onde !== 'rua' && r.onde !== 'corrida');
    if (reto) { this.para(); return eco < 0 ? r : { ...r, p: [...r.p] }; }
    const T = (b.t - a.t) / 1000, m = Math.min(1, dt * 14); for (let i = 0; i < 3; i++) this.vel[i] += ((b.p[i] - a.p[i]) / T - this.vel[i]) * (dt ? m : 1);
    // Para onde, dizem as posições; a que velocidade, diz o próprio carro, sem o tremor de medir por diferença.
    const mede = Math.hypot(this.vel[0], this.vel[2]), anda = b.batido || mede < 3 ? mede : Math.abs(r.v), h = Math.atan2(this.vel[0], this.vel[2]); if (anda > 5 && dt && !b.batido) { const c = clamp(wrap(h - this.rumo) / dt, -1.6, 1.6); this.curva += (c - this.curva) * Math.min(1, dt * 7); } else this.curva = 0; this.rumo = h;
    if (eco < 0) return r;
    // O palpite entra e sai aos poucos, e some quando a pessoa cala ou quando o carro vira destroço.
    this.fe += ((calado || b.batido ? 0 : 1) - this.fe) * Math.min(1, dt * (calado ? 9 : b.batido ? 1.5 : 5)); const s = (clamp((this.desvio + eco + b.eco + 25) / 1000, 0, PALPITE) + Math.min(resto, 260) / 1000) * this.fe, w = this.curva, g = w * s, k = Math.abs(g) < 1e-3 ? 1 : Math.sin(g / 2) / (g / 2), x = h + g / 2, y = Math.sin(g / 2), c = Math.cos(g / 2), [qx, qy, qz, qw] = r.q;
    return { ...r, p: [r.p[0] + Math.sin(x) * anda * s * k, r.p[1] + this.vel[1] * s, r.p[2] + Math.cos(x) * anda * s * k], q: [c * qx + y * qz, c * qy + y * qw, c * qz - y * qx, c * qw - y * qy] };
  }
}
/** Voltou para a pista, foi até um amigo: entre as duas posições não houve caminho. */
const salto = (a: Pose, b: Pose) => Math.hypot(a.p[0] - b.p[0], a.p[1] - b.p[1], a.p[2] - b.p[2]) > 12 + (Math.max(Math.abs(a.v), Math.abs(b.v)) + 25) * ((b.t - a.t) / 1000) * 1.5;
