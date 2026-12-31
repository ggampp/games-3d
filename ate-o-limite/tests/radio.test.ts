import { existsSync, readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { ESTACOES, Radio, SEGUINTE, type Estacao } from '../src/audio/radio.ts';
import { MISSOES } from '../src/missions/dados.ts';

type Item = { arquivo: string; segundos: number; texto?: string; entra?: number };
const man = JSON.parse(readFileSync('public/audio/manifesto.json', 'utf8')) as Record<string, Item[]>;
/** Uma rádio de mentira que anota tudo. `mudo`: o locutor não consegue falar. */
function estudio(mudo = false) {
  const l: string[] = [], e = {
    musica: (n: string) => { const i = man[n]?.[0]; return i ? { segundos: i.segundos, entra: i.entra ?? 0, texto: i.texto ?? '' } : null; }, poe: (n: string, de: number) => { l.push(`poe ${n} ${de.toFixed(0)}`); }, tira: () => {}, onde: () => null,
    fala: (id: string) => { if (mudo) return 0; const i = man[`${r.estacao}_${id}`]?.[0]; expect(i, id).toBeDefined(); l.push(id); return i!.segundos; }, missao: () => { l.push('missao'); return 6; }, tocando: () => {},
  }, r: Radio = new Radio(e, (() => { let s = 7; return () => (s = (s * 16807) % 2147483647) / 2147483647; })());
  return { r, l, anda: (seg: number, livre = true) => { for (let t = 0; t < seg; t += 0.1) r.passo(0.1, livre); } };
}

describe('rádios', () => {
  it('têm gravadas as 40 missões, os comentários e as músicas, e cada arquivo existe', () => {
    for (const e of Object.keys(ESTACOES) as Estacao[]) {
      const ids = [...MISSOES.map((m) => `${e}_missao_${m.n}`), ...['abertura_1', 'abertura_2', 'ponte_vento', 'ponte_obra', 'ponte_queda', 'batida_grande', 'rival_solto', 'sequencia', 'volta_1', 'volta_2'].map((q) => `${e}_${q}`), ...ESTACOES[e].musicas.flatMap((m) => [`${e}_vem_${m}`, `musica_${e}_${m}`])];
      for (const i of ids) { expect(man[i]?.[0].texto, i).toBeTruthy(); expect(existsSync(`public/audio/${man[i][0].arquivo}`), i).toBe(true); }
      // Cada chamada diz o nome da missão.
      for (const m of MISSOES) expect(man[`${e}_missao_${m.n}`][0].texto!.toLowerCase()).toContain(m.nome.toLowerCase());
    }
  });
  it('abre com o locutor, apresenta a música e fala em cima da introdução', () => {
    const { r, l, anda } = estudio(); r.liga('rock'); expect(l).toEqual(['abertura_1']); anda(25); expect(l[1]).toMatch(/^vem_/); expect(l[2]).toBe(`poe musica_rock_${l[1].slice(4)} 0`);
  });
  it('toca todas as músicas antes de repetir e nunca repete em seguida', () => {
    const { r, l, anda } = estudio(); r.liga('samba'); anda(2400); const p = l.filter((q) => q.startsWith('poe')).map((q) => q.split(' ')[1]); expect(p.length).toBeGreaterThan(14);
    expect(new Set(p.slice(0, 6)).size).toBe(6); expect(new Set(p.slice(6, 12)).size).toBe(6); p.forEach((q, i) => i && expect(q).not.toBe(p[i - 1]));
  });
  it('chama missões no passeio, mais ou menos uma por minuto e meio, e se cala na corrida', () => {
    const a = estudio(); a.r.liga('rock'); a.anda(1800); const n = a.l.filter((q) => q === 'missao').length; expect(n).toBeGreaterThan(14); expect(n).toBeLessThan(32);
    const b = estudio(); b.r.liga('rock'); b.anda(1800, false); expect(b.l).not.toContain('missao'); expect(b.l.filter((q) => q.startsWith('volta'))).toEqual([]); expect(b.l.filter((q) => q.startsWith('vem')).length).toBeGreaterThan(10);
  });
  it('trocar e voltar continua a música de onde parou', () => {
    const { r, l, anda } = estudio(); r.liga('rock'); anda(60); const m = l.findLast((q) => q.startsWith('poe'))!.split(' ')[1]; r.liga('samba'); anda(30); r.liga('rock'); const [, n, de] = l.at(-1)!.split(' '); expect(n).toBe(m); expect(Number(de)).toBeGreaterThan(20);
    r.liga(null); const q = l.length; anda(300); expect(l.length).toBe(q); expect([SEGUINTE('rock'), SEGUINTE('samba'), SEGUINTE(null)]).toEqual(['samba', null, 'rock']);
  });
  it('sem a lista de sons fica quieta, em vez de trocar de música sem parar', () => {
    let n = 0; const r = new Radio({ musica: () => null, poe: () => { n++; }, tira: () => {}, onde: () => null, fala: () => 0, missao: () => 0, tocando: () => { n++; } }); r.liga('rock'); for (let i = 0; i < 600; i++) r.passo(0.1, true); expect(n).toBe(0);
  });
  it('segue tocando mesmo sem conseguir falar', () => { const { r, l, anda } = estudio(true); r.liga('rock'); anda(400); expect(l.filter((q) => q.startsWith('poe')).length).toBeGreaterThan(2); });
});
