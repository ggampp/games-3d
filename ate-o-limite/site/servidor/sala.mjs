/**
 * Salas do Até o Limite: até 8 pessoas passeando na mesma cidade. Só repassa mensagens; nada é gravado.
 *
 * Quem é a pessoa, o porteiro responde: aqui se pergunta a ele com o cookie dela (/sala) ou com a chave do aplicativo (/sala-app), na entrada e a cada minuto. Senha trocada ou pessoa
 * tirada, a conexão cai. O nome nunca vem do jogo.
 *
 * Do jogo para cá, em texto: {t:'cria'|'entra', cod, chave, volta, carro, cor}, {t:'carro', carro, cor}, {t:'sinal', n}, {t:'eco', n},
 *   {t:'trombada', a, f, ex, ez, nx, nz, l, perde, causa}, {t:'bati', por, causa}, {t:'inteiro'} e, na corrida, 'corrida', 'pronto', 'cheguei' e 'desisti'.
 *   Em bytes: a posição (BYTES) ou os amassados (ESTRAGO na frente e 13 bytes por choque).
 * Daqui para o jogo: as mesmas coisas, com o número de quem mandou, mais 'sala', 'chegou', 'saiu', 'dono', 'larga', 'placar' e 'erro'.
 *   Em bytes: 20 vezes por segundo, as posições que mudaram, cada uma com o número da pessoa na frente; e os amassados, na hora.
 *
 * Quem bate em quem, cada jogo decide na própria tela; aqui só se confere se os números fazem sentido e se a pessoa está na sala.
 */
import { randomBytes, randomInt } from 'node:crypto';
import { createServer, request as pede } from 'node:http';
import { pathToFileURL } from 'node:url';
import { WebSocketServer } from 'ws';

/** O mesmo tamanho de BYTES em src/rede/pose.ts. */
export const BYTES = 28;
/** Também de src/rede/pose.ts. */
export const ESTRAGO = 0x80, CHOQUE = 13, MAX_CHOQUES = 12, GUARDA = 40;
export const LIMITE = { salas: 4, gente: 8, porPessoa: 3, conexoes: 40, poses: 45, textos: 14, codigos: 8 };
/** Corrida, em ms: quanto se espera quem ainda não carregou, o aviso antes do verde e quanto resta depois que o primeiro chega. */
export const CORRIDA = { espera: 25000, aviso: 4500, resto: 90000 };
const CAUSAS = new Set(['parede', 'solo', 'trafego', 'vertical', 'lateral', 'destrocos', 'explosao', 'baia', 'show']);
/** De onde as páginas de dentro do aplicativo dizem que vêm. */
export const APP = 'https://ateolimite.invalid';
/** Sem vogais, para não formar palavra, e sem letras que se confundem. */
export const LETRAS = 'BCDFGHJKLMNPRSTVXZ';
const CARRO = /^[a-z0-9_]{1,20}$/, COD = new RegExp(`^[${LETRAS}]{4}$`), PASSO = 50;

/** Quantas vezes por segundo, com folga para uma rajada: devolve falso quando passou da conta. */
const ritmo = (porSegundo, folga = porSegundo) => { let tem = folga, t = Date.now(); return () => { const a = Date.now(); tem = Math.min(folga, tem + ((a - t) / 1000) * porSegundo); t = a; return tem >= 1 ? (tem--, true) : false; }; };

/**
 * `quem(pedido, chave)`: promete o nome da pessoa ou null. A chave só vem do aplicativo. `confere`: de quanto em quanto tempo se pergunta de novo, em ms.
 * `origem`: só aceita quem vem da própria página.
 */
export function abre({ porta = 8001, host = '0.0.0.0', quem, confere = 60000, vigia = 15000, origem = true, corrida = CORRIDA } = {}) {
  const salas = new Map(), gente = new Set(), erradas = new Map();
  const http = createServer((q, r) => { const ok = q.url === '/saude'; r.writeHead(ok ? 200 : 404, { 'Cache-Control': 'no-store' }); r.end(ok ? 'ok\n' : ''); });
  http.requestTimeout = 10000; http.headersTimeout = 8000;
  const wss = new WebSocketServer({ noServer: true, maxPayload: 256, perMessageDeflate: false, handleProtocols: (l) => (l.has('limite') ? 'limite' : false) });
  const nega = (s, c) => { s.end(`HTTP/1.1 ${c} Nao\r\nConnection: close\r\nContent-Length: 0\r\n\r\n`); };

  http.on('upgrade', async (q, s, topo) => {
    s.on('error', () => {}); const caminho = q.url.split('?')[0];
    const app = caminho === '/sala-app'; if (caminho !== '/sala' && !app) return nega(s, 404);
    // O aplicativo não tem cookie: manda a chave junto do nome da conversa, que não aparece em registro nenhum como apareceria no endereço.
    const chave = app ? (q.headers['sec-websocket-protocol'] ?? '').split(',').map((v) => v.trim()).find((v) => /^[\w-]{40,300}$/.test(v)) : undefined; if (app && (q.headers.origin !== APP || !chave)) return nega(s, 403);
    if (origem && !app) { let h = ''; try { h = new URL(q.headers.origin).host; } catch { /* sem origem ou torta */ } if (!h || h !== q.headers.host) return nega(s, 403); }
    let nome = null; try { nome = await quem(q, chave); } catch { return nega(s, 503); }
    if (!nome) return nega(s, 401);
    if (s.destroyed) return;
    const cheio = gente.size >= LIMITE.conexoes || [...gente].filter((p) => p.nome === nome).length >= LIMITE.porPessoa;
    if (cheio && gente.size >= LIMITE.conexoes + 20) return nega(s, 429);
    wss.handleUpgrade(q, s, topo, (ws) => { if (cheio) { ws.on('error', () => {}); ws.send('{"t":"erro","m":"demais"}'); ws.close(1013); } else chega(ws, () => quem(q, chave), nome); });
  });

  const diz = (p, m) => { if (p.ws.readyState === 1) p.ws.send(typeof m === 'string' ? m : JSON.stringify(m)); };
  const todos = (sala, m, menos) => { const t = JSON.stringify(m); for (const p of sala.gente.values()) if (p !== menos) diz(p, t); };
  const cartao = (p) => ({ id: p.id, nome: p.nome, carro: p.carro, cor: p.cor });
  const fora = (p, porque, codigo = 1008) => { p.ws.close(codigo, porque); setTimeout(() => p.ws.terminate(), 1000).unref(); };

  function sai(p) {
    const s = p.sala; if (!s) return; p.sala = null; if (s.gente.get(p.id) !== p) return;
    s.gente.delete(p.id); if (!s.gente.size) { fimDaCorrida(s); salas.delete(s.cod); return; }
    todos(s, { t: 'saiu', id: p.id }); const c = s.corrida; if (c) { c.prontos.delete(p.id); if (c.anda) { if (c.tempos.get(p.id) === 0) marca(s, p.id, -1); } else { c.tempos.delete(p.id); larga(s); } }
    if (s.dono === p.id) { s.dono = s.gente.keys().next().value; todos(s, { t: 'dono', id: s.dono }); }
  }

  // Corrida: todos carregam, ficam prontos e largam juntos. O tempo é medido em cada aparelho e conferido aqui.
  const finito = (v, m) => typeof v === 'number' && Math.abs(v) <= m, correndo = (c) => [...c.tempos.values()].some((v) => v === 0);
  function fimDaCorrida(s) { if (!s.corrida) return; clearTimeout(s.corrida.relogio); s.corrida = null; }
  function placar(s) { const c = s.corrida, fim = !correndo(c); todos(s, { t: 'placar', l: [...c.tempos], fim }); if (fim) fimDaCorrida(s); }
  function marca(s, id, v) {
    const c = s.corrida; c.tempos.set(id, v);
    if (v > 0 && !c.primeiro) { c.primeiro = true; clearTimeout(c.relogio); c.relogio = setTimeout(() => { for (const [k, t] of c.tempos) if (t === 0) c.tempos.set(k, -1); placar(s); }, corrida.resto); todos(s, { t: 'resta', ms: corrida.resto }); }
    placar(s);
  }
  function larga(s, ja = false) {
    const c = s.corrida; if (!c || c.anda) return; if (!c.tempos.size) return fimDaCorrida(s); if (!ja && [...c.tempos.keys()].some((id) => !c.prontos.has(id))) return;
    clearTimeout(c.relogio); if (!c.prontos.size) { fimDaCorrida(s); todos(s, { t: 'larga', em: 0, gente: [] }); return; }
    for (const id of [...c.tempos.keys()]) if (!c.prontos.has(id)) c.tempos.delete(id);
    c.anda = Date.now() + corrida.aviso; c.relogio = setTimeout(() => { for (const [k, t] of c.tempos) if (t === 0) c.tempos.set(k, -1); placar(s); }, 1.5e6); todos(s, { t: 'larga', em: corrida.aviso, gente: [...c.tempos.keys()] });
  }
  function poe(p, s, m) {
    sai(p); let id = 1; const antigo = [...s.gente.values()].find((o) => typeof m.chave === 'string' && o.chave === m.chave && o.nome === p.nome);
    if (antigo) { id = antigo.id; p.pose = antigo.pose; antigo.sala = null; antigo.ws.terminate(); if (s.corrida?.tempos.get(id) === 0) { if (s.corrida.anda) marca(s, id, -1); else { s.corrida.tempos.delete(id); s.corrida.prontos.delete(id); larga(s); } } } else while (s.gente.has(id)) id++;
    Object.assign(p, { id, sala: s, chave: randomBytes(9).toString('base64url'), carro: m.carro, cor: m.cor, nova: false, estrago: [] }); s.gente.set(id, p); s.dono ??= id;
    diz(p, { t: 'sala', cod: s.cod, eu: id, chave: p.chave, max: LIMITE.gente, dono: s.dono, gente: [...s.gente.values()].filter((o) => o !== p).map(cartao) });
    if (!antigo) todos(s, { t: 'chegou', p: cartao(p) }, p); else todos(s, { t: 'carro', id, carro: p.carro, cor: p.cor }, p);
    // Quem chega vê logo onde os outros estão, mesmo parados.
    const l = [...s.gente.values()].filter((o) => o !== p && o.pose); if (l.length) p.ws.send(Buffer.concat(l.map((o) => o.pose)));
    for (const o of s.gente.values()) if (o !== p) for (let i = 0; i < o.estrago.length; i += MAX_CHOQUES) p.ws.send(Buffer.concat([Buffer.from([ESTRAGO | o.id]), ...o.estrago.slice(i, i + MAX_CHOQUES)]));
  }
  const cria = (cod) => { const s = { cod, gente: new Map(), dono: undefined, corrida: null }; salas.set(cod, s); return s; };
  const sorteia = () => { let c; do c = Array.from({ length: 4 }, () => LETRAS[randomInt(LETRAS.length)]).join(''); while (salas.has(c)); return c; };
  const carroOk = (m) => typeof m.carro === 'string' && CARRO.test(m.carro) && Number.isInteger(m.cor) && m.cor >= 0 && m.cor <= 0xffffff;

  /** Devolve falso se a mensagem não faz sentido: quem manda isso não é o jogo. */
  function texto(p, m) {
    if (m === null || typeof m !== 'object') return false;
    if (m.t === 'cria') {
      if (!carroOk(m)) return false;
      if (salas.size >= LIMITE.salas && !(p.sala && p.sala.gente.size === 1)) return diz(p, { t: 'erro', m: 'muitas' }), true;
      sai(p); poe(p, cria(sorteia()), m); return true;
    }
    if (m.t === 'entra') {
      if (!carroOk(m) || typeof m.cod !== 'string' || !COD.test(m.cod)) return false;
      let s = salas.get(m.cod);
      if (!s && m.volta === true && salas.size < LIMITE.salas) s = cria(m.cod); // o servidor reiniciou: a turma se reencontra no mesmo código
      if (!s) {
        const e = erradas.get(p.nome) ?? erradas.set(p.nome, ritmo(LIMITE.codigos / 60, LIMITE.codigos)).get(p.nome); // quem chuta códigos espera
        return diz(p, { t: 'erro', m: e() ? 'nao_existe' : 'espera' }), true;
      }
      if (s.gente.size >= LIMITE.gente && ![...s.gente.values()].some((o) => o === p || (o.chave === m.chave && o.nome === p.nome))) return diz(p, { t: 'erro', m: 'cheia' }), true;
      if (p.sala === s) return true;
      poe(p, s, m); return true;
    }
    if (m.t === 'carro') { if (!carroOk(m) || !p.sala) return false; p.carro = m.carro; p.cor = m.cor; todos(p.sala, { t: 'carro', id: p.id, carro: m.carro, cor: m.cor }, p); return true; }
    if (m.t === 'eco') { if (!finito(m.n, 1e12)) return false; diz(p, { t: 'eco', n: m.n }); return true; }
    if (['trombada', 'bati', 'inteiro', 'corrida', 'pronto', 'cheguei', 'desisti'].includes(m.t) && !p.sala) return true; // a sala acabou de fechar
    if (m.t === 'trombada') {
      if (!finito(m.f, 90) || ![m.ex, m.ez].every((v) => finito(v, 90)) || ![m.nx, m.nz].every((v) => finito(v, 1.01)) || !Array.isArray(m.l) || m.l.length !== 3 || !m.l.every((v) => finito(v, 30)) || typeof m.perde !== 'boolean' || !CAUSAS.has(m.causa)) return false;
      const o = p.sala.gente.get(m.a); if (o && o !== p) diz(o, { t: 'trombada', id: p.id, f: m.f, ex: m.ex, ez: m.ez, nx: m.nx, nz: m.nz, l: m.l, perde: m.perde, causa: m.causa }); return true;
    }
    if (m.t === 'bati') { if (!Number.isInteger(m.por) || !CAUSAS.has(m.causa)) return false; todos(p.sala, { t: 'bati', id: p.id, por: m.por !== p.id && p.sala.gente.has(m.por) ? m.por : 0, causa: m.causa }, p); return true; }
    if (m.t === 'inteiro') { p.estrago = []; todos(p.sala, { t: 'inteiro', id: p.id }, p); return true; }
    if (m.t === 'corrida') {
      const s = p.sala; if (!Number.isInteger(m.n) || m.n < 1 || m.n > 999) return false; if (s.dono !== p.id || s.corrida) return true;
      s.corrida = { n: m.n, tempos: new Map([...s.gente.keys()].map((k) => [k, 0])), prontos: new Set(), anda: 0, primeiro: false, relogio: setTimeout(() => larga(s, true), corrida.espera) };
      todos(s, { t: 'corrida', n: m.n, semente: randomInt(1e6), gente: [...s.gente.keys()] }); return true;
    }
    if (m.t === 'pronto') { const c = p.sala.corrida; if (c && !c.anda && c.tempos.has(p.id)) { c.prontos.add(p.id); larga(p.sala); } return true; }
    if (m.t === 'desisti') { const s = p.sala, c = s.corrida; if (c && c.tempos.get(p.id) === 0) { if (c.anda) marca(s, p.id, -1); else { c.tempos.delete(p.id); c.prontos.delete(p.id); larga(s); } } return true; }
    if (m.t === 'cheguei') { const c = p.sala.corrida; if (!finito(m.ms, 1e8)) return false; const real = c ? Date.now() - c.anda : 0; if (c?.anda && real > 0 && c.tempos.get(p.id) === 0) marca(p.sala, p.id, Math.max(1, Math.round(Math.min(real, Math.max(real - 1500, m.ms))))); return true; }
    if (m.t === 'sinal') { if (!Number.isInteger(m.n) || m.n < 0 || m.n > 4 || !p.sala) return false; todos(p.sala, { t: 'sinal', id: p.id, n: m.n }, p); return true; }
    return false;
  }
  function posicao(p, b) {
    if (b[0] === ESTRAGO && b.length > 1 && (b.length - 1) % CHOQUE === 0 && b.length <= 1 + CHOQUE * MAX_CHOQUES) {
      if (!p.sala) return true; for (let o = 1; o < b.length; o += CHOQUE) p.estrago.push(Buffer.from(b.subarray(o, o + CHOQUE))); p.estrago = p.estrago.slice(-GUARDA);
      const m = Buffer.from(b); m[0] = ESTRAGO | p.id; for (const o of p.sala.gente.values()) if (o !== p && o.ws.readyState === 1 && o.ws.bufferedAmount < 32768) o.ws.send(m); return true;
    }
    if (b.length !== BYTES) return false;
    for (const o of [4, 8, 12]) if (!(Math.abs(b.readFloatLE(o)) < 30000)) return false; // também recusa o que não é número
    if (!p.sala) return true; // a sala acabou de fechar
    p.pose = Buffer.concat([Buffer.from([p.id]), b]); p.nova = true; return true;
  }

  function chega(ws, denovo, nome) {
    const p = { ws, nome, sala: null, id: 0, chave: '', carro: '', cor: 0, pose: null, nova: false, vivo: true, estrago: [] }, pose = ritmo(LIMITE.poses), txt = ritmo(LIMITE.textos, LIMITE.textos * 2);
    gente.add(p); ws.on('error', () => {}); ws.on('pong', () => { p.vivo = true; }); ws.on('close', () => { gente.delete(p); clearInterval(p.relogio); sai(p); });
    ws.on('message', (b, bin) => {
      if (ws.readyState !== 1) return;
      if (!(bin ? pose() : txt())) return fora(p, 'depressa demais');
      let m; if (!bin) { try { m = JSON.parse(b.toString()); } catch { return fora(p, 'mensagem torta'); } }
      if (!(bin ? posicao(p, b) : texto(p, m))) fora(p, 'mensagem torta');
    });
    // O porteiro fora do ar por um instante não derruba ninguém; um "não" dele, sim.
    p.relogio = setInterval(() => { Promise.resolve(denovo()).then((n) => { if (n !== nome) fora(p, 'sessao', 4001); }, () => {}); }, confere); p.relogio.unref();
  }

  const envia = setInterval(() => {
    for (const s of salas.values()) {
      const l = [...s.gente.values()].filter((p) => p.nova && p.pose); if (!l.length) continue;
      for (const p of s.gente.values()) { const v = l.filter((o) => o !== p); if (v.length && p.ws.readyState === 1 && p.ws.bufferedAmount < 32768) p.ws.send(Buffer.concat(v.map((o) => o.pose))); }
      for (const p of l) p.nova = false;
    }
  }, PASSO);
  const pulso = setInterval(() => { for (const p of gente) { if (!p.vivo || p.ws.bufferedAmount > 1e6) { p.ws.terminate(); continue; } p.vivo = false; p.ws.ping(); } if (erradas.size > 500) erradas.clear(); }, vigia);
  return new Promise((ok) => http.listen(porta, host, () => ok({
    porta: http.address().port, salas, gente,
    fecha: () => new Promise((f) => { for (const s of salas.values()) fimDaCorrida(s); clearInterval(envia); clearInterval(pulso); for (const p of gente) p.ws.terminate(); wss.close(); http.close(() => f()); http.closeAllConnections(); }),
  })));
}

/** Pergunta ao porteiro de quem é o cookie ou a chave. */
export const perguntaPorteiro = (url) => (q, chave) => new Promise((ok, erro) => {
  const corpo = chave === undefined ? '' : `chave=${chave}`, r = pede(`${url}/${corpo ? 'sessao-app' : 'quem'}`, { method: corpo ? 'POST' : 'GET', headers: corpo ? { 'Content-Length': corpo.length } : { Cookie: q.headers.cookie ?? '' }, timeout: 4000 }, (a) => {
    let t = ''; a.setEncoding('utf8'); a.on('data', (d) => { if ((t += d).length > 500) r.destroy(); }); a.on('error', erro);
    a.on('end', () => { if (a.statusCode === 401) return ok(null); try { const n = JSON.parse(t).nome; if (a.statusCode !== 200 || typeof n !== 'string') throw 0; ok(n); } catch { erro(new Error('porteiro')); } });
  });
  r.on('timeout', () => r.destroy(new Error('demorou'))); r.on('error', erro); r.end(corpo);
});

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  // Para testar nesta máquina, sem login: SEM_LOGIN=1, e o nome vem no endereço. Só atende a própria máquina.
  const solto = process.env.SEM_LOGIN === '1', nome = (q) => new URL(q.url, 'http://x').searchParams.get('nome')?.match(/^[a-z0-9._-]{2,40}$/)?.[0] ?? 'visita';
  const s = await abre(solto ? { porta: Number(process.env.PORTA ?? 8020), host: '127.0.0.1', quem: async (q) => nome(q), origem: false } : { porta: Number(process.env.PORTA ?? 8001), quem: perguntaPorteiro(process.env.PORTEIRO ?? 'http://ate-o-limite-porteiro:8000') });
  console.log(`salas na porta ${s.porta}`); for (const f of ['SIGTERM', 'SIGINT']) process.on(f, () => { void s.fecha().then(() => process.exit(0)); });
}
