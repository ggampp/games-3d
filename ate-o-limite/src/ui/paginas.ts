import { CARROS, EXTRAS, ficha } from '../drive/carros.ts';
import { CACADAS, LICENCAS, MISSOES, NOME_TIPO, OBJETIVO, type Missao } from '../missions/dados.ts';
import { reais, tempoTxt } from '../missions/motor.ts';
import { NOME_ACAO, PADRAO, nomeTecla, type Acao } from '../input/entrada.ts';
import type { Fita } from '../replay/fita.ts';
import { album, licenca, totalEstrelas, type Progresso } from '../save/save.ts';
import type { Jogo } from '../jogo.ts';
import { caminho, destinoClicado, destinoNo, type Destino } from '../city/guia.ts';
import { botao, COR_TIPO, el, estrelas, logo, metros, opcao, ROTA } from './tela.ts';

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
  constructor(j: Jogo) {
    this.j = j; const som = (n: string, vol: number) => j.som.um(n, { vol, barra: 'efeitos', espera: 0.03 });
    j.ui.addEventListener('focusin', (e) => { if ((e.target as HTMLElement).closest('.opcao')) som('menu_passa', 0.35); });
    j.ui.addEventListener('click', (e) => { const b = (e.target as HTMLElement).closest('button'); if (b && !b.closest('.replay')) som(b.closest('.menu .faixas') && b === b.parentElement!.firstElementChild ? 'menu_partida' : 'menu_escolhe', 0.6); }, true);
    addEventListener('keydown', (e) => { if (!this.at) return; if ((e.code === 'Enter' || e.code === 'Space') && !e.repeat && document.activeElement instanceof HTMLButtonElement) { e.preventDefault(); this.aciona(); return; } if (!/^Arrow(Up|Down)$/.test(e.code) || (e.target as HTMLElement).matches?.('select, input[type=range]')) return; e.preventDefault(); this.navega(e.code === 'ArrowUp' ? -1 : 1); });
  }
  fecha() { this.at?.remove(); this.at = null; }
  get aberta() { return !!this.at; }
  /** Passa a escolha para a opção de cima ou de baixo. */
  navega(d: number) { const l = [...(this.at?.querySelectorAll<HTMLElement>('button, input, select') ?? [])].filter((b) => b.offsetParent && !(b as HTMLButtonElement).disabled); if (l.length) l[(l.indexOf(document.activeElement as HTMLElement) + d + l.length) % l.length].focus(); }
  /** Aperta o que está escolhido, pelo controle. */
  aciona() { const b = document.activeElement as HTMLElement | null; if (b && this.at?.contains(b)) b.click(); }
  private abre(e: HTMLElement, passa = true) {
    this.fecha(); this.at = e; this.j.ui.append(e); (e.querySelector('.opcao, button') as HTMLButtonElement | null)?.focus({ preventScroll: true }); if (passa) this.passada();
  }
  /** A pincelada que limpa a tela na troca. */
  passada() { const p = el('div', 'passada', el('i'), el('i')); this.j.ui.append(p); setTimeout(() => p.remove(), 460); }

  menu() {
    const p = this.j.p, e = totalEstrelas(p), l = licenca(e), prox = LICENCAS[l + 1], barra = el('span', 'cresce', el('i')), ini = LICENCAS[l].estrelas; (barra.firstChild as HTMLElement).style.transform = `scaleX(${prox ? (e - ini) / (prox.estrelas - ini) : 1})`;
    const lado = el('div', 'lado', logo(), el('div', 'licenca', el('b', '', `Licença ${LICENCAS[l].nome}`), barra, prox ? `${e} de ${prox.estrelas} ★ para ${prox.nome}` : `${e} ★ · todas as licenças`),
      el('nav', 'faixas', opcao(e || p.visto.length ? 'Continuar' : 'Jogar', 'volante', () => this.j.livre()), opcao('Mapa e missões', 'mapa', () => this.mapa(true)), opcao('Garagem', 'chave', () => this.j.garagem()), opcao('Álbum de batidas', 'camera', () => void this.album()), opcao('Festa', 'bandeira', () => this.festa()), opcao('Opções', 'engrenagem', () => this.opcoes(() => this.menu()))));
    const f = el('form', 'conta'); if (this.j.pessoa) { f.append(el('span', 'quem', this.j.pessoa), el('button', 'liso mini', 'Sair')); f.method = 'post'; f.action = './sair'; } f.append(botao('Créditos', () => this.creditos(), 'liso mini')); lado.append(f);
    this.abre(el('div', 'pagina menu', lado));
  }

  creditos() {
    const d = el('dl'), por = (t: string, ...f: string[]) => d.append(el('dt', '', t), el('dd', '', ...f));
    por('Mapa', this.j.w.cid.mapa.credito); por('Carros e prédios', 'Modelados no Sculta.'); por('Pinturas', 'Texturas, logo e cenas feitas no Muse.'); por('Sons', 'Vozes, música e efeitos gerados no ElevenLabs.'); por('Ferramentas', 'Three.js, Rapier, Vite e a letra Barlow Condensed (Licença Aberta de Fontes). A letra dos títulos é própria.');
    this.abre(this.cartaz('album', el('div', 'folha creditos', el('header', '', el('h1', 'faixa', 'Créditos'), botao('Voltar', () => this.menu(), 'liso')), d)));
  }
  /** Página com uma pintura de fundo. */
  private cartaz(fundo: string, dentro: HTMLElement) { const g = el('div', 'pagina cartaz', dentro); g.style.backgroundImage = `url(${import.meta.env.BASE_URL}ui/fundo_${fundo}.webp)`; return g; }

  pausa() {
    const j = this.j, l = el('nav', 'faixas', opcao('Continuar', 'toca', () => j.despausa()));
    if (j.partida) l.append(opcao('Recomeçar', 'refaz', () => j.comeca(j.partida!.m, true)), opcao('Desistir', 'sai', () => j.desiste()));
    l.append(opcao('Mapa', 'mapa', () => this.mapa(false))); if (!j.partida) l.append(opcao('Garagem', 'chave', () => j.garagem()));
    l.append(opcao('Opções', 'engrenagem', () => this.opcoes(() => this.pausa())), opcao('Menu', 'casa', () => j.menu()));
    this.abre(el('div', 'pagina pausa', el('div', 'miolo', el('h2', 'faixa', 'Pausa'), l), el('div', 'onde', el('small', '', j.partida ? NOME_TIPO[j.partida.m.tipo] : 'Você está em'), j.partida?.m.nome ?? j.ondeEstou())));
  }

  /** Tela antes da largada: o que fazer e por onde. O mapa desenha o caminho aos poucos. */
  abertura(m: Missao, metas: readonly number[], rota: number[][], pula: () => void) {
    const j = this.j, cv = el('canvas'), cor = COR_TIPO[m.tipo], cid = j.w.cid; cv.width = 1160; cv.height = 860;
    const tela = el('div', 'pagina abertura', el('div', 'texto', el('span', 'tipo', NOME_TIPO[m.tipo]), el('h1', '', m.nome), el('p', '', m.lugar), el('p', '', OBJETIVO[m.tipo]),
      el('div', 'metas', ...[0, 1, 2].map((i) => el('span', '', estrelas(i + 1), metaTxt(m, metas[i], metas)))), m.dica ? el('p', 'dica', m.dica) : null), cv, el('span', 'pula', el('kbd', '', 'Enter'), 'pula'));
    tela.style.setProperty('--cor', cor); tela.onpointerdown = pula; j.ui.append(tela);
    if (cv.clientWidth > 50) cv.height = Math.round((cv.width * cv.clientHeight) / cv.clientWidth);
    const xs = rota.map((p) => p[0]), zs = rota.map((p) => p[1]), a = Math.min(...xs), b = Math.max(...xs), c = Math.min(...zs), d = Math.max(...zs), k = Math.min(0.42, cv.width / (b - a + 700), cv.height / (d - c + 700)), fim = rota[rota.length - 1], de = j.w.jogador.v;
    const s = [0]; for (let i = 1; i < rota.length; i++) s.push(s[i - 1] + Math.hypot(rota[i][0] - rota[i - 1][0], rota[i][1] - rota[i - 1][1]));
    const pinta = (u: number) => {
      const ate = s[s.length - 1] * u, l = rota.filter((_, i) => s[i] <= ate), pts = m.pontos.map((p, i) => ({ x: cid.nos[p].x, z: cid.nos[p].z, cor: i === m.pontos.length - 1 ? '#ff5fa2' : '#fdfbf3', forma: (i === m.pontos.length - 1 ? 'alfinete' : 'bola') as 'alfinete' | 'bola', r: i === m.pontos.length - 1 ? 14 : 6 }));
      j.mapa.desenha(cv, (a + b) / 2, (c + d) / 2, 0, k, false, [...pts, { x: de.x, z: de.z, cor, forma: 'losango', r: 11 }, ...(u < 1 && l.length > 1 && fim ? [{ x: l[l.length - 1][0], z: l[l.length - 1][1], cor: '#fff', r: 8 }] : [])], l, 0.3);
    };
    pinta(0); return { tela, pinta };
  }

  resultado(m: Missao, est: number, motivo: string, metas: readonly number[], nov: string[], recorde: boolean, temFita: boolean, subiu: boolean, antes: number) {
    const j = this.j, c = el('div', 'placa-verde resultado', el('h2', '', est ? 'Missão cumprida!' : 'Não foi dessa vez'), estrelas(est), el('div', 'num', motivo), recorde ? el('div', '', 'Novo recorde!') : null,
      el('p', '', metas.map((v) => metaTxt(m, v, metas)).join('  ·  ')), ...nov.map((n) => el('div', 'novidade', n)),
      el('div', 'acoes', est ? botao('Seguir', () => j.livre(true)) : botao('Tentar de novo', () => j.comeca(m, true)), est ? botao('De novo', () => j.comeca(m, true), 'liso') : botao('Sair', () => j.livre(true), 'liso'), temFita ? botao('Rever a melhor batida', () => j.replay('melhor'), 'liso') : null));
    this.abre(el('div', 'pagina fim', c, this.carteira(est, subiu, antes)));
  }
  /** Carteira de motorista do jogo, carimbada quando a missão é cumprida. */
  private carteira(est: number, subiu: boolean, antes: number) {
    const p = this.j.p, e = totalEstrelas(p), l = licenca(e), prox = LICENCAS[l + 1], ini = LICENCAS[l].estrelas, fr = (n: number) => (prox ? Math.max(0, Math.min(1, (n - ini) / (prox.estrelas - ini))) : 1);
    const foto = el('div'); foto.innerHTML = '<svg viewBox="0 0 60 70" aria-hidden="true"><path d="M4 70q2-20 26-20t26 20z" fill="#c8391c"/><path d="M12 30a18 20 0 0 1 36 0v12q0 10-18 10T12 42z" fill="#ffc400" stroke="#10232b" stroke-width="2.4"/><path d="M15 29h30v11H15z" fill="#10232b"/><path d="M18 31l9 0-5 7h-4z" fill="#7fb7cf"/><path d="M27 10h6v18h-6z" fill="#10232b"/></svg>';
    const i = el('i'); i.style.transform = `scaleX(${fr(e)})`; i.style.setProperty('--de', String(fr(antes)));
    return el('div', 'carteira', el('header', '', el('span', '', 'Carteira do Limite'), el('span', '', `Categoria ${LICENCAS[l].nome}`)),
      el('div', 'corpo', foto, el('div', '', el('small', '', 'Motorista'), el('b', '', this.j.pessoa || 'Sem juízo'), el('small', '', 'Derrubadas e maior prejuízo'), el('b', '', `${p.derrubadas} · ${reais(p.maiorPrejuizo)}`), el('small', '', prox ? `${e} ★ · faltam ${prox.estrelas - e} para ${prox.nome}` : `${e} ★ · todas as categorias`), el('div', 'cresce', i))),
      est ? el('div', `carimbo${subiu ? ' sobe' : ''}`, subiu ? 'Promovido' : 'Cumprida', estrelas(est)) : null);
  }

  /** Clicar numa rua marca o destino; clicar numa missão também a escolhe. */
  mapa(doMenu: boolean) {
    const j = this.j, p = j.p, cid = j.w.cid, NO = cid.nos, lic = licenca(totalEstrelas(p)), cv = el('canvas'), lista = el('div', 'lista'), barra = el('div', 'destino'), acao = el('div', 'acoes'), v = j.w.jogador.v;
    const de = doMenu ? j.saida() : { x: v.x, y: v.y, z: v.z, rumo: v.rumo }, naMissao = !!j.partida;
    let sel = 0, alvo: Destino | null = doMenu ? null : j.guia.destino, rota = alvo && caminho(cid, de, alvo);
    cv.width = 1300; cv.height = 860; cv.setAttribute('aria-label', 'Mapa: clique numa rua para marcar o destino; a roda do mouse aproxima e arrastar move');
    // Vista: centro em metros e pontos por metro. A roda aproxima em volta do cursor; arrastar move.
    const nx = Object.values(NO).map((n) => n.x), nz = Object.values(NO).map((n) => n.z), lim = [Math.min(...nx) - 300, Math.max(...nx) + 300, Math.min(...nz) - 300, Math.max(...nz) + 300], cabe = (a: number, b: number, c: number, d: number) => ({ x: (a + b) / 2, z: (c + d) / 2, k: Math.min(cv.width / (b - a), cv.height / (d - c)) }); let tudo = cabe(lim[0], lim[1], lim[2], lim[3]);
    let vista = tudo; const mira = (v: typeof tudo) => { const k = Math.max(tudo.k, Math.min(0.6, v.k)); vista = { k, x: Math.max(lim[0], Math.min(lim[1], v.x)), z: Math.max(lim[2], Math.min(lim[3], v.z)) }; if (k === tudo.k) vista = tudo; pinta(); };
    const pinta = () => {
      const pts = MISSOES.map((m) => ({ x: NO[m.no].x, z: NO[m.no].z, cor: m.licenca <= lic ? COR_TIPO[m.tipo] : '#6d7f86', forma: 'losango' as const, r: m.n === sel ? 14 : 9, txt: String(m.n % 100), pisca: m.n === sel }));
      const s = cid.servicos.map((q) => ({ x: q.x, z: q.z, cor: { oficina: '#2a9d8f', posto: '#e63946', pintura: '#b77bff', ferrovelho: '#c49a6c' }[q.tipo], r: 5 }));
      cv.dataset.vista = `${vista.x},${vista.z},${vista.k}`; j.mapa.desenha(cv, vista.x, vista.z, de.rumo, vista.k, false, [...s, ...pts, ...(alvo ? [{ x: alvo.x, z: alvo.z, cor: ROTA, forma: 'alfinete' as const, r: 11 }] : []), ...(doMenu && !alvo ? [] : [{ x: de.x, z: de.z, cor: '#fff', forma: 'seta' as const, r: 9 }])], rota ? [[de.x, de.z], ...rota.p.map((q) => [q[0], q[2]])] : null, 0.3);
    };
    const diz = (aviso = '') => {
      if (naMissao) { barra.replaceChildren(el('span', '', 'Durante a missão, o caminho é o do próximo ponto.')); return; }
      if (!alvo || !rota) { barra.replaceChildren(el('span', '', aviso || 'Clique em qualquer rua do mapa para marcar aonde quer ir.')); return; }
      const d = alvo; barra.replaceChildren(el('span', '', el('b', '', d.nome), `${metros(rota.comp)} pelo caminho marcado`), el('div', 'acoes', botao('Dirigir até lá', () => { if (doMenu) { j.livre(); j.marca(d); } else j.despausa(); }, 'mini'), botao('Apagar', () => marca(null), 'liso mini')));
      (barra.querySelector('button') as HTMLButtonElement).focus({ preventScroll: true });
    };
    const marca = (d: Destino | null, aviso = '') => { alvo = d; rota = d && caminho(cid, de, d); if (!doMenu) j.marca(d); diz(aviso); pinta(); };
    const escolhe = (n: number) => { sel = n; const m = MISSOES.find((q) => q.n === n)!; lista.querySelectorAll('.item').forEach((e) => e.classList.toggle('on', (e as HTMLElement).dataset.n === String(n))); acao.replaceChildren(m.licenca <= lic ? botao(`Jogar “${m.nome}”`, () => j.comeca(m)) : el('b', '', `Pede licença ${LICENCAS[m.licenca].nome}`), naMissao ? '' : botao('Marcar caminho', () => marca(destinoNo(cid, m.no)), 'liso')); pinta(); };
    lista.append(el('h1', 'faixa', 'Mapa'), el('div', 'acoes', botao('Voltar', () => (doMenu ? this.menu() : j.despausa()), 'liso mini')), acao);
    for (const m of MISSOES) { const n = el('span', 'n', el('span', '', String(m.n % 100))); n.style.background = m.licenca <= lic ? COR_TIPO[m.tipo] : '#6d7f86'; const b = el('button', 'item', n, el('span', '', m.nome, el('small', '', `${NOME_TIPO[m.tipo]} · ${m.lugar}`)), estrelas(p.estrelas[m.n] ?? 0)); b.dataset.n = String(m.n); b.onclick = () => escolhe(m.n); lista.append(b); }
    const ruas = Object.entries(p.ruas); if (ruas.length) { lista.append(el('h3', '', 'Dono da Rua')); for (const [r, q] of ruas) lista.append(el('p', '', `${r}: ${q.tempo ? tempoTxt(q.tempo) : '—'} · ${q.show ? reais(q.show) : '—'}`)); }
    lista.append(el('p', 'credito', cid.mapa.credito));
    /** Onde, no mundo, está o cursor. */
    const ponto = (e: MouseEvent) => { const r = cv.getBoundingClientRect(), k = Math.min(cv.clientWidth / cv.width, cv.clientHeight / cv.height) * vista.k; return [(e.clientX - r.left - r.width / 2) / k + vista.x, (e.clientY - r.top - r.height / 2) / k + vista.z]; };
    let pega: { x: number; y: number; v: typeof tudo } | null = null, moveu = false;
    cv.onpointerdown = (e) => { pega = { x: e.clientX, y: e.clientY, v: vista }; moveu = false; };
    cv.onpointermove = (e) => { if (!pega || !e.buttons) return; const dx = e.clientX - pega.x, dy = e.clientY - pega.y; if (!moveu && Math.hypot(dx, dy) < 6) return; if (!moveu) { moveu = true; cv.setPointerCapture(e.pointerId); } const k = Math.min(cv.clientWidth / cv.width, cv.clientHeight / cv.height) * pega.v.k; mira({ ...pega.v, x: pega.v.x - dx / k, z: pega.v.z - dy / k }); };
    cv.onpointerup = () => { pega = null; };
    const aproxima = (q: number, em?: number[]) => { const k = Math.max(tudo.k, Math.min(0.6, vista.k * q)), [x, y] = em ?? [vista.x, vista.z], f = vista.k / k; mira({ k, x: x + (vista.x - x) * f, z: y + (vista.z - y) * f }); };
    cv.onwheel = (e) => { e.preventDefault(); aproxima(Math.exp(-e.deltaY * 0.0016), ponto(e)); };
    const perto = (a: number, b: number, c: number, d: number) => () => mira(cabe(a, b, c, d));
    const vistas = el('div', 'vistas', botao('+', () => aproxima(1.6), 'liso mini'), botao('−', () => aproxima(1 / 1.6), 'liso mini'), botao('Centro', perto(lim[0], -5200, 0, 3700), 'liso mini'), botao('Zona Sul', perto(-8900, -4000, 3400, lim[3]), 'liso mini'), botao('Niterói', perto(-2600, lim[1], -1500, lim[3]), 'liso mini'), botao('Tudo', () => mira(tudo), 'liso mini'), doMenu ? null : botao('Meu carro', () => mira({ x: de.x, z: de.z, k: 0.22 }), 'liso mini'));
    cv.onclick = (e) => {
      if (moveu) return;
      const [x, y] = ponto(e); let m: Missao | null = null, d = 14 / vista.k; for (const q of MISSOES) { const n = NO[q.no], l = Math.hypot(n.x - x, n.z - y); if (l < d) { d = l; m = q; } }
      if (m) escolhe(m.n); if (naMissao) return;
      if (m) marca(destinoNo(cid, m.no)); else marca(destinoClicado(cid, de, x, y, Math.max(120, 32 / vista.k)), 'Não há rua por perto. Clique mais perto de uma rua.');
    };
    this.abre(el('div', 'pagina escura mapao', el('div', 'quadro', cv, vistas, barra), lista));
    // O desenho toma a proporção do quadro na tela, sem sobras em cima e embaixo.
    if (cv.clientWidth > 50) { cv.height = Math.round((cv.width * cv.clientHeight) / cv.clientWidth); vista = tudo = cabe(lim[0], lim[1], lim[2], lim[3]); }
    diz(); pinta();
  }

  garagem(sai: () => void) {
    const j = this.j, p = j.p, todos = [...CARROS, ...EXTRAS.filter((e) => p.carros.includes(e.id))], pg = el('div', 'pagina garagem');
    let i = Math.max(0, todos.findIndex((c) => c.id === p.carro));
    const pinta = () => {
      const f = todos[i], tem = p.carros.includes(f.id), n = (t: string, v: number) => { const b = el('i'); b.style.width = `${Math.round(Math.min(1, Math.max(0.08, v)) * 100)}%`; return el('div', 'nota', t, el('div', '', b)); }, ca = CACADAS.find((c) => c.carro === f.id);
      j.mostraCarro(f.id, p.cores[f.id] ?? f.cores[0], tem);
      const como = tem ? f.frase : ca ? `Derrube ${ca.nome} ${ca.vidas} vezes pela cidade (licença ${LICENCAS[ca.licenca].nome}).` : f.como === 'rua' || f.como === 'pista' || f.como === 'elite' ? `Chega com a licença ${{ rua: 'Rua', pista: 'Pista', elite: 'Elite' }[f.como]}.` : f.frase;
      const cores = el('div', 'cores', ...f.cores.map((c) => { const b = botao('', () => { p.cores[f.id] = c; j.salva(); pinta(); }, (p.cores[f.id] ?? f.cores[0]) === c ? 'on' : ''); b.style.setProperty('--c', `#${c.toString(16).padStart(6, '0')}`); b.setAttribute('aria-label', 'Cor'); return b; }));
      pg.replaceChildren(el('div', 'nome', el('h1', 'faixa', f.nome), el('small', '', `Classe ${{ velocidade: 'velocidade', agressao: 'agressão', manobra: 'manobra' }[f.classe]} · ${i + 1} de ${todos.length}${tem ? '' : ' · trancado'}`)), el('div', 'ficha placa-verde', el('p', '', como), n('Velocidade', (f.vturbo - 70) / 32), n('Arrancada', (f.acel - 14) / 16), n('Curva', (f.curva - 0.8) / 0.55), n('Pancada', (f.forca - 0.3) / 1.7), tem ? cores : null),
        el('div', 'acoes', botao('◀', () => { i = (i + todos.length - 1) % todos.length; pinta(); }, 'liso'), botao('▶', () => { i = (i + 1) % todos.length; pinta(); }, 'liso'), tem ? botao(p.carro === f.id ? 'Pronto' : 'Usar este', () => { p.carro = f.id; j.salva(); sai(); }) : null, botao('Voltar', sai, 'liso')));
    };
    this.abre(pg); pinta();
  }

  async album() {
    const j = this.j, l = el('div', 'fitas'), f = el('div', 'folha', el('header', '', el('h1', 'faixa', 'Álbum de batidas'), botao('Voltar', () => this.menu(), 'liso')), el('p', '', 'As 10 últimas ficam guardadas sozinhas. Favorite para não perder. Limpar os dados do site apaga o álbum.'), l);
    this.abre(this.cartaz('album', f));
    let fitas: Fita[] = []; try { fitas = (await album.lista()).filter((t) => t.info.mapa === j.w.cid.mapa.nome); } catch { /* sem banco no modo privado */ }
    if (!fitas.length) { l.append(el('p', 'vazio-album', 'Nenhuma batida ainda. Vá para a rua e capriche.')); return; }
    for (const t of fitas) { const c = el('div', 'fita', el('div', 'valor', reais(t.info.prejuizo)), `${t.info.lugar} · ${ficha([...CARROS, ...EXTRAS][0].id) && t.info.titulo}`, el('br'), `${t.info.atingidos} carros, ${t.info.pecas} peças, ${new Date(t.info.quando).toLocaleDateString('pt-BR')}`, el('div', 'acoes', botao('Assistir', () => j.assiste(t), 'mini'), botao(t.favorita ? '★' : '☆', () => { t.favorita = !t.favorita; void album.muda(t).then(() => this.album()); }, 'mini liso'), botao('Apagar', () => { void album.tira(t.chave!).then(() => this.album()); }, 'mini liso'))); l.append(c); }
  }

  opcoes(volta: () => void) {
    const j = this.j, o = j.p.opcoes, aplica = () => { j.aplica(); j.salva(); }, faixa = (t: string, v: number, f: (n: number) => void) => { const i = el('input'); i.type = 'range'; i.min = '0'; i.max = '1'; i.step = '0.05'; i.value = String(v); i.style.setProperty('--v', String(v)); i.oninput = () => { i.style.setProperty('--v', i.value); f(Number(i.value)); aplica(); }; return el('label', '', t, i); };
    const marca = (t: string, v: boolean, f: (b: boolean) => void) => { const i = el('input'); i.type = 'checkbox'; i.checked = v; i.style.justifySelf = 'start'; i.onchange = () => { f(i.checked); aplica(); }; return el('label', '', t, i); };
    const q = el('select'); for (const [v, t] of [['auto', 'Automática'], ['alta', 'Alta'], ['baixa', 'Baixa']]) { const x = el('option', '', t); x.value = v; q.append(x); } q.value = o.qualidade; q.onchange = () => { o.qualidade = q.value as typeof o.qualidade; aplica(); };
    const teclas = (Object.keys(PADRAO) as Acao[]).map((a) => { const b = botao(nomeTecla(o.teclas[a] ?? PADRAO[a]), () => { b.textContent = 'Aperte uma tecla…'; j.ent.captura = (c) => { for (const k of Object.keys(PADRAO) as Acao[]) if ((o.teclas[k] ?? PADRAO[k]) === c && k !== a) o.teclas[k] = o.teclas[a] ?? PADRAO[a]; o.teclas[a] = c; aplica(); this.opcoes(volta); }; }, 'mini liso'); b.style.justifySelf = 'start'; return el('label', '', NOME_ACAO[a], b); });
    this.abre(this.cartaz('opcoes', el('div', 'folha', el('header', '', el('h1', 'faixa', 'Opções'), botao('Voltar', volta, 'liso')),
      el('div', 'opcoes', faixa('Volume geral', o.som.geral, (n) => { o.som.geral = n; }), faixa('Motor', o.som.motor, (n) => { o.som.motor = n; }), faixa('Batidas e pista', o.som.efeitos, (n) => { o.som.efeitos = n; }), faixa('Narrador e rádio', o.som.voz, (n) => { o.som.voz = n; }), faixa('Música', o.som.musica, (n) => { o.som.musica = n; }), faixa('Tremor da câmera', o.tremor, (n) => { o.tremor = n; }), marca('Clarões na tela', o.clarao, (b) => { o.clarao = b; }), marca('Câmera das derrubadas', o.cortes, (b) => { o.cortes = b; }), marca('Rádio Limite', o.radio, (b) => { o.radio = b; }), el('label', '', 'Qualidade', q)),
      el('h3', '', 'Teclas'), el('div', 'opcoes', ...teclas), el('div', 'acoes', botao('Teclas de fábrica', () => { o.teclas = {}; aplica(); this.opcoes(volta); }, 'mini liso')),
      el('p', '', 'No controle: RT acelera, LT freia, A turbo, X freio de mão, B explosão, LB + RB Show de Batidas, direcional para cima revê a batida.'))));
  }

  festa() {
    const j = this.j; let n = 2;
    const q = el('div', 'num', '2 pessoas'), muda = (d: number) => { n = Math.max(2, Math.min(8, n + d)); q.textContent = `${n} pessoas`; };
    this.abre(this.cartaz('festa', el('div', 'placa-verde resultado', el('h2', 'faixa', 'Festa'), el('p', '', 'Um controle, várias pessoas. Cinco desafios curtos; cada um joga na sua vez e passa adiante.'), el('div', 'conta-gente', botao('−', () => muda(-1), 'liso'), q, botao('+', () => muda(1), 'liso')), el('div', 'acoes', botao('Começar', () => j.festaComeca(n)), botao('Voltar', () => this.menu(), 'liso')))));
  }
  festaVez(quem: number, m: Missao, rodada: number, pontos: number[], comeca: () => void) {
    this.abre(this.cartaz('festa', el('div', 'placa-verde resultado', el('p', '', `Rodada ${rodada} de 5 · ${m.nome}`), el('h2', 'faixa', `Vez da pessoa ${quem + 1}`), el('p', '', OBJETIVO[m.tipo]), el('p', '', pontos.map((v, i) => `${i + 1}: ${v}`).join('   ')), el('div', 'acoes', botao('Estou pronto', comeca), botao('Encerrar', () => this.j.menu(), 'liso')))));
  }
  festaFim(pontos: number[]) {
    const o = pontos.map((v, i) => ({ v, i })).sort((a, b) => b.v - a.v);
    this.abre(this.cartaz('festa', el('div', 'placa-verde resultado', el('h2', 'faixa', `Pessoa ${o[0].i + 1} venceu!`), ...o.map((q, k) => el('div', 'num', `${k + 1}º  Pessoa ${q.i + 1}: ${q.v}`)), el('div', 'acoes', botao('Outra festa', () => this.festa()), botao('Menu', () => this.j.menu(), 'liso')))));
  }
}
