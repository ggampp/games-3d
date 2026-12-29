import type { Cidade } from '../city/cidade.ts';
import { caminho, destinoNo } from '../city/guia.ts';
import { clamp } from '../core/util.ts';
import { Dano } from '../crash/dano.ts';
import { molde } from '../crash/forma.ts';
import { FREQUENCIA, indice, TODOS } from '../drive/carros.ts';
import type { Palco } from './palco.ts';

type V3 = [number, number, number]; type Q4 = [number, number, number, number];
const PASSO = 3, VEL = 17;
/** Cada plano: ângulo em volta do carro a partir da frente dele, distância, altura e lente. O carro fica à direita, fora das opções. */
const PLANOS = [
  { a: 0.5, gira: 0.03, d: 5.9, y: 0.95, fov: 47, lado: 1.75, seg: 13 },
  { a: 1.28, gira: -0.025, d: 6.6, y: 1.25, fov: 44, lado: 1.8, seg: 10 },
  { a: 2.55, gira: 0.03, d: 8.2, y: 2.5, fov: 50, lado: 2.2, seg: 11 },
  { a: 0.2, gira: 0.05, d: 7.6, y: 2.1, fov: 42, lado: 1.9, seg: 11 },
];

/**
 * A cena do menu: o carro do jogador derrapa pela Avenida Atlântica, do Leme ao Posto Seis. É ensaiada, sem física e sem trânsito de verdade:
 * nada bate, e a câmera sabe sempre onde o carro vai estar.
 */
export class CenaMenu {
  private p: V3[] = []; private t = 0; private s = 40; private fi = 0; private cor = 0; private dano!: Dano; private rodas = 0;
  private outros: { fi: number; cor: number; dano: Dano; em: number }[] = [];
  /** Avisa quando a volta recomeça, para a troca ficar atrás da passada de pneu. */
  recomeca: () => void = () => { /* nada */ };
  constructor(cid: Cidade) {
    const de = cid.nos.princesa, v = cid.vias.find((q) => q.nome === 'Avenida Atlântica' && q.a === 'princesa' && q.len > 500)!, a = cid.ponto(v, 30, v.meia * 0.4), c = caminho(cid, { x: a.x, y: de.y, z: a.z, rumo: Math.atan2(a.dx, a.dz) }, destinoNo(cid, 'posto6'));
    // Pontos a cada 3 m, com a curva amaciada: a câmera não perdoa quina.
    const l = (c?.p ?? []).map((q) => [...q] as V3); let falta = 0; for (let i = 1; i < l.length; i++) { const d = Math.hypot(l[i][0] - l[i - 1][0], l[i][2] - l[i - 1][2]); for (; falta < d; falta += PASSO) { const k = falta / d; this.p.push([l[i - 1][0] + (l[i][0] - l[i - 1][0]) * k, l[i - 1][1] + (l[i][1] - l[i - 1][1]) * k, l[i - 1][2] + (l[i][2] - l[i - 1][2]) * k]); } falta -= d; }
    for (let r = 0; r < 14; r++) this.p = this.p.map((q, i, m) => (i && i < m.length - 1 ? [0, 1, 2].map((e) => (m[i - 1][e] + q[e] * 2 + m[i + 1][e]) / 4) as V3 : q));
    const rua = Object.keys(FREQUENCIA).filter((id) => !/onibus|caminhao|tanque|1113/.test(id)); this.outros = Array.from({ length: 9 }, (_, i) => { const fi = indice(rua[(i * 7 + 3) % rua.length]), f = TODOS[fi]; return { fi, cor: f.cores[i % f.cores.length], dano: new Dano(molde(f)), em: i * 61 + (i % 3) * 11 }; });
  }
  get comp() { return (this.p.length - 1) * PASSO; }
  comeca(fi: number, cor: number) { this.fi = fi; this.cor = cor; this.dano = new Dano(molde(TODOS[fi])); this.t = 0; this.s = 40; }
  /** Onde o carro está: é em volta daqui que as ruas precisam existir. */
  get pos(): V3 { return this.em(this.s).p; }
  /** Vaga da garagem: na pista da praia, com o calçadão e o mar atrás. `v` aponta para o mar. */
  vaga(cid: Cidade) { const e = this.em(this.comp * 0.452), v: [number, number] = [e.dz, -e.dx], x = e.p[0] + v[0] * 15.4, z = e.p[2] + v[1] * 15.4; return { pos: [x, cid.chao(x, z, e.p[1] + 1).y + 0.05, z] as V3, v }; }
  private em(s: number) { const n = this.p.length - 1, u = clamp(s / PASSO, 0, n - 0.001), i = Math.floor(u), k = u - i, a = this.p[i], b = this.p[i + 1], d = Math.hypot(b[0] - a[0], b[2] - a[2]) || 1; return { p: [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k] as V3, dx: (b[0] - a[0]) / d, dz: (b[2] - a[2]) / d }; }
  passo(real: number, pal: Palco) {
    this.t += real; this.s += VEL * real; if (this.s > this.comp - 60) { this.s = 40; this.t = 0; pal.fx.limpa(); this.recomeca(); }
    const t = this.t, f = TODOS[this.fi], F = pal.frota, moto = f.forma === 'moto', o = this.em(this.s), adiante = this.em(this.s + 14);
    // Vai e volta de traseira: o ângulo segura no máximo e troca de lado depressa.
    const g = moto ? 0 : Math.tanh(2.4 * Math.sin(t * 0.62)) * 0.52, vai = Math.sin(t * 0.62 - 0.7) * 1.7, x = o.p[0] - o.dz * vai, z = o.p[2] + o.dx * vai, y = o.p[1] + 0.06, rumo = Math.atan2(o.dx + adiante.dx, o.dz + adiante.dz), yaw = rumo + g, rola = -g * 0.075 + Math.sin(t * 17) * 0.004;
    this.rodas += (VEL * real) / f.roda; const a = Math.sin(yaw / 2), b = Math.cos(yaw / 2), r = Math.sin(rola / 2), q = Math.cos(rola / 2);
    F.inicio();
    F.carro({ id: 60001, fi: this.fi, cor: this.cor, p: [x, y, z], q: [a * r, a * q, b * r, b * q] as Q4, dano: this.dano, vira: -g * 0.85, giro: this.rodas, v: VEL, freio: false }, t); F.chao(x, y, z, yaw, this.fi, 0);
    // Quem vem pela outra pista.
    this.outros.forEach((c, i) => { const s = this.s + ((((c.em - t * (VEL + 13)) % 549) + 549) % 549) - 110, e = this.em(s), px = e.p[0] + e.dz * 12.2, pz = e.p[2] - e.dx * 12.2, w = Math.atan2(-e.dx, -e.dz); if (s < 4 || s > this.comp - 4) return; F.carro({ id: 60010 + i, fi: c.fi, cor: c.cor, p: [px, e.p[1] + 0.05, pz], q: [0, Math.sin(w / 2), 0, Math.cos(w / 2)], dano: c.dano, vira: 0, giro: t * 40, v: 13, freio: false }, t); F.chao(px, e.p[1] + 0.05, pz, w, c.fi, 0); });
    F.fim();
    const sn = Math.sin(yaw), c = Math.cos(yaw), solta = Math.abs(g) > 0.3; if (real > 0) for (const i of [-1, 1]) {
      const l = f.larg * 0.42 * i, X = x - sn * f.eixo + c * l, Z = z - c * f.eixo - sn * l;
      if (solta) { pal.fx.marca(8000 + i, X, y - 0.05, Z, sn, c); for (let n = real * 62; n > Math.random(); n--) pal.fx.fumaPneu([X, y, Z], false, [o.dx * VEL * 0.6, 0, o.dz * VEL * 0.6]); if (i * g > 0 && Math.random() < real * 7) pal.fx.faisca([X, y + 0.08, Z], 5, [o.dx * VEL * 0.5, 1, o.dz * VEL * 0.5]); } else pal.fx.semMarca(8000 + i);
    }
    let k = 0, u = t % PLANOS.reduce((m, l) => m + l.seg, 0); while (u > PLANOS[k].seg) u -= PLANOS[k++].seg;
    const P = PLANOS[k], m = rumo + P.a + P.gira * u, d = P.d * clamp(f.comp / 4.3, 0.75, 1.25), cx = x + Math.sin(m) * d, cz = z + Math.cos(m) * d;
    pal.fixa([cx, y + P.y, cz], [x - Math.cos(m) * P.lado, y + 0.75, z + Math.sin(m) * P.lado], P.fov);
  }
}
