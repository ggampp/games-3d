import { clamp, damp, dampAngle, quatYPR, wrap, type Quat } from '../core/util.ts';
import type { Chao, Cidade, Parede } from '../city/cidade.ts';
import type { Ficha } from './carros.ts';

export interface Comando { acel: number; freio: number; vira: number; mao: boolean; turbo: boolean; gira: number; tomba: number }
export const PARADO: Comando = { acel: 0, freio: 0, vira: 0, mao: false, turbo: false, gira: 0, tomba: 0 };

export interface Toque { tipo: 'parede' | 'solo'; forca: number; x: number; y: number; z: number; nx: number; nz: number; parede?: Parede }

const RESTO = -30;

/**
 * Carro de jogo, não de simulador. O rumo do movimento e o ângulo do carro são separados:
 * a diferença entre os dois é a derrapagem, que o jogador comanda com o volante.
 * Guinada zero aponta para +z; a direita do carro é (-cos, sin).
 */
export class Veiculo {
  x = 0; y = 0; z = 0;
  /** Rumo do movimento e velocidade ao longo dele (negativa em ré). */
  rumo = 0; v = 0; vy = 0;
  /** Quanto o carro aponta para fora do rumo. */
  desvio = 0;
  /** Empurrões laterais recebidos em trombadas (velocidade no mundo). */
  ex = 0; ez = 0;
  pitch = 0; roll = 0; wp = 0; wr = 0; wy = 0;
  volante = 0;
  noChao = true;
  derrapando = false;
  turboLigado = false;
  /** Ajuda de corrida para quem está atrás: multiplica velocidade e arrancada. */
  embalo = 1;
  tempoAr = 0; giro = 0; tombo = 0;
  chao: Chao = { y: 0, tipo: 'pista', via: -1, salto: -1 };
  toques: Toque[] = [];
  raspando = 0;
  rodas = 0;
  /** Roda da frente torta puxa o carro para o lado dela: negativo é para a esquerda. */
  puxa = 0;
  f: Ficha;
  private aux: Chao = { y: 0, tipo: 'pista', via: -1, salto: -1 };
  private tDeriva = 0;

  constructor(f: Ficha) { this.f = f; }

  get yaw() { return this.rumo + this.desvio; }
  get kmh() { return Math.abs(this.v) * 3.6; }
  quat(out?: Quat) { return quatYPR(this.yaw, this.pitch, this.roll, out); }
  velocidade(): [number, number, number] { return [Math.sin(this.rumo) * this.v + this.ex, this.vy, Math.cos(this.rumo) * this.v + this.ez]; }

  coloca(x: number, y: number, z: number, yaw: number, v = 0) {
    Object.assign(this, { x, y, z, rumo: yaw, v, vy: 0, desvio: 0, ex: 0, ez: 0, pitch: 0, roll: 0, wp: 0, wr: 0, wy: 0, noChao: true, derrapando: false, tempoAr: 0, giro: 0, tombo: 0, volante: 0, raspando: 0 });
  }

  passo(dt: number, c: Comando, cid: Cidade) {
    this.toques.length = 0;
    this.raspando = Math.max(0, this.raspando - dt * 5);
    this.volante = damp(this.volante, c.vira, c.vira === 0 ? 12 : 8, dt);
    if (this.noChao) this.solo(dt, c); else this.ar(dt, c);
    // Em alta velocidade o passo é dividido, para nunca pular uma parede.
    const [vx, , vz] = this.velocidade(), n = Math.max(1, Math.ceil((Math.hypot(vx, vz) * dt) / 0.7));
    for (let i = 0; i < n; i++) {
      const [ux, , uz] = this.velocidade();
      this.x += (ux * dt) / n;
      this.z += (uz * dt) / n;
      this.paredes(cid);
    }
    const k = Math.exp(-5 * dt);
    this.ex *= k; this.ez *= k;
    this.vertical(dt, cid);
    this.rodas += (this.v / this.f.roda) * dt;
  }

  private solo(dt: number, c: Comando) {
    const f = this.f, a = Math.abs(this.v), fora = this.chao.tipo === 'terra';
    this.turboLigado = c.turbo && this.v > 3;
    const vmax = (this.turboLigado ? f.vturbo : f.vmax) * (fora ? 0.72 : 1) * this.embalo;
    if (c.acel > 0 || this.turboLigado) {
      const forca = f.acel * this.embalo * (this.turboLigado ? 1.55 : 1) * (this.v < 0 ? 2 : Math.max(0, 1 - (this.v / vmax) ** 2));
      if (this.v < vmax) this.v = Math.min(vmax, this.v + Math.max(forca, 1.2) * Math.max(c.acel, this.turboLigado ? 1 : 0) * dt);
    }
    if (c.freio > 0) this.v = this.v > 0.5 ? Math.max(0, this.v - 34 * c.freio * dt) : Math.max(-13, this.v - 12 * c.freio * dt);
    if (this.v > vmax) this.v = damp(this.v, vmax, 0.9, dt);
    if (!c.acel && !c.freio && !this.turboLigado) this.v = damp(this.v, 0, a < 4 ? 2.5 : 0.28, dt);

    // Derrapagem: toque no freio (ou freio de mão) virando. Acelerar mantém; soltar o volante endireita.
    const quer = this.v > 15 && Math.abs(c.vira) > 0.25 && (c.mao || (c.freio > 0.2 && c.acel > 0.2));
    if (quer && !this.derrapando) { this.derrapando = true; this.tDeriva = 0; }
    if (this.derrapando) {
      this.tDeriva += dt;
      const lado = Math.sign(this.desvio) || -Math.sign(this.volante);
      const alvo = this.volante * lado < 0 ? -this.volante * 0.72 * f.deriva : lado * 0.12;
      this.desvio = damp(this.desvio, clamp(alvo, -0.95, 0.95), 4.2, dt);
      this.v -= Math.abs(this.desvio) * (c.mao ? 11 : 3.4) * dt;
      if (this.v < 11 || (this.tDeriva > 0.35 && Math.abs(this.desvio) < 0.13 && !c.mao)) {
        this.derrapando = false;
        if (this.tDeriva > 0.8 && c.acel > 0) this.v += 2.5; // empurrão de quem sai alinhado
      }
    } else this.desvio = damp(this.desvio, -this.volante * clamp(a / 60, 0, 1) * 0.09, 7, dt);

    const aderencia = (fora ? 24 : 34) * f.curva * (this.derrapando ? 1.45 : 1);
    const taxa = Math.min(a / 5.5, 2.6 * f.curva, aderencia / Math.max(a, 1));
    this.rumo = wrap(this.rumo - (this.derrapando ? this.volante : this.volante + this.puxa * clamp(a / 25, 0, 1)) * taxa * Math.sign(this.v || 1) * dt);
  }

  private ar(dt: number, c: Comando) {
    this.turboLigado = c.turbo && this.v > 3;
    if (this.turboLigado) this.v = Math.min(this.f.vturbo, this.v + 9 * dt);
    this.tempoAr += dt;
    this.wy = damp(this.wy, -c.gira * 4.2 - c.vira * 0.7, 4, dt);
    this.wr = damp(this.wr, c.tomba * 6.5, 4, dt);
    this.wp = damp(this.wp, (c.freio - c.acel * 0.25) * -0.9, 3, dt);
    this.desvio += this.wy * dt; this.giro += this.wy * dt;
    this.roll += this.wr * dt; this.tombo += this.wr * dt;
    this.pitch += this.wp * dt;
    // Ajuda para cair nas rodas quando ninguém está girando.
    if (!c.tomba) this.roll = dampAngle(this.roll, 0, 3.4, dt);
    this.pitch = dampAngle(this.pitch, clamp(-this.vy * 0.018, -0.35, 0.35), 1.6, dt);
    if (!c.gira) this.desvio = dampAngle(this.desvio, 0, 1.6, dt);
  }

  private vertical(dt: number, cid: Cidade) {
    const f = this.f, yaw = this.yaw, s = Math.sin(yaw), co = Math.cos(yaw), ch = cid.chao(this.x, this.z, this.y, this.chao);
    this.vy += RESTO * dt;
    const yAr = this.y + this.vy * dt;
    if (this.noChao && ch.tipo !== 'agua') {
      const queda = this.y - ch.y, subida = (ch.y - this.y) / dt;
      // Gruda na pista enquanto ela não foge mais rápido do que a gravidade.
      if (yAr <= ch.y + 0.02 || queda < 0.05 + Math.max(0, 14 - Math.abs(this.v)) * 0.03) {
        this.vy = clamp(damp(this.vy, subida, 30, dt), -40, Math.abs(this.v) * 0.5 + 1);
        this.y = ch.y;
        this.inclina(cid, s, co, f, dt);
        return;
      }
      this.noChao = false; this.tempoAr = 0; this.giro = 0; this.tombo = 0; this.wy = 0; this.wr = 0; this.wp = 0; this.derrapando = false;
    }
    this.y = yAr;
    if (ch.tipo !== 'agua' && this.y <= ch.y) {
      const forca = -this.vy, torto = Math.max(Math.abs(wrap(this.roll)), Math.abs(wrap(this.pitch)) * 0.8);
      this.y = ch.y;
      this.toques.push({ tipo: 'solo', forca: torto > 1.15 ? 30 : forca * 0.32, x: this.x, y: this.y, z: this.z, nx: 0, nz: 0 });
      this.vy = 0;
      this.noChao = true;
      this.desvio = wrap(this.desvio);
      if (Math.abs(this.desvio) > 1.9) { this.rumo = wrap(this.rumo + Math.PI); this.desvio = wrap(this.desvio - Math.PI); this.v = -this.v * 0.6; }
      this.derrapando = Math.abs(this.desvio) > 0.25;
      this.roll = wrap(this.roll); this.pitch = wrap(this.pitch);
    }
  }

  private inclina(cid: Cidade, s: number, co: number, f: Ficha, dt: number) {
    const e = f.eixo, w = f.larg * 0.42, y = this.y, a = this.aux;
    const h = (l: number, r: number) => { const c = cid.chao(this.x + s * l - co * r, this.z + co * l + s * r, y, a); return Math.abs(c.y - y) > 1.4 ? y : c.y; };
    const alvoP = -Math.atan2(h(e, 0) - h(-e, 0), 2 * e), alvoR = Math.atan2(h(0, -w) - h(0, w), 2 * w);
    this.pitch = dampAngle(this.pitch, alvoP, 16, dt);
    this.roll = dampAngle(this.roll, alvoR + this.volante * clamp(this.v / 60, 0, 1) * -0.05, 14, dt);
  }

  /** O carro é visto como três círculos ao longo do comprimento. */
  private paredes(cid: Cidade) {
    const f = this.f, r = f.larg / 2, m = f.comp / 2 - r, topo = this.y + f.alt;
    for (const o of f.comp > 7 ? [m, m / 2, 0, -m / 2, -m] : [m, 0, -m]) {
      const s = Math.sin(this.yaw), co = Math.cos(this.yaw), px = this.x + s * o, pz = this.z + co * o;
      for (const p of cid.gradePar.at(px, pz)) {
        if (topo < p.y0 || this.y + 0.35 > p.y1 || quebradas.has(p.id)) continue;
        const ex = p.bx - p.ax, ez = p.bz - p.az, t = clamp(((px - p.ax) * ex + (pz - p.az) * ez) / (ex * ex + ez * ez), 0, 1);
        const qx = p.ax + ex * t, qz = p.az + ez * t;
        let nx = px - qx, nz = pz - qz;
        const d = Math.hypot(nx, nz);
        if (d >= r || d < 1e-5) continue;
        nx /= d; nz /= d;
        const [vx, , vz] = this.velocidade(), vn = vx * nx + vz * nz, forca = -vn;
        if (p.quebra && forca > 15) { // a mureta cede e o carro passa
          quebradas.add(p.id);
          this.toques.push({ tipo: 'parede', forca, x: qx, y: this.y + 0.6, z: qz, nx, nz, parede: p });
          this.v *= 0.82;
          continue;
        }
        this.x += nx * (r - d); this.z += nz * (r - d);
        if (vn >= 0) continue;
        this.toques.push({ tipo: 'parede', forca, x: qx, y: this.y + 0.6, z: qz, nx, nz, parede: p });
        this.raspando = 1;
        // Tira a componente que entra na parede e alinha o rumo com ela.
        const wx = vx - vn * 1.12 * nx, wz = vz - vn * 1.12 * nz, w = Math.hypot(wx, wz);
        this.ex = this.ez = 0;
        const frente = Math.sin(this.rumo) * wx + Math.cos(this.rumo) * wz >= 0 ? 1 : -1;
        if (w > 1) {
          const novo = Math.atan2(wx * frente, wz * frente), dif = wrap(novo - this.rumo);
          this.rumo = wrap(this.rumo + dif); this.desvio = clamp(this.desvio - dif, -1, 1);
        }
        this.v = w * frente * (1 - clamp(forca * 0.012, 0, 0.25));
        if (this.derrapando && forca > 3) this.derrapando = false;
      }
    }
  }

  /** Trombada: soma velocidade no mundo, separando o que vai no rumo do que vai de lado. */
  empurra(dvx: number, dvz: number) {
    const s = Math.sin(this.rumo), c = Math.cos(this.rumo), al = dvx * s + dvz * c;
    this.v += al;
    this.ex += dvx - al * s; this.ez += dvz - al * c;
  }
}

/** Muretas já derrubadas. Voltam quando o mundo é reiniciado. */
export const quebradas = new Set<number>();
