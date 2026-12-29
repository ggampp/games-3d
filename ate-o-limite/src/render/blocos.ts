import * as THREE from 'three';

/** Junta formas simples numa malha só, com cor por vértice. É a base de quase tudo que se vê na cidade. */
export class Blocos {
  pos: number[] = []; cor: number[] = []; uv: number[] = []; idx: number[] = []; nor: number[] = [];
  /** Camada de textura do que for posto a seguir (0 = cor lisa) e pesos do terreno. Ver texturas.ts. */
  camada = 0; cam: number[] = []; pes: number[] = [];
  private c = new THREE.Color();

  quad(a: number[], b: number[], c: number[], d: number[], cor: number | THREE.Color, uv?: number[]) {
    const i = this.pos.length / 3, k = cor instanceof THREE.Color ? cor : this.c.set(cor);
    this.pos.push(...a, ...b, ...c, ...d);
    for (let q = 0; q < 4; q++) this.cor.push(k.r, k.g, k.b);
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
  caixa(x: number, y: number, z: number, w: number, h: number, l: number, cor: number, yaw = 0, uv = 0, topo = cor, afina = 1, u0 = 0, v0 = 0) {
    const s = Math.sin(yaw), c = Math.cos(yaw), p = (a: number, b: number, k: number, f = 1) => [x + (a * c + b * s) * f, y + k, z + (-a * s + b * c) * f];
    const q = [[-w / 2, -l / 2], [w / 2, -l / 2], [w / 2, l / 2], [-w / 2, l / 2]];
    for (let i = 0; i < 4; i++) {
      const [a, b] = q[(i + 1) % 4], [d, e] = q[i], m = uv ? Math.max(1, Math.round((i % 2 ? l : w) / uv)) / 4 : 0, n = uv ? Math.round(h / 3.2) / 4 : 0;
      this.quad(p(a, b, 0), p(d, e, 0), p(d, e, h, afina), p(a, b, h, afina), cor, uv ? [u0 + m, v0, u0, v0, u0, v0 + n, u0 + m, v0 + n] : undefined);
    }
    const cam = this.camada; if (uv) this.camada = 0;
    this.quad(p(q[3][0], q[3][1], h, afina), p(q[2][0], q[2][1], h, afina), p(q[1][0], q[1][1], h, afina), p(q[0][0], q[0][1], h, afina), topo);
    this.camada = cam;
  }
  cilindro(x: number, y: number, z: number, r0: number, r1: number, h: number, cor: number, n = 8, tampa = true) {
    for (let i = 0; i < n; i++) {
      const a = (i / n) * 6.2832, b = ((i + 1) / n) * 6.2832, P = (t: number, r: number, k: number) => [x + Math.sin(t) * r, y + k, z + Math.cos(t) * r];
      this.quad(P(a, r0, 0), P(b, r0, 0), P(b, r1, h), P(a, r1, h), cor);
      if (tampa && r1 > 0.02) this.quad(P(a, r1, h), P(b, r1, h), [x, y + h, z], [x, y + h, z], cor);
    }
  }
  bola(x: number, y: number, z: number, r: number, cor: number, ry = r, n = 7, m = 4) {
    const P = (i: number, j: number) => { const a = (i / n) * 6.2832, b = (j / m) * Math.PI; return [x + Math.sin(a) * Math.sin(b) * r, y - Math.cos(b) * ry, z + Math.cos(a) * Math.sin(b) * r]; };
    for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) this.quad(P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1), cor);
  }
  geo() {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.pos, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(this.nor, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(this.cor, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(this.uv, 2));
    if (this.cam.some((c) => c > 0)) { g.setAttribute('camada', new THREE.Float32BufferAttribute(this.cam, 1)); if (this.pes.some((c) => c > 0)) g.setAttribute('pesos', new THREE.BufferAttribute(Uint8Array.from(this.pes, (v) => Math.round(v * 255)), 4, true)); }
    g.setIndex(this.idx);
    g.computeBoundingSphere();
    return g;
  }
  get vazio() { return !this.idx.length; }
}
