import * as THREE from 'three';
import type { V3 } from '../core/util.ts';
import type { TipoObj } from '../city/cidade.ts';

interface Part { x: number; y: number; z: number; vx: number; vy: number; vz: number; g: number; t: number; vida: number; r0: number; r1: number; c0: THREE.Color; c1: THREE.Color; giro: number; estica: number; chao: number }
const cor = (h: number) => new THREE.Color(h), FUMO = cor(0xe9e6e0), FUMO2 = cor(0x9d9a98), PRETO = cor(0x3a3634), FOGO = cor(0xffd447), LARANJA = cor(0xff6a13), POEIRA = cor(0xd8bd8e), AGUA = cor(0xd6f4f7), FAISCA = cor(0xffe08a), VIDRO = cor(0xbfe9f5);

class Lote {
  m: THREE.InstancedMesh; l: Part[] = [];
  private M = new THREE.Matrix4(); private Q = new THREE.Quaternion(); private E = new THREE.Euler(); private P = new THREE.Vector3(); private S = new THREE.Vector3(); private C = new THREE.Color(); private F = new THREE.Vector3(0, 0, 1); private D = new THREE.Vector3();
  private max: number;
  constructor(g: THREE.BufferGeometry, mat: THREE.Material, max: number) { this.max = max; this.m = new THREE.InstancedMesh(g, mat, max); this.m.frustumCulled = false; this.m.count = 0; this.m.setColorAt(0, this.C.set(1, 1, 1)); this.m.instanceMatrix.setUsage(THREE.DynamicDrawUsage); }
  poe(p: Part) { if (this.l.length >= this.max) this.l.shift(); this.l.push(p); }
  passo(dt: number) {
    let n = 0;
    for (const p of this.l) {
      p.t += dt; if (p.t >= p.vida) continue;
      p.vy += p.g * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
      if (p.y < p.chao) { p.y = p.chao; p.vy *= -0.4; p.vx *= 0.7; p.vz *= 0.7; }
      this.l[n++] = p;
    }
    this.l.length = n;
    this.l.forEach((p, i) => {
      const k = p.t / p.vida, r = (p.r0 + (p.r1 - p.r0) * Math.sqrt(k)) * (k > 0.6 ? 1 - (k - 0.6) / 0.4 : 1);
      if (p.estica) { this.D.set(p.vx, p.vy, p.vz); const v = this.D.length() || 1; this.Q.setFromUnitVectors(this.F, this.D.divideScalar(v)); this.S.set(r, r, r + v * p.estica); }
      else { this.Q.setFromEuler(this.E.set(p.giro * p.t, p.giro * 0.7 * p.t, 0)); this.S.set(r, r, r); }
      this.m.setMatrixAt(i, this.M.compose(this.P.set(p.x, p.y, p.z), this.Q, this.S));
      this.m.setColorAt(i, this.C.copy(p.c0).lerp(p.c1, k));
    });
    this.m.count = n; this.m.instanceMatrix.needsUpdate = true; if (this.m.instanceColor) this.m.instanceColor.needsUpdate = true;
  }
}

/** Fumaça em bolotas, faíscas, vidro em cubinhos, explosões e marcas de pneu. */
export class Efeitos {
  raiz = new THREE.Group();
  private bola = new Lote(new THREE.IcosahedronGeometry(1, 1), new THREE.MeshLambertMaterial(), 420);
  private brilho = new Lote(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ toneMapped: false }), 460);
  private cubo = new Lote(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshLambertMaterial(), 420);
  private clarao: { m: THREE.Mesh; t: number; r: number }[] = [];
  private marcas: THREE.Mesh; private mPos: Float32Array; private mi = 0; private antes = new Map<number, number[]>();
  private riscos: THREE.InstancedMesh; private R = Array.from({ length: 46 }, () => ({ a: Math.random() * 6.28, r: 3 + Math.random() * 7, z: Math.random() }));
  intenso = 1;

  constructor() {
    this.raiz.add(this.bola.m, this.brilho.m, this.cubo.m);
    this.mPos = new Float32Array(900 * 18);
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(this.mPos, 3).setUsage(THREE.DynamicDrawUsage));
    this.marcas = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ color: 0x17181c, transparent: true, opacity: 0.42, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3, side: THREE.DoubleSide }));
    this.marcas.frustumCulled = false;
    this.riscos = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.28, depthWrite: false }), 46);
    this.riscos.frustumCulled = false; this.riscos.visible = false;
    this.raiz.add(this.marcas, this.riscos);
  }
  private p(x: number, y: number, z: number, v: number, o: Partial<Part>): Part { const r = () => (Math.random() - 0.5) * 2 * v; return { x, y, z, vx: r(), vy: Math.random() * v, vz: r(), g: 0, t: 0, vida: 1, r0: 0.3, r1: 1, c0: FUMO, c1: FUMO2, giro: Math.random() * 4, estica: 0, chao: -99, ...o }; }

  faisca(p: V3, n: number, vel: V3 = [0, 0, 0]) { for (let i = 0; i < n * this.intenso; i++) { const a = this.p(p[0], p[1], p[2], 9, { g: -22, vida: 0.25 + Math.random() * 0.45, r0: 0.05, r1: 0.03, c0: FAISCA, c1: LARANJA, estica: 0.035, chao: p[1] - 1 }); a.vx += vel[0] * 0.45; a.vz += vel[2] * 0.45; this.brilho.poe(a); } }
  vidro(p: V3) { for (let i = 0; i < 24 * this.intenso; i++) this.cubo.poe(this.p(p[0], p[1], p[2], 7, { g: -20, vida: 1.2 + Math.random(), r0: 0.1, r1: 0.08, c0: VIDRO, c1: VIDRO, giro: 9, chao: p[1] - 1.1 })); }
  batida(p: V3, f: number) {
    const n = Math.min(14, f * 0.6);
    this.faisca(p, n * 1.6);
    for (let i = 0; i < n * this.intenso; i++) this.bola.poe(this.p(p[0], p[1], p[2], 5, { vida: 0.6 + Math.random() * 0.7, r0: 0.25, r1: 0.75 + f * 0.008 }));
    for (let i = 0; i < n * this.intenso; i++) this.cubo.poe(this.p(p[0], p[1], p[2], 9, { g: -22, vida: 1.6, r0: 0.16, r1: 0.12, c0: PRETO, c1: FUMO2, giro: 10, chao: p[1] - 0.6 }));
  }
  explosao(p: V3, r: number) {
    const m = new THREE.Mesh(new THREE.IcosahedronGeometry(1, 2), new THREE.MeshBasicMaterial({ color: 0xfff2b0, transparent: true, toneMapped: false })); m.position.set(...p); this.raiz.add(m); this.clarao.push({ m, t: 0, r: r * 0.42 });
    for (let i = 0; i < 34 * this.intenso; i++) this.brilho.poe(this.p(p[0], p[1] + 1, p[2], 11, { g: 3, vida: 0.45 + Math.random() * 0.5, r0: 1.4, r1: 2.6, c0: FOGO, c1: LARANJA }));
    for (let i = 0; i < 30 * this.intenso; i++) this.bola.poe(this.p(p[0], p[1] + 1.5, p[2], 7, { g: 4, vida: 1.2 + Math.random() * 1.3, r0: 1, r1: 3.4, c0: LARANJA, c1: PRETO }));
    this.faisca(p, 46);
  }
  agua(p: V3) { for (let i = 0; i < 50 * this.intenso; i++) { const a = this.p(p[0], 0.2, p[2], 6, { g: -18, vida: 1 + Math.random() * 0.8, r0: 0.5, r1: 1.3, c0: AGUA, c1: AGUA }); a.vy = 6 + Math.random() * 14; this.bola.poe(a); } }
  fumaPneu(p: V3, terra: boolean) { this.bola.poe(this.p(p[0], p[1] + 0.2, p[2], 1.4, { g: 1.5, vida: 0.7 + Math.random() * 0.5, r0: 0.25, r1: 1.25, c0: terra ? POEIRA : FUMO, c1: terra ? POEIRA : FUMO })); }
  fumaca(p: V3, preta: boolean) { this.bola.poe(this.p(p[0], p[1] + 0.9, p[2], 0.8, { g: 4.5, vida: 0.95, r0: 0.16, r1: 0.6, c0: preta ? PRETO : FUMO2, c1: FUMO2 })); }
  chama(p: V3, v: V3) { for (let i = 0; i < 2; i++) { const a = this.p(p[0], p[1], p[2], 1.2, { vida: 0.13, r0: 0.24, r1: 0.08, c0: cor(0x7fd8ff), c1: cor(0xff8a1f), estica: 0.012 }); a.vx += v[0]; a.vy += v[1]; a.vz += v[2]; this.brilho.poe(a); } }
  objeto(t: TipoObj, p: V3, v: V3) {
    const C: Record<TipoObj, number[]> = { poste: [0x5d6b78, 0xfff1c4], arvore: [0x5aa84f, 0x74bf5a, 0x8a5a3b], palmeira: [0x4fa65a, 0xb08a5e], quiosque: [0xffffff, 0xe63946, 0x9be564], cone: [0xff7a1a], placa: [0xd7263d, 0xfff6e0, 0xffb703], portao: [0xffc300, 0x222222], lixeira: [0xf28f3b, 0xd8f3dc, 0x5b6770], conteiner: [0xe76f51, 0xdddddd], cabine: [0x3f88c5, 0xbfe3f2, 0xffd166], barril: [0xe63946] };
    const n = t === 'placa' || t === 'quiosque' || t === 'cabine' ? 34 : 18;
    for (let i = 0; i < n * this.intenso; i++) { const c = cor(C[t][i % C[t].length]), a = this.p(p[0], p[1] + Math.random() * (t === 'placa' ? 2.5 : 2), p[2], 6, { g: -18, vida: 1.1 + Math.random(), r0: 0.18 + Math.random() * 0.3, r1: 0.15, c0: c, c1: c, giro: 12, chao: p[1] }); a.vx += v[0] * 0.7; a.vz += v[2] * 0.7; this.cubo.poe(a); }
  }
  /** O que o caminhão levava: galinhas de borracha, melancias ou colchões. */
  carga(p: V3, v: V3, q: number) {
    const C = [[0xffd21f, 0xffd21f, 0xff5a36], [0x3f9b4b, 0x2f7d3b, 0xff5d5d], [0xf4f7fb, 0x8fc1ea, 0xf4f7fb]][q];
    for (let i = 0; i < 46 * this.intenso; i++) { const c = cor(C[i % 3]), a = this.p(p[0], p[1], p[2], 7, { g: -17, vida: 3 + Math.random() * 2, r0: q === 2 ? 0.75 : 0.36, r1: q === 2 ? 0.75 : 0.34, c0: c, c1: c, giro: 5, chao: p[1] - 1.75 }); a.vx += v[0] * 0.6; a.vz += v[2] * 0.6; (q === 1 ? this.bola : this.cubo).poe(a); }
  }
  /** Marca de pneu: liga o ponto anterior ao atual. */
  marca(id: number, x: number, y: number, z: number, dx: number, dz: number) {
    const w = 0.13, a = [x - dz * w, y + 0.12, z + dx * w, x + dz * w, y + 0.12, z - dx * w], b = this.antes.get(id);
    this.antes.set(id, a);
    if (!b || Math.hypot(b[0] - a[0], b[2] - a[2]) > 4) return;
    this.mPos.set([...b, a[0], a[1], a[2], b[3], b[4], b[5], a[3], a[4], a[5], a[0], a[1], a[2]], this.mi * 18);
    this.mi = (this.mi + 1) % 900;
    this.marcas.geometry.attributes.position.needsUpdate = true;
  }
  semMarca(id: number) { this.antes.delete(id); }

  passo(dt: number, cam: THREE.PerspectiveCamera, vento: number) {
    this.bola.passo(dt); this.brilho.passo(dt); this.cubo.passo(dt);
    this.clarao = this.clarao.filter((c) => { c.t += dt; const k = c.t / 0.28; if (k >= 1) { c.m.removeFromParent(); (c.m.material as THREE.Material).dispose(); c.m.geometry.dispose(); return false; } c.m.scale.setScalar(c.r * (0.3 + k)); (c.m.material as THREE.MeshBasicMaterial).opacity = 1 - k; return true; });
    this.riscos.visible = vento > 0.05;
    if (this.riscos.visible) {
      const M = new THREE.Matrix4(), P = new THREE.Vector3(), S = new THREE.Vector3();
      (this.riscos.material as THREE.MeshBasicMaterial).opacity = vento * 0.34;
      this.R.forEach((r, i) => { r.z -= dt * (1.1 + vento * 2); if (r.z < 0) { r.z += 1; r.a = Math.random() * 6.28; r.r = 3 + Math.random() * 7; } P.set(Math.sin(r.a) * r.r, Math.cos(r.a) * r.r * 0.7, -4 - r.z * 40).applyMatrix4(cam.matrixWorld); this.riscos.setMatrixAt(i, M.compose(P, cam.quaternion, S.set(0.025, 0.025, 3 + vento * 6))); });
      this.riscos.instanceMatrix.needsUpdate = true;
    }
  }
  limpa() { this.bola.l.length = this.brilho.l.length = this.cubo.l.length = 0; this.mPos.fill(0); this.antes.clear(); this.marcas.geometry.attributes.position.needsUpdate = true; }
}
