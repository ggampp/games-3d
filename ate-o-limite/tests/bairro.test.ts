import { describe, expect, it } from 'vitest';
import { niteroi } from './mapa.ts';

const cid = niteroi(), locais = cid.vias.filter((v) => v.tipo === 'local');

describe('Piratininga com todas as ruas', () => {
  it('são mais de 200 trechos e quase todos se ligam ao resto da cidade', () => {
    expect(locais.length).toBeGreaterThan(200); expect(locais.reduce((n, v) => n + v.len, 0)).toBeGreaterThan(28000);
    expect(locais.filter((v) => cid.ligacoes[v.a].length > 1 || cid.ligacoes[v.b].length > 1).length / locais.length).toBeGreaterThan(0.98);
    // Da avenida da praia se chega a todas elas de carro.
    const praia = cid.vias.find((v) => /Tamandaré/.test(v.nome))!; for (const v of locais) expect(cid.rota(praia.a, v.a).length + Number(praia.a === v.a), v.nome).toBeGreaterThan(0);
  });
  it('nenhuma rua de bairro repete outra', () => {
    const visto = new Set<string>(); for (const v of [...cid.vias].sort((a, b) => Number(a.tipo === 'local') - Number(b.tipo === 'local'))) { const n = v.px.length >> 1, k = [[v.a, v.b].sort().join('>'), v.px[n].toFixed(0), v.pz[n].toFixed(0)].join('|'); if (v.tipo === 'local') expect(visto.has(k), `${v.nome} ${k}`).toBe(false); visto.add(k); }
  });
  it('as ruas têm nome de verdade', () => {
    const nomes = new Set(locais.map((v) => v.nome)); expect(nomes.size).toBeGreaterThan(60); expect(nomes.has('Via Chico Xavier')).toBe(true); expect(locais.filter((v) => /sem nome/i.test(v.nome)).length / locais.length).toBeLessThan(0.3);
  });
  it('as casas ficam em terra, fora do asfalto e sem uma em cima da outra', () => {
    const c = cid.predios.filter((p) => p.casa && cid.noBairro(p.x, p.z)); expect(c.length).toBeGreaterThan(3000);
    for (const p of c) { expect(cid.queAgua(p.x, p.z), `casa em ${p.x},${p.z}`).toBe(0); expect(cid.livre(p.x, p.z, 1)).toBe(true); }
    const g = new Map<string, number[][]>(); let juntas = 0;
    for (const p of c) { const i = Math.floor(p.x / 8), j = Math.floor(p.z / 8); for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (const q of g.get(`${i + a},${j + b}`) ?? []) if (Math.hypot(q[0] - p.x, q[1] - p.z) < 3) juntas++; const k = `${i},${j}`; if (!g.has(k)) g.set(k, []); g.get(k)!.push([p.x, p.z]); } expect(juntas).toBe(0);
  });
  it('a lagoa não é mar, e a praia é de areia da avenida até a água', () => {
    expect(cid.queAgua(3400, 6900)).toBe(2); expect(cid.queAgua(3000, 8400)).toBe(1);
    const l = cid.vias.filter((q) => /Tamandaré/.test(q.nome) && q.tipo !== 'local' && q.px[0] > 1700 && q.px[0] < 4000); expect(l.length).toBeGreaterThan(25);
    for (const v of l) { const p = [-1, 1].map((k) => cid.ponto(v, v.len / 2, k * (v.meia + 25))).sort((a, b) => b.z - a.z)[0]; expect(cid.ehAreia(p.x, p.z), `${p.x},${p.z}`).toBe(true); }
  });
  it('Icaraí e Santa Rosa: ruas pequenas com prédios e casas, e a praia aberta para o mar', () => {
    const ruas = locais.filter((v) => cid.qualBairro(v.px[0], v.pz[0]) === 1); expect(ruas.length).toBeGreaterThan(190);
    for (const n of ['Rua Ator Paulo Gustavo', 'Rua Doutor Tavares de Macedo', 'Rua Nóbrega', 'Rua Vital Brasil Filho']) expect(ruas.some((v) => v.nome === n), n).toBe(true);
    const p = cid.predios.filter((q) => cid.qualBairro(q.x, q.z) === 1 && cid.denso(q.x, q.z)); expect(p.filter((q) => q.casa).length).toBeGreaterThan(300); expect(p.filter((q) => !q.casa).length).toBeGreaterThan(600);
    // Entre a avenida e o mar não sobra prédio nenhum.
    const orla = cid.vias.filter((v) => v.nome === 'Avenida Jornalista Alberto Francisco Torres' && v.tipo !== 'local' && cid.orlaIcarai(v.px[v.px.length >> 1], v.pz[v.pz.length >> 1])); expect(orla.length).toBeGreaterThan(5);
    expect(p.filter((q) => q.h > 5 && cid.areia(q.x, q.z)).map((q) => `${q.x.toFixed(0)},${q.z.toFixed(0)}`)).toEqual([]);
  });
  it('Centro, Ponta d\'Areia e Ingá: ruas pequenas com nome, e o aterro das barcas aberto', () => {
    const ruas = locais.filter((v) => v.px[0] < -10 && v.pz[0] < 2820 && !(v.px[0] > -330 && v.pz[0] > 1480)); expect(ruas.length).toBeGreaterThan(170);
    for (const n of ['Rua Marquês de Caxias', 'Rua Visconde de Sepetiba', 'Rua da Penha', 'Rua Visconde de Uruguai']) expect(ruas.some((v) => v.nome === n), n).toBe(true);
    const aterro = cid.predios.filter((p) => p.x < -1230 && p.x > -1450 && p.z > 220 && p.z < 580); expect(aterro.length).toBeLessThan(12);
  });
  it('São Francisco e Charitas: ruas com nome, casas, e nada entre a avenida e o mar', () => {
    const ruas = locais.filter((v) => v.px[0] > 400 && v.px[0] < 3150 && v.pz[0] > 3080 && v.pz[0] < 5950); expect(ruas.length).toBeGreaterThan(200);
    for (const n of ['Rua Timbiras', 'Rua General Rondon', 'Rua Tupinambás', 'Avenida Taubaté']) expect(ruas.some((v) => v.nome === n), n).toBe(true);
    const orla = cid.vias.filter((v) => /Quintino Bocaiúva|Sylvio Picanço/.test(v.nome) && v.tipo !== 'local' && v.pz[0] > 3400 && v.pz[0] < 4400); expect(orla.length).toBeGreaterThan(8);
    expect(cid.muros.filter((m) => cid.orlaFrancisco(m.ax, m.az) && cid.areia(m.ax, m.az)).length).toBe(0);
    expect(cid.predios.filter((p) => p.casa && cid.noBairro(p.x, p.z) && cid.areia(p.x, p.z) && p.h > 5).map((p) => `${p.x.toFixed(0)},${p.z.toFixed(0)}`)).toEqual([]);
  });
  it('muros não fecham a rua, e nenhum fica dentro da pista', () => {
    expect(cid.muros.length).toBeGreaterThan(3000);
    for (const m of cid.muros) for (const f of [0, 0.25, 0.5, 0.75, 1]) expect(cid.livre(m.ax + (m.bx - m.ax) * f, m.az + (m.bz - m.az) * f, 1), `${m.ax.toFixed(0)},${m.az.toFixed(0)}`).toBe(true);
  });
});
