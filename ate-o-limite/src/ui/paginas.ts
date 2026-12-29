import { CARROS, EXTRAS, ficha } from '../drive/carros.ts';
import { CACADAS, LICENCAS, MISSOES, NOME_TIPO, OBJETIVO, type Missao } from '../missions/dados.ts';
import { reais, tempoTxt } from '../missions/motor.ts';
import { NOME_ACAO, PADRAO, nomeTecla, type Acao } from '../input/entrada.ts';
import type { Fita } from '../replay/fita.ts';
import { album, licenca, totalEstrelas, type Progresso } from '../save/save.ts';
import type { Jogo } from '../jogo.ts';
import { botao, COR_TIPO, el, estrelas, posNo } from './tela.ts';

export const metaTxt = (m: Missao, v: number, metas?: readonly number[]) => (m.tipo === 'cruzamento' || m.tipo === 'ataque' ? reais(v) : m.tipo === 'manobras' ? `${v.toLocaleString('pt-BR')} pontos` : m.tipo === 'furia' ? `${v} derrubadas` : m.tipo === 'corrida' || m.tipo === 'eliminacao' ? `${v}º lugar` : m.tipo === 'alvo' ? ['chegar', 'até 2 batidas', 'nenhuma batida'][v - 1] : tempoTxt(metas ? v : v));
export const recordeTxt = (m: Missao, v: number) => (m.tipo === 'alvo' ? `${v} batida${v === 1 ? '' : 's'}` : metaTxt(m, v));

export function cartaoMissao(m: Missao, p: Progresso, metas: readonly number[], pode: boolean, ajuda: string) {
  const c = el('div', 'placa-verde'), t = el('span', 'tipo', NOME_TIPO[m.tipo]); t.style.color = COR_TIPO[m.tipo];
  c.append(t, el('h2', '', m.nome), el('p', '', OBJETIVO[m.tipo]), el('p', '', el('b', '', `Meta: ${metaTxt(m, metas[0], metas)}`), p.recordes[m.n] !== undefined ? `  ·  Seu recorde: ${recordeTxt(m, p.recordes[m.n])}` : ''));
  c.append(el('div', 'rodape', estrelas(p.estrelas[m.n] ?? 0), pode ? el('span', '', ajuda) : el('b', '', `Licença ${LICENCAS[m.licenca].nome} (${LICENCAS[m.licenca].estrelas} ★)`)));
  return c;
}

export class Paginas {
  private j: Jogo; private at: HTMLElement | null = null;
  constructor(j: Jogo) { this.j = j; }
  fecha() { this.at?.remove(); this.at = null; }
  get aberta() { return !!this.at; }
  private abre(e: HTMLElement) { this.fecha(); this.at = e; this.j.ui.append(e); (e.querySelector('button') as HTMLButtonElement | null)?.focus({ preventScroll: true }); }

  menu() {
    const p = this.j.p, e = totalEstrelas(p), l = licenca(e), prox = LICENCAS[l + 1];
    const lado = el('div', 'lado', el('h1', 'titulo', 'Até o', el('span', '', 'Limite')),
      el('p', 'licenca', `Licença ${LICENCAS[l].nome} · ${e} de 120 ★`, el('br'), prox ? `Faltam ${prox.estrelas - e} para ${prox.nome}` : 'Todas as licenças'),
      botao(e || p.visto.length ? 'Continuar' : 'Jogar', () => this.j.livre()), botao('Mapa e missões', () => this.mapa(true), 'liso'), botao('Garagem', () => this.j.garagem(), 'liso'), botao('Álbum de batidas', () => void this.album(), 'liso'), botao('Festa: 2 a 8 pessoas', () => this.festa(), 'liso'), botao('Opções', () => this.opcoes(() => this.menu()), 'liso'));
    if (this.j.pessoa) { const f = el('form', 'conta', el('span', '', this.j.pessoa), el('button', 'liso mini', 'Sair')); f.method = 'post'; f.action = './sair'; lado.append(f); }
    this.abre(el('div', 'pagina menu', lado));
  }

  pausa() {
    const j = this.j, f = el('div', 'folha resultado', el('h2', '', 'Pausa'), el('div', 'acoes',
      botao('Continuar', () => j.despausa()), j.partida ? botao('Recomeçar', () => j.comeca(j.partida!.m)) : null, j.partida ? botao('Desistir', () => j.desiste(), 'liso') : null,
      botao('Mapa', () => this.mapa(false), 'liso'), !j.partida ? botao('Garagem', () => j.garagem(), 'liso') : null, botao('Opções', () => this.opcoes(() => this.pausa()), 'liso'), botao('Menu', () => j.menu(), 'liso')));
    this.abre(el('div', 'pagina escura', f));
  }

  resultado(m: Missao, est: number, motivo: string, metas: readonly number[], nov: string[], recorde: boolean, temFita: boolean) {
    const j = this.j, c = el('div', 'placa-verde resultado', el('h2', '', est ? 'Missão cumprida!' : 'Não foi dessa vez'), estrelas(est), el('div', 'num', motivo), recorde ? el('div', '', 'Novo recorde!') : null,
      el('p', '', metas.map((v) => metaTxt(m, v, metas)).join('  ·  ')), ...nov.map((n) => el('div', 'novidade', n)),
      el('div', 'acoes', est ? botao('Seguir', () => j.livre(true)) : botao('Tentar de novo', () => j.comeca(m)), est ? botao('De novo', () => j.comeca(m), 'liso') : botao('Sair', () => j.livre(true), 'liso'), temFita ? botao('Rever a melhor batida', () => j.replay('melhor'), 'liso') : null));
    this.abre(el('div', 'pagina', c));
  }

  mapa(doMenu: boolean) {
    const j = this.j, p = j.p, lic = licenca(totalEstrelas(p)), cv = el('canvas'), lista = el('div', 'lista'), pg = el('div', 'pagina escura mapao', cv, lista);
    let sel = 0;
    cv.width = 1300; cv.height = 860;
    const z = 0.285, cx = 0, cz = 230, pinta = () => {
      const pts = MISSOES.map((m) => ({ x: posNo(m.no).x, z: posNo(m.no).z, cor: m.licenca <= lic ? COR_TIPO[m.tipo] : '#6d7f86', forma: 'losango' as const, r: m.n === sel ? 14 : 9, txt: String(m.n), pisca: m.n === sel }));
      const s = j.w.cid.servicos.map((q) => ({ x: q.x, z: q.z, cor: { oficina: '#2a9d8f', posto: '#e63946', pintura: '#b77bff', ferrovelho: '#c49a6c' }[q.tipo], r: 5 }));
      const v = j.w.jogador.v; j.mapa.desenha(cv, cx, cz, 0, z, false, [...s, ...pts, ...(doMenu ? [] : [{ x: v.x, z: v.z, cor: '#fff', forma: 'seta' as const, r: 9 }])], null, 0.3);
    };
    const acao = el('div', 'acoes');
    const escolhe = (n: number) => { sel = n; const m = MISSOES[n - 1]; lista.querySelectorAll('.item').forEach((e) => e.classList.toggle('on', (e as HTMLElement).dataset.n === String(n))); acao.replaceChildren(m.licenca <= lic ? botao(`Jogar “${m.nome}”`, () => j.comeca(m)) : el('b', '', `Pede licença ${LICENCAS[m.licenca].nome}`), doMenu ? '' : botao('Marcar caminho', () => { j.marca(m.no); j.despausa(); }, 'liso')); pinta(); };
    lista.append(el('div', 'acoes', botao('Voltar', () => (doMenu ? this.menu() : j.despausa()), 'liso mini')), acao, el('p', '', `Placas ${p.placas.length}/40 · Portões ${p.portoes.length}/100 · Super saltos ${p.saltos.length}/20`));
    for (const m of MISSOES) { const n = el('span', 'n', el('span', '', String(m.n))); n.style.background = m.licenca <= lic ? COR_TIPO[m.tipo] : '#6d7f86'; const b = el('button', 'item', n, el('span', '', m.nome, el('small', '', `${NOME_TIPO[m.tipo]} · ${m.lugar}`)), estrelas(p.estrelas[m.n] ?? 0)); b.dataset.n = String(m.n); b.onclick = () => escolhe(m.n); lista.append(b); }
    const ruas = Object.entries(p.ruas); if (ruas.length) { lista.append(el('h3', '', 'Dono da Rua')); for (const [r, q] of ruas) lista.append(el('p', '', `${r}: ${q.tempo ? tempoTxt(q.tempo) : '—'} · ${q.show ? reais(q.show) : '—'}`)); }
    cv.onclick = (e) => { const r = cv.getBoundingClientRect(), k = Math.min(r.width / cv.width, r.height / cv.height), x = ((e.clientX - r.left - r.width / 2) / k) / z + cx, y = ((e.clientY - r.top - r.height / 2) / k) / z + cz; let m = 0, d = 90; for (const q of MISSOES) { const n = posNo(q.no), l = Math.hypot(n.x - x, n.z - y); if (l < d) { d = l; m = q.n; } } if (m) escolhe(m); };
    cv.style.objectFit = 'contain';
    this.abre(pg); pinta();
  }

  garagem(sai: () => void) {
    const j = this.j, p = j.p, todos = [...CARROS, ...EXTRAS.filter((e) => p.carros.includes(e.id))], pg = el('div', 'pagina garagem');
    let i = Math.max(0, todos.findIndex((c) => c.id === p.carro));
    const pinta = () => {
      const f = todos[i], tem = p.carros.includes(f.id), n = (t: string, v: number) => { const b = el('i'); b.style.width = `${Math.round(Math.min(1, Math.max(0.08, v)) * 100)}%`; return el('div', 'nota', t, el('div', '', b)); }, ca = CACADAS.find((c) => c.carro === f.id);
      j.mostraCarro(f.id, p.cores[f.id] ?? f.cores[0], tem);
      const como = tem ? f.frase : ca ? `Derrube ${ca.nome} ${ca.vidas} vezes pela cidade (licença ${LICENCAS[ca.licenca].nome}).` : f.como === 'rua' || f.como === 'pista' || f.como === 'elite' ? `Chega com a licença ${{ rua: 'Rua', pista: 'Pista', elite: 'Elite' }[f.como]}.` : f.frase;
      const cores = el('div', 'cores', ...f.cores.map((c) => { const b = botao('', () => { p.cores[f.id] = c; j.salva(); pinta(); }, (p.cores[f.id] ?? f.cores[0]) === c ? 'on' : ''); b.style.background = `#${c.toString(16).padStart(6, '0')}`; b.setAttribute('aria-label', 'Cor'); return b; }));
      pg.replaceChildren(el('div', 'ficha placa-verde', el('span', 'tipo', { velocidade: 'Velocidade', agressao: 'Agressão', manobra: 'Manobra' }[f.classe]), el('h2', '', f.nome), el('p', '', como), n('Velocidade', (f.vturbo - 70) / 32), n('Arrancada', (f.acel - 14) / 16), n('Curva', (f.curva - 0.8) / 0.55), n('Pancada', (f.forca - 0.3) / 1.7), tem ? cores : null),
        el('div', 'acoes', botao('◀', () => { i = (i + todos.length - 1) % todos.length; pinta(); }, 'liso'), botao('▶', () => { i = (i + 1) % todos.length; pinta(); }, 'liso'), tem ? botao(p.carro === f.id ? 'Pronto' : 'Usar este', () => { p.carro = f.id; j.salva(); sai(); }) : null, botao('Voltar', sai, 'liso')));
    };
    this.abre(pg); pinta();
  }

  async album() {
    const j = this.j, l = el('div', 'fitas'), f = el('div', 'folha', el('header', '', el('h1', '', 'Álbum de batidas'), botao('Voltar', () => this.menu(), 'liso')), el('p', '', 'As 10 últimas ficam guardadas sozinhas. Favorite para não perder. Limpar os dados do site apaga o álbum.'), l);
    this.abre(el('div', 'pagina escura', f));
    let fitas: Fita[] = []; try { fitas = await album.lista(); } catch { /* sem banco no modo privado */ }
    if (!fitas.length) { l.append(el('p', '', 'Nenhuma batida ainda. Vá para a rua e capriche.')); return; }
    for (const t of fitas) { const c = el('div', 'fita', el('b', '', reais(t.info.prejuizo)), `${t.info.lugar} · ${ficha([...CARROS, ...EXTRAS][0].id) && t.info.titulo}`, el('br'), `${t.info.atingidos} carros, ${t.info.pecas} peças, ${new Date(t.info.quando).toLocaleDateString('pt-BR')}`, el('div', 'acoes', botao('Assistir', () => j.assiste(t), 'mini'), botao(t.favorita ? '★' : '☆', () => { t.favorita = !t.favorita; void album.muda(t).then(() => this.album()); }, 'mini liso'), botao('Apagar', () => { void album.tira(t.chave!).then(() => this.album()); }, 'mini liso'))); l.append(c); }
  }

  opcoes(volta: () => void) {
    const j = this.j, o = j.p.opcoes, aplica = () => { j.aplica(); j.salva(); }, faixa = (t: string, v: number, f: (n: number) => void) => { const i = el('input'); i.type = 'range'; i.min = '0'; i.max = '1'; i.step = '0.05'; i.value = String(v); i.oninput = () => { f(Number(i.value)); aplica(); }; return el('label', '', t, i); };
    const marca = (t: string, v: boolean, f: (b: boolean) => void) => { const i = el('input'); i.type = 'checkbox'; i.checked = v; i.style.justifySelf = 'start'; i.onchange = () => { f(i.checked); aplica(); }; return el('label', '', t, i); };
    const q = el('select'); for (const [v, t] of [['auto', 'Automática'], ['alta', 'Alta'], ['baixa', 'Baixa']]) { const x = el('option', '', t); x.value = v; q.append(x); } q.value = o.qualidade; q.onchange = () => { o.qualidade = q.value as typeof o.qualidade; aplica(); };
    const teclas = (Object.keys(PADRAO) as Acao[]).map((a) => { const b = botao(nomeTecla(o.teclas[a] ?? PADRAO[a]), () => { b.textContent = 'Aperte uma tecla…'; j.ent.captura = (c) => { for (const k of Object.keys(PADRAO) as Acao[]) if ((o.teclas[k] ?? PADRAO[k]) === c && k !== a) o.teclas[k] = o.teclas[a] ?? PADRAO[a]; o.teclas[a] = c; aplica(); this.opcoes(volta); }; }, 'mini liso'); b.style.justifySelf = 'start'; return el('label', '', NOME_ACAO[a], b); });
    this.abre(el('div', 'pagina escura', el('div', 'folha', el('header', '', el('h1', '', 'Opções'), botao('Voltar', volta, 'liso')),
      el('div', 'opcoes', faixa('Volume geral', o.som.geral, (n) => { o.som.geral = n; }), faixa('Motor', o.som.motor, (n) => { o.som.motor = n; }), faixa('Batidas e pista', o.som.efeitos, (n) => { o.som.efeitos = n; }), faixa('Narrador e rádio', o.som.voz, (n) => { o.som.voz = n; }), faixa('Música', o.som.musica, (n) => { o.som.musica = n; }), faixa('Tremor da câmera', o.tremor, (n) => { o.tremor = n; }), marca('Clarões na tela', o.clarao, (b) => { o.clarao = b; }), marca('Rádio Limite', o.radio, (b) => { o.radio = b; }), el('label', '', 'Qualidade', q)),
      el('h3', '', 'Teclas'), el('div', 'opcoes', ...teclas), el('div', 'acoes', botao('Teclas de fábrica', () => { o.teclas = {}; aplica(); this.opcoes(volta); }, 'mini liso')),
      el('p', '', 'No controle: RT acelera, LT freia, A turbo, X freio de mão, B explosão, LB + RB Show de Batidas, direcional para cima revê a batida.'))));
  }

  festa() {
    const j = this.j; let n = 2;
    const q = el('div', 'num', '2 pessoas'), muda = (d: number) => { n = Math.max(2, Math.min(8, n + d)); q.textContent = `${n} pessoas`; };
    this.abre(el('div', 'pagina escura', el('div', 'placa-verde resultado', el('h2', '', 'Festa'), el('p', '', 'Um controle, várias pessoas. Cinco desafios curtos; cada um joga na sua vez e passa adiante.'), q, el('div', 'acoes', botao('−', () => muda(-1), 'liso'), botao('+', () => muda(1), 'liso')), el('div', 'acoes', botao('Começar', () => j.festaComeca(n)), botao('Voltar', () => this.menu(), 'liso')))));
  }
  festaVez(quem: number, m: Missao, rodada: number, pontos: number[], comeca: () => void) {
    this.abre(el('div', 'pagina escura', el('div', 'placa-verde resultado', el('p', '', `Rodada ${rodada} de 5 · ${m.nome}`), el('h2', '', `Vez da pessoa ${quem + 1}`), el('p', '', OBJETIVO[m.tipo]), el('p', '', pontos.map((v, i) => `${i + 1}: ${v}`).join('   ')), el('div', 'acoes', botao('Estou pronto', comeca), botao('Encerrar', () => this.j.menu(), 'liso')))));
  }
  festaFim(pontos: number[]) {
    const o = pontos.map((v, i) => ({ v, i })).sort((a, b) => b.v - a.v);
    this.abre(el('div', 'pagina escura', el('div', 'placa-verde resultado', el('h2', '', `Pessoa ${o[0].i + 1} venceu!`), ...o.map((q, k) => el('div', 'num', `${k + 1}º  Pessoa ${q.i + 1}: ${q.v}`)), el('div', 'acoes', botao('Outra festa', () => this.festa()), botao('Menu', () => this.j.menu(), 'liso')))));
  }
}
