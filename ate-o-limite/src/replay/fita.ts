import type { Quat, V3 } from '../core/util.ts';
import type { Choque } from '../crash/dano.ts';
import type { Evento, Mundo } from '../sim/mundo.ts';

/**
 * Replay por gravação: guarda onde cada coisa estava, 60 vezes por segundo, e os acontecimentos.
 * O amassado não é gravado: refazer os mesmos choques, na mesma ordem, dá a mesma lataria.
 */
export const BYTES = 18, MAX_ATORES = 96, MEMORIA = 45 * 60;

export interface Ator {
  id: number; fi: number; cor: number;
  /** -1 é carro inteiro; o resto é a peça solta. */
  peca: number;
  /** Quadro (relativo ao começo da fita) em que apareceu. */
  de: number;
  /** Choques sofridos antes do começo da fita. */
  antes: Choque[];
}
export interface Marca { q: number; e: Evento }
export interface Fita {
  versao: 1; quadros: ArrayBuffer[]; atores: Ator[]; marcas: Marca[];
  /** Quadro da batida e quem bateu. */
  batida: number; foco: number;
  info: { quando: number; lugar: string; prejuizo: number; forca: number; atingidos: number; pecas: number; voo: number; carro: number; titulo: string; /** Mapa real onde foi gravada; sem isso, a baía. */ mapa?: string };
  favorita?: boolean; chave?: number;
}

const R2 = Math.SQRT1_2;
/** Rotação em 32 bits: guarda as três menores componentes. */
export function empacota(q: Quat): number {
  let m = 0;
  for (let i = 1; i < 4; i++) if (Math.abs(q[i]) > Math.abs(q[m])) m = i;
  const s = q[m] < 0 ? -1 : 1;
  let r = m, k = 2;
  for (let i = 0; i < 4; i++) if (i !== m) { r += Math.round(((q[i] * s) / R2 * 0.5 + 0.5) * 1023) * 2 ** k; k += 10; }
  return r;
}
export function desempacota(v: number, out: Quat = [0, 0, 0, 1]): Quat {
  const m = v & 3;
  let k = 2, soma = 0;
  for (let i = 0; i < 4; i++) if (i !== m) { const c = ((Math.floor(v / 2 ** k) & 1023) / 1023 * 2 - 1) * R2; out[i] = c; soma += c * c; k += 10; }
  out[m] = Math.sqrt(Math.max(0, 1 - soma));
  return out;
}

export interface Pose { id: number; p: V3; q: Quat }
export function escreveQuadro(l: Pose[]): ArrayBuffer {
  const b = new ArrayBuffer(l.length * BYTES), d = new DataView(b);
  l.forEach((a, i) => { const o = i * BYTES; d.setUint16(o, a.id & 0xffff, true); d.setFloat32(o + 2, a.p[0], true); d.setFloat32(o + 6, a.p[1], true); d.setFloat32(o + 10, a.p[2], true); d.setUint32(o + 14, empacota(a.q), true); });
  return b;
}
export function leQuadro(b: ArrayBuffer): Map<number, Pose> {
  const d = new DataView(b), m = new Map<number, Pose>();
  for (let o = 0; o < b.byteLength; o += BYTES) m.set(d.getUint16(o, true), { id: d.getUint16(o, true), p: [d.getFloat32(o + 2, true), d.getFloat32(o + 6, true), d.getFloat32(o + 10, true)], q: desempacota(d.getUint32(o + 14, true)) });
  return m;
}

export class Gravador {
  private q: ArrayBuffer[] = [];
  private ini = 0;
  private atores = new Map<number, Ator>();
  private marcas: Marca[] = [];
  private zera: { id: number; q: number }[] = [];
  /** Número do quadro atual desde o começo do jogo. */
  n = 0;

  grava(w: Mundo) {
    const l: Pose[] = [], j = w.jogador, foco = j.batido ? w.destrocos.get(j.id)?.p ?? [j.v.x, j.v.y, j.v.z] : [j.v.x, j.v.y, j.v.z];
    const poe = (id: number, fi: number, cor: number, peca: number, p: V3, q: Quat) => {
      if (l.length >= MAX_ATORES) return;
      l.push({ id, p, q });
      const k = id & 0xffff;
      if (!this.atores.has(k)) this.atores.set(k, { id: k, fi, cor, peca, de: this.n, antes: [] });
    };
    for (const c of [j, ...w.rivais]) if (!c.fora && !c.batido) poe(c.id, c.fi, c.cor, -1, [c.v.x, c.v.y, c.v.z], [...c.v.quat()] as Quat);
    for (const d of w.destrocos.values()) poe(d.id, d.fi, d.cor, -1, d.p, d.q);
    for (const p of w.pecas.values()) poe(p.id, p.fi, p.cor, p.peca, p.p, p.q);
    const perto = w.traf.unidades.map((u) => ({ u, d: (u.x - foco[0]) ** 2 + (u.z - foco[2]) ** 2 })).filter((a) => a.d < 26000).sort((a, b) => a.d - b.d);
    for (const { u } of perto) { const s = Math.sin(u.yaw / 2), c = Math.cos(u.yaw / 2), a = Math.sin(u.pitch / 2), b = Math.cos(u.pitch / 2); poe(u.id, u.f, u.cor, -1, [u.x, u.y, u.z], [a * c, b * s, -a * s, b * c]); }
    this.q.push(escreveQuadro(l));
    for (const e of w.ev) if (e.t !== 'contramao' && e.t !== 'fina') this.marcas.push({ q: this.n, e: { ...e } });
    this.n++;
    if (this.q.length > MEMORIA + 300) {
      const corta = this.q.length - MEMORIA;
      this.q.splice(0, corta);
      this.ini += corta;
      // O que saiu da memória continua valendo como estado inicial dos carros que ainda existem.
      let i = 0;
      for (; i < this.marcas.length && this.marcas[i].q < this.ini; i++) this.dobra(this.marcas[i].e, (id) => this.atores.get(id));
      this.marcas.splice(0, i);
      const vivos = new Set<number>();
      for (let k = 0; k < this.q.length; k += 20) { const d = new DataView(this.q[k]); for (let o = 0; o < d.byteLength; o += BYTES) vivos.add(d.getUint16(o, true)); }
      for (const [id, a] of this.atores) if (!vivos.has(id) && a.de < this.ini) this.atores.delete(id);
    }
  }
  private dobra(e: Evento, a: (id: number) => Ator | undefined) {
    if (e.t === 'choque') a(e.id & 0xffff)?.antes.push(e.c);
    if (e.t === 'voltou') { const q = a(e.id & 0xffff); if (q) q.antes = []; }
  }
  /** O carro foi consertado (oficina ou nova partida). */
  conserta(id: number) { this.marcas.push({ q: this.n, e: { t: 'voltou', id } }); this.zera.push({ id, q: this.n }); }

  /** Recorta um trecho. `de` e `ate` são números de quadro. */
  recorta(de: number, ate: number, batida: number, foco: number, info: Fita['info']): Fita {
    de = Math.max(de, this.ini); ate = Math.min(ate, this.n);
    const quadros = this.q.slice(de - this.ini, ate - this.ini), usados = new Set<number>();
    for (const b of quadros) { const d = new DataView(b); for (let o = 0; o < d.byteLength; o += BYTES) usados.add(d.getUint16(o, true)); }
    const atores = new Map<number, Ator>();
    for (const id of usados) { const a = this.atores.get(id); if (a) atores.set(id, { ...a, de: Math.max(0, a.de - de), antes: [...a.antes] }); }
    const marcas: Marca[] = [];
    for (const m of this.marcas) { if (m.q >= ate) break; if (m.q < de) this.dobra(m.e, (id) => atores.get(id)); else marcas.push({ q: m.q - de, e: m.e }); }
    return { versao: 1, quadros, atores: [...atores.values()], marcas, batida: batida - de, foco: foco & 0xffff, info };
  }
  get inicio() { return this.ini; }
}

/** Choques que valem para cada carro num instante da fita. Serve para ir e voltar no tempo. */
export function choquesAte(f: Fita, quadro: number): Map<number, Choque[]> {
  const m = new Map<number, Choque[]>();
  for (const a of f.atores) m.set(a.id, [...a.antes]);
  for (const k of f.marcas) {
    if (k.q > quadro) break;
    if (k.e.t === 'choque') { const id = k.e.id & 0xffff, l = m.get(id); if (l) l.push(k.e.c); else m.set(id, [k.e.c]); }
    if (k.e.t === 'voltou') m.set(k.e.id & 0xffff, []);
  }
  return m;
}
export const tamanho = (f: Fita) => f.quadros.reduce((s, q) => s + q.byteLength, 0) + JSON.stringify(f.marcas).length;
