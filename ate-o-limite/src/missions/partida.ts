import { clamp, damp } from '../core/util.ts';
import { CARROS, ficha } from '../drive/carros.ts';
import type { Mundo } from '../sim/mundo.ts';
import { RIVAIS, type Missao } from './dados.ts';
import { Motor, type Efeito, type Foto } from './motor.ts';

/** Ajuda para quem está atrás do líder, em metros pelas ruas: nada até 20 m, crescendo até 8% de velocidade e arrancada aos 300 m. */
export const embaloDe = (atras: number) => 1 + 0.08 * clamp((atras - 20) / 280, 0, 1);

/** Liga a missão ao mundo: prepara a largada, tira as fotos e aplica os efeitos. */
export class Partida {
  motor: Motor;
  contagem = 3;
  comp = 0;
  private resto: number[] = [];
  private contou = false; private falta = 0; private tFalta = 0;
  private w: Mundo;
  readonly m: Missao;

  constructor(w: Mundo, m: Missao, carro?: { f: string; cor: number }) {
    this.w = w; this.m = m;
    if (m.carro) { const f = ficha(m.carro); w.trocaCarro(f, m.nome === 'Ambulância' ? 0xf5f5f0 : f.cores[0]); } else if (carro) w.trocaCarro(ficha(carro.f), carro.cor);
    w.limpa();
    const seq = [m.no, ...m.pontos], rota = [];
    for (let i = 1; i < seq.length; i++) { const r = w.cid.rota(seq[i - 1], seq[i]); rota.push(...r); this.resto.push(r.reduce((s, t) => s + w.cid.vias[t.via].len, 0)); }
    this.comp = this.resto.reduce((a, b) => a + b, 0);
    this.motor = new Motor(m, this.comp);
    const T = m.tipo, l0 = w.cid.ligacoes[m.no].map((l) => ({ via: l.via, direto: w.cid.vias[l.via].a === m.no })).sort((a, b) => w.cid.vias[b.via].meia - w.cid.vias[a.via].meia)[0];
    const linha = ['corrida', 'eliminacao'].includes(T), nr = m.rivais ?? 0;
    w.largada(w.jogador, m.no, rota[0] ?? l0, m.turma ? m.turma.vaga : linha ? nr : 0);
    if (m.so) w.traf.so = m.so;
    w.traf.densidade = m.dens ?? (linha ? 0.75 : 1);
    if (linha) for (let i = 0; i < nr; i++) {
      const evita = new Set<number>(), r = [];
      for (let k = 1; k < seq.length; k++) { const q = w.cid.rota(seq[k - 1], seq[k], i % 3 === 2 && T === 'corrida' ? evita : undefined); r.push(...q); if (i % 3 === 0) for (const t of q) evita.add(t.via); }
      const f = CARROS[(m.n * 3 + i * 5) % CARROS.length], c = w.rival(f, f.cores[(i + 1) % 3], RIVAIS[i], m.no, r, 0.25 + (m.hab ?? 0) * 0.4, m.hab ?? 0.3, 99);
      w.largada(c, m.no, r[0], i);
      c.piloto!.i = 0;
    }
    if (T === 'furia' || T === 'alvo') for (let i = 0; i < nr; i++) {
      const id = T === 'alvo' ? (m.n === 3 ? 'britadeira' : m.n === 12 ? (i % 2 ? 'garoa' : 'cinquentinha') : ['touro', 'marreta', 'jamanta'][i % 3]) : ['Estiva', 'Comboio'].includes(m.nome) ? ['jamanta', 'marreta', 'britadeira'][i % 3] : CARROS[(m.n + i * 5) % CARROS.length].id;
      const f = ficha(id), c = w.rival(f, m.n === 3 ? 0x15171a : f.cores[(i + 1) % 3], RIVAIS[i], m.no, null, T === 'alvo' ? 0.75 + (m.hab ?? 0) * 0.25 : 0.35 + (m.hab ?? 0) * 0.3, m.hab ?? 0.3, 99);
      w.poePerto(c, T === 'alvo' ? -40 - i * 16 : i % 2 ? -30 - i * 9 : 30 + i * 9);
    }
    w.acumula = T === 'furia' || T === 'alvo';
    if (T === 'cruzamento') {
      w.modo = 'cruzamento'; w.traf.distraidos = true;
      const alvo = m.pontos[m.pontos.length - 1];
      // Enche as ruas que chegam ao cruzamento.
      for (const l of w.cid.ligacoes[alvo]) { const v = w.cid.vias[l.via], ida = v.b === alvo; if (v.tipo === 'servico') continue; for (let q = 0; q < v.faixas; q++) for (let d = 16; d < Math.min(v.len - 10, 260); d += 24 / (m.dens ?? 1) + (q % 2) * 5) if (w.traf.unidades.length < 95) w.traf.poe(v, v.len - w.cid.raioNo[alvo] - d, ida, q); }
      w.traf.maximo = 95;
    } else w.traf.maximo = 60;
    w.abasteceTudo();
    w.destino = this.alvo;
    w.turbo.tamanho = 1; w.turbo.barra = T === 'cruzamento' ? 100 : 40;
    this.falta = this.comp;
  }

  /** Metros até a chegada, pelas ruas. */
  get faltam() { return this.falta; }
  get alvo(): string | null { return this.motor.ponto < this.m.pontos.length ? this.m.pontos[this.motor.ponto] : null; }

  foto(): Foto {
    const w = this.w, j = w.jogador, v = j.v, a = this.alvo, n = a ? w.cid.nos[a] : null;
    const d = n ? Math.hypot(v.x - n.x, v.z - n.z) : 0, chegou = !!n && !j.batido && d < w.cid.raioNo[a!] + 17 && Math.abs(v.y - n.y) < 26;
    this.tFalta -= 1 / 60;
    if (this.tFalta <= 0 && a && (this.m.rivais || this.m.turma)) { this.tFalta = this.m.turma ? 0.1 : 0.4; this.falta = w.distancia(v, a) + this.resto.slice(this.motor.ponto + 1).reduce((x, y) => x + y, 0); }
    return {
      faltaPonto: d, falta: this.falta, chegouPonto: chegou, batido: j.batido, acabouBatida: w.acabouBatida, prejuizo: w.prejuizo,
      rivais: this.m.turma?.rivais() ?? w.rivais.map((r) => ({ id: r.id, falta: r.piloto!.falta(), fora: r.fora })), derrapando: v.derrapando, v: v.v, noChao: v.noChao,
    };
  }

  passo(dt: number): Efeito[] {
    const w = this.w, f = this.foto(), ef = this.motor.tick(dt, f, w.ev, w.jogador.id);
    if (f.chegouPonto) { this.tFalta = 0; w.destino = this.alvo; }
    for (const e of ef) if (e.e === 'elimina') { const r = w.rivais.find((q) => q.id === e.id); if (r) { r.fora = true; w.dest.tira(r.id); w.destrocos.delete(r.id); w.ev.push({ t: 'explosao', p: [r.v.x, r.v.y, r.v.z], r: 4 }); } }
    // Quem está atrás anda um pouco mais; quem está na frente alivia.
    // Nas travessias longas, com quilômetros de reta, ele alivia mais: senão uma batida decide a corrida.
    const alivio = this.comp > 9000 && this.m.tipo === 'corrida' ? -0.95 : -0.6;
    if (this.m.tipo === 'corrida' || this.m.tipo === 'eliminacao') for (const r of w.rivais) r.folga = Math.max(alivio, Math.min(0.6, (r.piloto!.falta() - f.falta) / 260));
    if (this.m.tipo === 'corrida' || this.m.tipo === 'eliminacao') {
      let lider = Infinity; for (const r of f.rivais) if (!r.fora) lider = Math.min(lider, r.falta);
      const v = w.jogador.v, e = embaloDe(f.falta - lider); v.embalo = damp(v.embalo, e, 0.8, dt);
      if (!this.contou && this.motor.t > 8 && v.embalo > 1.03) { this.contou = true; ef.push({ e: 'aviso', txt: 'Você está atrás: o carro corre um pouco mais' }); }
    }
    if (this.m.tipo === 'alvo') for (const r of w.rivais) r.folga = Math.max(r.folga, 0.1);
    return ef;
  }
  acaba() { const w = this.w; w.modo = 'normal'; w.traf.distraidos = false; w.traf.so = null; w.traf.maximo = 60; w.traf.densidade = 1; w.destino = null; w.acumula = false; w.rivais.length = 0; w.jogador.v.embalo = 1; if (w.jogador.batido) w.volta(false); w.jogador.dano.limpa(); }
}
