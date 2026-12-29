import * as THREE from 'three';
import { clamp, hash, smooth } from '../core/util.ts';
import { CEL, TNX, TNZ, TX0, TZ0, type Cidade, type Objeto, type TipoObj, type Via } from '../city/cidade.ts';
import { quebradas } from '../drive/veiculo.ts';
import { Blocos } from './blocos.ts';
import { ASFALTO as T_ASFALTO, CARTAZ, CONCRETO, LOJA, luzNoite, ONDA, PEDRA, TERRENO, texturizaChao, texturizaPredio } from './texturas.ts';


const BL = 384, C = (h: number) => new THREE.Color(h);
const ASFALTO = C(0x6a6a6b), ASFALTO_PONTE = C(0x747476), CALCADA = C(0xdccbb0), FAIXA = C(0xf3efe2), AMARELA = C(0xf0b93a);
const PALETA = [0xf6e2c0, 0xf2b8a0, 0xa9d5c8, 0x9cc3e0, 0xf4d58d, 0xe9a0a8, 0xd8e2dc, 0xc9b6e4, 0xf7cdb0, 0xb8d8a8, 0xe8e4da, 0xd99a7c];

/** Avenidas de frente para o mar: calçadão de ondas. */
const ORLA = /Atlântica|Vieira Souto|Delfim Moreira|Praia de|Quintino Bocaiúva|Avenida Portugal/;

interface Bloco { g: THREE.Group; longe: THREE.Object3D[]; perto: THREE.Object3D[]; x: number; z: number }

export class CidadeMalha {
  raiz = new THREE.Group();
  private blocos = new Map<string, Bloco>();
  private mat = texturizaChao(new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide }));
  private matPredio = texturizaPredio(new THREE.MeshLambertMaterial({ vertexColors: true }));
  private matLuz = new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.DoubleSide });
  private inst = new Map<number, { m: THREE.InstancedMesh; i: number; base: THREE.Matrix4 }>();
  private muretas = new Map<number, { m: THREE.InstancedMesh; i: number; base: THREE.Matrix4 }>();
  agua!: THREE.Mesh;
  private matAgua!: THREE.ShaderMaterial;
  private luzes: THREE.InstancedMesh[] = [];
  private cid: Cidade;
  alcance = 1500;

  constructor(cid: Cidade) {
    this.cid = cid;
    const solo = new Map<string, Blocos>(), pred = new Map<string, Blocos>(), luz = new Map<string, Blocos>();
    const em = (m: Map<string, Blocos>, x: number, z: number) => { const k = `${Math.floor(x / BL)},${Math.floor(z / BL)}`; let b = m.get(k); if (!b) m.set(k, (b = new Blocos())); return b; };
    this.terreno(solo, em); this.ruas(solo, luz, em); this.predios(solo, pred, em); this.rampas(solo, em); this.marcos(solo, em);
    for (const [k, b] of solo) { const m = new THREE.Mesh(b.geo(), this.mat); m.receiveShadow = true; this.poe(k, m, 'longe'); }
    for (const [k, b] of pred) { const m = new THREE.Mesh(b.geo(), this.matPredio); m.castShadow = m.receiveShadow = true; this.poe(k, m, 'longe'); }
    for (const [k, b] of luz) if (!b.vazio) this.poe(k, new THREE.Mesh(b.geo(), this.matLuz), 'longe');
    this.objetos(); this.railes(); this.mar();
    this.raiz.traverse((o) => { o.matrixAutoUpdate = false; o.updateMatrix(); });
  }

  private poe(k: string, o: THREE.Object3D, q: 'longe' | 'perto') {
    let b = this.blocos.get(k);
    if (!b) { const [i, j] = k.split(',').map(Number); this.blocos.set(k, (b = { g: new THREE.Group(), longe: [], perto: [], x: (i + 0.5) * BL, z: (j + 0.5) * BL })); this.raiz.add(b.g); }
    b[q].push(o); b.g.add(o);
  }

  private terreno(solo: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    const A = this.cid.alturas, areia = C(0xf3dfae), grama = C(0x8cc063), mata = C(0x4f9a56), pedra = C(0xa39a8d), piso = C(0xb9b6a6), fundo = C(0x2d8f9c), K = [new THREE.Color(), new THREE.Color(), new THREE.Color()];
    for (let j = 0; j < TNZ; j++) for (let i = 0; i < TNX; i++) {
      const k = j * (TNX + 1) + i, h = [A[k], A[k + 1], A[k + TNX + 1], A[k + TNX + 2]];
      if (Math.max(...h) < -2.5 || this.cid.buracos.has(j * TNX + i)) continue;
      const x = TX0 + i * CEL, z = TZ0 + j * CEL, b = em(solo, x, z), a = [x, h[0], z], c = [x + CEL, h[1], z], d = [x, h[2], z + CEL], e = [x + CEL, h[3], z + CEL];
      const m = (h[0] + h[1] + h[2] + h[3]) / 4, inc = (Math.max(...h) - Math.min(...h)) / CEL, urb = (x < -860 && z < 200) || (x > 830 && z < 430 && x < 1840);
      b.camada = TERRENO;
      // Cor por vértice: a areia se funde com a grama em vez de fazer dentes.
      const w = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], praia = urb ? 0 : this.praia(i, j);
      const t = (q: number, n: number, y: number) => {
        const sa = Math.max(1 - smooth(2.7, 3.45, y), praia * (1 - smooth(4.4, 5.4, y))), ma = y > 5.5 ? smooth(5.5, 8, y) : 0, pe = inc > 0.95 ? smooth(0.95, 1.5, inc) : 0;
        w[n * 4] = sa * (1 - pe); w[n * 4 + 1] = ma * (1 - sa) * (1 - pe); w[n * 4 + 2] = pe; w[n * 4 + 3] = urb ? (1 - sa) * (1 - ma) * (1 - pe) : 0;
        const cor = K[n].copy(urb ? piso : grama).lerp(areia, sa);
        if (y > 5.5) cor.lerp(mata, ma * (0.6 + hash(i, j, 5) * 0.4));
        if (y < 0.2) cor.lerp(fundo, clamp(0.4 - y * 0.3, 0, 1));
        if (inc > 0.95) cor.lerp(pedra, smooth(0.95, 1.5, inc));
        return cor.multiplyScalar(0.95 + hash(i * 2 + q, j, 9) * 0.08);
      };
      void m;
      b.tri(a, d, c, t(0, 0, h[0]), t(0, 1, h[2]), t(0, 2, h[1]), w); b.tri(c, d, e, t(1, 0, h[1]), t(1, 1, h[2]), t(1, 2, h[3]), w);
      b.camada = 0;
    }
  }
  /** 1 junto ao mar, 0 a mais de 75 m: é onde o chão plano vira areia. */
  private praia(i: number, j: number) {
    const A = this.cid.alturas; let m = 99;
    for (let b = -6; b <= 6; b++) for (let a = -6; a <= 6; a++) { const x = i + a, z = j + b; if (x < 0 || z < 0 || x > TNX || z > TNZ) continue; if (A[z * (TNX + 1) + x] < 0) m = Math.min(m, Math.hypot(a, b)); }
    return 1 - smooth(4.4, 6, m);
  }

  private fita(v: Via, em: (x: number, z: number) => Blocos, l0: number, l1: number, dy: number, cor: THREE.Color, s0 = 0, s1 = v.len, passo = 8, cam = 0) {
    const n = Math.max(1, Math.round((s1 - s0) / passo));
    let p = this.cid.ponto(v, s0, l0), q = this.cid.ponto(v, s0, l1);
    for (let i = 1; i <= n; i++) {
      const s = s0 + ((s1 - s0) * i) / n, p2 = this.cid.ponto(v, s, l0), q2 = this.cid.ponto(v, s, l1);
      const b = em(p.x, p.z), a = s0 + ((s1 - s0) * (i - 1)) / n; b.camada = cam;
      b.quad([q.x, q.y + dy, q.z], [q2.x, q2.y + dy, q2.z], [p2.x, p2.y + dy, p2.z], [p.x, p.y + dy, p.z], cor, cam ? [a, l1, s, l1, s, l0, a, l0] : undefined); b.camada = 0;
      p = p2; q = q2;
    }
  }

  private ruas(solo: Map<string, Blocos>, luz: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    const cid = this.cid, S = (x: number, z: number) => em(solo, x, z), concreto = C(0xb3b0a8), escuro = C(0x8d8b86);
    for (const v of cid.vias) {
      const m = v.meia, dy = 0.03 + (v.i % 4) * 0.012, ponte = v.tipo === 'ponte' || v.tipo === 'servico';
      this.fita(v, S, -m, m, dy, ponte ? ASFALTO_PONTE : ASFALTO, 0, v.len, 8, T_ASFALTO);
      const ra = cid.raioNo[v.a] + 1, rb = v.len - cid.raioNo[v.b] - 1;
      if (v.tipo === 'avenida' || v.tipo === 'rua' || v.tipo === 'expressa') for (const l of [-1, 1]) { this.fita(v, S, l > 0 ? m : -m - 4.4, l > 0 ? m + 4.4 : -m, 0.1, CALCADA, ra - 4, rb + 4, 8, ORLA.test(v.nome) ? ONDA : PEDRA); }
      // Pintura no chão
      for (const l of [-1, 1]) this.fita(v, S, l * (m - 0.5) - 0.09, l * (m - 0.5) + 0.09, dy + 0.02, FAIXA, ra, rb, 16);
      if (v.faixas > 1) for (const l of [-0.28, 0.28]) this.fita(v, S, l - 0.09, l + 0.09, dy + 0.02, AMARELA, ra, rb, 16);
      for (let s = ra + 2; s < rb - 3; s += v.faixas > 1 ? 11 : 8) {
        if (v.faixas === 1) { this.fita(v, S, -0.1, 0.1, dy + 0.02, AMARELA, s, s + 3.6, 4); continue; }
        for (let f = 1; f < v.faixas; f++) for (const l of [-1, 1]) { const o = l * (f * (m - 0.8)) / v.faixas; this.fita(v, S, o - 0.09, o + 0.09, dy + 0.02, FAIXA, s, s + 4.2, 5); }
      }
      if (rb - ra > 30 && !ponte && v.tipo !== 'tunel') for (const e of [ra + 1, rb - 4]) for (let o = -m + 1.4; o < m - 1; o += 1.5) this.fita(v, S, o, o + 0.75, dy + 0.02, FAIXA, e, e + 3, 4);
      if (v.tipo === 'serra') for (let s = ra; s < rb; s += 22) { const p = cid.ponto(v, s, m + 0.9); S(p.x, p.z).caixa(p.x, p.y, p.z, 0.18, 0.9, 0.18, 0xe8e4da); }
      if (ponte) this.obraPonte(v, S, concreto, escuro);
      if (v.tipo === 'tunel') this.obraTunel(v, S, (x, z) => em(luz, x, z));
    }
    // Miolo dos cruzamentos
    for (const id in cid.ligacoes) {
      const l = cid.ligacoes[id]; if (!l.length) continue;
      const v = cid.vias[l[0].via], p = cid.ponto(v, v.a === id ? 0 : v.len), r = cid.raioNo[id] * (l.length > 1 ? 1.04 : 1), b = S(p.x, p.z), n = 18; b.camada = T_ASFALTO;
      for (let i = 0; i < n; i++) { const a = (i / n) * 6.2832, c = ((i + 1) / n) * 6.2832; b.tri([p.x, p.y + 0.085, p.z], [p.x + Math.sin(a) * r, p.y + 0.085, p.z + Math.cos(a) * r], [p.x + Math.sin(c) * r, p.y + 0.085, p.z + Math.cos(c) * r], ASFALTO); }
      b.camada = 0;
    }
  }

  private obraPonte(v: Via, S: (x: number, z: number) => Blocos, concreto: THREE.Color, escuro: THREE.Color) {
    const m = v.meia + 0.55, f = (s: number, l: number, dy: number) => { const p = this.cid.ponto(v, s, l); return [p.x, p.y + dy, p.z]; }, alta = v.tipo === 'ponte', e = alta ? 2.4 : 1;
    for (let s = 0; s < v.len - 0.1; s += 8) {
      const t = Math.min(v.len, s + 8), b = S(f(s, 0, 0)[0], f(s, 0, 0)[2]); b.camada = CONCRETO;
      b.quad(f(s, m, 0.05), f(t, m, 0.05), f(t, m, -e), f(s, m, -e), concreto); b.quad(f(t, -m, 0.05), f(s, -m, 0.05), f(s, -m, -e), f(t, -m, -e), concreto);
      b.quad(f(s, m, -e), f(t, m, -e), f(t, -m, -e), f(s, -m, -e), escuro); b.camada = 0;
    }
    for (let s = 24; s < v.len - 10; s += alta ? 58 : 40) {
      const p = this.cid.ponto(v, s), yaw = Math.atan2(p.dx, p.dz), b = S(p.x, p.z), chao = Math.max(-6, this.cid.terreno(p.x, p.z) - 1);
      if (p.y - chao < 6) continue;
      b.camada = CONCRETO;
      if (alta) for (const l of [-9, 9]) { const q = this.cid.ponto(v, s, l); b.caixa(q.x, chao, q.z, 3.2, p.y - e - chao, 4.5, 0xc4c0b6, yaw); }
      b.caixa(p.x, p.y - e - 1.8, p.z, alta ? 27 : 7, 1.8, alta ? 5.5 : 3, 0xb3afa5, yaw);
      if (!alta) b.caixa(p.x, chao, p.z, 2.4, p.y - e - chao, 2.4, 0xc4c0b6, yaw);
      b.camada = 0;
    }
  }

  private obraTunel(v: Via, S: (x: number, z: number) => Blocos, L: (x: number, z: number) => Blocos) {
    const a = this.cid.boca(v, v.a), b = v.len - this.cid.boca(v, v.b), m = v.meia + 0.5, H = 6.6;
    const f = (s: number, l: number, dy: number) => { const p = this.cid.ponto(v, s, l); return [p.x, p.y + dy, p.z]; }, par = C(0x9aa4a8), azul = C(0x3f7f93), teto = C(0x6d7478);
    for (let s = a; s < b - 0.1; s += 8) {
      const t = Math.min(b, s + 8), q = S(f(s, 0, 0)[0], f(s, 0, 0)[2]);
      q.quad(f(t, m, 0), f(s, m, 0), f(s, m, 1.5), f(t, m, 1.5), azul); q.quad(f(s, -m, 0), f(t, -m, 0), f(t, -m, 1.5), f(s, -m, 1.5), azul);
      q.quad(f(t, m, 1.5), f(s, m, 1.5), f(s, m, H - 1), f(t, m, H - 1), par); q.quad(f(s, -m, 1.5), f(t, -m, 1.5), f(t, -m, H - 1), f(s, -m, H - 1), par);
      q.quad(f(t, m, H - 1), f(s, m, H - 1), f(s, m - 2, H), f(t, m - 2, H), par); q.quad(f(s, -m, H - 1), f(t, -m, H - 1), f(t, -m + 2, H), f(s, -m + 2, H), par);
      q.quad(f(t, m - 2, H), f(s, m - 2, H), f(s, -m + 2, H), f(t, -m + 2, H), teto);
      const l = L(f(s, 0, 0)[0], f(s, 0, 0)[2]);
      for (const o of [-3.4, 3.4]) l.quad(f(t - 3, o + 0.3, H - 0.05), f(s, o + 0.3, H - 0.05), f(s, o - 0.3, H - 0.05), f(t - 3, o - 0.3, H - 0.05), C(0xffe2a0));
    }
    // Fachada das bocas
    for (const [s, d] of [[a, -1], [b, 1]] as const) {
      const p = this.cid.ponto(v, s), yaw = Math.atan2(p.dx, p.dz), q = S(p.x, p.z); q.camada = CONCRETO;
      for (const l of [-1, 1]) { const c = this.cid.ponto(v, s + d * 0.4, l * (m + 8)); q.caixa(c.x, p.y - 3, c.z, 16, 13.5, 1.6, 0xd8cfbd, yaw); }
      q.caixa(p.x + p.dx * d * 0.4, p.y + H - 0.1, p.z + p.dz * d * 0.4, m * 2 + 1, 4, 1.6, 0xd8cfbd, yaw); q.camada = 0;
      q.caixa(p.x + p.dx * d * 0.7, p.y + H + 0.9, p.z + p.dz * d * 0.7, m * 1.3, 1.5, 1.6, 0x2c7a4b, yaw);
    }
  }

  private predios(solo: Map<string, Blocos>, pred: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    for (const p of this.cid.predios) {
      const b = em(pred, p.x, p.z), s = em(solo, p.x, p.z), cor = PALETA[p.cor % PALETA.length], loja = [0xf1dcc0, 0xe8cdb2, 0xd9e0cf, 0xd3dce6, 0xf4e2b8][p.cor % 5];
      s.caixa(p.x, p.y, p.z, p.w + 0.3, 4.4, p.d + 0.3, loja, p.yaw);
      s.caixa(p.x, p.y + 4.4, p.z, p.w + 1.7, 0.35, p.d + 1.7, 0xf4efe4, p.yaw);
      // Lojas no térreo, nas quatro faces: cinco metros cada, começando numa loja sorteada.
      const sn = Math.sin(p.yaw), co = Math.cos(p.yaw), branco = 0xffffff; b.camada = LOJA;
      [[1, 0, p.d, p.w], [-1, 0, p.d, p.w], [0, 1, p.w, p.d], [0, -1, p.w, p.d]].forEach(([nx, nz, larg, prof], i) => {
        const n = Math.max(1, Math.round(larg / 5)), e = prof / 2 + 0.19, u = ((p.cor >> i) % 3) / 3, fila = ((p.cor >> (i + 2)) & 1) * 0.5 + 0.5;
        const P = (a: number, y: number) => { const l = nx * e + nz * a, f = nz * e - nx * a; return [p.x + l * co + f * sn, p.y + y, p.z - l * sn + f * co]; };
        b.quad(P(-larg / 2, 0.45), P(larg / 2, 0.45), P(larg / 2, 4.38), P(-larg / 2, 4.38), branco, [u, 0.004 - fila, u + n / 3, 0.004 - fila, u + n / 3, 0.498 - fila, u, 0.498 - fila]);
      });
      b.camada = p.estilo + 1; const du = (p.cor % 97) / 4, dv = Math.floor(p.cor / 10) / 4;
      const h = p.h - 4.4;
      if (p.estilo === 1 && h > 26) { const h1 = Math.round(h * 0.62 / 3.2) * 3.2; b.caixa(p.x, p.y + 4.4, p.z, p.w, h1, p.d, cor, p.yaw, 3.6, 0xb7b2a8, 1, du, dv); b.caixa(p.x, p.y + 4.4 + h1, p.z, p.w * 0.66, h - h1, p.d * 0.66, cor, p.yaw, 3.6, 0xb7b2a8, 1, du, dv); }
      else b.caixa(p.x, p.y + 4.4, p.z, p.w, h, p.d, cor, p.yaw, 3.6, p.estilo === 2 ? 0xc97b5a : 0xb7b2a8, 1, du, dv);
      b.camada = 0;
      const top = p.y + p.h;
      if (p.estilo !== 2) { s.caixa(p.x, top, p.z, p.w * 0.3, 2.4, p.d * 0.25, 0xd9d4c7, p.yaw); if (p.cor % 3 === 0) s.cilindro(p.x + 2, top, p.z + 2, 1.2, 1.2, 2, 0x4c9bd1, 7); }
      else s.caixa(p.x, top, p.z, p.w + 0.9, 1.8, p.d + 0.9, 0xc8694a, p.yaw, 0, 0xc8694a, 0.55);
    }
  }

  private rampas(solo: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    for (const r of this.cid.rampas) {
      const b = em(solo, r.x, r.z), s = Math.sin(r.yaw), c = Math.cos(r.yaw), P = (l: number, f: number, y: number) => [r.x + l * c + f * s, y, r.z - l * s + f * c], w = r.larg / 2, n = r.tipo === 'salto' ? 5 : 1;
      const cor = r.tipo === 'salto' ? C(0xff7a1a) : r.tipo === 'plataforma' ? C(0xa8a7a0) : C(0x8f97a3), Y = (f: number) => r.y0 + (r.y1 - r.y0) * (f / r.comp) + 0.06;
      for (let i = 0; i < n; i++) { const a = (r.comp * i) / n, e = (r.comp * (i + 1)) / n, k = r.tipo === 'salto' && i % 2 ? C(0xfff3dc) : cor; b.quad(P(-w, a, Y(a)), P(-w, e, Y(e)), P(w, e, Y(e)), P(w, a, Y(a)), k); b.quad(P(w, a, Y(a) - 0.3), P(w, e, Y(e) - 0.3), P(-w, e, Y(e) - 0.3), P(-w, a, Y(a) - 0.3), C(0x6b6f78)); }
      for (const l of [-w, w]) b.quad(...(l < 0 ? [P(l, 0, Y(0) - 0.3), P(l, r.comp, Y(r.comp) - 0.3), P(l, r.comp, Y(r.comp)), P(l, 0, Y(0))] : [P(l, r.comp, Y(r.comp) - 0.3), P(l, 0, Y(0) - 0.3), P(l, 0, Y(0)), P(l, r.comp, Y(r.comp))]) as [number[], number[], number[], number[]], C(0x3a3d45));
      b.quad(P(-w, r.comp, Y(r.comp) - 0.3), P(w, r.comp, Y(r.comp) - 0.3), P(w, r.comp, Y(r.comp)), P(-w, r.comp, Y(r.comp)), C(0x3a3d45));
      const passo = r.tipo === 'plataforma' ? 9 : 5;
      for (let f = passo; f <= r.comp; f += passo) for (const l of [-w + 0.3, w - 0.3]) { const p = P(l, f - 0.3, 0), g = this.cid.terreno(p[0], p[2]), q = this.cid.chao(p[0], p[2], r.y0 < 9 && r.tipo === 'salto' ? r.y0 + 0.5 : g + 1).y, y = Math.max(-6, Math.min(q, Y(f))); if (Y(f) - y > 0.6) b.caixa(p[0], y, p[2], 0.35, Y(f) - y - 0.2, 0.35, 0x5a5f69, r.yaw); }
    }
  }

  private marcos(solo: Map<string, Blocos>, em: (m: Map<string, Blocos>, x: number, z: number) => Blocos) {
    for (const m of this.cid.marcos) {
      const b = em(solo, m.x, m.z), s = Math.sin(m.yaw), c = Math.cos(m.yaw), P = (l: number, f: number): [number, number] => [m.x + l * c + f * s, m.z - l * s + f * c];
      if (m.tipo === 'igreja') {
        b.caixa(m.x, m.y - 1, m.z, 22, 15, 30, 0xf1e4c8); b.caixa(m.x, m.y + 14, m.z, 23, 1, 31, 0xc9a96a);
        for (const l of [-8, 8]) { b.caixa(m.x + l, m.y + 14, m.z + 12, 5.5, 11, 5.5, 0xf1e4c8); b.cilindro(m.x + l, m.y + 25, m.z + 12, 2.8, 0.1, 5, 0x6fa08b, 8); }
        b.cilindro(m.x, m.y + 15, m.z - 3, 7, 7, 6, 0xf1e4c8, 14); b.bola(m.x, m.y + 21, m.z - 3, 7.2, 0x8fb8a4, 7.5, 14, 6); b.cilindro(m.x, m.y + 28, m.z - 3, 1, 0.8, 4, 0xf1e4c8, 6);
        for (const l of [-6, 0, 6]) b.caixa(m.x + l, m.y, m.z + 15.1, 3, 6.5, 0.4, 0x7a4a2a);
      } else if (m.tipo === 'arcos') {
        for (let i = -7; i <= 7; i++) {
          const l = i * 9 + (i < 0 ? -4.5 : i > 0 ? 4.5 : 0);
          if (i) { const [x, z] = P(-l, 0); b.caixa(x, m.y - 1, z, 2.6, 19, 4, 0xf7f4ea, m.yaw); }
        }
        const [x, z] = P(0, 0); b.caixa(x, m.y + 15.5, z, 138, 3.4, 4.2, 0xf7f4ea, m.yaw); b.caixa(x, m.y + 9.2, z, 138, 1, 4, 0xeae5d6, m.yaw); b.caixa(x, m.y + 18.9, z, 139, 0.6, 5, 0xe2dccb, m.yaw);
      } else if (m.tipo === 'disco') {
        b.cilindro(m.x, m.y - 1, m.z, 4, 3, 9, 0xf2f2ee, 12); b.cilindro(m.x, m.y + 7, m.z, 3, 15, 5, 0xffffff, 22, false); b.cilindro(m.x, m.y + 12, m.z, 15.2, 14.4, 2, 0x35495e, 22, false); b.cilindro(m.x, m.y + 14, m.z, 14.8, 13, 1.6, 0xffffff, 22);
        b.caixa(m.x + 13, m.y + 0.5, m.z + 9, 4, 0.7, 20, 0xe4572e, 0.5);
      } else if (m.tipo === 'guindaste') {
        for (const [l, f] of [[-5, -4], [5, -4], [-5, 4], [5, 4]]) { const [x, z] = P(l, f); b.caixa(x, m.y - 3, z, 1.1, 27, 1.1, 0xf2a71b, m.yaw); }
        b.caixa(m.x, m.y + 23, m.z, 12, 2, 10, 0xf2a71b, m.yaw); const [x, z] = P(0, 14); b.caixa(x, m.y + 25, z, 2, 2, 52, 0xe08e0b, m.yaw); b.caixa(m.x, m.y + 27, m.z, 4, 4, 4, 0x35495e, m.yaw);
        const [u, w] = P(0, 30); b.caixa(u, m.y + 12, w, 0.2, 13, 0.2, 0x333333); b.caixa(u, m.y + 9.4, w, 2.6, 2.6, 6, 0xbc4749, m.yaw + 0.4);
      } else if (m.tipo === 'navio') {
        b.caixa(m.x, -2, m.z, 19, 12.2, 82, 0xb23a48, m.yaw, 0, 0x9a9a94, 1); const [x, z] = P(0, 46); b.caixa(x, -2, z, 13, 12.6, 12, 0xb23a48, m.yaw, 0, 0x9a9a94, 1.2);
        const [u, w] = P(8, -48); b.caixa(u, 8, w, 14, 14, 9, 0xf4f1e8, m.yaw); b.caixa(u, 22, w, 4, 5, 4, 0x35495e, m.yaw);
      } else if (m.tipo === 'barca') {
        b.caixa(m.x, -0.6, m.z, 11, 3.6, 34, 0xf4f1e8, m.yaw); b.caixa(m.x, 3, m.z, 9.5, 3, 28, 0x3f88c5, m.yaw); b.caixa(m.x, 6, m.z, 6, 2.4, 9, 0xf4f1e8, m.yaw);
      } else if (m.tipo === 'garagem') {
        for (let y = 4; y < 12; y += 4.6) { const [x, z] = P(0, 21); b.caixa(x, m.y + y, z, 36, 0.6, 42, 0xb8b4aa, m.yaw); b.caixa(x, m.y + y + 0.6, z, 36.6, 0.8, 42.6, 0xe9c46a, m.yaw); }
      }
    }
    for (const s of this.cid.servicos) {
      const b = em(solo, s.x, s.z), cor = { oficina: 0x2a9d8f, posto: 0xe63946, pintura: 0x9b5de5, ferrovelho: 0x8d6e4a }[s.tipo], sn = Math.sin(s.yaw), c = Math.cos(s.yaw);
      for (const l of [-4.4, 4.4]) for (const f of [-5, 5]) b.caixa(s.x + l * c + f * sn, s.y - 0.5, s.z - l * sn + f * c, 0.6, 6, 0.6, 0xf4f1e8, s.yaw);
      b.caixa(s.x, s.y + 5.4, s.z, 10.4, 1.5, 12, cor, s.yaw); b.caixa(s.x, s.y + 6.9, s.z, 9, 0.4, 10.4, 0xffffff, s.yaw);
      b.quad(...([[-4, -5], [-4, 5], [4, 5], [4, -5]].map(([l, f]) => [s.x + l * c + f * sn, s.y + 0.13, s.z - l * sn + f * c]) as [number[], number[], number[], number[]]), C(cor));
      const b2 = s.tipo === 'oficina' ? [[0, 0, 1, 2.6], [0, 0, 2.6, 1]] : s.tipo === 'posto' ? [[0, 0, 1.6, 2.4]] : s.tipo === 'pintura' ? [[-1, 0, 0.8, 2], [0, 0, 0.8, 2.4], [1, 0, 0.8, 2]] : [[0, 0, 2.6, 0.8], [0.4, 0.9, 1.4, 0.8]];
      b2.forEach(([l, y, w, h], i) => b.caixa(s.x + l * c, s.y + 8.4 + y + (s.tipo === 'oficina' && i ? 0.8 : 0) - (s.tipo === 'oficina' ? 0.6 : 0), s.z - l * sn, w, h, 0.7, s.tipo === 'pintura' ? [0xffd166, 0x06d6a0, 0xef476f][i] : cor, s.yaw));
    }
  }

  // ------------------------------------------------------------ o que quebra
  private objetos() {
    const G = {} as Record<TipoObj, THREE.BufferGeometry>;
    const faz = (t: TipoObj, f: (b: Blocos) => void) => { const b = new Blocos(); f(b); G[t] = b.geo(); };
    faz('poste', (b) => { b.cilindro(0, 0, 0, 0.16, 0.1, 8.4, 0x5d6b78, 6); b.caixa(1.3, 8.1, 0, 2.8, 0.14, 0.16, 0x5d6b78); b.caixa(2.5, 7.95, 0, 0.9, 0.18, 0.4, 0xfff1c4); });
    faz('arvore', (b) => { b.cilindro(0, 0, 0, 0.24, 0.16, 2.6, 0x8a5a3b, 6, false); b.bola(0, 4, 0, 1.9, 0x5aa84f, 1.7, 7, 4); b.bola(0.9, 5, 0.5, 1.3, 0x74bf5a, 1.1, 6, 3); b.bola(-0.8, 4.9, -0.5, 1.2, 0x4c9a48, 1.05, 6, 3); });
    faz('palmeira', (b) => { b.cilindro(0, 0, 0, 0.24, 0.13, 8, 0xb08a5e, 6, false); for (let i = 0; i < 7; i++) { const a = (i / 7) * 6.2832, s = Math.sin(a), c = Math.cos(a), P = (r: number, l: number, y: number) => [s * r + c * l, y, c * r - s * l]; for (const [r0, r1, y0, y1, w0, w1] of [[0, 1.6, 8, 8.5, 0.12, 0.42], [1.6, 3.2, 8.5, 7.3, 0.42, 0.05]]) { b.quad(P(r0, -w0, y0), P(r0, w0, y0), P(r1, w1, y1), P(r1, -w1, y1), 0x4fa65a); b.quad(P(r1, -w1, y1), P(r1, w1, y1), P(r0, w0, y0), P(r0, -w0, y0), 0x3f8f4d); } } b.bola(0, 7.9, 0, 0.34, 0x7a5230, 0.3, 5, 3); });
    faz('quiosque', (b) => { b.caixa(0, 0, 0, 2.6, 1.1, 2.6, 0xffffff); b.caixa(0, 1.1, 0, 2.8, 0.12, 2.8, 0xe9c46a); for (const x of [-1.1, 1.1]) for (const z of [-1.1, 1.1]) b.caixa(x, 1.2, z, 0.1, 1.2, 0.1, 0xffffff); for (let i = 0; i < 8; i++) { const a = (i / 8) * 6.2832, c = ((i + 1) / 8) * 6.2832; b.tri([Math.sin(a) * 2.3, 2.3, Math.cos(a) * 2.3], [Math.sin(c) * 2.3, 2.3, Math.cos(c) * 2.3], [0, 3.3, 0], C(i % 2 ? 0xffffff : 0xe63946)); } });
    faz('cone', (b) => { b.caixa(0, 0, 0, 0.5, 0.06, 0.5, 0xff7a1a); b.cilindro(0, 0.06, 0, 0.18, 0.04, 0.7, 0xff7a1a, 8); });
    faz('lixeira', (b) => { b.caixa(0, 0, 0, 0.8, 1.1, 0.8, 0xf28f3b); b.caixa(0, 1.1, 0, 0.9, 0.14, 0.9, 0x5b6770); });
    faz('barril', (b) => b.cilindro(0, 0, 0, 0.35, 0.35, 1, 0xe63946, 9));
    faz('conteiner', (b) => { b.caixa(0, 0, 0, 2.5, 2.6, 6, 0xffffff); });
    faz('cabine', (b) => { b.caixa(0, 0, 0, 1.6, 1, 2.6, 0x3f88c5); b.caixa(0, 1, 0, 1.4, 1.3, 2.4, 0xbfe3f2); b.caixa(0, 2.3, 0, 7.2, 0.4, 5, 0xffd166); });
    faz('placa', (b) => {
      for (const x of [-1.5, 1.5]) b.caixa(x, -1.2, 0, 0.18, 1.6, 0.18, 0x5a5f69);
      b.caixa(0, 0.2, 0, 4.1, 4.1, 0.2, 0xfff6e0); b.camada = CARTAZ;
      for (const f of [1, -1]) b.quad([-1.85 * f, 0.4, 0.12 * f], [1.85 * f, 0.4, 0.12 * f], [1.85 * f, 4.1, 0.12 * f], [-1.85 * f, 4.1, 0.12 * f], 0xffffff, [0.02, 0.98, 0.98, 0.98, 0.98, 0.02, 0.02, 0.02]);
      b.camada = 0;
    });
    faz('portao', (b) => { for (const x of [-1.8, 1.8]) b.caixa(x, 0, 0, 0.2, 1.7, 0.2, 0xffc300); for (const y of [0.35, 0.85, 1.35]) b.caixa(0, y, 0, 3.6, 0.2, 0.1, y === 0.85 ? 0x222222 : 0xffc300); });
    const por = new Map<string, Objeto[]>();
    for (const o of this.cid.objetos) { const k = `${Math.floor(o.x / BL)},${Math.floor(o.z / BL)}|${o.tipo}`, l = por.get(k); if (l) l.push(o); else por.set(k, [o]); }
    const M = new THREE.Matrix4(), q = new THREE.Quaternion(), Y = new THREE.Vector3(0, 1, 0), cor = new THREE.Color();
    for (const [k, l] of por) {
      const [bl, t] = k.split('|'), m = new THREE.InstancedMesh(G[t as TipoObj], this.mat, l.length);
      l.forEach((o, i) => { const e = o.tipo === 'arvore' || o.tipo === 'palmeira' ? 0.85 + hash(o.id, 3) * 0.4 : 1; M.compose(new THREE.Vector3(o.x, o.y - 0.05, o.z), q.setFromAxisAngle(Y, o.yaw), new THREE.Vector3(e, e, e)); m.setMatrixAt(i, M); if (o.tipo === 'conteiner') m.setColorAt(i, cor.set([0xe76f51, 0x2a9d8f, 0x457b9d, 0xe9c46a][o.id % 4])); this.inst.set(o.id, { m, i, base: M.clone() }); });
      m.computeBoundingSphere(); m.receiveShadow = true; m.castShadow = t !== 'cone' && t !== 'lixeira';
      this.poe(bl, m, t === 'placa' || t === 'conteiner' || t === 'cabine' ? 'longe' : 'perto');
    }
  }
  private railes() {
    const b = new Blocos(); b.caixa(0, 0, 0, 0.45, 0.62, 1, 0xd9d5ca, 0, 0, 0xe9e6dc, 1); b.caixa(0, 0.62, 0, 0.26, 0.42, 1, 0xefece2);
    const g = b.geo(), por = new Map<string, typeof this.cid.paredes>(), M = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler();
    for (const p of this.cid.paredes) if (p.quebra) { const k = `${Math.floor((p.ax + p.bx) / 2 / BL)},${Math.floor((p.az + p.bz) / 2 / BL)}`, l = por.get(k); if (l) l.push(p); else por.set(k, [p]); }
    for (const [k, l] of por) {
      const m = new THREE.InstancedMesh(g, this.mat, l.length);
      l.forEach((p, i) => {
        const x = (p.ax + p.bx) / 2, z = (p.az + p.bz) / 2, len = Math.hypot(p.bx - p.ax, p.bz - p.az), ya = this.cid.chao(p.ax, p.az, p.y1).y, yb = this.cid.chao(p.bx, p.bz, p.y1).y, y0 = Math.abs(ya - p.y1) < 5 ? ya : p.y0 + 1, y1 = Math.abs(yb - p.y1) < 5 ? yb : p.y0 + 1;
        M.compose(new THREE.Vector3(x, (y0 + y1) / 2, z), q.setFromEuler(e.set(-Math.atan2(y1 - y0, len), Math.atan2(p.bx - p.ax, p.bz - p.az), 0, 'YXZ')), new THREE.Vector3(1, 1, len + 0.15));
        m.setMatrixAt(i, M); this.muretas.set(p.id, { m, i, base: M.clone() });
      });
      m.computeBoundingSphere(); m.receiveShadow = true;
      this.poe(k, m, 'longe');
    }
  }

  private mar() {
    const pos: number[] = [], A = this.cid.alturas, P = 4;
    for (let j = 0; j < TNZ; j += P) for (let i = 0; i < TNX; i += P) {
      let mar = false;
      for (let b = 0; b <= P; b++) for (let a = 0; a <= P; a++) if (A[Math.min(TNZ, j + b) * (TNX + 1) + Math.min(TNX, i + a)] < 0.4) mar = true;
      if (mar) { const x = TX0 + i * CEL, z = TZ0 + j * CEL, e = P * CEL; pos.push(x, 0, z, x, 0, z + e, x + e, 0, z, x + e, 0, z, x, 0, z + e, x + e, 0, z + e); }
    }
    // Mar até o horizonte.
    const F = 9000, x0 = TX0, z0 = TZ0, x1 = TX0 + TNX * CEL, z1 = TZ0 + TNZ * CEL + 24;
    for (const [a, b, c, d] of [[-F, -F, F, z0], [-F, z1, F, F], [-F, z0, x0, z1], [x1, z0, F, z1]]) pos.push(a, -0.05, b, a, -0.05, d, c, -0.05, b, c, -0.05, b, a, -0.05, d, c, -0.05, d);
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    this.matAgua = new THREE.ShaderMaterial({
      uniforms: { t: { value: 0 }, ceu: { value: C(0xffe3bd) }, fundo: { value: C(0x1c93ab) }, raso: { value: C(0x4fd0c4) }, sol: { value: new THREE.Vector3(0.5, 0.45, 0.3).normalize() }, neb: { value: C(0xffdcb8) }, dist: { value: new THREE.Vector2(500, 2600) } },
      vertexShader: 'varying vec3 w; void main(){ w=(modelMatrix*vec4(position,1.)).xyz; gl_Position=projectionMatrix*viewMatrix*vec4(w,1.); }',
      fragmentShader: `varying vec3 w; uniform float t; uniform vec3 ceu,fundo,raso,sol,neb; uniform vec2 dist;
        void main(){ vec3 v=cameraPosition-w; float d=length(v); v/=d; vec2 p=w.xz;
          float a=sin(p.x*.13+t*1.1)+sin(p.y*.17-t*.9)+sin((p.x+p.y)*.31+t*1.7)*.6, b=cos(p.x*.19-t*1.3)+cos(p.y*.11+t)+cos((p.x-p.y)*.27-t*1.5)*.6;
          vec3 n=normalize(vec3(a*.055,1.,b*.055)); float f=pow(1.-max(dot(n,v),0.),3.);
          vec3 c=mix(mix(fundo,raso,.35+.18*a*.4),ceu,f*.75); float s=pow(max(dot(reflect(-v,n),sol),0.),90.);
          c+=vec3(1.,.85,.6)*step(.45,s)*.7; c+=step(1.95,a*.75+b*.55)*.12;
          gl_FragColor=vec4(c,1.);
          #include <tonemapping_fragment>
          #include <colorspace_fragment>
          gl_FragColor.rgb=mix(gl_FragColor.rgb,linearToOutputTexel(vec4(neb,1.)).rgb,smoothstep(dist.x,dist.y,d));
        }`,
    });
    this.agua = new THREE.Mesh(g, this.matAgua);
    this.agua.frustumCulled = false;
    this.raiz.add(this.agua);
  }

  esconde(id: number) { this.troca(this.inst.get(id), false); }
  escondeMureta(id: number) { this.troca(this.muretas.get(id), false); }
  /** Refaz o que quebrou. Placas e portões já achados podem ficar de fora. */
  refaz(fora: Set<number> = new Set()) { for (const [id, a] of this.inst) this.troca(a, !fora.has(id)); for (const [id, a] of this.muretas) this.troca(a, !quebradas.has(id)); }
  private troca(a: { m: THREE.InstancedMesh; i: number; base: THREE.Matrix4 } | undefined, mostra: boolean) { if (!a) return; a.m.setMatrixAt(a.i, mostra ? a.base : ZERO); a.m.instanceMatrix.needsUpdate = true; }

  ambiente(noite: boolean, neblina: THREE.Color, perto: number, longe: number, ceu: THREE.Color) {
    const u = this.matAgua.uniforms;
    u.neb.value.copy(neblina); u.dist.value.set(perto, longe); u.ceu.value.copy(ceu);
    u.fundo.value.set(noite ? 0x0c2f4a : 0x1c93ab); u.raso.value.set(noite ? 0x164a63 : 0x4fd0c4);
    luzNoite(noite);
  }

  atualiza(cam: THREE.Vector3, t: number) {
    this.matAgua.uniforms.t.value = t;
    for (const b of this.blocos.values()) {
      const d = Math.hypot(b.x - cam.x, b.z - cam.z);
      b.g.visible = d < this.alcance + BL * 0.7;
      const p = d < 430 + BL * 0.5;
      for (const o of b.perto) o.visible = p;
    }
    void this.luzes;
  }
}
const ZERO = new THREE.Matrix4().makeScale(0, 0, 0);
