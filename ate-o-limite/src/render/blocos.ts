import * as THREE from 'three';
import { aparelho } from '../core/aparelho.ts';

function solta(this: THREE.BufferAttribute) { (this as { array: unknown }).array = null; }

export interface Pronto { pos: Float32Array; nor: Int8Array; cor: Float32Array; uv: Float32Array; cam: Float32Array | null; pes: Uint8Array | null; idx: Uint32Array | Uint16Array }
export function geoDe(d: Pronto) {
  const g = new THREE.BufferGeometry(), a = (n: string, v: Float32Array | Int8Array | Uint8Array, t: number, norma = false) => g.setAttribute(n, new THREE.BufferAttribute(v, t, norma));
  a('position', d.pos, 3); a('normal', d.nor, 3, true); a('color', d.cor, 3); a('uv', d.uv, 2);
  if (d.cam) a('camada', d.cam, 1); if (d.pes) a('pesos', d.pes, 4, true);
  g.setIndex(new THREE.BufferAttribute(d.idx, 1)); g.computeBoundingSphere();
  // Em aparelho com pouca memória, a cópia sai assim que a placa de vídeo recebe a dela.
  if (aparelho !== 'pc') for (const v of [...Object.values(g.attributes), g.index!]) (v as THREE.BufferAttribute).onUpload(solta);
  return g;
}

/** Prédio do Sculta, aberto uma vez: metros, normais e cor já em luz linear. */
export interface Malha { pos: Float32Array; nor: Float32Array; cor: Float32Array; vid: Uint8Array; idx: Uint16Array }
export interface MalhaCrua { pos: string; nor: string; cor: string; vid: string; idx: string }
export function abreMalha(m: MalhaCrua): Malha {
  const b = (s: string) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0)), c = b(m.cor);
  return { pos: Float32Array.from(new Int16Array(b(m.pos).buffer), (v) => v / 100), nor: Float32Array.from(new Int8Array(b(m.nor).buffer), (v) => v / 127), cor: Float32Array.from(c, (v) => (v / 255 <= 0.04045 ? v / 255 / 12.92 : ((v / 255 + 0.055) / 1.055) ** 2.4)), vid: b(m.vid), idx: new Uint16Array(b(m.idx).buffer) };
}

/** Junta formas simples numa malha só, com cor por vértice. É a base de quase tudo que se vê na cidade. */
export class Blocos {
  pos: number[] = []; cor: number[] = []; uv: number[] = []; idx: number[] = []; nor: number[] = [];
  /** Camada de textura do que for posto a seguir (0 = cor lisa) e pesos do terreno. Ver texturas.ts. */
  camada = 0; cam: number[] = []; pes: number[] = [];
  private c = new THREE.Color(); private cb = new THREE.Color(); private ct = new THREE.Color();
  /** Pé mais escuro e um pouco frio, topo mais claro: prende a forma no chão e dá volume sem custar nada à placa de vídeo. */
  private grau(cor: number, k: number, sai: THREE.Color) { sai.set(cor); return k < 1 ? sai.setRGB(sai.r * k, sai.g * (k + (1 - k) * 0.08), sai.b * (k + (1 - k) * 0.3)) : sai.multiplyScalar(k); }

  /** `corT`: cor dos dois últimos cantos, quando a face vai de uma cor a outra. */
  quad(a: number[], b: number[], c: number[], d: number[], cor: number | THREE.Color, uv?: number[], corT?: THREE.Color) {
    const i = this.pos.length / 3, k = cor instanceof THREE.Color ? cor : this.c.set(cor);
    this.pos.push(...a, ...b, ...c, ...d);
    const t = corT ?? k; this.cor.push(k.r, k.g, k.b, k.r, k.g, k.b, t.r, t.g, t.b, t.r, t.g, t.b);
    this.uv.push(...(uv ?? [0, 0, 0, 0, 0, 0, 0, 0])); this.cam.push(this.camada, this.camada, this.camada, this.camada); for (let q = 0; q < 16; q++) this.pes.push(0);
    // Num polo da bola dois cantos coincidem: usa a outra diagonal.
    const f = Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]) + Math.abs(a[2] - b[2]) < 1e-6 ? c : b;
    const ux = f[0] - a[0], uy = f[1] - a[1], uz = f[2] - a[2], vx = d[0] - a[0], vy = d[1] - a[1], vz = d[2] - a[2];
    let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const n = Math.hypot(nx, ny, nz) || 1;
    nx /= n; ny /= n; nz /= n;
    for (let q = 0; q < 4; q++) this.nor.push(nx, ny, nz);
    this.idx.push(i, i + 1, i + 2, i, i + 2, i + 3);
  }
  tri(a: number[], b: number[], c: number[], cor: THREE.Color, corB = cor, corC = cor, pesos?: number[]) {
    const i = this.pos.length / 3;
    this.pos.push(...a, ...b, ...c);
    for (const k of [cor, corB, corC]) { this.cor.push(k.r, k.g, k.b); this.uv.push(0, 0); this.cam.push(this.camada); }
    if (pesos) this.pes.push(...pesos); else for (let q = 0; q < 12; q++) this.pes.push(0);
    const ux = b[0] - a[0], uy = b[1] - a[1], uz = b[2] - a[2], vx = c[0] - a[0], vy = c[1] - a[1], vz = c[2] - a[2];
    const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx, n = Math.hypot(nx, ny, nz) || 1;
    for (let q = 0; q < 3; q++) this.nor.push(nx / n, ny / n, nz / n);
    this.idx.push(i, i + 1, i + 2);
  }
  /** Caixa com base em y. `uv`: tamanho de um módulo de janela; sem isso, cor lisa. */
  caixa(x: number, y: number, z: number, w: number, h: number, l: number, cor: number, yaw = 0, uv = 0, topo = cor, afina = 1, u0 = 0, v0 = 0, pe = h > 0.9 ? 0.78 : 0.92) {
    const s = Math.sin(yaw), c = Math.cos(yaw), p = (a: number, b: number, k: number, f = 1) => [x + (a * c + b * s) * f, y + k, z + (-a * s + b * c) * f];
    const base = this.grau(cor, pe, this.cb), cima = this.grau(cor, 1, this.ct);
    const q = [[-w / 2, -l / 2], [w / 2, -l / 2], [w / 2, l / 2], [-w / 2, l / 2]];
    for (let i = 0; i < 4; i++) {
      const [a, b] = q[(i + 1) % 4], [d, e] = q[i], m = uv ? Math.max(1, Math.round((i % 2 ? l : w) / uv)) / 4 : 0, n = uv ? Math.round(h / 3.2) / 4 : 0;
      this.quad(p(a, b, 0), p(d, e, 0), p(d, e, h, afina), p(a, b, h, afina), base, uv ? [u0 + m, v0, u0, v0, u0, v0 + n, u0 + m, v0 + n] : undefined, cima);
    }
    const cam = this.camada; if (uv) this.camada = 0;
    this.quad(p(q[3][0], q[3][1], h, afina), p(q[2][0], q[2][1], h, afina), p(q[1][0], q[1][1], h, afina), p(q[0][0], q[0][1], h, afina), topo);
    this.camada = cam;
  }
  cilindro(x: number, y: number, z: number, r0: number, r1: number, h: number, cor: number, n = 8, tampa = true) {
    const base = this.grau(cor, h > 0.9 ? 0.78 : 0.92, this.cb), cima = this.grau(cor, 1.04, this.ct);
    for (let i = 0; i < n; i++) {
      const a = (i / n) * 6.2832, b = ((i + 1) / n) * 6.2832, P = (t: number, r: number, k: number) => [x + Math.sin(t) * r, y + k, z + Math.cos(t) * r];
      this.quad(P(a, r0, 0), P(b, r0, 0), P(b, r1, h), P(a, r1, h), base, undefined, cima);
      if (tampa && r1 > 0.02) this.quad(P(a, r1, h), P(b, r1, h), [x, y + h, z], [x, y + h, z], cor);
    }
  }
  bola(x: number, y: number, z: number, r: number, cor: number, ry = r, n = 7, m = 4) {
    const P = (i: number, j: number) => { const a = (i / n) * 6.2832, b = (j / m) * Math.PI; return [x + Math.sin(a) * Math.sin(b) * r, y - Math.cos(b) * ry, z + Math.cos(a) * Math.sin(b) * r]; };
    for (let j = 0; j < m; j++) {
      const base = this.grau(cor, 0.7 + 0.4 * (j / m), this.cb), cima = this.grau(cor, 0.7 + 0.4 * ((j + 1) / m), this.ct);
      for (let i = 0; i < n; i++) this.quad(P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1), base, undefined, cima);
    }
  }
  /** Modelo pronto, girado e esticado. Vidro (6) e lâmpada (7) são camadas à parte: acendem à noite. */
  malha(m: Malha, x: number, y: number, z: number, yaw: number, sx: number, sy: number, sz: number) {
    const s = Math.sin(yaw), c = Math.cos(yaw), i0 = this.pos.length / 3, n = m.vid.length;
    for (let i = 0; i < n; i++) {
      const a = m.pos[i * 3] * sx, b = m.pos[i * 3 + 2] * sz, u = m.nor[i * 3] / sx, v = m.nor[i * 3 + 1] / sy, w = m.nor[i * 3 + 2] / sz, k = Math.hypot(u, v, w) || 1;
      this.pos.push(x + a * c + b * s, y + m.pos[i * 3 + 1] * sy, z - a * s + b * c); this.nor.push((u * c + w * s) / k, v / k, (w * c - u * s) / k);
      this.cor.push(m.cor[i * 3], m.cor[i * 3 + 1], m.cor[i * 3 + 2]); this.uv.push(0, 0); this.cam.push(m.vid[i] ? 5 + m.vid[i] : 0); this.pes.push(0, 0, 0, 0);
    }
    for (const q of m.idx) this.idx.push(i0 + q);
  }
  /** Telhado de quatro águas. A textura acompanha a casa, com as fileiras deitadas ao longo do beiral. */
  telhado(x: number, y: number, z: number, w: number, h: number, l: number, cor: number, yaw: number, afina: number) {
    const s = Math.sin(yaw), c = Math.cos(yaw), p = (a: number, b: number, k: number, f = 1) => [x + (a * c + b * s) * f, y + k, z + (-a * s + b * c) * f];
    const base = this.grau(cor, 0.86, this.cb), cima = this.grau(cor, 1.05, this.ct), q = [[-w / 2, -l / 2], [w / 2, -l / 2], [w / 2, l / 2], [-w / 2, l / 2]];
    for (let i = 0; i < 4; i++) {
      const [a, b] = q[(i + 1) % 4], [d, e] = q[i], L = (i % 2 ? l : w) / 2, v = Math.hypot(h, ((i % 2 ? w : l) / 2) * (1 - afina));
      this.quad(p(a, b, 0), p(d, e, 0), p(d, e, h, afina), p(a, b, h, afina), base, [L, 0, -L, 0, -L * afina, v, L * afina, v], cima);
    }
    const W = (w / 2) * afina, M = (l / 2) * afina; this.quad(p(...(q[3] as [number, number]), h, afina), p(...(q[2] as [number, number]), h, afina), p(...(q[1] as [number, number]), h, afina), p(...(q[0] as [number, number]), h, afina), cima, [-W, M, W, M, W, -M, -W, -M]);
  }
  /** Tudo em vetores compactos, prontos para ir de um processo a outro. */
  dados(): Pronto {
    const tem = this.cam.some((c) => c > 0), n = this.pos.length / 3;
    return { pos: new Float32Array(this.pos), nor: Int8Array.from(this.nor, (v) => Math.round(v * 127)), cor: new Float32Array(this.cor), uv: new Float32Array(this.uv), cam: tem ? new Float32Array(this.cam) : null, pes: tem && this.pes.some((c) => c > 0) ? Uint8Array.from(this.pes, (v) => Math.round(v * 255)) : null, idx: n > 65535 ? new Uint32Array(this.idx) : new Uint16Array(this.idx) };
  }
  geo() { return geoDe(this.dados()); }
  get vazio() { return !this.idx.length; }
}
