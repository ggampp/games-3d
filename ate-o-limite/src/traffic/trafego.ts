import { clamp, damp, lerp, Rng, wrap } from '../core/util.ts';
import type { Cidade, Via } from '../city/cidade.ts';
import { FREQUENCIA, TODOS, TRAFEGO, indice, type Ficha } from '../drive/carros.ts';

export interface Unidade {
  id: number; f: number; cor: number; via: number; s: number; ida: boolean; faixa: number; v: number; alvo: number;
  x: number; y: number; z: number; yaw: number; pitch: number;
  /** Curva em andamento num cruzamento. */
  curva: { p: number[]; t: number; len: number; via: number; ida: boolean; faixa: number } | null;
  prox: { via: number; ida: boolean } | null;
  buzinou: number; fina: boolean; parado: number;
}
export interface Obstaculo { x: number; z: number; y: number }

const PESOS = TRAFEGO.map((f) => FREQUENCIA[f.id] / 100), LEVES = TRAFEGO.filter((f) => f.comp < 6);

/** Trânsito em volta do jogador. Só circula: ao ser atingido, o carro vira destroço e sai daqui. */
export class Trafego {
  unidades: Unidade[] = [];
  maximo = 60;
  /** Aparelho fraco leva menos carros. Nas missões de batida, que contam o estrago, o trânsito é inteiro. */
  peso = 1;
  densidade = 1;
  distraidos = false;
  /** Repõe carros mais perto: no Show de Batidas o foco quase não anda. */
  colado = false;
  /** Quando preenchido, só estes modelos circulam. */
  so: string[] | null = null;
  private R = new Rng(31);
  private t = 0;
  private faixas = new Map<number, Unidade[]>();
  private cid: Cidade;
  private novoId: () => number;
  semeia(n: number) { this.R = new Rng(31 + n * 613); }
  constructor(cid: Cidade, novoId: () => number) { this.cid = cid; this.novoId = novoId; }

  private pose(u: Unidade) {
    const v = this.cid.vias[u.via], p = this.cid.ponto(v, u.ida ? u.s : v.len - u.s, (u.ida ? 1 : -1) * this.lado(v, u.faixa)), d = u.ida ? 1 : -1;
    u.x = p.x; u.y = p.y; u.z = p.z; u.yaw = Math.atan2(p.dx * d, p.dz * d); u.pitch = -Math.atan(p.inclina * d);
  }
  lado(v: Via, faixa: number) { return v.mao ? (((faixa + 0.5) / v.faixas) * 2 - 1) * (v.meia - 0.8) : v.faixas === 1 ? v.meia * 0.46 : ((faixa + 0.5) * (v.meia - 0.8)) / v.faixas; }

  limpa() { this.unidades.length = 0; }
  tira(id: number) { const i = this.unidades.findIndex((u) => u.id === id); if (i >= 0) this.unidades.splice(i, 1); }

  private sorteia(): Ficha {
    if (this.so) return TODOS[indice(this.R.pick(this.so))];
    let r = this.R.next();
    for (let i = 0; i < PESOS.length; i++) if ((r -= PESOS[i]) < 0) return TRAFEGO[i];
    return TRAFEGO[0];
  }

  poe(via: Via, s: number, ida: boolean, faixa: number, f = this.sorteia()): Unidade | null {
    if (via.mao && !ida) { ida = true; s = via.len - s; }
    if (via.tipo === 'rua' || via.tipo === 'serra' || via.tipo === 'servico' || via.tipo === 'alca' || via.tipo === 'local') if (f.comp > 9 && !this.so) f = LEVES[this.R.int(LEVES.length)];
    const u: Unidade = { id: this.novoId(), f: indice(f.id), cor: this.R.pick(f.cores), via: via.i, s, ida, faixa, v: 0, alvo: 0, x: 0, y: 0, z: 0, yaw: 0, pitch: 0, curva: null, prox: null, buzinou: 0, fina: false, parado: 0 };
    u.alvo = via.limite * this.R.range(0.72, 1) * (faixa === 0 ? 1 : 0.9);
    u.v = u.alvo;
    this.pose(u);
    for (const o of this.unidades) if (Math.abs(o.y - u.y) < 4 && Math.hypot(o.x - u.x, o.z - u.z) < (f.comp + TODOS[o.f].comp) / 2 + 9) return null;
    this.unidades.push(u);
    return u;
  }

  /** Mantém a rua cheia em volta do foco. `perto` enche também o que está à vista (início, depois de uma volta). */
  abastece(fx: number, fz: number, vx: number, vz: number, perto: boolean, evita: Obstaculo[] = []) {
    const longe = 430, min = perto ? 45 : this.colado ? 95 : 250;
    this.unidades = this.unidades.filter((u) => Math.hypot(u.x - fx, u.z - fz) < longe + 40 && u.parado < 25);
    const alvo = Math.round(this.maximo * this.densidade * (this.maximo > 60 ? 1 : this.peso)), tent = perto ? alvo * 12 : this.colado ? 14 : 5;
    const vel = Math.hypot(vx, vz), nx = vel > 8 ? vx / vel : 0, nz = vel > 8 ? vz / vel : 0;
    for (let i = 0; i < tent && this.unidades.length < alvo; i++) {
      const a = this.R.range(0, 6.283), r = Math.sqrt(this.R.range(min * min, longe * longe)), x = fx + Math.sin(a) * r, z = fz + Math.cos(a) * r;
      if (!perto && vel > 25 && Math.sin(a) * nx + Math.cos(a) * nz < 0.2) continue; // em alta velocidade, só interessa o que vem pela frente
      const segs = this.cid.gradeSeg.at(x, z);
      if (!segs.length) continue;
      const g = segs[this.R.int(segs.length)], v = this.cid.vias[g.via];
      if (v.tipo === 'servico' || (v.tipo === 'local' && (v.len < 60 || this.R.next() < 0.72))) continue; // rua de bairro tem pouco movimento
      const s = clamp(g.s + this.R.range(0, g.len), 14, v.len - 14), ida = this.R.next() < 0.5, p = this.cid.ponto(v, s);
      if (Math.hypot(p.x - fx, p.z - fz) < min || evita.some((o) => Math.hypot(o.x - p.x, o.z - p.z) < 30)) continue;
      this.poe(v, ida ? s : v.len - s, ida, this.R.int(v.faixas));
    }
  }

  verde(no: string, dx: number, dz: number) {
    let h = 0;
    for (let i = 0; i < no.length; i++) h = (h * 31 + no.charCodeAt(i)) % 97;
    return ((Math.floor((this.t + h) / 8) % 2) === 0) === Math.abs(dx) > Math.abs(dz);
  }

  passo(dt: number, obst: Obstaculo[]) {
    this.t += dt;
    const F = this.faixas;
    F.clear();
    for (const u of this.unidades) if (!u.curva) { const k = u.via * 16 + u.faixa * 2 + (u.ida ? 1 : 0), l = F.get(k); if (l) l.push(u); else F.set(k, [u]); }
    for (const l of F.values()) l.sort((a, b) => a.s - b.s);
    for (const [, l] of F) for (let i = 0; i < l.length; i++) {
      const u = l[i], v = this.cid.vias[u.via], fim = u.ida ? v.b : v.a, r = this.cid.raioNo[fim] + 2, comp = TODOS[u.f].comp;
      let livre = Infinity;
      if (i + 1 < l.length) livre = l[i + 1].s - u.s - (comp + TODOS[l[i + 1].f].comp) / 2 - 3;
      const falta = v.len - r - u.s, semaforo = this.cid.ligacoes[fim].length > 2 && v.tipo !== 'ponte' && this.cid.praca(fim);
      if (semaforo && falta < 70 && falta > -2 && !this.distraidos && !this.verde(fim, Math.sin(u.yaw), Math.cos(u.yaw))) livre = Math.min(livre, falta - comp / 2 - 1);
      if (!this.distraidos) for (const o of obst) {
        const dx = o.x - u.x, dz = o.z - u.z;
        if (Math.abs(dx) + Math.abs(dz) > 60 || Math.abs(o.y - u.y) > 3) continue;
        const s = Math.sin(u.yaw), c = Math.cos(u.yaw), f = dx * s + dz * c;
        if (f > 0 && Math.abs(dx * c - dz * s) < 2) livre = Math.min(livre, f - comp / 2 - 4);
      }
      const quer = livre < 1 ? 0 : Math.min(u.alvo, Math.sqrt(2 * 7 * Math.max(0, livre - 1)));
      u.v = quer < u.v ? Math.max(quer, u.v - 11 * dt) : damp(u.v, quer, 0.9, dt);
      u.parado = u.v < 0.3 ? u.parado + dt : 0;
      u.s += u.v * dt;
      if (u.s >= v.len - r) this.entraCurva(u, v, fim, r); else this.pose(u);
    }
    for (const u of this.unidades) if (u.curva) {
      const c = u.curva, [ax, az, bx, bz, cx, cz, ay, cy] = c.p;
      u.v = damp(u.v, Math.min(u.alvo, 13), 1.5, dt);
      c.t = Math.min(1, c.t + (u.v * dt) / c.len);
      const t = c.t, i = 1 - t;
      u.x = i * i * ax + 2 * i * t * bx + t * t * cx; u.z = i * i * az + 2 * i * t * bz + t * t * cz; u.y = lerp(ay, cy, t);
      const ang = Math.atan2(2 * i * (bx - ax) + 2 * t * (cx - bx), 2 * i * (bz - az) + 2 * t * (cz - bz));
      u.yaw = wrap(u.yaw + wrap(ang - u.yaw) * Math.min(1, dt * 14));
      if (t >= 1) { const v = this.cid.vias[c.via]; u.via = c.via; u.ida = c.ida; u.faixa = c.faixa; u.s = this.cid.raioNo[c.ida ? v.a : v.b] + 2; u.curva = null; u.alvo = v.limite * this.R.range(0.72, 1); this.pose(u); }
    }
  }

  private entraCurva(u: Unidade, v: Via, no: string, r: number) {
    const op = this.cid.ligacoes[no].filter((l) => l.via !== u.via && this.cid.vias[l.via].tipo !== 'servico' && !(this.cid.vias[l.via].mao && this.cid.vias[l.via].a !== no));
    // Beco sem saída: some quem chegou ao fim, e ninguém entra nele.
    for (let i = op.length - 1; i >= 0 && op.length > 1; i--) if (this.cid.vias[op[i].via].tipo === 'local' && (this.cid.ligacoes[op[i].outro].length < 2 || TODOS[u.f].comp > 7)) op.splice(i, 1);
    if (!op.length) { u.parado = 99; return; }
    // Prefere seguir em frente.
    const s = Math.sin(u.yaw), c = Math.cos(u.yaw);
    let m = op[0], q = -Infinity;
    for (const l of op) {
      const w = this.cid.vias[l.via], p = this.cid.ponto(w, w.a === no ? 20 : w.len - 20), n = this.cid.ponto(w, w.a === no ? 0 : w.len), d = Math.hypot(p.x - n.x, p.z - n.z) || 1;
      const k = ((p.x - n.x) * s + (p.z - n.z) * c) / d + this.R.range(0, 1.1) - (w.tipo === 'local' && v.tipo !== 'local' ? 0.75 : 0);
      if (k > q) { q = k; m = l; }
    }
    const w = this.cid.vias[m.via], ida = w.a === no, faixa = Math.min(u.faixa, w.faixas - 1), r2 = this.cid.raioNo[no] + 2;
    this.pose(u);
    const e = this.cid.ponto(w, ida ? r2 : w.len - r2, (ida ? 1 : -1) * this.lado(w, faixa)), d2 = ida ? 1 : -1;
    // Ponto de controle: onde as duas direções se cruzam; se forem paralelas, o meio.
    const ex = e.dx * d2, ez = e.dz * d2, det = s * ez - c * ex;
    let bx = (u.x + e.x) / 2, bz = (u.z + e.z) / 2;
    if (Math.abs(det) > 0.25) { const k = ((e.x - u.x) * ez - (e.z - u.z) * ex) / det; if (k > 0 && k < r + r2 + 20) { bx = u.x + s * k; bz = u.z + c * k; } }
    u.curva = { p: [u.x, u.z, bx, bz, e.x, e.z, u.y, e.y], t: 0, len: Math.max(6, Math.hypot(bx - u.x, bz - u.z) + Math.hypot(e.x - bx, e.z - bz)), via: m.via, ida, faixa };
    void v;
  }
}
