import { afterEach, describe, expect, it } from 'vitest';
import { WebSocket } from 'ws';
import { quatYPR } from '../src/core/util.ts';
import { escreve, escreveChoques, le, leChoques } from '../src/rede/pose.ts';
// @ts-expect-error o servidor é JavaScript puro
import { abre, BYTES, LETRAS, LIMITE } from '../site/servidor/sala.mjs';
import { BYTES as B2 } from '../src/rede/pose.ts';
import { LETRAS as L2 } from '../src/rede/sala.ts';

type Msg = { t: string } & Record<string, unknown>;
let s: { porta: number; salas: Map<string, unknown>; gente: Set<unknown>; fecha(): Promise<void> }, vale = new Set<string>();
const sobe = async (o = {}) => { vale = new Set(['ana', 'bia', ...Array.from({ length: 60 }, (_, i) => `p${i}`)]); s = (await abre({ porta: 0, host: '127.0.0.1', quem: (q: { headers: { cookie?: string } }) => { const n = q.headers.cookie; return Promise.resolve(n && vale.has(n) ? n : null); }, ...o })) as typeof s; };
afterEach(async () => { await s.fecha(); });
/** Uma pessoa. `ate` espera a mensagem de um tipo. */
class P {
  ws: WebSocket; l: Msg[] = []; b: ArrayBuffer[] = []; fim: number | null = null; resp = 0;
  constructor(nome: string, o: { origem?: string | null; caminho?: string } = {}) { const h: Record<string, string> = { Cookie: nome }; if (o.origem !== null) h.Origin = o.origem ?? `http://127.0.0.1:${s.porta}`; this.ws = new WebSocket(`ws://127.0.0.1:${s.porta}${o.caminho ?? '/sala'}`, { headers: h }); this.ws.binaryType = 'arraybuffer'; this.ws.on('message', (d, bin) => { if (bin) this.b.push(d as ArrayBuffer); else this.l.push(JSON.parse(String(d instanceof ArrayBuffer ? Buffer.from(d) : d)) as Msg); }); this.ws.on('close', (c) => { this.fim = c; }); this.ws.on('unexpected-response', (_q, r) => { this.resp = r.statusCode!; this.fim = 0; }); this.ws.on('error', () => { this.fim ??= 0; }); }
  async q(f: () => unknown, ms = 3000) { const t = Date.now(); while (!f()) { if (Date.now() - t > ms) throw new Error(`demorou: ${f} ${JSON.stringify(this.l)} ${this.fim}`); await new Promise((r) => setTimeout(r, 5)); } }
  async ate(t: string) { await this.q(() => this.l.some((m) => m.t === t)); const i = this.l.findIndex((m) => m.t === t); return this.l.splice(i, 1)[0]; }
  aberta() { return this.q(() => this.ws.readyState === 1); }
  diz(m: unknown) { this.ws.send(typeof m === 'string' ? m : JSON.stringify(m)); }
}
const C = { carro: 'fubica', cor: 0x112233 }, entra = async (nome: string, m: object) => { const p = new P(nome); await p.aberta(); p.diz({ ...C, ...m }); return p; };
const onde = (x: number) => new Uint8Array(escreve({ t: 1000, p: [x, 2, 3], q: quatYPR(1, 0, 0), v: 9, vira: 0, freio: false, turbo: false, batido: false, derrapa: false, onde: 'rua', eco: 0, falta: 0 }));

describe('salas', () => {
  it('o jogo e o servidor falam a mesma língua', () => { expect(BYTES).toBe(B2); expect(LETRAS).toBe(L2); return sobe(); });
  it('cria, entra pelo código, vê os outros, troca de carro, buzina e sai', async () => {
    await sobe(); const a = await entra('ana', { t: 'cria' }), sa = await a.ate('sala'); expect(sa.cod).toMatch(new RegExp(`^[${LETRAS}]{4}$`)); expect(sa.gente).toEqual([]);
    a.ws.send(onde(50)); await new Promise((r) => setTimeout(r, 80));
    const b = await entra('bia', { t: 'entra', cod: sa.cod, carro: 'cometa' }), sb = await b.ate('sala'); expect(sb.gente).toEqual([{ id: 1, nome: 'ana', ...C }]); expect((await a.ate('chegou')).p).toMatchObject({ id: 2, nome: 'bia', carro: 'cometa' });
    await b.q(() => b.b.length); expect(le(b.b[0])[0][0]).toBe(1); expect(le(b.b[0])[0][1].p[0]).toBeCloseTo(50); // já sabe onde ela está, mesmo parada
    b.ws.send(onde(70)); await a.q(() => a.b.length); expect(le(a.b[0])[0][0]).toBe(2); expect(le(a.b[0])[0][1].p[0]).toBeCloseTo(70);
    b.diz({ t: 'sinal', n: 0 }); expect(await a.ate('sinal')).toEqual({ t: 'sinal', id: 2, n: 0 }); b.diz({ t: 'carro', carro: 'limite', cor: 5 }); expect(await a.ate('carro')).toEqual({ t: 'carro', id: 2, carro: 'limite', cor: 5 });
    b.ws.close(); expect((await a.ate('saiu')).id).toBe(2); a.ws.close(); await a.q(() => s.salas.size === 0);
  });
  it('ninguém recebe a própria posição, nem a de outra sala', async () => {
    await sobe(); const a = await entra('ana', { t: 'cria' }), b = await entra('bia', { t: 'cria' }); await a.ate('sala'); await b.ate('sala'); a.ws.send(onde(1)); await new Promise((r) => setTimeout(r, 200)); expect(a.b.length + b.b.length).toBe(0);
  });
  it('a nona pessoa não entra, e a quinta sala não abre', async () => {
    await sobe(); const a = await entra('p0', { t: 'cria' }), cod = (await a.ate('sala')).cod; const l = [a]; for (let i = 1; i < LIMITE.gente; i++) { const p = await entra(`p${i}`, { t: 'entra', cod }); await p.ate('sala'); l.push(p); }
    const n = await entra('p8', { t: 'entra', cod }); expect((await n.ate('erro')).m).toBe('cheia'); for (let i = 1; i < LIMITE.salas; i++) await (await entra(`p${20 + i}`, { t: 'cria' })).ate('sala'); expect((await (await entra('p40', { t: 'cria' })).ate('erro')).m).toBe('muitas');
  });
  it('quem caiu volta para o mesmo lugar, e a turma se reencontra se o servidor reiniciar', async () => {
    await sobe(); const a = await entra('ana', { t: 'cria' }), sa = await a.ate('sala'), b = await entra('bia', { t: 'entra', cod: sa.cod }), sb = await b.ate('sala');
    const c = await entra('bia', { t: 'entra', cod: sa.cod, chave: sb.chave, volta: true }), sc = await c.ate('sala'); expect(sc.eu).toBe(sb.eu); await b.q(() => b.fim !== null); expect(s.gente.size).toBe(2); expect(a.l.some((m) => m.t === 'saiu')).toBe(false);
    // Com a chave de outra pessoa não se toma o lugar dela.
    const d = await entra('p1', { t: 'entra', cod: sa.cod, chave: sc.chave }); expect((await d.ate('sala')).eu).toBe(3); expect(c.fim).toBe(null);
    await s.fecha(); await sobe(); const e = await entra('ana', { t: 'entra', cod: sa.cod, chave: sa.chave, volta: true }); expect((await e.ate('sala')).cod).toBe(sa.cod);
  });
});

describe('segurança das salas', () => {
  it('sem login, de outro site ou por outro caminho, não conecta', async () => {
    await sobe(); for (const [p, cod] of [[new P('ninguem'), 401], [new P('ana', { origem: 'https://outro.exemplo' }), 403], [new P('ana', { origem: null }), 403], [new P('ana', { origem: 'null' }), 403], [new P('ana', { caminho: '/outra' }), 404]] as const) { await p.q(() => p.resp); expect(p.resp).toBe(cod); } expect(s.gente.size).toBe(0);
  });
  it('sessão que deixou de valer cai sozinha; porteiro fora do ar não derruba', async () => {
    let fora = false; await sobe({ confere: 60, quem: (q: { headers: { cookie: string } }) => (fora ? Promise.reject(new Error('fora')) : Promise.resolve(vale.has(q.headers.cookie) ? q.headers.cookie : null)) });
    const a = await entra('ana', { t: 'cria' }); await a.ate('sala'); fora = true; await new Promise((r) => setTimeout(r, 200)); expect(a.fim).toBe(null); fora = false; vale.delete('ana'); await a.q(() => a.fim !== null); expect(a.fim).toBe(4001);
  });
  it('mensagem torta derruba só quem mandou', async () => {
    await sobe(); const a = await entra('ana', { t: 'cria' }), cod = (await a.ate('sala')).cod;
    const nan = onde(1); new DataView(nan.buffer).setFloat32(4, NaN, true); const longe = onde(9e8);
    let i = 0; for (const m of ['{', 'null', '[]', '1', { t: 'x' }, { t: 'sinal', n: 9 }, { t: 'sinal', n: '0' }, { t: 'carro', carro: '<b>', cor: 1 }, { t: 'carro', carro: 'gol', cor: -1 }, { t: 'entra', cod: '../..', ...C }, { t: 'cria', carro: 5, cor: 1 }, 'x'.repeat(5000), new Uint8Array(3), new Uint8Array(BYTES + 1), nan, longe]) {
      const p = await entra(`p${i++}`, { t: 'entra', cod }); await p.ate('sala'); if (m instanceof Uint8Array) p.ws.send(m); else p.diz(m); await p.q(() => p.fim !== null); expect([1008, 1009], JSON.stringify(m).slice(0, 40)).toContain(p.fim); await a.ate('saiu');
    }
    expect(a.fim).toBe(null); a.diz({ t: 'sinal', n: 1 }); await new Promise((r) => setTimeout(r, 50)); expect(a.fim).toBe(null);
  });
  it('quem manda demais cai; no ritmo do jogo, não', async () => {
    await sobe(); const a = await entra('ana', { t: 'cria' }); await a.ate('sala'); const t = setInterval(() => a.ws.send(onde(1)), 45); const b = await entra('bia', { t: 'cria' }); await b.ate('sala'); for (let i = 0; i < 200; i++) if (b.ws.readyState === 1) b.ws.send(onde(1)); await b.q(() => b.fim !== null); expect(b.fim).toBe(1008);
    const c = await entra('p1', { t: 'cria' }); await c.ate('sala'); for (let i = 0; i < 60; i++) if (c.ws.readyState === 1) c.diz({ t: 'sinal', n: 0 }); await c.q(() => c.fim !== null); await new Promise((r) => setTimeout(r, 1500)); clearInterval(t); expect(a.fim).toBe(null);
  });
  it('chutar códigos trava, e uma pessoa não ocupa o servidor', async () => {
    await sobe(); const a = new P('ana'); await a.aberta(); const r: unknown[] = []; for (let i = 0; i < LIMITE.codigos + 2; i++) { a.diz({ t: 'entra', cod: `BBB${LETRAS[i]}`, ...C }); r.push((await a.ate('erro')).m); } expect(r.slice(0, LIMITE.codigos).every((m) => m === 'nao_existe')).toBe(true); expect(r[LIMITE.codigos + 1]).toBe('espera');
    const l = [new P('ana'), new P('ana')]; for (const p of l) await p.aberta(); const q = new P('ana'); expect((await q.ate('erro')).m).toBe('demais'); await q.q(() => q.fim !== null);
  });
});

describe('batidas e corrida pela sala', () => {
  const dois = async (o = {}) => { await sobe(o); const a = await entra('ana', { t: 'cria' }), sa = await a.ate('sala'), b = await entra('bia', { t: 'entra', cod: sa.cod }), sb = await b.ate('sala'); await a.ate('chegou'); return { a, b, cod: sa.cod as string, sb }; }, T = { t: 'trombada', a: 2, f: 20, ex: 3, ez: 0, nx: 1, nz: 0, l: [0, 0.6, 1], perde: true, causa: 'lateral' };
  it('o tranco vai só para quem levou, com o número de quem deu', async () => {
    const { a, b, cod } = await dois(), c = await entra('p1', { t: 'entra', cod }); await c.ate('sala'); a.diz({ ...T, id: 9, extra: 'x' }); const { a: _, ...resto } = T; expect(await b.ate('trombada')).toEqual({ ...resto, id: 1 }); a.diz({ ...T, a: 7 }); a.diz({ t: 'bati', por: 2, causa: 'parede' }); expect(await c.ate('bati')).toEqual({ t: 'bati', id: 1, por: 2, causa: 'parede' }); expect(c.l.some((m) => m.t === 'trombada')).toBe(false); a.diz({ t: 'eco', n: 5 }); expect((await a.ate('eco')).n).toBe(5);
  });
  it('tranco torto derruba quem mandou', async () => {
    const { cod } = await dois(); let i = 0; for (const m of [{ ...T, f: 1e9 }, { ...T, l: [1, 2] }, { ...T, nx: 'a' }, { ...T, perde: 1 }, { ...T, causa: '<b>' }, { t: 'bati', por: 'x', causa: 'parede' }, { t: 'corrida', n: 0 }, { t: 'cheguei', ms: '1' }]) { const p = await entra(`p${i++}`, { t: 'entra', cod }); await p.ate('sala'); p.diz(m); await p.q(() => p.fim !== null); expect(p.fim, JSON.stringify(m)).toBe(1008); }
  });
  it('os amassados chegam a todos, e quem entra depois também os vê', async () => {
    const { a, b, cod } = await dois(), l = Array.from({ length: 9 }, (_, i) => ({ x: i / 10, y: 0.5, z: 1, dx: 0, dy: 0, dz: -1, f: 9, sem: i })); a.ws.send(new Uint8Array(escreveChoques(l))); await b.q(() => b.b.length); expect(new Uint8Array(b.b[0])[0]).toBe(0x81); expect(leChoques(b.b[0]).length).toBe(9);
    for (let i = 0; i < 6; i++) a.ws.send(new Uint8Array(escreveChoques(l))); await b.q(() => b.b.length === 7); const c = await entra('p1', { t: 'entra', cod }); await c.ate('sala'); await c.q(() => c.b.reduce((n, q) => n + leChoques(q).length, 0) === 40); a.diz({ t: 'inteiro' }); expect((await b.ate('inteiro')).id).toBe(1); const d = await entra('p2', { t: 'entra', cod }); await d.ate('sala'); await new Promise((r) => setTimeout(r, 80)); expect(d.b.length).toBe(0);
  });
  const R = { corrida: { espera: 250, aviso: 60, resto: 200 } };
  it('corrida: só quem comanda começa, todos prontos largam, o tempo dá a ordem', async () => {
    const { a, b } = await dois(R); b.diz({ t: 'corrida', n: 101 }); a.diz({ t: 'corrida', n: 101 }); expect((await b.ate('corrida')).gente).toEqual([1, 2]); expect(a.l.filter((m) => m.t === 'corrida').length).toBe(1); a.diz({ t: 'pronto' }); await new Promise((r) => setTimeout(r, 40)); expect(b.l.some((m) => m.t === 'larga')).toBe(false); b.diz({ t: 'pronto' }); expect((await b.ate('larga')).gente).toEqual([1, 2]);
    b.diz({ t: 'cheguei', ms: 5 }); await new Promise((r) => setTimeout(r, 40)); expect(a.l.some((m) => m.t === 'placar')).toBe(false); // antes do verde não vale
    await new Promise((r) => setTimeout(r, 90)); b.diz({ t: 'cheguei', ms: 1e7 }); const p = await a.ate('placar'), t = (p.l as number[][]).find((q) => q[0] === 2)![1]; expect(p.fim).toBe(false); expect(t).toBeGreaterThan(20); expect(t).toBeLessThan(3000); // ninguém escolhe o próprio tempo
    await a.ate('resta'); const f = await a.ate('placar'); expect(f.fim).toBe(true); expect((f.l as number[][]).find((q) => q[0] === 1)![1]).toBe(-1); a.diz({ t: 'corrida', n: 102 }); await b.q(() => b.l.some((m) => m.t === 'corrida' && m.n === 102));
  });
  it('quem não carrega fica, quem sai não segura, e o comando passa adiante', async () => {
    const { a, b, cod } = await dois(R), c = await entra('p1', { t: 'entra', cod }); expect((await c.ate('sala')).dono).toBe(1); a.diz({ t: 'corrida', n: 101 }); await c.ate('corrida'); a.diz({ t: 'pronto' }); b.diz({ t: 'pronto' }); expect((await c.ate('larga')).gente).toEqual([1, 2]); b.diz({ t: 'desisti' }); expect((await c.ate('placar')).fim).toBe(false); a.ws.close(); expect((await b.ate('dono')).id).toBe(2); await b.q(() => b.l.some((m) => m.t === 'placar' && m.fim)); b.diz({ t: 'corrida', n: 103 }); expect((await c.ate('corrida')).gente).toEqual(expect.arrayContaining([2, 3])); await new Promise((r) => setTimeout(r, 330)); expect((await c.ate('larga')).gente).toEqual([]); // ninguém respondeu: não sai corrida
  });
});
