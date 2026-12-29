import { beforeAll, describe, expect, it } from 'vitest';
import type { Cidade } from '../src/city/cidade.ts';
import { iniciaFisica } from '../src/crash/destrocos.ts';
import { ficha } from '../src/drive/carros.ts';
import { PARADO } from '../src/drive/veiculo.ts';
import { FESTA, MISSOES } from '../src/missions/dados.ts';
import { converte, novo, registra, totalEstrelas } from '../src/save/save.ts';
import { Mundo } from '../src/sim/mundo.ts';
import { Robo } from '../src/sim/robo.ts';
import { niteroi, pista } from './mapa.ts';

const DT = 1 / 60;
let cid: Cidade, reta: Cidade;
beforeAll(async () => { await iniciaFisica(); cid = niteroi(); reta = pista(); });
const mundo = (id = 'marreta', onde = cid) => { const w = new Mundo(onde, ficha(id), 0xffffff); w.limpa(); return w; };

describe('mundo', () => {
  it('Show de Batidas: o carro quica, atinge outros e uma hora acaba', () => {
    const r: number[] = [];
    for (const rua of ['Avenida Ernani do Amaral Peixoto', 'Avenida Jornalista Alberto Francisco Torres', 'Alameda São Boaventura']) {
      const w = mundo(), j = w.jogador;
      const via = cid.vias.filter((v) => v.nome === rua).sort((a, b) => b.len - a.len)[0];
      w.largada(j, via.a, { via: via.i, direto: true }, 0, 40); w.abasteceTudo();
      w.modo = 'show'; w.energia = 100; j.protegido = 0;
      const s = Math.sin(j.v.yaw), c = Math.cos(j.v.yaw), robo = new Robo(w, null);
      w.bate(j, 18, [j.v.x + s * 2, j.v.y + 0.5, j.v.z + c * 2], [-s * 0.2, 0.3, -c * 0.2], 'show');
      let t = 0, quiques = 0;
      for (; t < 60 && !w.acabouBatida; t += DT) { w.ev.length = 0; w.passo(DT, robo.comando(DT)); if (process.env.V && Math.round(t * 60) % 60 === 0) { const d = w.destrocos.get(j.id)!; console.log(t.toFixed(0), d.p.map((q) => q.toFixed(0)).join(), 'E', w.energia.toFixed(0), 'perto', Math.min(...w.traf.unidades.map((u) => Math.hypot(u.x - d.p[0], u.z - d.p[2]))).toFixed(0), w.traf.unidades.length); } quiques += w.ev.filter((e) => e.t === 'quique').length; }
      console.log(rua, 'R$', w.prejuizo, 'carros', w.atingidos, 'quiques', quiques, 't', t.toFixed(1));
      expect(t).toBeLessThan(60); expect(quiques).toBeGreaterThan(3);
      r.push(w.prejuizo);
    }
    // O robô mira o carro mais perto sem ver paredes, então uma das ruas pode render pouco.
    expect(r.filter((v) => v > 100000).length).toBeGreaterThanOrEqual(2);
  });

  it('derrubada devolve à pista com turbo cheio e marca vingança', () => {
    const w = mundo('marreta', reta), j = w.jogador;
    w.largada(j, 'a', null, 0, 40);
    const r = w.rival(ficha('pipa'), 1, 'Teste', 'esquina', null, 0, 0.3, 3);
    w.poePerto(r, 20); r.protegido = 0; j.protegido = 0; w.passo(DT, PARADO);
    w.marcado = r.id; w.turbo.barra = 5; w.ev.length = 0;
    r.toque = { por: j.id, t: w.t };
    w.bate(r, 20, [r.v.x + 1, r.v.y + 0.5, r.v.z], [-1, 0, 0], 'parede');
    const e = w.ev.find((q) => q.t === 'derrubada');
    expect(e && e.t === 'derrubada' && e.vinganca && e.tipo === 'parede').toBe(true);
    expect(w.turbo.barra).toBe(200);
  });

  it('caminhão-tanque explode em cadeia e o número de destroços tem teto', () => {
    // Batida em cadeia é caótica: vale a média de cinco sorteios, não um só.
    const contas: number[] = [], v = reta.via('Ponte', 'ponte');
    for (let n = 0; n < 5; n++) {
      const w = mundo('marreta', reta); w.semeia(n);
      w.largada(w.jogador, 'ponte', { via: v.i, direto: true }, 0, 0);
      for (let s = 200; s < 420; s += 14) for (let f = 0; f < 4; f++) w.traf.poe(v, s, true, f, ficha('t_tanque'));
      w.jogador.protegido = 0; w.modo = 'cruzamento';
      const p = reta.ponto(v, 190, w.traf.lado(v, 0)); w.jogador.v.coloca(p.x, p.y, p.z, Math.atan2(p.dx, p.dz), 80);
      let explosoes = 0;
      for (let i = 0; i < 60 * 12; i++) { w.ev.length = 0; w.passo(DT, { ...PARADO, acel: 1 }); explosoes += w.ev.filter((e) => e.t === 'explosao').length; expect(w.destrocos.size).toBeLessThanOrEqual(41); expect(w.pecas.size).toBeLessThanOrEqual(50); }
      contas.push(explosoes);
      for (const d of w.destrocos.values()) expect(d.p.every(Number.isFinite)).toBe(true);
    }
    expect(Math.min(...contas), contas.join(' ')).toBeGreaterThan(0);
    expect(contas.reduce((x, y) => x + y) / 5, contas.join(' ')).toBeGreaterThan(2);
  });

  it('o trânsito anda dez minutos sem carro saltar de lugar', () => {
    const w = mundo(); w.largada(w.jogador, 'icarai', null, 0, 0); w.jogador.protegido = 1e9; w.abasteceTudo();
    const antes = new Map<number, [number, number]>(); let pior = 0;
    for (let i = 0; i < 60 * 600; i++) { w.traf.passo(DT, []); if (i % 5 === 0) w.traf.abastece(w.jogador.v.x, w.jogador.v.z, 0, 0, false); for (const u of w.traf.unidades) { const a = antes.get(u.id); if (a) pior = Math.max(pior, Math.hypot(u.x - a[0], u.z - a[1])); antes.set(u.id, [u.x, u.z]); } }
    expect(pior).toBeLessThan(1.1);
    expect(w.traf.unidades.length).toBeGreaterThan(30);
  });
});

describe('progresso', () => {
  it('cada missão tem o seu cruzamento, e a festa tem cinco provas de pontos', () => {
    expect(new Set(MISSOES.map((m) => m.no)).size).toBe(MISSOES.length);
    expect(FESTA.length).toBe(5); for (const m of FESTA) expect(['cruzamento', 'ataque', 'manobras']).toContain(m?.tipo);
  });
  it('estrelas só sobem, licença e carros chegam, 120 dá o prêmio', () => {
    const p = novo();
    registra(p, 101, 3, 1, true); registra(p, 101, 1, 3, true);
    expect(p.estrelas[101]).toBe(3); expect(p.recordes[101]).toBe(1);
    for (let n = 102; n <= 103; n++) registra(p, n, 3, 5, false);
    expect(registra(p, 104, 3, 5, false)).toMatchObject({ subiu: 1, carros: ['relampago', 'pipa'] });
    for (let n = 105; n <= 140; n++) registra(p, n, 3, 5, false);
    expect(totalEstrelas(p)).toBe(120); expect(p.carros).toContain('limite');
  });
  it('quem jogou na baía mantém estrelas e carros; recordes de lá recomeçam', () => {
    const { mapa: _, ...velho } = { ...novo(), estrelas: { 1: 3, 40: 2, 101: 1 }, recordes: { 1: 9, 101: 4 }, carros: ['fubica', 'cometa'], placas: [1, 2], saltos: [3], ruas: { 'Avenida Atlântica': { tempo: 9 }, 'Rua Gavião (Niterói real)': { show: 5 } } };
    const p = converte(velho);
    expect(p).toMatchObject({ mapa: 'niteroi', estrelas: { 1: 3, 40: 2, 101: 1 }, recordes: { 101: 4 }, carros: ['fubica', 'cometa'], placas: [], saltos: [], ruas: { 'Rua Gavião': { show: 5 } } });
    expect(Object.keys(p.recordes!)).toEqual(['101']); expect(converte(p)).toBe(p);
  });
});
