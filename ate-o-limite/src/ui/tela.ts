import { perfil } from '../core/aparelho.ts';
import type { Cidade } from '../city/cidade.ts';
import { Atlas } from './atlas.ts';
import type { TipoMissao } from '../missions/dados.ts';

type Filho = Node | string | null | false | undefined;
export function el<K extends keyof HTMLElementTagNameMap>(t: K, c = '', ...f: Filho[]): HTMLElementTagNameMap[K] {
  const e = document.createElement(t);
  if (c) e.className = c;
  for (const q of f) if (q) e.append(q);
  return e;
}
export const botao = (txt: string, f: () => void, c = '') => { const b = el('button', c, txt); b.type = 'button'; b.onclick = f; return b; };
/** Ícones das opções, em linha grossa. */
const ICONES = {
  nota: '<path d="M9 18V5l11-2v13"/><circle cx="6.2" cy="18" r="2.8"/><circle cx="17.2" cy="16" r="2.8"/>',
  volante: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="2.4"/><path d="M3.4 10.5h6.3M14.3 10.5h6.3M12 14.4V21"/>',
  mapa: '<path d="M3 6l6-2.5L15 6l6-2.5V18l-6 2.5L9 18l-6 2.5zM9 3.5V18M15 6v14.5"/>',
  chave: '<path d="M20.4 6.6a5 5 0 0 1-6.7 6L6 20.4a2 2 0 0 1-2.8-2.8l7.8-7.8a5 5 0 0 1 6-6.6L14 6.1l.6 3 3 .6z"/>',
  camera: '<path d="M3 7.5h4.3L9 5h6l1.700 2.5H21V19H3z"/><circle cx="12" cy="13" r="3.6"/>',
  gente: '<circle cx="8.500" cy="8" r="3.300"/><path d="M2.500 19.500q0-6 6-6t6 6z"/><circle cx="16.800" cy="9" r="2.600"/><path d="M16 13.600q5.500-.6 5.500 5.400h-4"/>',
  bandeira: '<path d="M5 21V4h15v10H5"/><path d="M5 4h5v5H5zM10 9h5v5h-5zM15 4h5v5h-5z" fill="currentColor" stroke="none"/>',
  engrenagem: '<path d="M12 2.8l1.500 2.900 3.200-.9.9 3.200 2.900 1.500-1.600 2.900 1.600 2.900-2.900 1.500-.9 3.200-3.200-.9L12 21.800l-1.500-2.700-3.200.9-.9-3.200-2.900-1.500 1.600-2.900-1.600-2.900 2.900-1.500.9-3.200 3.200.9z"/><circle cx="12" cy="12.300" r="3"/>',
  toca: '<path d="M7 4l12 8-12 8z" fill="currentColor"/>', refaz: '<path d="M19.500 12a7.500 7.500 0 1 1-2.400-5.500M19.800 3v4.500h-4.500"/>', sai: '<path d="M6 6l12 12M18 6L6 18" stroke-width="3.200"/>', casa: '<path d="M3.500 11.500L12 4l8.500 7.500M6 10v10h12V10M10 20v-5.500h4V20"/>',
};
/** Opção de menu em faixa: ícone no bloco preto e o nome ao lado. */
export const opcao = (txt: string, ic: keyof typeof ICONES, f: () => void) => { const b = botao(txt, f, 'opcao'), i = el('span', 'ic'); i.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true">${ICONES[ic]}</svg>`; b.prepend(i); b.onpointerenter = () => b.focus({ preventScroll: true }); return b; };
/** A logo, com o nome para quem não vê a imagem. */
export const logo = () => { const i = el('img'); i.src = `${import.meta.env.BASE_URL}ui/logo.webp`; i.alt = 'Até o Limite'; i.draggable = false; return el('h1', 'logo', i); };
export const estrelas = (n: number, de = 3) => { const s = el('span', 'estrelas'); s.setAttribute('aria-label', `${n} de ${de} estrelas`); for (let i = 0; i < de; i++) s.append(el('i', i < n ? 'cheia' : '', '★')); return s; };
export const COR_TIPO: Record<TipoMissao, string> = { corrida: '#ffc400', furia: '#ff4d3d', alvo: '#b14aed', manobras: '#12c2a9', chamas: '#ff8a1f', cruzamento: '#ff5fa2', eliminacao: '#4aa3ff', ataque: '#9be564', volta: '#f5f5f0' };

/** Cor do caminho marcado, no mapa e na pista. */
export const ROTA = '#ff5fa2';
export const metros = (m: number) => (m > 950 ? `${(m / 1000).toFixed(1).replace('.', ',')} km` : `${Math.round(m / 10) * 10} m`);
type Ponto = { x: number; z: number; cor: string; r?: number; forma?: 'seta' | 'losango' | 'bola' | 'alfinete'; pisca?: boolean; txt?: string; /** Fora do mapinha, fica na beirada. */ beira?: boolean; /** Escrito embaixo, no mapa grande. */ nome?: string };

/** Mapa pequeno e grande, desenhado a partir das mesmas ruas da corrida. */
export class Mapa {
  private cid: Cidade; private atlas: Atlas | null = null;
  private base = document.createElement('canvas');
  readonly esc: number; private ox: number; private oz: number;
  constructor(cid: Cidade) {
    this.cid = cid;
    const L = cid.tnx * 12, A = cid.tnz * 12, e = (this.esc = Math.min(0.34, perfil.mapa / Math.max(L, A))), b = this.base; this.ox = 16 - cid.tx0; this.oz = 26 - cid.tz0; b.width = (L + 52) * e; b.height = (A + 20) * e;
    const g = b.getContext('2d')!;
    g.fillStyle = '#1d6f86'; g.fillRect(0, 0, b.width, b.height);
    // Um ponto por quadrado do terreno, ampliado de uma vez.
    const q = document.createElement('canvas'); q.width = cid.tnx; q.height = cid.tnz; const gq = q.getContext('2d')!, im = gq.createImageData(cid.tnx, cid.tnz), cor = (h: number) => (h < 2.9 ? [228, 211, 162] : h < 9 ? [61, 107, 87] : h < 40 ? [75, 127, 92] : [93, 148, 104]);
    for (let z = 0; z < cid.tnz; z++) for (let x = 0; x < cid.tnx; x++) { const h = cid.terreno(cid.tx0 + x * 12 + 6, cid.tz0 + z * 12 + 6); if (h < 0.3) continue; const [r, v, a] = cor(h), k = (z * cid.tnx + x) * 4; im.data[k] = r; im.data[k + 1] = v; im.data[k + 2] = a; im.data[k + 3] = 255; }
    gq.putImageData(im, 0, 0); g.drawImage(q, (cid.tx0 + this.ox) * e, (cid.tz0 + this.oz) * e, L * e, cid.tnz * 12 * e);
    g.lineCap = g.lineJoin = 'round';
    for (const p of [0, 1]) for (const v of [...cid.vias].sort((a, c) => Number(!!a.alto) - Number(!!c.alto))) {
      const m = v.meia, viela = v.tipo === 'local';
      g.strokeStyle = p ? (v.tipo === 'tunel' ? '#8fa3b5' : v.tipo === 'ponte' ? '#ffe08a' : v.tipo === 'expressa' || v.tipo === 'rodovia' ? '#fff3d0' : '#eef2ee') : '#16323c';
      g.lineWidth = (m * (viela ? 1.2 : 1.5) + (p ? 0 : viela ? 5 : 9)) * e; if (v.tipo === 'tunel') g.setLineDash(p ? [5, 5] : []); else g.setLineDash([]);
      g.beginPath(); v.px.forEach((x, i) => (i ? g.lineTo((x + this.ox) * e, (v.pz[i] + this.oz) * e) : g.moveTo((x + this.ox) * e, (v.pz[i] + this.oz) * e))); g.stroke();
    }
    // Atalhos em amarelo tracejado e rampas em azul.
    g.setLineDash([9 * e * 2, 7 * e * 2]); g.strokeStyle = '#ffc400'; g.lineWidth = 11 * e; for (const [ax, az, bx, bz] of cid.mapa.atalhos ?? []) { g.beginPath(); g.moveTo((ax + this.ox) * e, (az + this.oz) * e); g.lineTo((bx + this.ox) * e, (bz + this.oz) * e); g.stroke(); }
    g.setLineDash([]); g.fillStyle = '#1668ff'; g.strokeStyle = '#fff'; g.lineWidth = 3 * e; for (const r of cid.rampas) { g.save(); g.translate((r.x + this.ox) * e, (r.z + this.oz) * e); g.rotate(-r.yaw + Math.PI); g.scale(e, e); g.lineWidth = 3; g.beginPath(); g.moveTo(0, -20); g.lineTo(14, 8); g.lineTo(-14, 8); g.closePath(); g.fill(); g.stroke(); g.restore(); }
  }
  desenha(c: HTMLCanvasElement, x: number, z: number, yaw: number, zoom: number, gira: boolean, pontos: Ponto[], rota: number[][] | null, t: number, perto: 'nao' | 'rapido' | 'fino' = 'nao') {
    const g = c.getContext('2d')!, w = c.width, h = c.height, k = zoom;
    if (perto !== 'nao') (this.atlas ??= new Atlas(this.cid)).pinta(g, x, z, k, perto === 'rapido');
    g.save(); if (perto === 'nao') { g.fillStyle = '#1d6f86'; g.fillRect(0, 0, w, h); } g.translate(w / 2, h * (gira ? 0.66 : 0.5)); if (gira) g.rotate(yaw + Math.PI); g.scale(k, k);
    if (perto === 'nao') g.drawImage(this.base, (-this.ox - x), (-this.oz - z), this.base.width / this.esc, this.base.height / this.esc);
    if (rota && rota.length > 1) { g.lineJoin = g.lineCap = 'round'; g.beginPath(); rota.forEach((p, i) => (i ? g.lineTo(p[0] - x, p[1] - z) : g.moveTo(p[0] - x, p[1] - z))); g.strokeStyle = '#10232b'; g.lineWidth = 11 / k; g.stroke(); g.strokeStyle = ROTA; g.lineWidth = 7 / k; g.stroke(); }
    for (const p of pontos) {
      let px = p.x - x, pz = p.z - z;
      const r = (p.r ?? 6) / k;
      if (gira && p.forma !== 'seta') { const lim = (w * 0.44) / k, d = Math.hypot(px, pz); if (d > lim) { if (!p.pisca && !p.beira && p.forma !== 'losango') continue; px *= lim / d; pz *= lim / d; } }
      g.save(); g.translate(px, pz); g.fillStyle = p.cor; g.strokeStyle = '#10232b'; g.lineWidth = 2 / k;
      if (p.pisca) { const q = (t * 1.6) % 1; g.globalAlpha = 1 - q; g.beginPath(); g.arc(0, 0, r * (1 + q * 3), 0, 7); g.fill(); g.globalAlpha = 1; }
      if (p.forma === 'seta') { g.rotate(-yaw + Math.PI); g.scale(1, -1); g.beginPath(); g.moveTo(0, r * 1.7); g.lineTo(r * 1.1, -r); g.lineTo(0, -r * 0.4); g.lineTo(-r * 1.1, -r); g.closePath(); g.rotate(Math.PI); g.fill(); g.stroke(); }
      else if (p.forma === 'losango') { if (gira) g.rotate(-yaw - Math.PI); g.rotate(Math.PI / 4); g.beginPath(); g.rect(-r, -r, r * 2, r * 2); g.fill(); g.stroke(); if (p.txt) { g.rotate(-Math.PI / 4); g.fillStyle = '#10232b'; g.font = `400 ${r * 1.5}px Limite`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText(p.txt, 0, r * 0.1); } }
      else if (p.forma === 'alfinete') { if (gira) g.rotate(-yaw - Math.PI); g.beginPath(); g.moveTo(0, 0); g.lineTo(-r * 0.86, -r * 1.7); g.arc(0, -r * 2.2, r, Math.PI * 0.83, Math.PI * 0.17); g.closePath(); g.fill(); g.stroke(); g.fillStyle = '#fff'; g.beginPath(); g.arc(0, -r * 2.2, r * 0.42, 0, 7); g.fill(); }
      else { g.beginPath(); g.arc(0, 0, r, 0, 7); g.fill(); g.stroke(); if (p.nome && !gira) { g.font = `700 ${17 / k}px "Barlow Condensed"`; g.textAlign = 'center'; g.lineWidth = 4 / k; g.strokeText(p.nome, 0, r + 17 / k); g.fillText(p.nome, 0, r + 17 / k); } }
      g.restore();
    }
    g.restore();
  }
}

/** Desenho de cada virada, em linha grossa. */
const SETAS = {
  reto: 'M12 21V4M5 11l7-7 7 7', direita: 'M6 21v-8q0-4 4-4h10M14 3l6 6-6 6', esquerda: 'M18 21v-8q0-4-4-4H4M10 3L4 9l6 6',
  manterD: 'M8 21v-6L18 5M10 5h8v8', manterE: 'M16 21v-6L6 5M14 5H6v8', retorno: 'M18 21V10q0-6-6-6t-6 6v8M1 13l5 5 5-5',
};

/** Tudo que aparece por cima do jogo enquanto se dirige. */
export class Hud {
  raiz = el('div', 'hud');
  private vel = el('b', '', '0'); private barra = el('div', 'barra'); private cheio = el('i'); private risco = el('span', 'risco'); private riscosEl = el('div', 'riscos'); private marcas = el('div', 'marcas');
  private obj = el('div', 'objetivo'); private tipo = el('span', 'tipo'); private linha = el('div', 'linha'); private tempo = el('div', 'tempo'); private sub = el('div', 'sub');
  mini = el('canvas', 'minimapa'); private avisos = el('div', 'avisos'); private grande = el('div', 'grande'); private legenda = el('div', 'legenda'); private cartao = el('div', 'cartao');
  private estrago = el('div', 'estrago'); private valor = el('b'); private dica = el('span'); private carga = el('i'); private rival = el('div', 'rivalvida'); private dedos = el('div', 'dedos');
  private ruasEl = el('div', 'ruas some'); private rEsq = el('span', 'lado esq'); private rMeio = el('b'); private rDir = el('span', 'lado dir');
  private placa = el('div', 'guia some'); private seta = el('span', 'seta'); private vira = el('b'); private nomeRua = el('span', 'nome'); private resto = el('small');
  private flash = el('div', 'flash'); private borda = el('div', 'borda');
  private ultimo: Record<string, string> = {};

  constructor(pai: HTMLElement) {
    this.mini.width = this.mini.height = 260;
    this.barra.append(this.cheio, this.marcas);
    this.obj.append(this.tipo, this.linha, this.sub);
    this.estrago.append(el('small', '', 'Prejuízo'), this.valor, el('div', 'carga', this.carga), this.dica);
    this.placa.append(this.seta, el('div', '', this.vira, this.nomeRua, this.resto));
    this.ruasEl.append(this.rEsq, this.rMeio, this.rDir);
    this.raiz.append(this.borda, this.flash, this.obj, el('div', 'topo', this.ruasEl, this.placa, this.tempo, this.avisos), el('div', 'painel', el('div', 'conta-giros', this.riscosEl, el('div', 'kmh', this.vel, el('small', '', 'km/h'))), this.risco, this.barra), el('div', 'canto', this.mini), this.grande, this.legenda, this.cartao, this.estrago, this.rival, this.dedos);
    pai.append(this.raiz);
  }
  private txt(k: string, e: HTMLElement, v: string) { if (this.ultimo[k] !== v) { this.ultimo[k] = v; e.textContent = v; } }
  mostra(sim: boolean) { this.raiz.classList.toggle('some', !sim); }
  velocimetro(kmh: number, barra: number, tam: number, ligado: boolean, pronto: boolean, comb: number) {
    this.txt('vel', this.vel, String(Math.round(kmh)));
    this.cheio.style.transform = `scaleX(${barra / (tam * 100)})`;
    if (this.ultimo.tam !== String(tam)) { this.ultimo.tam = String(tam); this.marcas.replaceChildren(...Array.from({ length: tam }, () => el('i'))); this.barra.style.width = `${9.5 + tam * 1.62}em`; }
    this.barra.classList.toggle('ligado', ligado); this.barra.classList.toggle('pronto', pronto);
    this.txt('risco', this.risco, comb > 0 ? `Combustão x${comb}` : '');
    this.borda.style.opacity = ligado ? '1' : '0';
  }
  objetivo(tipo: string, cor: string, linha: string, sub: string) { this.obj.classList.toggle('some', !tipo); this.txt('tipo', this.tipo, tipo); this.obj.style.setProperty('--cor', cor); this.txt('linha', this.linha, linha); this.txt('sub', this.sub, sub); }
  relogio(t: number | null, alerta: boolean) { this.tempo.classList.toggle('some', t === null); if (t !== null) { const s = Math.max(0, t); this.txt('tempo', this.tempo, `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}${s < 10 ? ',' + Math.floor((s * 10) % 10) : ''}`); this.tempo.classList.toggle('alerta', alerta); } }
  /** Placa do caminho marcado: próxima virada, rua e quanto falta. */
  guia(tipo: keyof typeof SETAS | null, vira = '', rua = '', resto = '', perto = false) {
    this.placa.classList.toggle('some', !tipo); this.placa.classList.toggle('perto', perto); if (!tipo) return;
    if (this.ultimo.seta !== tipo) { this.ultimo.seta = tipo; this.seta.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${SETAS[tipo]}"/></svg>`; }
    this.txt('vira', this.vira, vira); this.txt('nomeRua', this.nomeRua, rua); this.txt('resto', this.resto, resto);
  }
  /** Placas do alto: a rua em que se está e as transversais que vêm. `siga`: o lado para onde vai o caminho. */
  ruas(p: { rua: string; esq: string; dir: string; perto: boolean } | null, siga: '' | 'esq' | 'dir' = '') {
    this.ruasEl.classList.toggle('some', !p); if (!p) return;
    this.txt('rMeio', this.rMeio, p.rua); this.txt('rEsq', this.rEsq, p.esq); this.txt('rDir', this.rDir, p.dir);
    for (const [e, l] of [[this.rEsq, 'esq'], [this.rDir, 'dir']] as const) { e.classList.toggle('vazio', !p[l]); e.classList.toggle('siga', siga === l); }
    this.ruasEl.classList.toggle('perto', p.perto);
  }
  /** O que está rendendo turbo agora, com quanto já rendeu. */
  riscos(l: { nome: string; valor: string; vivo: boolean }[]) {
    const k = l.map((q) => q.nome).join(); if (this.ultimo.riscos !== k) { this.ultimo.riscos = k; this.riscosEl.replaceChildren(...l.map((q) => el('div', '', `${q.nome} `, el('b')))); }
    l.forEach((q, i) => { const e = this.riscosEl.children[i]; e.classList.toggle('vivo', q.vivo); const b = e.lastElementChild!; if (b.textContent !== q.valor) b.textContent = q.valor; });
  }
  /** Modo cinema: some tudo que não é a cena, e os letreiros vão para o canto. */
  cinema(sim: boolean) { this.raiz.classList.toggle('cena', sim); }
  aviso(txt: string, c = '') { const a = el('div', `aviso ${c}`, txt); this.avisos.prepend(a); while (this.avisos.childElementCount > 4) this.avisos.lastElementChild!.remove(); setTimeout(() => a.remove(), c === 'musica' ? 4500 : 1900); }
  destaque(txt: string, sub = '', c = '') { const a = el('div', `destaque ${c}`, el('b', '', txt), sub ? el('span', '', sub) : null); this.grande.replaceChildren(a); setTimeout(() => a.remove(), 1700); }
  fala(txt: string, seg: number, quem: string) { this.legenda.replaceChildren(el('span', 'quem', quem), txt); this.legenda.classList.add('on'); clearTimeout(this.tl); this.tl = window.setTimeout(() => this.legenda.classList.remove('on'), seg * 1000 + 600); }
  private tl = 0;
  semFala() { this.legenda.classList.remove('on'); }
  /** Na tela de toque, o cartão começa a missão e a fala da rádio marca o caminho. */
  aoTocar(cartao: () => void, fala: () => void) { this.cartao.onclick = cartao; this.legenda.onclick = fala; }
  cartaoMissao(c: HTMLElement | null) { if (c) this.cartao.replaceChildren(c); this.cartao.classList.toggle('on', !!c); this.raiz.classList.toggle('comcartao', !!c); }
  batida(v: string | null, carga: number, dica: string) { this.estrago.classList.toggle('on', v !== null); if (v !== null) { this.txt('valor', this.valor, v); this.carga.style.transform = `scaleX(${carga / 100})`; this.txt('dica', this.dica, dica); this.estrago.classList.toggle('cheia', carga >= 100); } }
  vidaRival(nome: string | null, vida = 0, max = 1) { this.rival.classList.toggle('on', !!nome); const k = `${nome}${vida}/${max}`; if (nome && this.ultimo.rv !== k) { this.ultimo.rv = k; this.rival.replaceChildren(el('small', '', 'Rival solto'), el('b', '', nome), el('div', 'vidas', ...Array.from({ length: max }, (_, i) => el('i', i < vida ? 'on' : '')))); } }
  clarao(forca: number) { this.flash.style.transition = 'none'; this.flash.style.opacity = String(forca); void this.flash.offsetWidth; this.flash.style.transition = 'opacity .35s'; this.flash.style.opacity = '0'; }
  ajuda(l: [string, string][]) { const k = l.join(); if (this.ultimo.aj === k) return; this.ultimo.aj = k; this.dedos.replaceChildren(...l.map(([t, d]) => el('span', '', el('kbd', '', t), d))); }
}
