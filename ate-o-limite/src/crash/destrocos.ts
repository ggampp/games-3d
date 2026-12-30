import RAPIER from '@dimforge/rapier3d-compat';
import type { Cidade } from '../city/cidade.ts';
import { CEL } from '../city/cidade.ts';
import { quebradas } from '../drive/veiculo.ts';
import { quatYPR, type Quat, type V3 } from '../core/util.ts';

export const iniciaFisica = () => RAPIER.init();
/** Num mundo à parte, bate duas caixas no chão e uma na outra: a física só se prepara quando é usada, e isso parava a primeira batida. */
export function aquece() {
  const w = new RAPIER.World({ x: 0, y: -24, z: 0 }), fila = new RAPIER.EventQueue(true); w.timestep = 1 / 60;
  w.createCollider(RAPIER.ColliderDesc.trimesh(new Float32Array([-20, 0, -20, 20, 0, -20, 20, 0.5, 20, -20, 0, 20]), new Uint32Array([0, 2, 1, 0, 3, 2])).setFriction(0.6));
  for (const s of [1, -1]) { const rb = w.createRigidBody(RAPIER.RigidBodyDesc.dynamic().setTranslation(s * 2.6, 1.2, 0).setLinvel(-s * 24, -4, 1).setAngvel({ x: 1, y: 2, z: s }).setCcdEnabled(true)); w.createCollider(RAPIER.ColliderDesc.cuboid(0.8, 0.4, 2).setDensity(0.2).setActiveEvents(RAPIER.ActiveEvents.CONTACT_FORCE_EVENTS).setContactForceEventThreshold(1), rb); w.createCollider(RAPIER.ColliderDesc.cuboid(0.6, 0.3, 1).setTranslation(0, 0.7, 0).setDensity(0.1), rb); }
  for (let i = 0; i < 40; i++) { w.step(fila); fila.drainContactForceEvents((e) => { e.totalForceMagnitude(); }); } fila.free(); w.free();
}
const BLOCO = 48;

export interface Corpo {
  id: number; rb: RAPIER.RigidBody; massa: number; carro: boolean; nasceu: number; parado: number; ultimo: number;
}
export interface Contato { id: number; outro: number; f: number; p: V3; n: V3 }

/** Física dos destroços: carros batidos e peças soltas. O chão em volta deles é montado aos poucos, só onde é preciso. */
export class Destrocos {
  private w = new RAPIER.World({ x: 0, y: -24, z: 0 });
  private fila = new RAPIER.EventQueue(true);
  corpos = new Map<number, Corpo>();
  private porColisor = new Map<number, number>();
  private blocos = new Map<number, { cs: RAPIER.Collider[]; uso: number }>();
  private t = 0;
  contatos: Contato[] = [];
  private cid: Cidade;

  constructor(cid: Cidade) { this.cid = cid; this.w.timestep = 1 / 60; }

  carro(id: number, p: V3, q: Quat, v: V3, giro: V3, dim: { w: number; l: number; alt: number }, massa: number) {
    const rb = this.w.createRigidBody(RAPIER.RigidBodyDesc.dynamic().setTranslation(...p).setRotation({ x: q[0], y: q[1], z: q[2], w: q[3] }).setLinvel(...v).setAngvel({ x: giro[0], y: giro[1], z: giro[2] }).setCcdEnabled(true).setAngularDamping(0.5).setLinearDamping(0.12));
    const baixo = dim.alt * 0.3, vol = dim.w * dim.l * baixo * 8, d = massa / vol / 1000;
    const a = RAPIER.ColliderDesc.cuboid(dim.w * 0.96, baixo, dim.l * 0.97).setTranslation(0, baixo + 0.06, 0).setDensity(d).setFriction(0.42).setRestitution(0.18)
      .setActiveEvents(RAPIER.ActiveEvents.CONTACT_FORCE_EVENTS).setContactForceEventThreshold(massa / 1000 * 40);
    const b = RAPIER.ColliderDesc.cuboid(dim.w * 0.74, dim.alt * 0.2, dim.l * (dim.l > 3.5 ? 0.95 : 0.45)).setTranslation(0, dim.alt * 0.78, dim.l > 3.5 ? 0 : -dim.l * 0.1).setDensity(d * 0.2).setFriction(0.4).setRestitution(0.2)
      .setActiveEvents(RAPIER.ActiveEvents.CONTACT_FORCE_EVENTS).setContactForceEventThreshold(massa / 1000 * 40);
    for (const c of [a, b]) this.porColisor.set(this.w.createCollider(c, rb).handle, id);
    this.corpos.set(id, { id, rb, massa, carro: true, nasceu: this.t, parado: 0, ultimo: -1 });
  }

  peca(id: number, p: V3, q: Quat, v: V3, giro: V3, m: V3) {
    const rb = this.w.createRigidBody(RAPIER.RigidBodyDesc.dynamic().setTranslation(...p).setRotation({ x: q[0], y: q[1], z: q[2], w: q[3] }).setLinvel(...v).setAngvel({ x: giro[0], y: giro[1], z: giro[2] }).setAngularDamping(0.35).setCcdEnabled(true));
    this.porColisor.set(this.w.createCollider(RAPIER.ColliderDesc.cuboid(Math.max(0.05, m[0]), Math.max(0.05, m[1]), Math.max(0.05, m[2])).setDensity(0.08).setFriction(0.5).setRestitution(0.4), rb).handle, id);
    this.corpos.set(id, { id, rb, massa: 20, carro: false, nasceu: this.t, parado: 0, ultimo: -1 });
  }

  tira(id: number) {
    const c = this.corpos.get(id);
    if (!c) return;
    for (let i = 0; i < c.rb.numColliders(); i++) this.porColisor.delete(c.rb.collider(i).handle);
    this.w.removeRigidBody(c.rb);
    this.corpos.delete(id);
  }

  /** Empurrão em mudança de velocidade (m/s), no centro ou num ponto. */
  impulso(id: number, dv: V3, ponto?: V3) {
    const c = this.corpos.get(id);
    if (!c) return;
    const m = c.rb.mass(), i = { x: dv[0] * m, y: dv[1] * m, z: dv[2] * m };
    if (ponto) c.rb.applyImpulseAtPoint(i, { x: ponto[0], y: ponto[1], z: ponto[2] }, true); else c.rb.applyImpulse(i, true);
  }

  passo() {
    this.contatos.length = 0;
    if (!this.corpos.size) return;
    this.t += 1 / 60;
    for (const c of this.corpos.values()) if (!c.rb.isSleeping()) {
      const p = c.rb.translation(), i0 = Math.floor(p.x / BLOCO), j0 = Math.floor(p.z / BLOCO);
      for (let i = i0 - 1; i <= i0 + 1; i++) for (let j = j0 - 1; j <= j0 + 1; j++) this.bloco(i, j);
    }
    this.w.step(this.fila);
    this.fila.drainContactForceEvents((e) => {
      const c1 = e.collider1(), c2 = e.collider2(), a = this.porColisor.get(c1) ?? -1, b = this.porColisor.get(c2) ?? -1;
      let ponto = null as V3 | null, n: V3 = [0, 1, 0];
      const A = this.w.getCollider(c1), B = this.w.getCollider(c2);
      if (!A || !B) return;
      this.w.contactPair(A, B, (m, virado) => {
        if (ponto || !m.numSolverContacts()) return;
        const q = m.solverContactPoint(0), v = m.normal(), s = virado ? -1 : 1;
        if (!q) return;
        ponto = [q.x, q.y, q.z]; n = [v.x * s, v.y * s, v.z * s];
      });
      if (!ponto) return;
      for (const [id, outro, s] of [[a, b, -1], [b, a, 1]] as const) {
        const c = this.corpos.get(id);
        if (!c?.carro || this.t - c.ultimo < 0.07) continue;
        const f = e.totalForceMagnitude() / c.rb.mass() / 60;
        if (f < 2.2) continue;
        c.ultimo = this.t;
        this.contatos.push({ id, outro, f: Math.min(f, 60), p: ponto, n: [n[0] * s, n[1] * s, n[2] * s] });
      }
    });
    for (const c of this.corpos.values()) {
      const p = c.rb.translation(), v = c.rb.linvel();
      c.parado = Math.hypot(v.x, v.y, v.z) < 0.6 ? c.parado + 1 / 60 : 0;
      // Rede de segurança: nada some embaixo do chão.
      const h = this.cid.chao(p.x, p.z, p.y + 3);
      if (h.tipo !== 'agua' && p.y < h.y - 1.2) { c.rb.setTranslation({ x: p.x, y: h.y + 0.4, z: p.z }, true); c.rb.setLinvel({ x: v.x * 0.5, y: 2, z: v.z * 0.5 }, true); }
      if (h.tipo === 'agua' && p.y < -0.35) { // boia um pouco e afunda devagar, de bico
        c.rb.setLinvel({ x: v.x * 0.95, y: Math.max(v.y * 0.8, -0.32), z: v.z * 0.95 }, true); c.rb.setAngvel({ x: 0.16, y: 0.12, z: 0.05 }, true);
      }
    }
    if (this.blocos.size > 90) for (const [k, b] of [...this.blocos].sort((x, y) => x[1].uso - y[1].uso).slice(0, 30)) { for (const c of b.cs) this.w.removeCollider(c, false); this.blocos.delete(k); }
  }

  private bloco(i: number, j: number) {
    const k = (i + 512) * 1024 + j + 512, tem = this.blocos.get(k);
    if (tem) { tem.uso = this.t; return; }
    const cs: RAPIER.Collider[] = [], cid = this.cid, x0 = i * BLOCO, z0 = j * BLOCO;
    const fixo = (d: RAPIER.ColliderDesc) => cs.push(this.w.createCollider(d.setFriction(0.55).setRestitution(0.12)));
    const pos: number[] = [], idx: number[] = [], n = BLOCO / CEL;
    let algum = false;
    for (let b = 0; b <= n; b++) for (let a = 0; a <= n; a++) { const x = x0 + a * CEL, z = z0 + b * CEL, h = cid.terreno(x, z); pos.push(x, h, z); if (h > -3) algum = true; }
    for (let b = 0; b < n; b++) for (let a = 0; a < n; a++) {
      if (cid.buracos.has(Math.floor((z0 + (b + 0.5) * CEL - cid.tz0) / CEL) * cid.tnx + Math.floor((x0 + (a + 0.5) * CEL - cid.tx0) / CEL))) continue;
      const q = b * (n + 1) + a;
      idx.push(q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2);
    }
    if (algum && idx.length) fixo(RAPIER.ColliderDesc.trimesh(new Float32Array(pos), new Uint32Array(idx)));
    const dentro = (x: number, z: number) => x >= x0 && x < x0 + BLOCO && z >= z0 && z < z0 + BLOCO, q: Quat = [0, 0, 0, 1];
    cid.gradeSeg.near(x0 + BLOCO / 2, z0 + BLOCO / 2, BLOCO, (g) => {
      const mx = (g.ax + g.bx) / 2, mz = (g.az + g.bz) / 2;
      if (!dentro(mx, mz)) return;
      const inc = -Math.atan2(g.by - g.ay, g.len);
      quatYPR(Math.atan2(g.dx, g.dz), inc, 0, q);
      fixo(RAPIER.ColliderDesc.cuboid(g.meia + 0.6, 0.5, g.len / 2 + 0.25).setTranslation(mx, (g.ay + g.by) / 2 - 0.5, mz).setRotation({ x: q[0], y: q[1], z: q[2], w: q[3] }));
    });
    cid.gradePar.near(x0 + BLOCO / 2, z0 + BLOCO / 2, BLOCO, (p) => {
      const mx = (p.ax + p.bx) / 2, mz = (p.az + p.bz) / 2;
      if (!dentro(mx, mz) || quebradas.has(p.id)) return;
      quatYPR(Math.atan2(p.bx - p.ax, p.bz - p.az), 0, 0, q);
      fixo(RAPIER.ColliderDesc.cuboid(0.2, (p.y1 - p.y0) / 2, Math.hypot(p.bx - p.ax, p.bz - p.az) / 2).setTranslation(mx, (p.y0 + p.y1) / 2, mz).setRotation({ x: q[0], y: q[1], z: q[2], w: q[3] }));
    });
    cid.gradeRampa.near(x0 + BLOCO / 2, z0 + BLOCO / 2, BLOCO, (r) => {
      const s = Math.sin(r.yaw), c = Math.cos(r.yaw), mx = r.x + s * r.comp / 2, mz = r.z + c * r.comp / 2;
      if (!dentro(mx, mz)) return;
      quatYPR(r.yaw, -Math.atan2(r.y1 - r.y0, r.comp), 0, q);
      fixo(RAPIER.ColliderDesc.cuboid(r.larg / 2, 0.2, r.comp / 2).setTranslation(mx, (r.y0 + r.y1) / 2 - 0.2, mz).setRotation({ x: q[0], y: q[1], z: q[2], w: q[3] }));
    });
    this.blocos.set(k, { cs, uso: this.t });
  }

  limpa() { for (const id of [...this.corpos.keys()]) this.tira(id); }
}
