import { ESTACOES, type Estacao } from '../audio/radio.ts';
import { CARROS, EXTRAS, ficha } from '../drive/carros.ts';
import { CACADAS, LICENCAS, MISSOES, NOME_TIPO, OBJETIVO, type Missao } from '../missions/dados.ts';
import { reais, tempoTxt } from '../missions/motor.ts';
import { aparelho, noApp } from '../core/aparelho.ts';
import { codigo, ESCRITA, NOME_ACAO, PADRAO, nomeTecla, type Acao } from '../input/entrada.ts';
import { conta } from '../rede/conta.ts';
import { PERCURSOS } from '../rede/corrida.ts';
import { CORES, LETRAS, SINAIS } from '../rede/sala.ts';
import type { Fita } from '../replay/fita.ts';
import { album, licenca, totalEstrelas, type Progresso } from '../save/save.ts';
import type { Jogo } from '../jogo.ts';
import { caminho, destinoClicado, destinoNo, type Destino } from '../city/guia.ts';
import { botao as comum, COR_TIPO, el, estrelas, logo, metros, opcao, ROTA } from './tela.ts';

/** Sair da tela pelo botão Voltar do celular, do controle remoto ou do controle aperta o botão marcado aqui. */
const botao: typeof comum = (txt, f, c) => { const b = comum(txt, f, c); if (/^(Voltar|Seguir|Sair|Encerrar|Menu)$/.test(txt)) b.dataset.volta = ''; return b; };

export const metaTxt = (m: Missao, v: number, metas?: readonly number[]) => (m.tipo === 'cruzamento' || m.tipo === 'ataque' ? reais(v) : m.tipo === 'manobras' ? `${v.toLocaleString('pt-BR')} pontos` : m.tipo === 'furia' ? `${v} derrubadas` : m.tipo === 'corrida' || m.tipo === 'eliminacao' ? `${v}º lugar` : m.tipo === 'alvo' ? ['chegar', 'até 2 batidas', 'nenhuma batida'][v - 1] : tempoTxt(metas ? v : v));
export const recordeTxt = (m: Missao, v: number) => (m.tipo === 'alvo' ? `${v} batida${v === 1 ? '' : 's'}` : metaTxt(m, v));

export function cartaoMissao(m: Missao, p: Progresso, metas: readonly number[], pode: boolean, ajuda: string) {
  const c = el('div', 'placa-verde'), t = el('span', 'tipo', NOME_TIPO[m.tipo]); t.style.color = COR_TIPO[m.tipo];
  c.append(t, el('h2', '', m.nome), el('p', '', OBJETIVO[m.tipo]), el('p', '', el('b', '', `Meta: ${metaTxt(m, metas[0], metas)}`), p.recordes[m.n] !== undefined ? `  ·  Seu recorde: ${recordeTxt(m, p.recordes[m.n])}` : ''));
  c.append(el('div', 'rodape', estrelas(p.estrelas[m.n] ?? 0), pode ? el('span', '', ajuda) : el('b', '', `Licença ${LICENCAS[m.licenca].nome} (${LICENCAS[m.licenca].estrelas} ★)`)));
  return c;
}

const SETA: Record<string, [number, number]> = { ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0] };

export class Paginas {
  private j: Jogo; private at: HTMLElement | null = null;
  constructor(j: Jogo) {
    this.j = j; const som = (n: string, vol: number) => j.som.um(n, { vol, barra: 'efeitos', espera: 0.03 });
    j.ui.addEventListener('focusin', (e) => { if ((e.target as HTMLElement).closest('.opcao')) som('menu_passa', 0.35); });
    j.ui.addEventListener('click', (e) => { const b = (e.target as HTMLElement).closest('button'); if (b && !b.closest('.replay')) som(b.closest('.menu .faixas') && b === b.parentElement!.firstElementChild ? 'menu_partida' : 'menu_escolhe', 0.6); }, true);
    addEventListener('keydown', (e) => { const c = codigo(e), f = document.activeElement, campo = !!f?.matches('select, input[type=range]'); if (!this.foco) return;
      if ((c === 'Enter' || c === 'Space') && !e.repeat && (f instanceof HTMLButtonElement || (c === 'Enter' && f?.matches('input[type=checkbox]')))) { e.preventDefault(); this.aciona(); return; }
      const d = SETA[c]; if (!d || (d[0] && f?.matches(ESCRITA)) || (campo && j.ent.modo === 'teclado')) return; e.preventDefault(); this.anda(...d); });
  }
  /** Onde as setas andam: a página aberta ou, sem teclado, os botões da sala de replay. */
  private get foco() { return this.at ?? (this.j.ent.modo === 'teclado' ? null : this.j.cabine?.raiz ?? null); }
  fecha() { this.at?.remove(); this.at = null; this.j.ui.classList.remove('parado'); }
  get aberta() { return !!this.at; }
  /** Na primeira tela, onde não há para onde voltar. */
  get noMenu() { return !!this.at?.classList.contains('menu'); }
  /** Passa a escolha para o que estiver mais perto naquela direção; no fim da lista, dá a volta. */
  anda(dx: number, dy: number) {
    const l = [...(this.foco?.querySelectorAll<HTMLElement>('button, input, select') ?? [])].filter((b) => b.offsetParent && !(b as HTMLButtonElement).disabled); if (!l.length) return;
    const de = document.activeElement as HTMLElement, i = l.indexOf(de); if (i < 0) { l[0].focus(); return; }
    if (dy && de.matches(ESCRITA) && l[i + dy]) { l[i + dy].focus(); return; } // num formulário, para baixo é o próximo campo e depois o sim
    if (dx && de.matches('select, input[type=range]')) { this.ajusta(de as HTMLInputElement | HTMLSelectElement, dx); return; }
    const caixa = (b: HTMLElement) => { const r = b.getBoundingClientRect(); return [(r.left + r.right) / 2, (r.top + r.bottom) / 2, r.left, r.right, r.top, r.bottom]; }, a = caixa(de); let melhor: HTMLElement | null = null, m = Infinity;
    for (const b of l) {
      if (b === de) continue; const c = caixa(b), frente = dx ? (c[0] - a[0]) * dx : (c[1] - a[1]) * dy; if (frente < 6) continue;
      const vao = dx ? Math.max(0, a[4] - c[5], c[4] - a[5]) : Math.max(0, a[2] - c[3], c[2] - a[3]), torto = Math.abs(dx ? c[1] - a[1] : c[0] - a[0]);
      if (dx && vao > frente * 1.5) continue; const n = frente + vao * 2.5 + torto * 0.25; if (n < m) { m = n; melhor = b; }
    }
    if (!melhor && dy) melhor = l[(i + dy + l.length) % l.length];
    melhor?.focus(); melhor?.scrollIntoView({ block: 'nearest' });
  }
  private ajusta(b: HTMLInputElement | HTMLSelectElement, d: number) { if (b instanceof HTMLSelectElement) { b.selectedIndex = (b.selectedIndex + d + b.options.length) % b.options.length; b.dispatchEvent(new Event('change')); } else { b.value = String(Number(b.value) + d * 0.1); b.dispatchEvent(new Event('input')); } }
  /** Botão Voltar. Devolve se havia para onde voltar. */
  volta() { const b = this.at?.querySelector<HTMLElement>('[data-volta]'); b?.click(); return !!b; }
  /** Aperta o que está escolhido, pelo controle. */
  aciona() { const b = document.activeElement as HTMLElement | null; if (b && this.foco?.contains(b)) b.click(); }
  private abre(e: HTMLElement, passa = true) {
    this.j.ent.limpa(); // no controle, o botão do turbo é o mesmo do sim: um aperto da corrida não pode escolher nada aqui
    this.fecha(); this.at = e; this.j.ui.append(e); this.j.ui.classList.toggle('parado', e.classList.contains('pausa')); (e.querySelector('.opcao, button') as HTMLButtonElement | null)?.focus({ preventScroll: true }); if (passa) this.passada();
  }
  /** A pincelada que limpa a tela na troca. */
  passada() { const p = el('div', 'passada', el('i'), el('i')); this.j.ui.append(p); setTimeout(() => p.remove(), 460); }

  menu() {
    const p = this.j.p, e = totalEstrelas(p), l = licenca(e), prox = LICENCAS[l + 1], barra = el('span', 'cresce', el('i')), ini = LICENCAS[l].estrelas; (barra.firstChild as HTMLElement).style.transform = `scaleX(${prox ? (e - ini) / (prox.estrelas - ini) : 1})`;
    const lado = el('div', 'lado', logo(), el('div', 'licenca', el('b', '', `Licença ${LICENCAS[l].nome}`), barra, prox ? `${e} de ${prox.estrelas} ★ para ${prox.nome}` : `${e} ★ · todas as licenças`),
      el('nav', 'faixas', opcao(e || p.visto.length ? 'Continuar' : 'Jogar', 'volante', () => this.j.livre()), opcao('Mapa e missões', 'mapa', () => this.mapa(true)), ...(this.j.turma.pode ? [opcao('Jogar com amigos', 'gente', () => this.sala())] : []), opcao('Garagem', 'chave', () => this.j.garagem()), opcao('Álbum de batidas', 'camera', () => void this.album()), ...(this.j.turma.pode ? [] : [opcao('Festa', 'bandeira', () => this.festa())]), opcao('Opções', 'engrenagem', () => this.opcoes(() => this.menu()))));
    const f = el('form', 'conta'); if (this.j.pessoa && noApp) f.append(el('span', 'quem', this.j.pessoa), botao('Sair da conta', () => { conta.sai(); this.j.pessoa = ''; this.j.turma.sala.sai(); this.menu(); }, 'liso mini')); else if (this.j.pessoa) { f.append(el('span', 'quem', this.j.pessoa), el('button', 'liso mini', 'Sair')); f.method = 'post'; f.action = './sair'; } f.append(botao('Créditos', () => this.creditos(), 'liso mini')); lado.append(f);
    this.abre(el('div', 'pagina menu', lado));
    // Quem abriu um convite cai direto na sala.
    if (this.convite && this.j.turma.pode && !this.j.turma.dentro) { const c = this.convite; this.convite = ''; this.sala(c); }
  }

  /** Código que veio no endereço ou, para quem precisou entrar antes, no cookie que o site deixou. */
  private convite = (() => { const c = /(?:^|; )convite=([A-Za-z]{4})/.exec(document.cookie)?.[1]; if (c) document.cookie = 'convite=; Path=/; Max-Age=0; SameSite=Lax'; return (new URLSearchParams(location.search).get('sala') ?? c ?? '').toUpperCase(); })();
  /** Passeio junto: cria uma sala, entra numa pelo código ou, já dentro, mostra quem está nela. */
  sala(cod = '') {
    if (noApp && !conta.nome) { this.entrar(cod); return; }
    const j = this.j, T = j.turma, S = T.sala, volta = () => { T.aoMudar = null; if (j.estado === 'pausa') this.pausa(); else this.menu(); }, voltar = botao('Voltar', volta, 'liso'), pg = (...f: (Node | null)[]) => this.abre(this.cartaz('festa', el('div', 'placa-verde resultado sala', ...f)));
    if (T.dentro) {
      const l = el('div', 'gente'), pinta = () => {
        if (!T.dentro) { if (this.at?.contains(l)) this.sala(); return; } const de = document.activeElement, i = l.contains(de) ? [...l.querySelectorAll('button')].indexOf(de as HTMLButtonElement) : -1;
        l.replaceChildren(...(S.gente.size ? [...S.gente.values()].map((p) => { const e = el('div', '', el('b', '', T.nomeDe(p.id)), el('small', '', T.onde(p)), j.partida ? null : botao('Ir até', () => { T.aoMudar = null; T.vaiAte(p.id); }, 'mini')); e.style.setProperty('--cor', CORES[p.id]); return e; }) : [el('p', '', 'Só você por enquanto. Passe o código para os amigos.')])); if (i >= 0) l.querySelectorAll('button')[Math.min(i, S.gente.size - 1)]?.focus({ preventScroll: true });
      };
      const manda = el('div', 'acoes manda'), pintaManda = () => { const k = S.ehDono ? 'eu' : 'outro'; if (manda.dataset.k === k) return; manda.dataset.k = k; manda.replaceChildren(S.ehDono ? botao('Fazer uma corrida', () => this.percursos(), 'mini') : el('small', '', `${T.nomeDe(S.dono) || 'Quem criou a sala'} escolhe as corridas.`)); };
      const copia = botao('Copiar convite', () => { navigator.clipboard?.writeText(T.convite()).then(() => { copia.textContent = 'Copiado!'; }, () => { copia.textContent = T.convite(); }); }, 'liso mini');
      pg(el('h2', 'faixa', 'Sala'), el('div', 'codigo', ...[...S.cod].map((c) => el('b', '', c))), aparelho === 'tv' ? null : copia, l,
        S.gente.size ? el('div', 'acoes sinais', ...SINAIS.slice(1).map((t, i) => botao(t, () => { T.manda(i + 1); if (j.estado === 'pausa') { T.aoMudar = null; j.despausa(); } }, 'liso mini'))) : null,
        manda, el('div', 'acoes', j.estado === 'pausa' ? botao('Seguir', () => { T.aoMudar = null; j.despausa(); }) : botao('Dirigir', () => { T.aoMudar = null; j.livre(); }), botao('Sair da sala', () => { T.aoMudar = null; S.sai(); this.sala(); }, 'liso'), ...(j.estado === 'pausa' ? [] : [voltar])));
      const tudo = () => { pinta(); if (T.dentro) pintaManda(); }; tudo(); T.aoMudar = tudo; return;
    }
    // As letras do código servem ao dedo, ao controle e ao remoto; no teclado, é só digitar.
    let c = cod.replace(new RegExp(`[^${LETRAS}]`, 'g'), '').slice(0, 4), indo = false; const casas = el('div', 'codigo'), diz = el('p', 'diz', ''), entra = botao('Entrar', () => vai(c)), cria = botao('Criar sala', () => vai(''));
    const pinta = () => { casas.replaceChildren(...[0, 1, 2, 3].map((i) => el('b', c[i] ? '' : 'vaga', c[i] ?? '·'))); entra.disabled = indo || c.length < 4; cria.disabled = indo; };
    const poe = (l: string) => { if (indo || c.length > 3) return; c += l; diz.textContent = ''; pinta(); if (c.length === 4) entra.focus({ preventScroll: true }); }, tira = () => { if (indo) return; c = c.slice(0, -1); pinta(); };
    const vai = (cod: string) => { indo = true; pinta(); diz.textContent = cod ? 'Procurando a sala…' : 'Abrindo a sala…'; const p = j.p.carro, f = ficha(p); S.entra(cod, p, j.p.cores[p] ?? f.cores[0]).then(() => { if (!teclas.isConnected) return; if (!cod) { this.sala(); return; } if (j.estado === 'pausa') j.som.pausa(false); j.livre(); }, (e: Error) => { indo = false; diz.textContent = e.message; pinta(); if (noApp) void conta.vale().then((v) => { if (!v && teclas.isConnected) { j.pessoa = ''; this.entrar(cod, 'Entre de novo para jogar com os amigos.'); } }); }); };
    const teclas = el('div', 'letras', ...[...LETRAS].map((l) => botao(l, () => poe(l), 'liso mini')), botao('⌫', tira, 'liso mini')); teclas.lastElementChild!.setAttribute('aria-label', 'Apagar');
    const tecla = (e: KeyboardEvent) => { if (!teclas.isConnected) { removeEventListener('keydown', tecla, true); return; } const l = e.key.toUpperCase(); if (e.ctrlKey || e.metaKey || e.altKey) return; if (l.length === 1 && LETRAS.includes(l)) { e.preventDefault(); e.stopPropagation(); j.ent.modo = 'teclado'; poe(l); } else if (e.key === 'Backspace') { e.preventDefault(); e.stopPropagation(); tira(); } };
    addEventListener('keydown', tecla, true); pg(el('h2', 'faixa', 'Jogar com amigos'), el('p', '', 'Até 8 pessoas na mesma cidade. Crie uma sala e passe o código, ou digite o código de um amigo.'), cria, casas, teclas, diz, el('div', 'acoes', entra, voltar), j.estado === 'pausa' ? null : el('p', 'outra', 'No mesmo aparelho, um de cada vez: ', botao('Festa', () => this.festa(), 'liso mini'))); pinta();
    if (c.length === 4) vai(c);
  }

  /** Login do aplicativo, com a mesma conta do site. */
  private entrar(cod = '', aviso = '') {
    const j = this.j, campo = (t: string, tipo: string, dica: AutoFill) => { const i = el('input'); i.type = tipo; i.autocomplete = dica; i.maxLength = tipo === 'password' ? 200 : 40; i.autocapitalize = 'none'; i.spellcheck = false; i.enterKeyHint = tipo === 'password' ? 'go' : 'next'; return [el('label', '', t, i), i] as const; }, [lu, usuario] = campo('Usuário', 'text', 'username'), [ls, senha] = campo('Senha', 'password', 'current-password'), diz = el('p', 'diz', aviso);
    const vai = () => { if (!usuario.value.trim() || !senha.value) { diz.textContent = 'Preencha usuário e senha.'; return; } b.disabled = true; diz.textContent = 'Entrando…'; conta.entra(usuario.value.trim(), senha.value).then(() => { senha.value = ''; j.pessoa = conta.nome; if (f.isConnected) this.sala(cod); }, (e: Error) => { b.disabled = false; senha.value = ''; diz.textContent = e.message; if (f.isConnected) senha.focus({ preventScroll: true }); }); };
    const b = botao('Entrar', vai), f = el('form', 'login', lu, ls, diz, el('div', 'acoes', b, botao('Voltar', () => { if (j.estado === 'pausa') this.pausa(); else this.menu(); }, 'liso'))); f.onsubmit = (e) => { e.preventDefault(); vai(); };
    usuario.onkeydown = (e) => { if (e.key === 'Enter') { e.preventDefault(); if (aparelho !== 'tv') senha.focus(); } }; senha.onkeydown = (e) => { if (e.key === 'Enter') { e.preventDefault(); if (aparelho !== 'tv') vai(); } }; // na TV, OK num campo abre o teclado
    this.abre(this.cartaz('festa', el('div', 'placa-verde resultado sala', el('h2', 'faixa', 'Entrar'), el('p', '', 'Para jogar com amigos, use a mesma conta do site. O resto do jogo não precisa dela.'), f))); usuario.focus({ preventScroll: true });
  }
  /** Quem comanda a sala escolhe o percurso; todos largam juntos. */
  percursos() {
    const j = this.j, T = j.turma, cid = j.w.cid, l = el('div', 'percursos'), comp = (m: Missao) => { let c = 0, de = m.no; for (const p of m.pontos) { c += cid.rota(de, p).reduce((s, t) => s + cid.vias[t.via].len, 0); de = p; } return c; }; T.aoMudar = () => { if (!T.dentro || !T.sala.ehDono) this.sala(); };
    for (const m of PERCURSOS) { const b = el('button', 'item', el('span', '', m.nome, el('small', '', m.lugar)), el('b', '', metros(comp(m)))); b.type = 'button'; b.onclick = () => { l.querySelectorAll('button').forEach((q) => { q.disabled = true; }); T.sala.diz({ t: 'corrida', n: m.n }); }; l.append(b); }
    this.abre(this.cartaz('festa', el('div', 'placa-verde resultado sala', el('h2', 'faixa', 'Corrida da sala'), el('p', '', 'Todos largam juntos. O trânsito é diferente na tela de cada um; os carros da turma são os mesmos, e batem.'), l, el('div', 'acoes', botao('Voltar', () => this.sala(), 'liso')))));
  }
  /** Chegada da corrida da sala. Vai se completando enquanto os outros chegam. */
  placar() {
    const j = this.j, T = j.turma, l = el('div', 'gente chegada'), aviso = el('p', 'diz'), acoes = el('div', 'acoes'); let feito = '';
    const pinta = () => {
      const c = T.corr; if (!l.isConnected && feito) { T.aoMudar = null; return; } if (!c) return;
      l.replaceChildren(...T.colocados().map((q) => { const e = el('div', q.id === T.sala.eu ? 'eu' : '', el('b', 'lugar', q.estado === 'chegou' ? `${q.lugar}º` : '–'), el('b', '', q.nome), el('small', '', q.txt)); e.style.setProperty('--cor', CORES[q.id]); return e; })); aviso.textContent = c.fim ? '' : 'Esperando os outros chegarem…';
      const k = `${c.fim}${T.sala.ehDono}`; if (k === feito) return; feito = k; acoes.replaceChildren(botao('Seguir', () => j.livre(true)), ...(c.fim && T.sala.ehDono ? [botao('Outra corrida', () => this.percursos(), 'liso')] : [])); acoes.querySelector('button')?.focus({ preventScroll: true });
    };
    const nosso = T.colocados().find((q) => q.id === T.sala.eu); this.abre(el('div', 'pagina fim', el('div', 'placa-verde resultado', el('h2', '', T.corr?.nome ?? 'Corrida'), nosso ? el('div', 'num', nosso.estado === 'fora' ? 'Você não chegou' : 'Você chegou!') : null, l, aviso, acoes))); T.aoMudar = pinta; pinta();
  }

  creditos() {
    const d = el('dl'), por = (t: string, ...f: string[]) => d.append(el('dt', '', t), el('dd', '', ...f));
    por('Mapa', this.j.w.cid.mapa.credito); por('Carros e prédios', 'Modelados no Sculta.'); por('Pinturas', 'Texturas, logo e cenas feitas no Muse.'); por('Sons', 'Vozes, música e efeitos gerados no ElevenLabs.'); por('Ferramentas', 'Three.js, Rapier, Vite e a letra Barlow Condensed (Licença Aberta de Fontes). A letra dos títulos é própria.'); por('Mar', 'Espuma e vai e vem adaptados do Ultra Water, © 2026 Humpalumps (licença MIT).');
    this.abre(this.cartaz('album', el('div', 'folha creditos', el('header', '', el('h1', 'faixa', 'Créditos'), botao('Voltar', () => this.menu(), 'liso')), d)));
  }
  /** Página com uma pintura de fundo. */
  private cartaz(fundo: string, dentro: HTMLElement) { const g = el('div', 'pagina cartaz', dentro); g.style.backgroundImage = `url(${import.meta.env.BASE_URL}ui/fundo_${fundo}.webp)`; return g; }

  pausa() {
    const j = this.j, l = el('nav', 'faixas', opcao('Continuar', 'toca', () => j.despausa())); (l.firstChild as HTMLElement).dataset.volta = '';
    // O controle remoto não tem botões de sobra: o que não coube nele fica aqui.
    if (j.ent.modo === 'remoto' && !j.partida && !j.w.jogador.batido) { if (j.ultimaFita) l.append(opcao('Rever batida', 'camera', () => { j.despausa(); j.replay('ultima'); })); l.append(opcao('Show de Batidas', 'toca', () => { j.despausa(); j.ent.novas.add('show'); })); }
    if (j.partida) l.append(...(j.partida.m.turma ? [] : [opcao('Recomeçar', 'refaz', () => j.comeca(j.partida!.m, true))]), opcao('Desistir', 'sai', () => j.desiste()));
    if (j.turma.pode && !j.partida?.m.turma) l.append(opcao(j.turma.dentro ? `Sala ${j.turma.sala.cod}` : 'Jogar com amigos', 'gente', () => this.sala()));
    if (j.ent.modo === 'remoto' || j.ent.modo === 'toque') { const nome = () => `Rádio: ${j.p.opcoes.radio ? ESTACOES[j.p.opcoes.estacao].nome : 'desligada'}`, r = opcao(nome(), 'nota', () => { j.trocaRadio(); r.lastChild!.textContent = nome(); }); l.append(r); }
    l.append(opcao('Mapa', 'mapa', () => this.mapa(false))); if (!j.partida) l.append(opcao('Garagem', 'chave', () => j.garagem()));
    l.append(opcao('Opções', 'engrenagem', () => this.opcoes(() => this.pausa())), opcao('Menu', 'casa', () => j.menu()));
    this.abre(el('div', 'pagina pausa', el('div', 'miolo', el('h2', 'faixa', 'Pausa'), l), el('div', 'onde', el('small', '', j.partida ? NOME_TIPO[j.partida.m.tipo] : 'Você está em'), j.partida?.m.nome ?? j.ondeEstou())));
  }

  /** Tela antes da largada: o que fazer e por onde. O mapa desenha o caminho aos poucos. */
  abertura(m: Missao, metas: readonly number[], rota: number[][], pula: () => void) {
    const j = this.j, cv = el('canvas'), cor = COR_TIPO[m.tipo], cid = j.w.cid; cv.width = 1160; cv.height = 860;
    const tela = el('div', 'pagina abertura', el('div', 'texto', el('span', 'tipo', NOME_TIPO[m.tipo]), el('h1', '', m.nome), el('p', '', m.lugar), el('p', '', OBJETIVO[m.tipo]),
      el('div', 'metas', ...[0, 1, 2].map((i) => el('span', '', estrelas(i + 1), metaTxt(m, metas[i], metas)))), m.dica ? el('p', 'dica', m.dica) : null), cv, el('span', 'pula', ...(j.ent.modo === 'toque' ? ['Toque para pular'] : [el('kbd', '', { teclado: 'Enter', pad: 'A', remoto: 'OK' }[j.ent.modo]), 'pula'])));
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
    const j = this.j, p = j.p, cid = j.w.cid, NO = cid.nos, lic = licenca(totalEstrelas(p)), cv = el('canvas'), lista = el('div', 'lista'), barra = el('div', 'destino'), acao = el('div', 'acoes joga'), semMouse = () => j.ent.modo === 'remoto' || j.ent.modo === 'pad', v = j.w.jogador.v;
    const de = doMenu ? j.saida() : { x: v.x, y: v.y, z: v.z, rumo: v.rumo }, naMissao = !!j.partida;
    let sel = 0, alvo: Destino | null = doMenu ? null : j.guia.destino, rota = alvo && caminho(cid, de, alvo);
    cv.width = 1300; cv.height = 860; cv.setAttribute('aria-label', 'Mapa: clique numa rua para marcar o destino; a roda do mouse aproxima e arrastar move');
    // Vista: centro em metros e pontos por metro. A roda aproxima em volta do cursor; arrastar move.
    const nx = Object.values(NO).map((n) => n.x), nz = Object.values(NO).map((n) => n.z), lim = [Math.min(...nx) - 300, Math.max(...nx) + 300, Math.min(...nz) - 300, Math.max(...nz) + 300], cabe = (a: number, b: number, c: number, d: number) => ({ x: (a + b) / 2, z: (c + d) / 2, k: Math.min(cv.width / (b - a), cv.height / (d - c)) }); let tudo = cabe(lim[0], lim[1], lim[2], lim[3]);
    let vista = tudo; const mira = (v: typeof tudo) => { const k = Math.max(tudo.k, Math.min(2.4, v.k)); vista = { k, x: Math.max(lim[0], Math.min(lim[1], v.x)), z: Math.max(lim[2], Math.min(lim[3], v.z)) }; if (k === tudo.k) vista = tudo; pinta(true); clearTimeout(depois); depois = window.setTimeout(() => { if (cv.isConnected) pinta(); }, 130); };
    let depois = 0; /** `rapido`: no meio do gesto; o desenho fino vem quando o mapa para. */
    const pinta = (rapido = false) => {
      const pts = MISSOES.map((m) => ({ x: NO[m.no].x, z: NO[m.no].z, cor: m.licenca <= lic ? COR_TIPO[m.tipo] : '#6d7f86', forma: 'losango' as const, r: m.n === sel ? 14 : 9, txt: String(m.n % 100), pisca: m.n === sel }));
      const s = cid.servicos.map((q) => ({ x: q.x, z: q.z, cor: { oficina: '#2a9d8f', posto: '#e63946', pintura: '#b77bff', ferrovelho: '#c49a6c' }[q.tipo], r: 5 }));
      cv.dataset.vista = `${vista.x},${vista.z},${vista.k}`; j.mapa.desenha(cv, vista.x, vista.z, de.rumo, vista.k, false, [...s, ...pts, ...j.turma.pontos(), ...(alvo ? [{ x: alvo.x, z: alvo.z, cor: ROTA, forma: 'alfinete' as const, r: 11 }] : []), ...(doMenu && !alvo ? [] : [{ x: de.x, z: de.z, cor: '#fff', forma: 'seta' as const, r: 9 }])], rota ? [[de.x, de.z], ...rota.p.map((q) => [q[0], q[2]])] : null, 0.3, rapido ? 'rapido' : 'fino');
    };
    const diz = (aviso = '') => {
      if (naMissao) { barra.replaceChildren(el('span', '', 'Durante a missão, o caminho é o do próximo ponto.')); return; }
      if (!alvo || !rota) { barra.replaceChildren(el('span', '', aviso || (j.ent.modo === 'toque' ? 'Toque numa rua para marcar aonde quer ir.' : j.ent.modo === 'remoto' ? 'Escolha uma missão na lista para marcar o caminho.' : 'Clique em qualquer rua do mapa para marcar aonde quer ir.'))); return; }
      const d = alvo; barra.replaceChildren(el('span', '', el('b', '', d.nome), `${metros(rota.comp)} pelo caminho marcado`), el('div', 'acoes', botao('Dirigir até lá', () => { if (doMenu) { j.livre(); j.marca(d); } else j.despausa(); }, 'mini'), botao('Ir direto', () => j.salta(d), 'liso mini'), botao('Apagar', () => marca(null), 'liso mini')));
      (barra.querySelector('button') as HTMLButtonElement).focus({ preventScroll: true });
    };
    const marca = (d: Destino | null, aviso = '') => { alvo = d; rota = d && caminho(cid, de, d); if (!doMenu) j.marca(d); diz(aviso); pinta(); };
    const escolhe = (n: number) => { sel = n; const m = MISSOES.find((q) => q.n === n)!; lista.querySelectorAll('.item').forEach((e) => e.classList.toggle('on', (e as HTMLElement).dataset.n === String(n))); acao.replaceChildren(m.licenca <= lic ? botao(`Jogar “${m.nome}”`, () => j.comeca(m)) : el('b', '', `Pede licença ${LICENCAS[m.licenca].nome}`), naMissao ? '' : botao('Marcar caminho', () => marca(destinoNo(cid, m.no)), 'liso')); if (semMouse()) acao.querySelector('button')?.focus(); pinta(); };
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
    const aproxima = (q: number, em?: number[]) => { const k = Math.max(tudo.k, Math.min(2.4, vista.k * q)), [x, y] = em ?? [vista.x, vista.z], f = vista.k / k; mira({ k, x: x + (vista.x - x) * f, z: y + (vista.z - y) * f }); };
    cv.onwheel = (e) => { e.preventDefault(); aproxima(Math.exp(-e.deltaY * 0.0016), ponto(e)); };
    const perto = (a: number, b: number, c: number, d: number) => () => mira(cabe(a, b, c, d));
    const vistas = el('div', 'vistas', botao('+', () => aproxima(1.6), 'liso mini'), botao('−', () => aproxima(1 / 1.6), 'liso mini'), botao('Rio', perto(lim[0], -5200, 0, 3700), 'liso mini'), botao('Zona Sul', perto(-8900, -4000, 3400, lim[3]), 'liso mini'), botao('Niterói', perto(-2600, lim[1], -1500, lim[3]), 'liso mini'), botao('Centro e Ingá', perto(-2250, 60, -420, 2500), 'liso mini'), botao('Icaraí', perto(-330, 2250, 1480, 3080), 'liso mini'), botao('São Francisco e Charitas', perto(700, 3250, 3050, 5900), 'liso mini'), botao('Piratininga', perto(1560, 4700, 6700, 8260), 'liso mini'), botao('Tudo', () => mira(tudo), 'liso mini'), doMenu ? null : botao('Meu carro', () => mira({ x: de.x, z: de.z, k: 0.5 }), 'liso mini'));
    cv.onclick = (e) => {
      if (moveu) return;
      const [x, y] = ponto(e); let m: Missao | null = null, d = 14 / vista.k; for (const q of MISSOES) { const n = NO[q.no], l = Math.hypot(n.x - x, n.z - y); if (l < d) { d = l; m = q; } }
      if (m) escolhe(m.n); if (naMissao) return;
      if (m) marca(destinoNo(cid, m.no)); else marca(destinoClicado(cid, de, x, y, Math.max(120, 32 / vista.k)), 'Não há rua por perto. Clique mais perto de uma rua.');
    };
    this.abre(el('div', 'pagina escura mapao', el('div', 'quadro', cv, vistas, barra), lista));
    // O desenho toma a proporção do quadro na tela, sem sobras em cima e embaixo.
    if (cv.clientWidth > 50) { cv.height = Math.round((cv.width * cv.clientHeight) / cv.clientWidth); vista = tudo = cabe(lim[0], lim[1], lim[2], lim[3]); }
    diz(); pinta(); if (semMouse()) lista.querySelector<HTMLElement>('.item')?.focus();
  }

  garagem(sai: () => void) {
    const j = this.j, p = j.p, todos = [...CARROS, ...EXTRAS.filter((e) => p.carros.includes(e.id))], pg = el('div', 'pagina garagem');
    let i = Math.max(0, todos.findIndex((c) => c.id === p.carro));
    const pinta = () => {
      const f = todos[i], tem = p.carros.includes(f.id), n = (t: string, v: number) => { const b = el('i'); b.style.width = `${Math.round(Math.min(1, Math.max(0.08, v)) * 100)}%`; return el('div', 'nota', t, el('div', '', b)); }, ca = CACADAS.find((c) => c.carro === f.id);
      j.mostraCarro(f.id, p.cores[f.id] ?? f.cores[0], tem);
      const como = tem ? f.frase : ca ? `Derrube ${ca.nome} ${ca.vidas} vezes pela cidade (licença ${LICENCAS[ca.licenca].nome}).` : f.como === 'rua' || f.como === 'pista' || f.como === 'elite' ? `Chega com a licença ${{ rua: 'Rua', pista: 'Pista', elite: 'Elite' }[f.como]}.` : f.frase;
      const cores = el('div', 'cores', ...f.cores.map((c) => { const b = botao('', () => { p.cores[f.id] = c; j.salva(); pinta(); }, (p.cores[f.id] ?? f.cores[0]) === c ? 'on' : ''); b.style.setProperty('--c', `#${c.toString(16).padStart(6, '0')}`); b.setAttribute('aria-label', 'Cor'); return b; }));
      const de = document.activeElement, dentro = pg.contains(de), qual = dentro && de?.parentElement?.className === 'cores' ? [...de.parentElement.children].indexOf(de) : -1, nome = dentro ? de!.textContent : '▶';
      pg.replaceChildren(el('div', 'nome', el('h1', 'faixa', f.nome), el('small', '', `Classe ${{ velocidade: 'velocidade', agressao: 'agressão', manobra: 'manobra' }[f.classe]} · ${i + 1} de ${todos.length}${tem ? '' : ' · trancado'}`)), el('div', 'ficha placa-verde', el('p', '', como), n('Velocidade', (f.vturbo - 70) / 32), n('Arrancada', (f.acel - 14) / 16), n('Curva', (f.curva - 0.8) / 0.55), n('Pancada', (f.forca - 0.3) / 1.7), tem ? cores : null),
        el('div', 'acoes', botao('◀', () => { i = (i + todos.length - 1) % todos.length; pinta(); }, 'liso'), botao('▶', () => { i = (i + 1) % todos.length; pinta(); }, 'liso'), tem ? botao(p.carro === f.id ? 'Pronto' : 'Usar este', () => { p.carro = f.id; j.salva(); sai(); }) : null, botao('Voltar', sai, 'liso')));
      // A página foi refeita: a escolha continua no mesmo botão.
      ((qual >= 0 ? cores.children[qual] : [...pg.querySelectorAll('button')].find((b) => b.textContent === nome)) as HTMLElement | undefined)?.focus();
    };
    this.abre(pg); pinta();
  }

  async album() {
    const j = this.j, l = el('div', 'fitas'), f = el('div', 'folha', el('header', '', el('h1', 'faixa', 'Álbum de batidas'), botao('Voltar', () => this.menu(), 'liso')), el('p', '', 'As 10 últimas ficam guardadas sozinhas. Favorite para não perder. Limpar os dados do ' + (noApp ? 'aplicativo' : 'site') + ' apaga o álbum.'), l);
    this.abre(this.cartaz('album', f));
    let fitas: Fita[] = []; try { fitas = (await album.lista()).filter((t) => t.info.mapa === j.w.cid.mapa.nome); } catch { /* sem banco no modo privado */ }
    if (!fitas.length) { l.append(el('p', 'vazio-album', 'Nenhuma batida ainda. Vá para a rua e capriche.')); return; }
    for (const t of fitas) { const c = el('div', 'fita', el('div', 'valor', reais(t.info.prejuizo)), `${t.info.lugar} · ${ficha([...CARROS, ...EXTRAS][0].id) && t.info.titulo}`, el('br'), `${t.info.atingidos} carros, ${t.info.pecas} peças, ${new Date(t.info.quando).toLocaleDateString('pt-BR')}`, el('div', 'acoes', botao('Assistir', () => j.assiste(t), 'mini'), botao(t.favorita ? '★' : '☆', () => { t.favorita = !t.favorita; void album.muda(t).then(() => this.album()); }, 'mini liso'), botao('Apagar', () => { void album.tira(t.chave!).then(() => this.album()); }, 'mini liso'))); l.append(c); }
  }

  /** Duas abas, para caber na tela sem rolar: o jogo e os comandos. */
  opcoes(volta: () => void, aba: 'jogo' | 'teclas' = 'jogo') {
    const j = this.j, o = j.p.opcoes, aplica = () => { j.aplica(); j.salva(); }, faixa = (t: string, v: number, f: (n: number) => void) => { const i = el('input'); i.type = 'range'; i.min = '0'; i.max = '1'; i.step = '0.05'; i.value = String(v); i.style.setProperty('--v', String(v)); i.oninput = () => { i.style.setProperty('--v', i.value); f(Number(i.value)); aplica(); }; return el('label', '', t, i); };
    const marca = (t: string, v: boolean, f: (b: boolean) => void) => { const i = el('input'); i.type = 'checkbox'; i.checked = v; i.style.justifySelf = 'start'; i.onchange = () => { f(i.checked); aplica(); }; return el('label', '', t, i); };
    const est = el('select'); for (const [v, t] of [...Object.entries(ESTACOES).map(([k, r]) => [k, `${r.nome} (${r.toca})`]), ['', 'Desligada']]) { const x = el('option', '', t); x.value = v; est.append(x); } est.value = o.radio ? o.estacao : ''; est.onchange = () => { o.radio = !!est.value; if (o.radio) o.estacao = est.value as Estacao; aplica(); };
    const q = el('select'); for (const [v, t] of [['auto', 'Automática'], ['alta', 'Alta'], ['baixa', 'Baixa']]) { const x = el('option', '', t); x.value = v; q.append(x); } q.value = o.qualidade; q.onchange = () => { o.qualidade = q.value as typeof o.qualidade; aplica(); };
    const teclas = (Object.keys(PADRAO) as Acao[]).map((a) => { const b = botao(nomeTecla(o.teclas[a] ?? PADRAO[a]), () => { b.textContent = 'Aperte uma tecla…'; j.ent.captura = (c) => { if (c === 'Escape' && a !== 'pausa') { this.opcoes(volta, aba); return; } for (const k of Object.keys(PADRAO) as Acao[]) if ((o.teclas[k] ?? PADRAO[k]) === c && k !== a) o.teclas[k] = o.teclas[a] ?? PADRAO[a]; o.teclas[a] = c; aplica(); this.opcoes(volta, aba); }; }, 'mini liso'); b.style.justifySelf = 'start'; return el('label', '', NOME_ACAO[a], b); });
    const sens = faixa('Sensibilidade ao inclinar', o.sensivel, (n) => { o.sensivel = n; }); sens.classList.toggle('some', !o.inclina);
    const pc = aparelho === 'pc', abas = el('div', 'abas', ...([['jogo', 'Jogo'], ['teclas', pc ? 'Teclas' : 'Comandos']] as const).map(([k, t]) => { const b = botao(t, () => { if (k !== aba) this.opcoes(volta, k); }, k === aba ? 'on' : 'liso'); b.setAttribute('aria-pressed', String(k === aba)); return b; }));
    const jogo = () => [el('div', 'opcoes', faixa('Volume geral', o.som.geral, (n) => { o.som.geral = n; }), faixa('Motor', o.som.motor, (n) => { o.som.motor = n; }), faixa('Batidas e pista', o.som.efeitos, (n) => { o.som.efeitos = n; }), faixa('Narrador e rádio', o.som.voz, (n) => { o.som.voz = n; }), faixa('Música', o.som.musica, (n) => { o.som.musica = n; }), faixa('Tremor da câmera', o.tremor, (n) => { o.tremor = n; }), marca('Clarões na tela', o.clarao, (b) => { o.clarao = b; }), marca('Câmera das derrubadas', o.cortes, (b) => { o.cortes = b; }), el('label', '', 'Rádio do carro', est), ...(aparelho === 'celular' ? [marca('Acelerar sozinho', o.sozinho, (b) => { o.sozinho = b; }), marca('Virar inclinando', o.inclina, (b) => { o.inclina = b; sens.classList.toggle('some', !b); }), sens] : []), el('label', '', 'Qualidade', q))];
    const comandos = () => [
      pc ? el('div', 'opcoes teclas', ...teclas) : null, pc ? el('div', 'acoes', botao('Teclas de fábrica', () => { o.teclas = {}; aplica(); this.opcoes(volta, aba); }, 'mini liso')) : null,
      aparelho === 'celular' ? el('p', '', 'Na tela: arraste o dedo do lado esquerdo para virar; os pedais ficam do lado direito. Com “Virar inclinando”, gire o celular como um volante.') : aparelho === 'tv' ? el('p', '', 'No controle remoto, o carro acelera sozinho: ◀ ▶ viram, ▲ liga o turbo, ▼ freia e dá ré, OK puxa o freio de mão e Voltar abre a pausa.') : null,
      el('p', '', 'No controle: RT acelera, LT freia, A turbo, X freio de mão, B explosão, LB + RB Show de Batidas, direcional para cima revê a batida.')];
    this.j.ent.captura = null; this.abre(this.cartaz('opcoes', el('div', 'folha ajustes', el('header', '', el('h1', 'faixa', 'Opções'), botao('Voltar', volta, 'liso')), abas, ...(aba === 'jogo' ? jogo() : comandos()))));
    (abas.children[aba === 'jogo' ? 0 : 1] as HTMLElement).focus({ preventScroll: true });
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
