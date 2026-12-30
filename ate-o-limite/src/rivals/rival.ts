import { clamp, Rng, wrap } from '../core/util.ts';
import type { Cidade } from '../city/cidade.ts';
import type { Comando, Veiculo } from '../drive/veiculo.ts';

/** Caminho contínuo por uma sequência de ruas, com a velocidade que cada ponto aguenta. */
export class Caminho {
  x: number[] = []; y: number[] = []; z: number[] = []; s: number[] = [0]; vmax: number[] = []; meia: number[] = [];
  fim = '';
  usadas = new Set<number>();
  private cid: Cidade;
  constructor(cid: Cidade, de: string) { this.cid = cid; this.fim = de; }

  segue(trechos: { via: number; direto: boolean }[]) {
    const ini = Math.max(0, this.x.length - 4);
    for (const t of trechos) {
      const v = this.cid.vias[t.via], a = t.direto ? v.a : v.b, b = t.direto ? v.b : v.a, k0 = Math.min(1, (v.len * 0.7) / ((this.cid.raioNo[a] + this.cid.raioNo[b]) * 0.7)), ra = this.cid.raioNo[a] * 0.7 * k0, rb = this.cid.raioNo[b] * 0.7 * k0;
      const n = Math.max(2, Math.round((v.len - ra - rb) / 9));
      for (let i = 0; i <= n; i++) {
        const s = ra + ((v.len - ra - rb) * i) / n, p = this.cid.ponto(v, t.direto ? s : v.len - s);
        this.x.push(p.x); this.y.push(p.y); this.z.push(p.z); this.meia.push(v.meia);
      }
      this.fim = b;
      this.usadas.add(t.via);
    }
    const N = this.x.length;
    // Arredonda as quinas dos cruzamentos.
    for (let k = 0; k < 3; k++) for (let i = Math.max(1, ini); i < N - 1; i++) {
      this.x[i] = this.x[i] * 0.5 + (this.x[i - 1] + this.x[i + 1]) * 0.25;
      this.z[i] = this.z[i] * 0.5 + (this.z[i - 1] + this.z[i + 1]) * 0.25;
    }
    for (let i = Math.max(1, ini); i < N; i++) this.s[i] = this.s[i - 1] + Math.hypot(this.x[i] - this.x[i - 1], this.z[i] - this.z[i - 1]);
    for (let i = ini; i < N; i++) {
      const a = Math.max(0, i - 1), b = Math.min(N - 1, i + 1);
      const h1 = Math.atan2(this.x[i] - this.x[a], this.z[i] - this.z[a]), h2 = Math.atan2(this.x[b] - this.x[i], this.z[b] - this.z[i]);
      const k = a === i || b === i ? 0 : Math.abs(wrap(h2 - h1)) / Math.max(1, (this.s[b] - this.s[a]) / 2);
      this.vmax[i] = Math.min(110, Math.sqrt(36 / Math.max(k, 0.0004)));
    }
    for (let i = N - 2; i >= 0; i--) this.vmax[i] = Math.min(this.vmax[i], Math.sqrt(this.vmax[i + 1] ** 2 + 2 * 24 * (this.s[i + 1] - this.s[i])));
    return this;
  }
  get total() { return this.s[this.s.length - 1]; }

  /** Continua sem destino, preferindo seguir reto. */
  vaga(R: Rng, para?: { x: number; z: number }) {
    const nos = this.cid.nos, no = this.fim, n = this.x.length, hx = n > 1 ? this.x[n - 1] - this.x[n - 2] : 0, hz = n > 1 ? this.z[n - 1] - this.z[n - 2] : 1, hl = Math.hypot(hx, hz) || 1;
    let m: { via: number; direto: boolean } | null = null, q = -Infinity;
    for (const l of this.cid.ligacoes[no]) {
      const v = this.cid.vias[l.via];
      if (v.tipo === 'servico' || v.tipo === 'local') continue;
      const p = this.cid.ponto(v, v.a === no ? 25 : v.len - 25), o = nos[no], dx = p.x - o.x, dz = p.z - o.z, d = Math.hypot(dx, dz) || 1;
      let k = (dx * hx + dz * hz) / d / hl + R.range(0, 0.9);
      if (para) { const B = nos[l.outro]; k += 1.4 * ((B.x - o.x) * (para.x - o.x) + (B.z - o.z) * (para.z - o.z)) / (Math.hypot(B.x - o.x, B.z - o.z) * Math.hypot(para.x - o.x, para.z - o.z) + 1); }
      if (n > 1 && (dx * hx + dz * hz) / d / hl < -0.8) k -= 5;
      if (v.mao && v.a !== no) k -= 3;
      if (k > q) { q = k; m = { via: l.via, direto: v.a === no }; }
    }
    if (m) this.segue([m]);
  }

  /** Índice do ponto mais próximo, procurando a partir do último. */
  perto(x: number, z: number, i: number, janela = 30) {
    let m = i, d = Infinity;
    for (let k = Math.max(0, i - 4); k < Math.min(this.x.length, i + janela); k++) { const q = (this.x[k] - x) ** 2 + (this.z[k] - z) ** 2; if (q < d) { d = q; m = k; } }
    return m;
  }
}

export interface Alvo { x: number; z: number; v: Veiculo }

export class Piloto {
  cam: Caminho;
  i = 0;
  /** 0 = só corre; 1 = vai para cima. */
  agressao: number;
  habilidade: number;
  lado = 0;
  vagando = false;
  turbo = 1;
  private R: Rng;
  private tLado = 0;
  private preso = 0;
  pediuVolta = false;

  constructor(cam: Caminho, semente: number, agressao: number, habilidade: number) {
    this.cam = cam; this.agressao = agressao; this.habilidade = habilidade; this.R = new Rng(semente);
    this.lado = this.R.range(-5, 5);
  }
  falta() { return this.cam.total - this.cam.s[this.i]; }

  comando(v: Veiculo, dt: number, perigos: { x: number; z: number; y: number; vx: number; vz: number }[], alvo: Alvo | null, folga: number): Comando {
    const c = this.cam;
    this.i = c.perto(v.x, v.z, this.i);
    if (this.vagando && c.total - c.s[this.i] < 320) c.vaga(this.R, alvo ?? undefined);
    const n = c.x.length - 1, vel = Math.max(8, Math.abs(v.v));
    let k = this.i;
    const olha = clamp(vel * 0.42, 9, 34);
    while (k < n && c.s[k] - c.s[this.i] < olha) k++;
    const kb = Math.min(n, k + 1), ka = Math.max(0, kb - 1), hx = c.x[kb] - c.x[ka], hz = c.z[kb] - c.z[ka], hl = Math.hypot(hx, hz) || 1, rx = -hz / hl, rz = hx / hl;

    // Escolhe a faixa: evita quem está na frente; se for agressivo e o alvo estiver ao lado, fecha nele.
    this.tLado -= dt;
    const s = Math.sin(v.rumo), co = Math.cos(v.rumo);
    let bateNele = false;
    if (alvo && this.agressao > 0) {
      const dx = alvo.x - v.x, dz = alvo.z - v.z, f = dx * s + dz * co, l = -dx * co + dz * s;
      if (Math.abs(f) < 9 && Math.abs(l) < 11 && this.R.next() < this.agressao * 0.9) { bateNele = true; const al = (alvo.x - c.x[this.i]) * rx + (alvo.z - c.z[this.i]) * rz; this.lado = clamp(al, -c.meia[this.i] - 1, c.meia[this.i] + 1); this.tLado = 0.25; }
    }
    if (this.tLado <= 0) {
      this.tLado = 0.22;
      const meia = Math.min(c.meia[this.i], c.meia[Math.min(n, this.i + 3)]) - 1.7;
      let melhor = this.lado, custo = Infinity;
      for (let q = -2; q <= 2; q++) {
        const cand = (q / 2) * Math.min(meia, 7);
        let k2 = Math.abs(cand - this.lado) * 0.12 + Math.abs(cand) * 0.04;
        for (const p of perigos) {
          if (Math.abs(p.y - v.y) > 4) continue;
          const dx = p.x - v.x, dz = p.z - v.z, f = dx * s + dz * co;
          if (f < 2 || f > 75) continue;
          const j = Math.min(n, this.i + Math.round(f / 9)), al = (p.x - c.x[j]) * rx + (p.z - c.z[j]) * rz, chega = vel - (p.vx * s + p.vz * co);
          if (chega > 0 && Math.abs(al - cand) < 2.9) k2 += 30 / (4 + f / Math.max(4, chega) * 9);
        }
        if (k2 < custo) { custo = k2; melhor = cand; }
      }
      this.lado = melhor;
    }
    const tx = c.x[k] + rx * this.lado, tz = c.z[k] + rz * this.lado;
    const erro = wrap(Math.atan2(tx - v.x, tz - v.z) - v.rumo);
    const lim = c.vmax[Math.min(n, this.i + 1)] * (0.82 + this.habilidade * 0.24), quer = Math.min(lim, 200);
    const reta = Math.abs(erro) < 0.16 && c.vmax[Math.min(n, this.i + 6)] > vel + 8;
    this.turbo = clamp(this.turbo + dt * 0.09, 0, 1);
    const usa = reta && this.turbo > 0.05 && (folga > 0.15 || (this.turbo > 0.6 && folga > -0.35)) && !bateNele;
    if (usa) this.turbo -= dt * 0.3;
    this.preso = Math.abs(v.v) < 3 ? this.preso + dt : 0;
    if (this.preso > 2.2 || Math.hypot(v.x - c.x[this.i], v.z - c.z[this.i]) > 60) { this.pediuVolta = true; this.preso = 0; }
    return {
      acel: v.v < quer ? 1 : 0, freio: v.v > quer + 4 ? clamp((v.v - quer) / 14, 0.2, 1) : 0,
      vira: clamp(-erro * 3.4, -1, 1), mao: Math.abs(erro) > 0.5 && v.v > 24, turbo: usa, gira: 0, tomba: 0,
    };
  }
}
