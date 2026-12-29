import { clamp, wrap } from '../core/util.ts';
import { TODOS } from '../drive/carros.ts';
import type { Comando } from '../drive/veiculo.ts';
import { Caminho, Piloto } from '../rivals/rival.ts';
import type { Partida } from '../missions/partida.ts';
import type { Mundo } from './mundo.ts';

/** Motorista automático. Serve de demonstração no menu e de prova de que as missões têm solução. */
export class Robo {
  private p!: Piloto;
  private t = 0;
  private w: Mundo; private partida: Partida | null;
  private pontos = 0;
  constructor(w: Mundo, partida: Partida | null) { this.w = w; this.partida = partida; this.planeja(); }

  private planeja() {
    const w = this.w, v = w.jogador.v, P = this.partida, q = w.cid.viaPerto(v.x, v.z, v.y, 400);
    this.pontos = P?.motor.ponto ?? 0;
    if (!q) return;
    const s = Math.sin(v.rumo), c = Math.cos(v.rumo), a = w.cid.ponto(q.via, q.s), direto = a.dx * s + a.dz * c >= 0, alvos = P ? P.m.pontos.slice(P.motor.ponto) : [];
    let cam: Caminho;
    if (alvos.length) {
      // Sai pela ponta da rua que deixa o caminho mais curto.
      const op = [true, false].map((d) => { const n = d ? q.via.b : q.via.a, r = w.cid.rota(n, alvos[0]); return { d, r, n, len: (d ? q.via.len - q.s : q.s) + r.reduce((x, y) => x + w.cid.vias[y.via].len, 0) + (d === direto ? 0 : 90) + (r[0]?.via === q.via.i ? 900 : 0) }; }).sort((x, y) => x.len - y.len)[0];
      cam = new Caminho(w.cid, op.d ? q.via.a : q.via.b).segue([{ via: q.via.i, direto: op.d }, ...op.r]);
      for (let i = 1; i < alvos.length; i++) cam.segue(w.cid.rota(alvos[i - 1], alvos[i]));
    } else cam = new Caminho(w.cid, direto ? q.via.a : q.via.b).segue([{ via: q.via.i, direto }]);
    this.p = new Piloto(cam, 5, 0, 0.8);
    this.p.vagando = !alvos.length;
    this.p.i = cam.perto(v.x, v.z, 0, 9999);
  }

  comando(dt: number): Comando {
    const w = this.w, j = w.jogador, v = j.v, T = this.partida?.m.tipo;
    this.t += dt;
    if (j.batido) {
      let m = null as { x: number; z: number } | null, d = 90;
      const p = w.destrocos.get(j.id)?.p ?? [v.x, v.y, v.z];
      for (const u of [...w.traf.unidades, ...w.rivais.filter((r) => !r.batido).map((r) => r.v)]) { const k = Math.hypot(u.x - p[0], u.z - p[2]); if (k < d) { d = k; m = u; } }
      if (w.carga >= 100 && (d < 16 || this.t % 3 < 0.1)) w.explode();
      if (!m) return { acel: 1, freio: 0, vira: 0, mao: false, turbo: true, gira: 0, tomba: 0 };
      const s = Math.sin(v.rumo), c = Math.cos(v.rumo), dx = m.x - p[0], dz = m.z - p[2], f = (dx * s + dz * c) / (d || 1), l = (-dx * c + dz * s) / (d || 1);
      return { acel: Math.max(0, f), freio: Math.max(0, -f), vira: l, mao: false, turbo: true, gira: 0, tomba: 0 };
    }
    if (this.p.pediuVolta || (this.partida && this.pontos !== this.partida.motor.ponto && !this.partida.m.pontos.length)) { this.p.pediuVolta = false; this.planeja(); }
    if (Math.hypot(v.x - this.p.cam.x[this.p.i], v.z - this.p.cam.z[this.p.i]) > 45) this.planeja();
    const per = w.traf.unidades.filter((u) => Math.abs(u.x - v.x) + Math.abs(u.z - v.z) < 100).map((u) => ({ x: u.x, y: u.y, z: u.z, vx: Math.sin(u.yaw) * u.v, vz: Math.cos(u.yaw) * u.v }));
    for (const d of w.destrocos.values()) per.push({ x: d.p[0], y: d.p[1], z: d.p[2], vx: 0, vz: 0 });
    let c = this.p.comando(v, dt, T === 'ataque' ? [] : per, null, 1);
    const mira = (x: number, z: number, k = 2.6) => { c = { ...c, vira: clamp(-wrap(Math.atan2(x - v.x, z - v.z) - v.rumo) * k, -1, 1) }; };
    const s = Math.sin(v.rumo), co = Math.cos(v.rumo);
    if (T === 'furia') {
      let m = null as (typeof w.rivais)[number] | null, d = 75;
      for (const r of w.rivais) if (!r.batido) { const k = Math.hypot(r.v.x - v.x, r.v.z - v.z), f = (r.v.x - v.x) * s + (r.v.z - v.z) * co; if (k < d && f > -8) { d = k; m = r; } }
      if (m) { const q = 0.25; mira(m.v.x + Math.sin(m.v.rumo) * m.v.v * q, m.v.z + Math.cos(m.v.rumo) * m.v.v * q, 3.2); c.acel = 1; c.freio = 0; c.turbo = d > 6; c.mao = false; }
    }
    if (T === 'ataque') {
      let m = null as { x: number; z: number; v: number; yaw: number } | null, d = 70;
      for (const u of w.traf.unidades) { const dx = u.x - v.x, dz = u.z - v.z, f = dx * s + dz * co, l = Math.abs(dx * co - dz * s); if (TODOS[u.f].massa < 12000 && f > 3 && f < d && l < 4 + f * 0.22 && Math.cos(u.yaw - v.rumo) > 0.5) { d = f; m = u; } }
      if (m) { mira(m.x + Math.sin(m.yaw) * m.v * 0.3, m.z + Math.cos(m.yaw) * m.v * 0.3); c.acel = 1; c.freio = 0; }
      c.turbo = true;
    }
    if (T === 'manobras') {
      const M = this.partida!.motor, guarda = M.soma * M.mult > M.metas[0] * 0.4;
      // Derrapa só com a pista livre à frente e larga o bastante.
      const livre = !per.some((q) => { const f = (q.x - v.x) * s + (q.z - v.z) * co; return f > 0 && f < 75 && Math.abs((q.x - v.x) * co - (q.z - v.z) * s) < 6; });
      const reto = Math.abs(c.vira) < 0.3 && v.v > 26 && !guarda && livre && (v.chao.via < 0 || w.cid.vias[v.chao.via].meia > 8);
      if (reto && this.t % 2.6 < 1.5) c = { ...c, mao: this.t % 2.6 < 0.3, vira: Math.floor(this.t / 2.6) % 2 ? 0.6 : -0.6, acel: 1, freio: 0 };
      if (!v.noChao && v.tempoAr > 0.1) c = { ...c, gira: v.vy > -9 ? 1 : 0 };
    }
    if (T === 'cruzamento') { c.turbo = true; c.acel = 1; }
    else c.turbo = (c.turbo || (w.turbo.ligado && Math.abs(c.vira) < 0.4 && !c.freio)) && w.turbo.pronto;
    return c;
  }
}
