import * as THREE from 'three';
import { hash } from '../core/util.ts';
import { CEL, type Cidade, type Modelo, type Objeto, type Parede, type TipoObj } from '../city/cidade.ts';
import type { Planta } from '../city/ruas.ts';
import { quebradas } from '../drive/veiculo.ts';
import { Blocos, geoDe } from './blocos.ts';
import { BL, chaveBloco, Fabrica, type Pecas } from './fabrica.ts';
import { CARTAZ, CONTEINER, FOLHA, luzNoite, texturizaChao, texturizaPredio } from './texturas.ts';

const C = (h: number) => new THREE.Color(h);
interface Bloco { g: THREE.Group; placas: THREE.Mesh[]; perto: THREE.Object3D[]; miudos: THREE.Object3D[]; x: number; z: number; objetos: number[]; railes: number[] }

let adiantado: Worker | null = null;
const contrata = () => new Worker(new URL('./fabrica.worker.ts', import.meta.url), { type: 'module' });
/** Põe o segundo processo para trabalhar já, enquanto a página calcula a mesma cidade: juntos, a abertura leva quase metade do tempo. */
export function adianta(mapa: Planta) { try { adiantado = contrata(); adiantado.postMessage({ mapa }); } catch { adiantado = null; } }

/** Mostra a cidade. Na baía tudo é montado no começo; num mapa grande, só os quarteirões em volta da câmera existem. */
export class CidadeMalha {
  raiz = new THREE.Group();
  private blocos = new Map<string, Bloco>();
  private mat = texturizaChao(new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide }));
  private matPredio = texturizaPredio(new THREE.MeshLambertMaterial({ vertexColors: true }));
  private matLuz = new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.DoubleSide });
  /** Placas de atalho e de rampa: acesas e piscando, de dia e de noite. */
  private matSinal = new THREE.MeshBasicMaterial({ vertexColors: true, toneMapped: false });
  private inst = new Map<number, { m: THREE.InstancedMesh; i: number; base: THREE.Matrix4 }>();
  private muretas = new Map<number, { m: THREE.InstancedMesh; i: number; base: THREE.Matrix4 }>();
  /** O que está quebrado agora, para o quarteirão que voltar a ser montado já aparecer assim. */
  private sumidos = new Set<number>();
  private G = {} as Record<TipoObj, THREE.BufferGeometry>; private gRaile!: THREE.BufferGeometry;
  private placaDe = new Map<string, Modelo[]>(); private objDe = new Map<string, Objeto[]>(); private raiDe = new Map<string, Parede[]>();
  agua!: THREE.Mesh;
  private matAgua!: THREE.ShaderMaterial;
  private cid: Cidade;
  alcance = 1500;
  // carga por pedaços
  private todas: { k: string; x: number; z: number }[] = [];
  private pedidos = new Set<string>(); private chegou: { k: string; p: Pecas }[] = [];
  private operario: Worker | null = null; private fab: Fabrica | null = null;

  constructor(cid: Cidade) {
    this.cid = cid;
    const junta = <T>(m: Map<string, T[]>, k: string, v: T) => { const l = m.get(k); if (l) l.push(v); else m.set(k, [v]); };
    for (const o of cid.objetos) junta(this.objDe, chaveBloco(o.x, o.z), o);
    for (const m of cid.modelos) if (m.placa && m.nome) junta(this.placaDe, chaveBloco(m.x, m.z), m);
    for (const p of cid.paredes) if (p.quebra) junta(this.raiDe, chaveBloco((p.ax + p.bx) / 2, (p.az + p.bz) / 2), p);
    this.formas(); this.mar();
    this.agua.matrixAutoUpdate = false; this.raiz.matrixAutoUpdate = false;
    for (let j = Math.floor(cid.tz0 / BL); j * BL < cid.tz0 + cid.tnz * CEL; j++) for (let i = Math.floor(cid.tx0 / BL); i * BL < cid.tx0 + cid.tnx * CEL; i++) this.todas.push({ k: `${i},${j}`, x: (i + 0.5) * BL, z: (j + 0.5) * BL });
    try {
      const cedo = adiantado; adiantado = null; this.operario = cedo ?? contrata();
      this.operario.onmessage = (e: MessageEvent<{ k: string; p: Pecas }>) => this.chegou.push(e.data);
      // Sem o segundo processo, a página monta sozinha, um quarteirão por quadro.
      this.operario.onerror = () => { this.operario = null; this.pedidos.clear(); void this.sozinha(); };
      if (!cedo) this.operario.postMessage({ mapa: cid.mapa });
    } catch { void this.sozinha(); }
  }
  private async sozinha() { const m = await import('./edificios.json'); this.fab ??= new Fabrica(this.cid, m.default); }

  private monta(k: string, p: Pecas) {
    if (this.blocos.has(k)) return;
    const [i, j] = k.split(',').map(Number), b: Bloco = { g: new THREE.Group(), placas: [], perto: [], miudos: [], x: (i + 0.5) * BL, z: (j + 0.5) * BL, objetos: [], railes: [] };
    if (p.solo) { const m = new THREE.Mesh(geoDe(p.solo), this.mat); m.receiveShadow = true; b.g.add(m); }
    if (p.pred) { const m = new THREE.Mesh(geoDe(p.pred), this.matPredio); m.castShadow = m.receiveShadow = true; b.g.add(m); }
    if (p.luz) b.g.add(new THREE.Mesh(geoDe(p.luz), this.matLuz));
    this.objetos(b, this.objDe.get(k) ?? []); this.railes(b, this.raiDe.get(k) ?? []);
    this.letreiros(b, this.placaDe.get(k) ?? []);
    b.g.traverse((o) => { o.matrixAutoUpdate = false; });
    this.blocos.set(k, b); this.raiz.add(b.g);
  }
  private desmonta(k: string) {
    const b = this.blocos.get(k); if (!b) return;
    for (const p of b.placas) { const m = p.material as THREE.MeshBasicMaterial; m.map?.dispose(); m.dispose(); }
    for (const o of b.g.children) { if (o instanceof THREE.InstancedMesh) o.dispose(); else (o as THREE.Mesh).geometry.dispose(); }
    for (const id of b.objetos) this.inst.delete(id); for (const id of b.railes) this.muretas.delete(id);
    b.g.removeFromParent(); this.blocos.delete(k);
  }

  /** Os quarteirões em volta de um ponto já existem? */
  pronto(x: number, z: number, raio: number) { return this.todas.every((t) => this.blocos.has(t.k) || Math.max(Math.abs(t.x - x), Math.abs(t.z - z)) > raio + BL / 2); }

  /** Outro lugar que deve ficar montado, mesmo longe da câmera: no menu, as ruas de onde o passeio começa. */
  guarda: { x: number; z: number } | null = null;
  /** Pede o que falta, do mais perto para o mais longe, põe em cena um por quadro e larga o que ficou para trás. */
  private carrega(cam: THREE.Vector3, tudo: boolean) {
    for (let n = tudo ? 12 : 1; n > 0 && this.chegou.length; n--) { const c = this.chegou.shift()!; this.pedidos.delete(c.k); this.monta(c.k, c.p); }
    // Na neblina se vê pouco, mas a tela de espera pede as ruas até 640 m para cada lado: menos que isto, ela nunca abriria.
    const longe = Math.max(this.alcance, 950) + BL * 0.7, g = this.guarda, falta = this.todas.map((t) => ({ t, d: Math.hypot(t.x - cam.x, t.z - cam.z) })).filter((q) => { if (g && Math.max(Math.abs(q.t.x - g.x), Math.abs(q.t.z - g.z)) < 700 + BL / 2) { q.d += q.d < longe ? 0 : 9999; return !this.blocos.has(q.t.k) && !this.pedidos.has(q.t.k); } if (q.d > longe + BL * 1.2) { this.desmonta(q.t.k); return false; } return q.d < longe && !this.blocos.has(q.t.k) && !this.pedidos.has(q.t.k); });
    if (!falta.length || this.pedidos.size >= 4) return;
    falta.sort((a, b) => a.d - b.d);
    if (this.operario) for (const q of falta.slice(0, 4 - this.pedidos.size)) { this.pedidos.add(q.t.k); this.operario.postMessage({ k: q.t.k }); }
    else if (this.fab) this.monta(falta[0].t.k, this.fab.pecas(falta[0].t.k));
  }

  /** Nome na fachada dos prédios especiais. Só aparece de perto. */
  private letreiros(b: Bloco, l: Modelo[]) {
    for (const m of l) {
      const [alt, larg, frente] = m.placa!, c = document.createElement('canvas'); c.width = 512; c.height = 64; const g = c.getContext('2d')!; let t = 46;
      g.fillStyle = '#17324a'; g.fillRect(0, 0, 512, 64); g.strokeStyle = '#f4efe1'; g.lineWidth = 4; g.strokeRect(5, 5, 502, 54); g.fillStyle = '#fdf8e8'; g.textAlign = 'center'; g.textBaseline = 'middle';
      do g.font = `800 ${t}px "Barlow Condensed"`; while (g.measureText(m.nome).width > 474 && (t -= 2) > 16); g.fillText(m.nome, 256, 34);
      const tx = new THREE.CanvasTexture(c); tx.colorSpace = THREE.SRGBColorSpace; tx.anisotropy = 4; const w = larg * m.sx, p = new THREE.Mesh(new THREE.PlaneGeometry(w, Math.min(w / 8, 1.5)), new THREE.MeshBasicMaterial({ map: tx, toneMapped: false })), f = frente * m.sz + 0.08;
      p.position.set(m.x + Math.sin(m.yaw) * f, m.y + alt * m.sy, m.z + Math.cos(m.yaw) * f); p.rotation.y = m.yaw; p.updateMatrix(); p.visible = false; b.placas.push(p); b.g.add(p);
    }
  }

  // ------------------------------------------------------------ o que quebra
  private formas() {
    const G = this.G;
    const faz = (t: TipoObj, f: (b: Blocos) => void) => { const b = new Blocos(); f(b); G[t] = b.geo(); };
    faz('poste', (b) => { b.cilindro(0, 0, 0, 0.16, 0.1, 8.4, 0x5d6b78, 6); b.caixa(1.3, 8.1, 0, 2.8, 0.14, 0.16, 0x5d6b78); b.caixa(2.5, 7.95, 0, 0.9, 0.18, 0.4, 0xfff1c4); });
// Oiti e mangueira: copa fechada e redonda.
    faz('arvore', (b) => { b.cilindro(0, 0, 0, 0.24, 0.16, 2.5, 0x7d5a40, 5, false); b.camada = FOLHA; b.bola(0, 4.1, 0, 2.1, 0x4f9448, 1.75, 7, 4); b.bola(0.7, 5.2, 0.5, 1.4, 0x64a94f, 1.1, 6, 3); b.camada = 0; });
    // Amendoeira e sibipiruna: copa larga, em andares.
    faz('sombreiro', (b) => { b.cilindro(0, 0, 0, 0.26, 0.15, 5.2, 0x7a5c46, 5, false); b.camada = FOLHA; b.bola(0, 4.2, 0, 3.1, 0x4c8f44, 1.15, 8, 4); b.bola(0.4, 5.5, -0.3, 2, 0x67a94c, 1, 7, 4); b.camada = 0; });
    // Ipês e flamboyants floridos: a cor vem de cada árvore.
    faz('ipe', (b) => { b.cilindro(0, 0, 0, 0.2, 0.12, 3, 0x7a6a60, 5, false); b.camada = FOLHA; b.bola(0, 4.2, 0, 2.1, 0xffffff, 1.4, 7, 4); b.bola(-0.9, 5.1, 0.6, 1.2, 0xffffff, 0.9, 6, 3); b.camada = 0; });
    faz('orelhao', (b) => {
      b.cilindro(0, 0, 0, 0.06, 0.05, 1.3, 0x9aa2a8, 5, false); b.caixa(-0.02, 1.15, 0, 0.16, 0.5, 0.26, 0x2c333a); const n = 8, m = 4, P = (i: number, j: number) => { const a = (i / n) * 4.6 - 2.3 - Math.PI / 2, h = (j / m) * Math.PI * 0.5; return [Math.sin(a) * 0.58 * Math.cos(h) - 0.02, 1.35 + Math.sin(h) * 0.72, Math.cos(a) * 0.58 * Math.cos(h)]; };
      for (let i = 0; i < n; i++) for (let j = 0; j < m; j++) b.quad(P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1), 0xffffff);
      for (let i = 0; i < n; i++) { const a = P(i, 0), c = P(i + 1, 0); b.quad([a[0], 0.95, a[2]], [c[0], 0.95, c[2]], c, a, 0xe8e8e8); }
    });
    // Banca de jornal: caixa de chapa com a frente aberta e as capas penduradas. A frente é +x, o lado da rua.
    faz('banca', (b) => {
      b.caixa(-0.35, 0, 0, 1.7, 2.5, 3.3, 0x6d8a7c); b.caixa(0, 2.5, 0, 2.7, 0.14, 3.6, 0x4d6a5e); b.caixa(0.54, 0.75, 0, 0.1, 1.45, 2.9, 0x2b3136); b.caixa(0.75, 0, 0, 0.5, 0.75, 2.9, 0x8aa396);
      const K = [0xe63946, 0xf4c430, 0x2f6fb0, 0xf2efe6, 0x2a9d8f, 0xf08a24, 0xd9628f]; for (let j = 0; j < 3; j++) for (let i = 0; i < 7; i++) { const z = -1.23 + i * 0.41, y = 0.86 + j * 0.45; b.quad([0.61, y, z + 0.15], [0.61, y, z - 0.15], [0.61, y + 0.38, z - 0.15], [0.61, y + 0.38, z + 0.15], K[(i * 3 + j * 5) % 7]); }
    });
    faz('ponto', (b) => {
      for (const z of [-1.9, 1.9]) b.caixa(-0.7, 0, z, 0.12, 2.5, 0.12, 0x7b858c); b.caixa(-0.1, 2.45, 0, 1.8, 0.22, 4.7, 0x46606e, 0, 0, 0x5d7683); b.caixa(-0.5, 0.42, 0, 0.42, 0.09, 3, 0xb98a5a); for (const z of [-1.1, 1.1]) b.caixa(-0.5, 0, z, 0.1, 0.42, 0.3, 0x7b858c);
      b.caixa(-0.72, 0.55, -1.1, 0.05, 1.5, 1.4, 0xf08a24); b.caixa(0.75, 0, 2.6, 0.09, 2.7, 0.09, 0x4b5560); b.caixa(0.75, 2.15, 2.6, 0.06, 0.75, 0.6, 0x1f5fa8);
    });
    faz('barraca', (b) => { b.cilindro(0, 0, 0, 0.04, 0.03, 2.1, 0xe9e4d8, 4, false); for (let i = 0; i < 8; i++) { const a = (i / 8) * 6.2832, c = ((i + 1) / 8) * 6.2832; b.tri([Math.sin(a) * 1.25, 1.75, Math.cos(a) * 1.25], [Math.sin(c) * 1.25, 1.75, Math.cos(c) * 1.25], [0, 2.3, 0], C(i % 2 ? 0xffffff : 0xb8b8b8)); } b.caixa(1.1, 0.02, 0.5, 0.7, 0.28, 1.5, 0xf6f1e4); });
    faz('palmeira', (b) => { b.cilindro(0, 0, 0, 0.24, 0.13, 8, 0xb08a5e, 6, false); for (let i = 0; i < 7; i++) { const a = (i / 7) * 6.2832, s = Math.sin(a), c = Math.cos(a), P = (r: number, l: number, y: number) => [s * r + c * l, y, c * r - s * l]; for (const [r0, r1, y0, y1, w0, w1] of [[0, 1.6, 8, 8.5, 0.12, 0.42], [1.6, 3.2, 8.5, 7.3, 0.42, 0.05]]) { b.quad(P(r0, -w0, y0), P(r0, w0, y0), P(r1, w1, y1), P(r1, -w1, y1), 0x4fa65a); b.quad(P(r1, -w1, y1), P(r1, w1, y1), P(r0, w0, y0), P(r0, -w0, y0), 0x3f8f4d); } } b.bola(0, 7.9, 0, 0.34, 0x7a5230, 0.3, 5, 3); });
    faz('quiosque', (b) => { b.caixa(0, 0, 0, 2.6, 1.1, 2.6, 0xffffff); b.caixa(0, 1.1, 0, 2.8, 0.12, 2.8, 0xe9c46a); for (const x of [-1.1, 1.1]) for (const z of [-1.1, 1.1]) b.caixa(x, 1.2, z, 0.1, 1.2, 0.1, 0xffffff); for (let i = 0; i < 8; i++) { const a = (i / 8) * 6.2832, c = ((i + 1) / 8) * 6.2832; b.tri([Math.sin(a) * 2.3, 2.3, Math.cos(a) * 2.3], [Math.sin(c) * 2.3, 2.3, Math.cos(c) * 2.3], [0, 3.3, 0], C(i % 2 ? 0xffffff : 0xe63946)); } });
    faz('cone', (b) => { b.caixa(0, 0, 0, 0.5, 0.06, 0.5, 0xff7a1a); b.cilindro(0, 0.06, 0, 0.18, 0.04, 0.7, 0xff7a1a, 8); });
    faz('lixeira', (b) => { b.caixa(0, 0, 0, 0.8, 1.1, 0.8, 0xf28f3b); b.caixa(0, 1.1, 0, 0.9, 0.14, 0.9, 0x5b6770); });
    faz('barril', (b) => b.cilindro(0, 0, 0, 0.35, 0.35, 1, 0xe63946, 9));
    faz('conteiner', (b) => { b.camada = CONTEINER; b.caixa(0, 0, 0, 2.5, 2.6, 6, 0xffffff, 0, 1.5); b.camada = 0; });
    faz('cabine', (b) => { b.caixa(0, 0, 0, 1.6, 1, 2.6, 0x3f88c5); b.caixa(0, 1, 0, 1.4, 1.3, 2.4, 0xbfe3f2); b.caixa(0, 2.3, 0, 7.2, 0.4, 5, 0xffd166); });
    faz('placa', (b) => {
      for (const x of [-1.5, 1.5]) b.caixa(x, -1.2, 0, 0.18, 1.6, 0.18, 0x5a5f69);
      b.caixa(0, 0.2, 0, 4.1, 4.1, 0.2, 0xfff6e0); b.camada = CARTAZ;
      for (const f of [1, -1]) b.quad([-1.85 * f, 0.4, 0.12 * f], [1.85 * f, 0.4, 0.12 * f], [1.85 * f, 4.1, 0.12 * f], [-1.85 * f, 4.1, 0.12 * f], 0xffffff, [0.02, 0.98, 0.98, 0.98, 0.98, 0.02, 0.02, 0.02]);
      b.camada = 0;
    });
    faz('portao', (b) => { for (const x of [-1.8, 1.8]) b.caixa(x, 0, 0, 0.2, 1.7, 0.2, 0xffc300); for (const y of [0.35, 0.85, 1.35]) b.caixa(0, y, 0, 3.6, 0.2, 0.1, y === 0.85 ? 0x222222 : 0xffc300); });
    faz('seta', (b) => {
      b.caixa(0, -0.3, 0, 0.14, 2.2, 0.14, 0x4a4f58); b.caixa(0, 1.8, 0, 2.5, 1.5, 0.12, 0xffc400, 0, 0, 0xffc400, 1, 0, 0, 1);
      // As pontas apontam para +x nas duas faces.
      for (const f of [1, -1]) for (const x of [-0.75, 0.15]) for (const y of [1, -1]) { const z = 0.08 * f, A = [x, 2.55 + y * 0.6, z], B = [x + 0.38, 2.55 + y * 0.6, z], D = [x + 0.88, 2.55, z], E = [x + 0.5, 2.55, z]; if (f * y > 0) b.quad(A, E, D, B, 0x15171a); else b.quad(B, D, E, A, 0x15171a); }
    });
    faz('salto', (b) => {
      b.caixa(0, -0.3, 0, 0.12, 2, 0.12, 0xdfe6ee);
      for (const f of [1, -1]) {
        const L = (r: number, z: number, cor: number) => b.quad([-r * f, 3.1, z * f], [0, 3.1 - r, z * f], [r * f, 3.1, z * f], [0, 3.1 + r, z * f], cor); L(1.55, 0.02, 0xffffff); L(1.38, 0.05, 0x1668ff);
        const P = (x: number, y: number) => [x * f, y, 0.08 * f]; b.quad(P(-0.18, 2.3), P(0.18, 2.3), P(0.18, 3.2), P(-0.18, 3.2), 0xffffff); b.tri(P(-0.58, 3.15), P(0.58, 3.15), P(0, 3.95), C(0xffffff));
      }
    });
    const b = new Blocos(); b.caixa(0, 0, 0, 0.45, 0.62, 1, 0xd9d5ca, 0, 0, 0xe9e6dc, 1); b.caixa(0, 0.62, 0, 0.26, 0.42, 1, 0xefece2); this.gRaile = b.geo();
  }
  private objetos(b: Bloco, todos: Objeto[]) {
    const por = new Map<TipoObj, Objeto[]>(), M = new THREE.Matrix4(), q = new THREE.Quaternion(), Y = new THREE.Vector3(0, 1, 0), cor = new THREE.Color();
    for (const o of todos) { const l = por.get(o.tipo); if (l) l.push(o); else por.set(o.tipo, [o]); }
    for (const [t, l] of por) {
      const sinal = t === 'seta' || t === 'salto', m = new THREE.InstancedMesh(this.G[t], sinal ? this.matSinal : this.mat, l.length);
      const K = CORES[t];
      l.forEach((o, i) => { const e = o.esc ?? (t === 'arvore' || t === 'palmeira' || t === 'sombreiro' ? 0.85 + hash(o.id, 3) * 0.4 : 1); if (K) m.setColorAt(i, cor.set(K[(o.var ?? o.id) % K.length])); M.compose(new THREE.Vector3(o.x, o.y - 0.05, o.z), q.setFromAxisAngle(Y, o.yaw), new THREE.Vector3(e, e, e)); m.setMatrixAt(i, this.sumidos.has(o.id) ? ZERO : M); this.inst.set(o.id, { m, i, base: M.clone() }); b.objetos.push(o.id); });
      m.computeBoundingSphere(); m.receiveShadow = true; m.castShadow = !MIUDOS.has(t) && !sinal;
      b.g.add(m); if (MIUDOS.has(t)) b.miudos.push(m); else if (t !== 'placa' && t !== 'conteiner' && t !== 'cabine') b.perto.push(m);
    }
  }
  private railes(b: Bloco, l: Parede[]) {
    if (!l.length) return;
    const M = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler(), m = new THREE.InstancedMesh(this.gRaile, this.mat, l.length);
    l.forEach((p, i) => {
      const x = (p.ax + p.bx) / 2, z = (p.az + p.bz) / 2, len = Math.hypot(p.bx - p.ax, p.bz - p.az), ya = this.cid.chao(p.ax, p.az, p.y1).y, yb = this.cid.chao(p.bx, p.bz, p.y1).y, y0 = Math.abs(ya - p.y1) < 5 ? ya : p.y0 + 1, y1 = Math.abs(yb - p.y1) < 5 ? yb : p.y0 + 1;
      M.compose(new THREE.Vector3(x, (y0 + y1) / 2, z), q.setFromEuler(e.set(-Math.atan2(y1 - y0, len), Math.atan2(p.bx - p.ax, p.bz - p.az), 0, 'YXZ')), new THREE.Vector3(1, 1, len + 0.15));
      m.setMatrixAt(i, quebradas.has(p.id) ? ZERO : M); this.muretas.set(p.id, { m, i, base: M.clone() }); b.railes.push(p.id);
    });
    m.computeBoundingSphere(); m.receiveShadow = true; b.g.add(m);
  }

  private mar() {
    const pos: number[] = [], lago: number[] = [], c = this.cid, A = c.alturas, P = 4, W = c.aguas();
    // A lagoa é água parada e escura. `lago` vale por faixa: 1 onde a maior parte da água do quadrado é de lagoa.
    const daLagoa = (i: number, j: number) => { let n = 0; for (let b = 0; b < P; b++) for (let a = 0; a < P; a++) { const w = W[Math.min(c.tnz - 1, j + b) * c.tnx + Math.min(c.tnx - 1, i + a)]; n += w === 2 ? 1 : w === 1 ? -1 : 0; } return n > 0 ? 1 : 0; };
    for (let j = 0; j < c.tnz; j += P) for (let i = 0, ini = -1, tipo = 0; i <= c.tnx; i += P) {
      let mar = false; const t = i < c.tnx ? daLagoa(i, j) : 0;
      if (i < c.tnx) for (let b = 0; b <= P; b++) for (let a = 0; a <= P; a++) if (A[Math.min(c.tnz, j + b) * (c.tnx + 1) + Math.min(c.tnx, i + a)] < 0.4) mar = true;
      if (ini >= 0 && (!mar || t !== tipo)) { const x = c.tx0 + ini * CEL, x2 = c.tx0 + i * CEL, z = c.tz0 + j * CEL, e = z + P * CEL; pos.push(x, 0, z, x, 0, e, x2, 0, z, x2, 0, z, x, 0, e, x2, 0, e); for (let q = 0; q < 6; q++) lago.push(tipo); ini = -1; }
      if (mar && ini < 0) { ini = i; tipo = t; }
    }
    // Mar até o horizonte.
    const F = 9000 + Math.max(c.tnx, c.tnz) * CEL, x0 = c.tx0, z0 = c.tz0, x1 = c.tx0 + c.tnx * CEL, z1 = c.tz0 + c.tnz * CEL;
    for (const [a, b, c, d] of [[-F, -F, F, z0], [-F, z1, F, F], [-F, z0, x0, z1], [x1, z0, F, z1]]) pos.push(a, -0.05, b, a, -0.05, d, c, -0.05, b, c, -0.05, b, a, -0.05, d, c, -0.05, d);
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); while (lago.length < pos.length / 3) lago.push(0); g.setAttribute('lago', new THREE.Float32BufferAttribute(lago, 1));
    this.matAgua = new THREE.ShaderMaterial({
      uniforms: { t: { value: 0 }, ceu: { value: C(0xffe3bd) }, fundo: { value: C(0x1c93ab) }, raso: { value: C(0x4fd0c4) }, sol: { value: new THREE.Vector3(0.5, 0.45, 0.3).normalize() }, neb: { value: C(0xffdcb8) }, dist: { value: new THREE.Vector2(500, 2600) } },
      vertexShader: 'attribute float lago; varying float vL; varying vec3 w; void main(){ vL=lago; w=(modelMatrix*vec4(position,1.)).xyz; gl_Position=projectionMatrix*viewMatrix*vec4(w,1.); }',
      fragmentShader: `varying vec3 w; varying float vL; uniform float t; uniform vec3 ceu,fundo,raso,sol,neb; uniform vec2 dist;
        void main(){ vec3 v=cameraPosition-w; float d=length(v); v/=d; vec2 p=w.xz;
          float a=sin(p.x*.13+t*1.1)+sin(p.y*.17-t*.9)+sin((p.x+p.y)*.31+t*1.7)*.6, b=cos(p.x*.19-t*1.3)+cos(p.y*.11+t)+cos((p.x-p.y)*.27-t*1.5)*.6;
          float o=mix(.055,.018,vL); vec3 n=normalize(vec3(a*o,1.,b*o)); float f=pow(1.-max(dot(n,v),0.),3.);
          vec3 agua=mix(mix(fundo,raso,.35+.18*a*.4),mix(fundo,vec3(.022,.085,.06),.9)*(1.+.06*a),vL); vec3 c=mix(agua,ceu,f*mix(.75,.42,vL)); float s=pow(max(dot(reflect(-v,n),sol),0.),90.);
          c+=vec3(1.,.85,.6)*step(.45,s)*.7; c+=step(1.95,a*.75+b*.55)*.12*(1.-vL);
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

  esconde(id: number) { this.sumidos.add(id); this.troca(this.inst.get(id), false); }
  escondeMureta(id: number) { this.troca(this.muretas.get(id), false); }
  /** Refaz o que quebrou. Placas e portões já achados podem ficar de fora. */
  refaz(fora: Set<number> = new Set()) { this.sumidos = new Set(fora); for (const [id, a] of this.inst) this.troca(a, !fora.has(id)); for (const [id, a] of this.muretas) this.troca(a, !quebradas.has(id)); }
  private troca(a: { m: THREE.InstancedMesh; i: number; base: THREE.Matrix4 } | undefined, mostra: boolean) { if (!a) return; a.m.setMatrixAt(a.i, mostra ? a.base : ZERO); a.m.instanceMatrix.needsUpdate = true; }

  ambiente(noite: boolean, neblina: THREE.Color, perto: number, longe: number, ceu: THREE.Color) {
    const u = this.matAgua.uniforms;
    u.neb.value.copy(neblina); u.dist.value.set(perto, longe); u.ceu.value.copy(ceu);
    u.fundo.value.set(noite ? 0x0c2f4a : 0x1c93ab); u.raso.value.set(noite ? 0x164a63 : 0x4fd0c4);
    luzNoite(noite);
  }

  /** `tudo`: a tela está coberta e vale montar vários por quadro. */
  atualiza(cam: THREE.Vector3, t: number, tudo = false) {
    this.matAgua.uniforms.t.value = t; this.matSinal.color.setScalar(t % 0.9 < 0.55 ? 1 : 0.55);
    this.carrega(cam, tudo);
    for (const b of this.blocos.values()) {
      const d = Math.hypot(b.x - cam.x, b.z - cam.z);
      b.g.visible = d < this.alcance + BL * 0.7;
      const p = d < 430 + BL * 0.5;
      for (const o of b.perto) o.visible = p; for (const o of b.miudos) o.visible = d < 150 + BL * 0.5;
      for (const o of b.placas) o.visible = p && Math.hypot(o.position.x - cam.x, o.position.z - cam.z) < 190;
    }
  }
}
/** Some de vista a 150 m da borda do quarteirão e não faz sombra. */
const MIUDOS = new Set<TipoObj>(['cone', 'lixeira', 'orelhao', 'barraca', 'banca', 'ponto']);
/** Cor de cada exemplar, por cima da cor do modelo. */
const CORES: Partial<Record<TipoObj, number[]>> = {
  conteiner: [0xe76f51, 0x2a9d8f, 0x457b9d, 0xe9c46a], arvore: [0xffffff, 0xe6f2d6, 0xf4f4c8, 0xd4e8d6, 0xc8dcc0], sombreiro: [0xffffff, 0xf2eec0, 0xdcecd0, 0xf6d8b0, 0xcfe0c4],
  ipe: [0xffd428, 0xf2a0cc, 0xf0602c], orelhao: [0xf08a24, 0x3a7cc4], barraca: [0xe63946, 0xffc400, 0x2a9d8f, 0x2f7fd0, 0xf27a1a],
};
const ZERO = new THREE.Matrix4().makeScale(0, 0, 0);
