import type { Cidade } from '../city/cidade.ts';
import { lerp, type V3 } from '../core/util.ts';

/** Um jeito de filmar: ângulo a partir do rumo do carro (0 é à frente dele), distância, altura e lente. `segue`: 0 fica parada, 1 anda junto. `gira`: radianos por segundo em volta do carro. */
export interface Tomada { az: number; d: number; h: number; fov: number; segue: number; gira?: number; dura: number }

/** A derrubada: o rival vem na direção da câmera, e depois um plano perto. */
export const DERRUBADA: Tomada[] = [{ az: 0.5, d: 12, h: 1, fov: 46, segue: 0.2, dura: 1.15 }, { az: 2, d: 6.4, h: 1.5, fov: 46, segue: 0.95, gira: 0.5, dura: 9 }];
/** A sua batida: do lado e de longe, colada no carro, e baixa enquanto ele para. */
export const BATIDA: Tomada[] = [{ az: 1.25, d: 9.5, h: 0.9, fov: 50, segue: 0.15, dura: 0.95 }, { az: 2.3, d: 5, h: 1.2, fov: 48, segue: 1, gira: 0.7, dura: 1 }, { az: 0.55, d: 9, h: 0.8, fov: 42, segue: 0.35, dura: 9 }];
/** Fim de missão: passeio em volta do carro. */
export const CHEGADA: Tomada[] = [{ az: 0.55, d: 8, h: 0.8, fov: 42, segue: 0.7, gira: -0.12, dura: 1.3 }, { az: -0.75, d: 4.8, h: 1.1, fov: 42, segue: 1, gira: -0.35, dura: 9 }];

/** Escolhe de onde filmar: de cada tomada, a primeira posição de onde se vê o carro. */
export class Cena {
  private i = -1; private t = 0; private cam: V3 = [0, 0, 0]; private ult: V3 | null = null; private az = 0; private atual!: Tomada;
  private cid: Cidade; private lista: Tomada[]; private rumo: number;
  constructor(cid: Cidade, lista: Tomada[], rumo: number) { this.cid = cid; this.lista = lista; this.rumo = rumo; }

  /** Quanto atrapalha pôr a câmera aqui: 0 é vista livre. */
  private custo(c: V3, p: V3) {
    const g = this.cid; let k = 0;
    if (g.alcance(p[0], p[2], c[0], c[2], p[1] + 0.9) < 1) k += 10;
    for (const u of [0.3, 0.6, 1]) { const x = lerp(p[0], c[0], u), z = lerp(p[2], c[2], u), y = lerp(p[1] + 0.8, c[1], u); if (g.chao(x, z, y + 1.2).y > y - 0.25) k += 6; }
    for (const u of [0.35, 0.7, 1]) { const x = lerp(p[0], c[0], u), z = lerp(p[2], c[2], u); for (const o of g.gradeObj.at(x, z)) if (Math.hypot(o.x - x, o.z - z) < o.r + (u === 1 ? 1.3 : 0.7) && c[1] < o.y + o.alt) k += 2; }
    return k;
  }
  private abre(p: V3) {
    const t = this.atual, onde = (az: number, d: number): V3 => { const x = p[0] + Math.sin(this.rumo + az) * d, z = p[2] + Math.cos(this.rumo + az) * d; return [x, Math.max(p[1], this.cid.chao(x, z, p[1] + 1.2).y) + t.h, z]; };
    let menor = Infinity;
    busca: for (const kd of [1, 0.72, 0.5]) for (const da of [0, 0.35, -0.35, 0.8]) for (const s of [1, -1]) {
      const az = (t.az + da) * s, c = onde(az, t.d * kd), k = this.custo(c, p) + (1 - kd) + Math.abs(da) * 0.3;
      if (k < menor) { menor = k; this.cam = c; this.az = az; } if (k < 0.6) break busca;
    }
    // Beco sem saída: de cima.
    if (menor >= 10) { this.cam = [p[0] - Math.sin(this.rumo) * 2.5, p[1] + 6, p[2] - Math.cos(this.rumo) * 2.5]; }
  }
  /** Devolve onde a câmera fica e a lente. `corte`: acabou de trocar de plano. */
  passo(p: V3, real: number): { pos: V3; fov: number; corte: boolean } {
    this.t += real; let corte = false;
    if (this.i < 0 || (this.t > this.atual.dura && this.i < this.lista.length - 1)) { this.atual = this.lista[++this.i]; this.t = 0; this.abre(p); this.ult = null; corte = true; }
    const T = this.atual, u = this.ult ?? p, c = this.cam;
    // Quem voltou para a pista em outro lugar não arrasta a câmera junto.
    if (Math.hypot(p[0] - u[0], p[2] - u[2]) < 9) for (let i = 0; i < 3; i++) c[i] += (p[i] - u[i]) * T.segue;
    this.ult = [...p];
    if (T.gira) { const a = T.gira * Math.sign(this.az || 1) * real, x = c[0] - p[0], z = c[2] - p[2], s = Math.sin(a), k = Math.cos(a), n: V3 = [p[0] + x * k + z * s, c[1], p[2] - x * s + z * k]; if (this.cid.alcance(p[0], p[2], n[0], n[2], p[1] + 0.9) >= 1) this.cam = n; }
    // O carro pode vir para cima da câmera: ela recua, para não ficar dentro dele.
    const m = this.cam, hx = m[0] - p[0], hz = m[2] - p[2], h = Math.hypot(hx, hz), perto = 4.4; if (h < perto) { const s = h > 0.05 ? perto / h : 0; m[0] = p[0] + (s ? hx * s : Math.sin(this.rumo + 1.6) * perto); m[2] = p[2] + (s ? hz * s : Math.cos(this.rumo + 1.6) * perto); }
    const q = this.cam, piso = this.cid.chao(q[0], q[2], q[1] + 0.5).y + 0.45; if (q[1] < piso && piso < q[1] + 4) q[1] = piso;
    return { pos: q, fov: T.fov, corte };
  }
}
