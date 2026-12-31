// Interface do mundo aberto. Um HTML por região da tela, refeito só quando o texto muda;
// todo botão tem data-act e cai no mesmo tratador.

import * as THREE from 'three';
import { icon } from '../../ui/icons';
import { DAY, STATION_SIZES, TRAINS, TRAIN_BY_ID, money, moneyShort, trainPrice, trainSeats } from '../catalogo';
import { deDedo, estaCheia, onde, pc, telaCheia, temTelaCheia } from '../aparelho';
import type { Panel, Tool, WorldGame } from '../jogo';
import { MISSIONS, MissionDef, NEWS, SPEAKERS } from '../missoes';
import { LAND, LEVELS, WORKS, WORK_BY_ID, WorkKind, levelOf, nextLevel } from '../urbano';
import type { SaveCard } from '../salvos';
import type { DayReport, Sim, TrainUnit } from '../sim';
import { RegionMap } from './mapa';

const esc = (s: string): string => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const int = (v: number): string => Math.round(v).toLocaleString('pt-BR');
const km = (m: number): string => (m >= 1000 ? `${(m / 1000).toLocaleString('pt-BR', { minimumFractionDigits: 1, maximumFractionDigits: 1 })} km` : `${Math.round(m)} m`);
const btn = (act: string, label: string, cls = '', data = ''): string => `<button class="btn ${cls}" data-act="${act}" ${data}>${label}</button>`;
const med = (act: string, img: string, label: string, cls = '', data = '', extra = ''): string => `<button class="med ${cls}" data-act="${act}" ${data}><img src="./arte/ui/med_${img}.webp" alt="" draggable="false" /><span>${label}</span>${extra}</button>`;

const TABS: { id: NonNullable<Panel>; name: string; key: string; icon: string }[] = [
  { id: 'construir', name: 'Construir', key: 'B', icon: 'build' },
  { id: 'linhas', name: 'Linhas', key: 'L', icon: 'linha' },
  { id: 'trens', name: 'Trens', key: 'T', icon: 'train' },
  { id: 'cidades', name: 'Cidades', key: 'I', icon: 'cidade' },
  { id: 'financas', name: 'Finanças', key: 'F', icon: 'moeda' },
  { id: 'missoes', name: 'Missões', key: 'J', icon: 'bandeira' },
];
const EXTRA: Record<string, string> = {
  linha: '<circle cx="5" cy="18" r="2.4"/><circle cx="19" cy="6" r="2.4"/><path d="M7 17c6-1 4-9 10-10.500"/>',
  cidade: '<path d="M3 21V10l5-3v14M8 21V4l7-1v18M15 21V9l6 2v10M2 21h20M11 8h1M11 12h1M11 16h1M18 14h.500M18 17h.500"/>',
  moeda: '<circle cx="12" cy="12" r="8.500"/><path d="M14.800 9.200c-.600-1-1.600-1.400-2.800-1.400-1.500 0-2.700.700-2.700 2s1.200 1.800 2.700 2.100c1.500.300 2.800.800 2.800 2.200s-1.300 2.200-2.800 2.200c-1.300 0-2.500-.500-3-1.600M12 6v12"/>',
  bandeira: '<path d="M6 21V4M6 4h11l-2.500 4L17 12H6"/>',
  menu: '<path d="M4 7h16M4 12h16M4 17h16"/>',
  fechar: '<path d="M6 6l12 12M18 6L6 18"/>',
  mira: '<circle cx="12" cy="12" r="6"/><path d="M12 2v5M12 17v5M2 12h5M17 12h5"/>',
};
const ic = (n: string): string => (EXTRA[n] ? `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${EXTRA[n]}</svg>` : icon(n));

export class UI {
  readonly root: HTMLElement;
  readonly map: RegionMap;
  modal = false;
  /** Diálogo que segura o tempo. */
  blocking = false;
  private cache = new Map<string, string>();
  /** O que está sob o dedo ou o botão do mouse: essa parte não é refeita no meio do gesto. */
  private pressed: Node | null = null;
  private acc = 1;
  private labels = new Map<string, HTMLElement>();
  private floats: { el: HTMLElement; p: THREE.Vector3; t: number }[] = [];
  private pending = new Map<number, number>();
  private queue: (() => void)[] = [];
  private modalKind = '';
  private shopModel = 'cafeeira';
  private shopCars = 3;
  private shopLine: number | null = null;
  private shop = false;
  private stationId: number | null = null;
  private cityId: number | null = null;
  private saveCards: SaveCard[] = [];
  private newMode: 'historia' | 'livre' = 'historia';

  constructor(private g: WorldGame) {
    this.root = document.getElementById('ui')!;
    this.root.innerHTML = `
      <div id="tags"></div>
      <div id="hud" hidden>
        <header id="co" class="sign"></header>
        <div id="clock"></div>
        <div id="speed" role="group" aria-label="Velocidade do tempo"></div>
        <nav id="tabs" class="wood" aria-label="Painéis"></nav>
        <aside id="panel" class="paper" hidden></aside>
        <section id="quest" hidden></section>
        <div id="corner"></div>
        <footer id="bar" hidden></footer>
      </div>
      <div id="map" hidden><canvas id="mapc" aria-label="Mapa da região"></canvas><div id="mapbar" class="wood"></div></div>
      <div id="toasts" role="status" aria-live="polite"></div>
      <div id="menu" hidden></div>
      <div id="load" hidden></div>
      <div id="modal" hidden></div>
      <input id="file" type="file" accept=".json,application/json" hidden />`;
    this.map = new RegionMap(this.$('mapc') as HTMLCanvasElement, () => g.sim);
    this.map.onStation = (s) => {
      if (g.draft) g.stationClicked(s.id);
      else {
        g.mapOpen = false;
        g.cam.go(s.x, s.z, 260, 0.5);
        this.openStation(s.id);
      }
    };
    this.map.onPlace = (x, z) => {
      if (g.draft) return;
      g.mapOpen = false;
      g.cam.go(x, z, 700, 0.7);
    };
    this.root.addEventListener('pointerdown', (e) => (this.pressed = e.target as Node));
    for (const n of ['pointerup', 'pointercancel']) addEventListener(n, () => setTimeout(() => (this.pressed = null)));
    this.root.addEventListener('click', (e) => {
      const b = (e.target as HTMLElement).closest<HTMLElement>('[data-act]');
      // Placas do mundo: o ponteiro passa pela câmera; aqui chega só o teclado.
      if (!b || (b as HTMLButtonElement).disabled || (b.classList.contains('tag') && e.detail)) return;
      this.press(b);
    });
    const tags = this.$('tags');
    tags.addEventListener('pointerdown', (e) => {
      const b = (e.target as HTMLElement).closest<HTMLElement>('.tag[data-act]');
      g.cam.begin(e, () => b && this.press(b));
    });
    tags.addEventListener('wheel', (e) => g.cam.wheel(e), { passive: false });
    tags.addEventListener('contextmenu', (e) => e.preventDefault());
    this.root.addEventListener('input', (e) => this.input(e.target as HTMLInputElement));
    (this.$('file') as HTMLInputElement).addEventListener('change', async (e) => {
      const f = (e.target as HTMLInputElement).files?.[0];
      (e.target as HTMLInputElement).value = '';
      if (!f) return;
      const r = await g.saves.import(await f.text());
      this.toast(typeof r === 'string' ? r : `${r.company} foi trazido para a lista`, typeof r === 'string' ? 'erro' : 'ok');
      await this.showSaves();
    });
  }

  /** Celular, em pé ou deitado: sobra pouco espaço em volta do mundo. */
  get small(): boolean {
    return innerWidth <= 820 || innerHeight <= 520;
  }
  /** Texto com as palavras de mouse ou de dedo, conforme o jogador. */
  say(text: string): string {
    return this.g.touching ? deDedo(text) : text;
  }

  private press(b: HTMLElement): void {
    this.g.sound.ui('clique');
    this.act(b.dataset.act!, b.dataset, b);
    this.acc = 1;
  }

  private $(id: string): HTMLElement {
    return document.getElementById(id)!;
  }
  private set(id: string, html: string): void {
    if (this.cache.get(id) === html || (this.pressed && this.$(id).contains(this.pressed))) return;
    const f = document.activeElement as HTMLElement | null;
    if (f && f.tagName === 'INPUT' && (f as HTMLInputElement).type === 'text' && this.$(id).contains(f)) return;
    const el = this.$(id);
    const top = el.scrollTop;
    this.cache.set(id, html);
    el.innerHTML = html;
    el.scrollTop = top;
  }

  // --- Menu ----------------------------------------------------------------

  async showMenu(): Promise<void> {
    this.$('hud').hidden = true;
    this.$('load').hidden = true;
    this.$('map').hidden = true;
    this.closeModal();
    this.clearTags();
    this.saveCards = await this.g.saves.list().catch(() => []);
    const last = this.saveCards[0];
    this.$('menu').hidden = false;
    this.cache.delete('menu');
    this.set('menu', `
      <div class="menu-art"></div>
      <div class="menu-col">
        <div class="logo sign"><h1>Linha <br>da Serra</h1><p>Construa a ferrovia que liga uma região inteira</p></div>
        <div class="menu-list">
          ${last ? `<button class="menu-btn main" data-act="load" data-id="${last.id}"><b>Continuar</b><small>${esc(last.company)} · dia ${last.day} · ${esc(last.chapter)}</small></button>` : ''}
          <button class="menu-btn ${last ? '' : 'main'}" data-act="new"><b>Novo jogo</b><small>História ou mundo livre</small></button>
          <button class="menu-btn" data-act="saves"><b>Jogos salvos</b><small>${this.saveCards.length ? `${this.saveCards.length} ${this.saveCards.length === 1 ? 'companhia' : 'companhias'}` : 'Nenhum ainda'}</small></button>
          <button class="menu-btn" data-act="options"><b>Opções</b><small>Imagem, som e horário</small></button>
          <a class="menu-btn" href="./maquete.html"><b>Maquete</b><small>O ferromodelismo original</small></a>
          ${pc ? '<button class="menu-btn" data-act="exit"><b>Sair</b><small>Fechar o jogo</small></button>' : ''}
        </div>
      </div>`);
  }

  private showNew(): void {
    const h = this.newMode === 'historia';
    this.openModal('novo', `
      <h2>Novo jogo</h2>
      <label class="field"><span>Nome da companhia</span><input type="text" id="n-name" maxlength="34" value="Companhia Linha da Serra" /></label>
      <div class="choice">
        <button class="card pick ${h ? 'on' : ''}" data-act="mode" data-v="historia"><b>História</b><p>Oito capítulos na região de Vila Esperança, com missões, personagens e contratos.</p></button>
        <button class="card pick ${h ? '' : 'on'}" data-act="mode" data-v="livre"><b>Mundo livre</b><p>Uma região nova a cada número. Sem capítulos: só contratos, cidades e a sua malha.</p></button>
      </div>
      ${h ? '' : `<label class="field"><span>Número do mundo</span><input type="text" inputmode="numeric" id="n-seed" maxlength="5" value="${1 + Math.floor(Math.random() * 99999)}" /></label>
      <label class="check"><input type="checkbox" id="n-rich" /> Dinheiro sem limite</label>`}
      <div class="row end">${btn('close', 'Voltar', 'ghost')}${btn('start', 'Começar', 'main')}</div>`);
  }

  async showSaves(): Promise<void> {
    this.saveCards = await this.g.saves.list().catch(() => []);
    this.openModal('salvos', `
      <h2>Jogos salvos</h2>
      <div class="saves">${this.saveCards.map((c) => `
        <article class="save">
          <div class="shot" ${c.thumb ? `style="background-image:url(${c.thumb})"` : ''}></div>
          <div class="save-info"><b>${esc(c.company)}</b><small>${esc(c.chapter)}</small>
            <small>Dia ${c.day} · ${moneyShort(c.money)} · ${int(c.carried)} passageiros · ${c.cities} de 8 cidades</small>
            <small>${new Date(c.savedAt).toLocaleString('pt-BR', { dateStyle: 'short', timeStyle: 'short' })} · ${Math.floor(c.playSeconds / 3600)} h ${Math.floor((c.playSeconds / 60) % 60)} min${c.mode === 'livre' ? ` · mundo ${c.seed}` : ''}</small></div>
          <div class="save-act">${btn('load', 'Jogar', 'main small', `data-id="${c.id}"`)}${btn('export', 'Exportar', 'small ghost', `data-id="${c.id}"`)}${btn('ask-delete', 'Apagar', 'small ghost danger', `data-id="${c.id}"`)}</div>
        </article>`).join('') || '<p class="empty">Nenhum jogo salvo neste aparelho. Comece um novo ou traga um arquivo exportado.</p>'}</div>
      <div class="row end">${btn('import', 'Trazer de arquivo', 'ghost')}${btn('close', 'Voltar', 'main')}</div>`);
  }

  private full = false;
  private showOptions(): void {
    void estaCheia().then((f) => {
      this.full = f;
      const el = this.$('modal').querySelector<HTMLInputElement>('[data-opt=full]');
      if (el) el.checked = f;
    });
    const o = this.g.options;
    const seg = (act: string, cur: string, list: [string, string][]): string => `<div class="seg">${list.map(([v, n]) => `<button class="${cur === v ? 'on' : ''}" data-act="${act}" data-v="${v}">${n}</button>`).join('')}</div>`;
    const sl = (id: string, name: string, v: number): string => `<label class="field"><span>${name}</span><input type="range" min="0" max="1" step="0.05" data-opt="${id}" value="${v}" /></label>`;
    this.openModal('opcoes', `
      <h2>Opções</h2>
      <div class="cols"><section><h3>Imagem</h3>
      <div class="field"><span>Qualidade</span>${seg('opt-quality', o.quality, [['economica', 'Econômica'], ['equilibrada', 'Equilibrada'], ['alta', 'Alta']])}</div>
      <div class="field"><span>Horário</span>${seg('opt-clock', o.clock, [['ciclo', 'Muda'], ['dia', 'Dia'], ['tarde', 'Tarde'], ['noite', 'Noite']])}</div>
      <label class="check"><input type="checkbox" data-opt="tilt" ${o.tilt ? 'checked' : ''} /> Desfoque de miniatura</label>
      <label class="check"><input type="checkbox" data-opt="shadows" ${o.shadows ? 'checked' : ''} /> Sombras</label>
      ${temTelaCheia() ? `<label class="check"><input type="checkbox" data-opt="full" ${this.full ? 'checked' : ''} /> Tela cheia${pc ? ' (F11)' : ''}</label>` : ''}</section>
      <section><h3>Som</h3>${sl('master', 'Volume geral', o.sound.master)}${sl('music', 'Música', o.sound.music)}${sl('voice', 'Vozes', o.sound.voice)}
      <label class="check"><input type="checkbox" data-opt="muted" ${o.sound.muted ? 'checked' : ''} /> Sem som</label></section></div>
      <div class="row end">${btn('close', 'Pronto', 'main')}</div>`);
  }

  pauseMenu(): void {
    this.openModal('pausa', `
      <h2>${esc(this.g.sim!.company)}</h2>
      <div class="stack">${btn('close', 'Voltar ao jogo', 'main')}${btn('save', 'Salvar agora')}${btn('options', 'Opções')}${btn('help', 'Como jogar')}${btn('quit', 'Salvar e sair para o menu')}</div>
      <p class="fine">O jogo salva sozinho a cada dia e a cada obra.</p>`, true);
  }

  private showHelp(): void {
    const k = (a: string, b: string): string => `<tr><th>${a}</th><td>${b}</td></tr>`;
    this.openModal('ajuda', `
      <h2>Como jogar</h2>
      <div class="cols"><section><h3>O negócio</h3><ol>
        <li><b>Estação:</b> em Construir, coloque uma perto de cada cidade.</li>
        <li><b>Trilhos:</b> ${this.say('clique na ponta de uma plataforma e vá clicando até a outra')}. Viadutos e túneis saem sozinhos onde o terreno pede.</li>
        <li><b>Linha:</b> escolha as estações na ordem.</li>
        <li><b>Trem:</b> compre e ponha na linha. Ele anda, para e volta sozinho.</li>
        <li><b>Crescer:</b> passageiro bem atendido viaja mais, e a cidade aumenta.</li>
        <li><b>Melhorar:</b> em Cidades, abra bairros, praças e lojas, e atenda aos pedidos das prefeituras.</li></ol></section>
      ${this.g.touching ? `<section><h3>Dedos</h3><table class="keys">
        ${k('Arrastar', 'Mover o chão')}${k('Dois dedos', 'Aproximar e girar a vista')}${k('Tocar num trem', 'Abrir e seguir o trem')}${k('Tocar numa placa', 'Ver a cidade ou a estação')}
        ${k('Ao construir', 'O toque mostra a prévia; Construir confirma')}${k('Botão Câmera', 'Seguir, cabine e passagem do trem')}${k('Ao dirigir', 'Deslize a alavanca: direita acelera, esquerda freia')}${onde === 'android' ? k('Voltar', 'Fecha o que estiver aberto') : ''}</table></section></div>` : `<section><h3>Teclas</h3><table class="keys">
        ${k('Arrastar', 'Mover o chão')}${k('Botão direito', 'Girar a vista')}${k('Roda', 'Aproximar')}${k('W A S D', 'Andar pelo mapa')}${k('Q E', 'Girar')}
        ${k('B L T I F J', 'Painéis')}${k('M', 'Mapa')}${k('C', 'Câmera do trem')}${k('Espaço, 1 a 4', 'Pausa e velocidade')}${k('G', 'Grade reta (trilhos)')}${k('Page Up / Down', 'Subir ou descer a via')}${k('Ctrl Z', 'Desfazer trecho')}
        ${k('Na cabine: W S', 'Acelerar e frear')}${k('X · H', 'Emergência · apito')}${pc ? k('F11', 'Tela cheia') : ''}</table></section></div>`}
      <div class="row end">${btn('close', 'Entendi', 'main')}</div>`, true);
  }

  loading(f: number, text: string): void {
    this.$('menu').hidden = true;
    this.closeModal();
    this.$('load').hidden = false;
    this.set('load', `<div class="menu-art"></div><div class="load-card wood"><h2>${text}</h2><div class="bar"><i style="width:${Math.round(f * 100)}%"></i></div></div>`);
  }

  enter(): void {
    this.$('load').hidden = true;
    this.$('menu').hidden = true;
    this.$('hud').hidden = false;
    this.cache.clear();
    this.clearTags();
    this.stationId = null;
    this.shop = false;
    this.queue = [];
    this.pending.clear();
  }

  // --- Janelas -------------------------------------------------------------

  private openModal(kind: string, html: string, block = false): void {
    this.modalKind = kind;
    this.modal = true;
    this.blocking = block;
    const m = this.$('modal');
    m.hidden = false;
    m.className = kind;
    m.innerHTML = `<div class="sheet paper" role="dialog" aria-modal="true">${html}</div>`;
    m.querySelector<HTMLElement>('.btn.main')?.focus({ preventScroll: true });
  }
  private closeModal(): void {
    this.modal = false;
    this.blocking = false;
    this.modalKind = '';
    const m = this.$('modal');
    if (m) {
      m.hidden = true;
      m.innerHTML = '';
    }
    if (this.g?.sound) this.g.sound.hush();
    const next = this.queue?.shift();
    if (next) next();
  }
  escape(): void {
    if (this.modal) this.closeModal();
  }

  dialog(m: MissionDef, part: 'intro' | 'outro'): void {
    const show = (): void => {
      const s = SPEAKERS[m.who];
      const ms = this.g.missions!;
      const end = part === 'outro';
      this.openModal('fala', `
        <div class="talk"><img src="./arte/${m.who}.jpg" alt="${s.name}" onerror="this.remove()" />
        <div><small class="over">${end ? 'Missão cumprida' : `Capítulo ${MISSIONS.indexOf(m) + 1}`}</small><h2>${m.title}</h2>
        <p class="say">${ms.text(end ? m.outro : m.intro)}</p><p class="who"><b>${s.name}</b> · ${s.role}</p>
        ${end ? `<p class="prize">${money(m.reward)}</p>` : ''}</div></div>
        <div class="row end">${btn(end ? 'mission-next' : 'close', end ? (ms.current ? 'Próximo capítulo' : 'Obrigado!') : 'Vamos lá', 'main')}</div>`, true);
      if (this.g.card?.mode === 'historia') this.g.sound.speak(`${m.voice}_${end ? 'fim' : 'inicio'}`);
    };
    if (this.modal) this.queue.push(show);
    else show();
  }

  /** Notícia fora da história, com retrato e, na campanha, voz. */
  news(id: keyof typeof NEWS, o: { title?: string; prize?: number; panel?: Panel } = {}): void {
    const n = NEWS[id];
    const s = SPEAKERS[n.who];
    const show = (): void => {
      this.openModal('fala', `
        <div class="talk"><img src="./arte/${n.who}.jpg" alt="${s.name}" onerror="this.remove()" />
        <div><small class="over">${id === 'pedido' ? 'Pedidos das cidades' : 'Notícia da prefeitura'}</small><h2>${esc(o.title ?? n.title)}</h2>
        <p class="say">${n.text}</p><p class="who"><b>${s.name}</b> · ${s.role}</p>${o.prize ? `<p class="prize">${money(o.prize)}</p>` : ''}</div></div>
        <div class="row end">${btn(o.panel ? 'news-panel' : 'close', o.panel ? 'Ver o pedido' : 'Que beleza!', 'main', o.panel ? `data-v="${o.panel}"` : '')}</div>`, true);
      this.g.sound.speak(id);
    };
    if (this.modal) this.queue.push(show);
    else show();
  }

  dayClosed(r: DayReport): void {
    const v = r.fares + (r.rent ?? 0) - r.upkeep;
    if (r.people || r.upkeep) this.toast(`Dia ${r.day}: ${int(r.people)} passageiros, ${v >= 0 ? 'lucro' : 'prejuízo'} de ${money(Math.abs(v))}`, v >= 0 ? 'dinheiro' : 'info');
  }

  stopReport(q: { error: number; time: number; dist: number; clean: boolean; to: number }): void {
    const st = this.g.sim!.stations.get(q.to)!;
    const note = q.error < 3 ? 'Parada perfeita' : q.error < 8 ? 'Boa parada' : q.error < 15 ? 'Parada aceitável' : 'Parou fora da marca';
    this.toast(`${note} em ${st.name}: ${q.error.toFixed(1).replace('.', ',')} m da marca, média de ${Math.round((q.dist / Math.max(1, q.time)) * 3.6)} km/h${q.clean ? '' : ', com excesso de velocidade'}`, q.error < 15 ? 'ok' : 'info');
  }

  toast(text: string, kind: 'ok' | 'erro' | 'info' | 'dinheiro' = 'info'): void {
    const box = this.$('toasts');
    for (const c of [...box.children]) if (c.textContent === text) c.remove();
    const el = document.createElement('div');
    el.className = `toast ${kind}`;
    el.textContent = text;
    box.append(el);
    while (box.children.length > (this.small ? 2 : 4)) box.firstElementChild!.remove();
    setTimeout(() => el.classList.add('out'), 4200);
    setTimeout(() => el.remove(), 4700);
  }

  floatMoney(fare: number, p: THREE.Vector3, train: number): void {
    // Junta os desembarques do mesmo trem num só número.
    const v = (this.pending.get(train) ?? 0) + fare;
    this.pending.set(train, v);
    if (v !== fare) return;
    const at = p.clone();
    setTimeout(() => {
      const total = this.pending.get(train) ?? 0;
      this.pending.delete(train);
      if (this.g.screen !== 'jogo' || this.g.mapOpen) return;
      if (this.g.cam.cam.position.distanceTo(at) < 1500) {
        const el = document.createElement('div');
        el.className = 'float';
        el.textContent = `+ ${money(total)}`;
        this.$('tags').append(el);
        this.floats.push({ el, p: at.setY(at.y + 9), t: 0 });
      }
      if (this.g.cam.cam.position.distanceTo(at) < 500) this.g.sound.ui('dinheiro', 0.35);
    }, 1500);
  }

  openStation(id: number): void {
    this.stationId = id;
    this.cityId = null;
    this.g.panel = 'cidades';
  }

  // --- Ações ---------------------------------------------------------------

  private input(el: HTMLInputElement): void {
    const g = this.g;
    const k = el.dataset.opt;
    if (k === 'full') void telaCheia(el.checked);
    else if (k) {
      const o = g.options;
      if (k === 'tilt' || k === 'shadows') o[k] = el.checked;
      else if (k === 'muted') o.sound.muted = el.checked;
      else if (k === 'master' || k === 'music' || k === 'voice') o.sound[k] = Number(el.value);
      g.storeOptions();
    }
    if (el.dataset.lever !== undefined && g.driven) {
      g.driven.lever = Number(el.value);
      // O punho acompanha a mão, mesmo com a mesa parada de se refazer.
      const img = el.parentElement!.querySelector('img');
      if (img) img.style.left = `${50 + g.driven.lever * 44}%`;
    }
    if (el.dataset.rename) {
      const s = g.sim!;
      const id = Number(el.dataset.id);
      const v = el.value.trim() || '…';
      if (el.dataset.rename === 'trem') s.trains.get(id)!.name = v;
      if (el.dataset.rename === 'linha') s.lines.get(id)!.name = v;
      if (el.dataset.rename === 'estacao') {
        s.stations.get(id)!.name = v;
        clearTimeout(this.renameT);
        this.renameT = window.setTimeout(() => g.stage.stations.rename(id), 600);
      }
    }
  }
  private renameT = 0;

  private act(a: string, d: DOMStringMap, el: HTMLElement): void {
    const g = this.g;
    const s = g.sim;
    const id = Number(d.id);
    const say = (e: string | null, ok?: string): boolean => {
      if (e) {
        g.sound.ui('erro');
        this.toast(e, 'erro');
        return false;
      }
      if (ok) this.toast(ok, 'ok');
      return true;
    };
    switch (a) {
      case 'close': this.closeModal(); return;
      case 'new': this.showNew(); return;
      case 'mode': {
        const n = (this.$('n-name') as HTMLInputElement).value;
        this.newMode = d.v as 'historia' | 'livre';
        this.showNew();
        (this.$('n-name') as HTMLInputElement).value = n;
        return;
      }
      case 'start': {
        const seed = Number((document.getElementById('n-seed') as HTMLInputElement | null)?.value.replace(/\D/g, '') || 0);
        void g.newGame({ company: (this.$('n-name') as HTMLInputElement).value, mode: this.newMode, seed: seed || undefined, rich: (document.getElementById('n-rich') as HTMLInputElement | null)?.checked });
        return;
      }
      case 'saves': void this.showSaves(); return;
      case 'load': void g.loadGame(d.id!); return;
      case 'export': void g.exportGame(d.id!); return;
      case 'import': this.$('file').click(); return;
      case 'ask-delete': {
        const c = this.saveCards.find((q) => q.id === d.id)!;
        this.openModal('apagar', `<h2>Apagar ${esc(c.company)}?</h2><p>O jogo do dia ${c.day} sai deste aparelho e não dá para recuperar. Exporte antes se quiser guardar uma cópia.</p><div class="row end">${btn('saves', 'Manter', 'ghost')}${btn('delete', 'Apagar', 'danger main', `data-id="${c.id}"`)}</div>`);
        return;
      }
      case 'delete': void g.saves.remove(d.id!).then(async () => {
        await this.showMenu();
        await this.showSaves();
      }); return;
      case 'options': this.showOptions(); return;
      case 'opt-quality': g.options.quality = d.v as never; g.storeOptions(); this.showOptions(); return;
      case 'opt-clock': g.options.clock = d.v as never; g.storeOptions(); this.showOptions(); return;
      case 'help': this.showHelp(); return;
      case 'exit': pc?.sair(); return;
      case 'news-panel': this.closeModal(); g.setPanel(d.v as Panel); return;
      case 'mission-next': this.closeModal(); setTimeout(() => g.missions?.begin(), 700); return;
    }
    if (!s) return;
    if (['draft-ok', 'line-del', 'buy', 'sell', 'cars', 'assign', 'borrow', 'take'].includes(a)) g.touch();
    switch (a) {
      case 'tab': g.setPanel(g.panel === d.v ? null : (d.v as Panel)); this.stationId = null; this.cityId = null; this.shop = false; break;
      case 'shut': g.setPanel(null); break;
      case 'menu': this.pauseMenu(); break;
      case 'save': void g.save(); this.closeModal(); break;
      case 'quit': void g.quit(); break;
      case 'pause': g.paused = !g.paused; break;
      case 'speed': g.setSpeed(Number(d.v)); break;
      case 'map': g.mapOpen = !g.mapOpen; break;
      case 'camera': g.nextCamera(); break;
      case 'mute': g.options.sound.muted = !g.options.sound.muted; g.storeOptions(); break;
      case 'tool': g.setTool(g.tool === d.v ? 'nenhuma' : (d.v as Tool)); break;
      case 'work': {
        g.work = d.v as WorkKind;
        // Vindo da ficha da cidade ou de um pedido, a vista vai até ela.
        if (d.id) {
          const c = s.world.cities[id];
          g.mapOpen = false;
          const far = Math.hypot(g.cam.target.x - c.x, g.cam.target.z - c.z) > s.plans[id].reach + 150;
          if (far || g.cam.dist > 1100 || g.cam.dist < 260 || g.cam.mode !== 'livre') g.cam.go(c.x, c.z, s.plans[id].reach * 2.1, 0.8);
        }
        g.panel = 'construir';
        g.setTool('bairro');
        break;
      }
      case 'town': this.cityId = d.id ? id : null; this.stationId = null; if (d.id) { const c = s.world.cities[id]; g.panel = 'cidades'; g.mapOpen = false; g.cam.go(c.x, c.z, s.plans[id].reach * 2.1, 0.7); } break;
      case 'size': g.size = Number(d.v); g.setTool('estacao'); break;
      case 'turn': g.rotate((Number(d.v) * Math.PI) / 12); break;
      case 'flip': g.side = -g.side as 1 | -1; g.rotate(0); break;
      case 'grade': g.straight = d.v === '1'; g.rotate(0); break;
      case 'lift': g.lift += Number(d.v); g.rotate(0); break;
      case 'undo': g.undoLast(); break;
      case 'cancel': g.cancel(); break;
      case 'confirm': g.confirm(); break;
      case 'draft': g.setPanel('linhas'); g.draft = []; break;
      case 'draft-off': g.draft = null; break;
      case 'pick': g.stationClicked(id); break;
      case 'draft-ok': {
        const r = s.addLine(g.draft ?? []);
        if (typeof r === 'string') {
          say(r);
          break;
        }
        g.draft = null;
        g.mapOpen = false;
        this.toast(`${r.name} criada. Falta um trem`, 'ok');
        this.shopLine = r.id;
        this.openShop(r.id);
        break;
      }
      case 'line-del': s.removeLine(id); break;
      case 'shop': this.openShop(d.id ? id : null); break;
      case 'shop-off': this.shop = false; break;
      case 'shop-model': {
        this.shopModel = d.v!;
        const m = TRAIN_BY_ID.get(d.v!)!;
        this.shopCars = Math.min(Math.max(m.minCars, this.shopCars), s.maxCars(m, this.shopLine !== null ? s.lines.get(this.shopLine) ?? null : null));
        break;
      }
      case 'shop-cars': this.shopCars += Number(d.v); break;
      case 'shop-line': this.shopLine = d.v ? Number(d.v) : null; break;
      case 'buy': {
        const r = s.buyTrain(this.shopModel, this.shopCars, this.shopLine);
        if (typeof r === 'string') {
          say(r);
          break;
        }
        g.sound.ui('confirma');
        this.toast(`${r.name} entrou na frota`, 'ok');
        this.shop = false;
        g.selected = r.id;
        break;
      }
      case 'train': g.selected = g.selected === id ? null : id; break;
      case 'follow': {
        const t = s.trains.get(id)!;
        if (t.state === 'deposito') {
          say('O trem está no depósito, esperando a plataforma');
          break;
        }
        g.selected = id;
        g.cam.setMode('seguir');
        break;
      }
      case 'drive': g.drive(id, true); break;
      case 'undrive': if (g.driven) g.drive(g.driven.id, false); break;
      case 'horn': g.honk(); break;
      case 'brake': if (g.driven) g.driven.emergency = true; break;
      case 'lever': if (g.driven) g.driven.lever = Math.max(-1, Math.min(1, Math.round((g.driven.lever + Number(d.v)) * 5) / 5)); break;
      case 'cars': say(s.resize(id, s.trains.get(id)!.cars + Number(d.v))); break;
      case 'assign': say(s.assign(id, d.v ? Number(d.v) : null)); break;
      case 'sell': {
        if (el.dataset.sure) {
          s.sellTrain(id);
          g.selected = null;
          if (g.cam.mode !== 'livre') g.cam.setMode('livre');
          this.toast('Trem vendido', 'info');
        } else {
          el.dataset.sure = '1';
          el.textContent = `Vender por ${moneyShort(s.trains.get(id)!.bought * 0.5)}?`;
        }
        break;
      }
      case 'city': {
        const c = s.world.cities[id];
        g.mapOpen = false;
        g.cam.go(c.x, c.z, s.plans[id].reach * 2.1, 0.62);
        break;
      }
      case 'station': this.stationId = d.id ? id : null; if (d.id) { const q = s.stations.get(id)!; g.cam.go(q.x, q.z, 260, 0.5); } break;
      case 'borrow': say(s.borrow(Number(d.v))); break;
      case 'take': say(s.acceptContract(id), s.contracts.find((c) => c.id === id)?.kind === 'obra' ? 'Pedido aceito' : 'Contrato aceito'); break;
      case 'drop': s.dropContract(id); break;
      case 'talk': if (g.missions?.current) this.dialog(g.missions.current, 'intro'); break;
      case 'goto-mission': {
        const m = g.missions?.current;
        if (m) {
          g.mapOpen = true;
          const c = m.cities.map((i) => s.world.cities[i]);
          if (c.length) this.map.focus(c.reduce((q, v) => q + v.x, 0) / c.length, c.reduce((q, v) => q + v.z, 0) / c.length, c.length > 2 ? 1.2 : 2.2);
        }
        break;
      }
    }
  }

  private openShop(line: number | null): void {
    const s = this.g.sim!;
    this.g.panel = 'trens';
    this.shop = true;
    this.shopLine = line ?? this.shopLine ?? [...s.lines.keys()][0] ?? null;
    if (this.shopLine !== null && !s.lines.has(this.shopLine)) this.shopLine = null;
    const m = TRAIN_BY_ID.get(this.shopModel)!;
    this.shopCars = Math.min(Math.max(m.minCars, this.shopCars), s.maxCars(m, this.shopLine !== null ? s.lines.get(this.shopLine)! : null));
  }

  // --- Quadro --------------------------------------------------------------

  frame(dt: number): void {
    const g = this.g;
    if (g.screen !== 'jogo' || !g.sim) return;
    this.tags(dt);
    this.$('map').hidden = !g.mapOpen;
    if (g.mapOpen) {
      this.map.picks = g.draft ?? [];
      this.map.view = { x: g.cam.target.x, z: g.cam.target.z, yaw: g.cam.yaw };
      this.map.highlight = g.missions?.state.started ? g.missions.current?.cities ?? [] : [];
      this.map.draw(performance.now() / 1000);
    }
    this.acc += dt;
    if (this.acc < 0.2) return;
    this.acc = 0;
    this.draw();
  }

  private draw(): void {
    const g = this.g;
    const s = g.sim!;
    const prev = s.history[s.history.length - 1];
    const trend = prev ? prev.fares + (prev.rent ?? 0) - prev.upkeep : 0;
    this.set('co', `<b>${esc(s.company)}</b><small>Dia ${s.day} · ${esc(g.saving || 'Novo jogo')}</small>`);
    const h = (g.options.clock === 'ciclo' ? g.hour : { dia: 10, tarde: 16.8, noite: 21.5 }[g.options.clock]) % 12;
    const hand = (turn: number, len: number, w: number): string => {
      const q = turn * Math.PI * 2;
      const x = Math.sin(q);
      const y = -Math.cos(q);
      return `<path d="M${(-x * 7).toFixed(1)} ${(-y * 7).toFixed(1)}L${(x * len).toFixed(1)} ${(y * len).toFixed(1)}" stroke="#1d130c" stroke-width="${w}" stroke-linecap="round"/>`;
    };
    this.set('clock', `
      <button class="win l" data-act="tab" data-v="financas" title="Finanças"><b class="${s.money < 0 ? 'neg' : ''}">${s.free ? 'Sem limite' : money(s.money)}</b><small>${prev ? `${trend >= 0 ? '+' : '−'} ${moneyShort(Math.abs(trend))} por dia` : 'em caixa'}</small></button>
      <svg viewBox="-50 -50 100 100" aria-hidden="true">${hand(Math.floor(h * 4) / 48, 20, 4.4)}${hand((Math.floor(h * 60) % 60) / 60, 31, 2.8)}<circle r="4" fill="#b9862f" stroke="#3b2508"/></svg>
      <div class="win r"><b>${int(s.carried)}</b><small>passageiros</small></div>`);
    this.set('speed', `<button class="${g.paused ? 'on' : ''}" data-act="pause" title="Pausar (espaço)" aria-label="Pausar">${ic(g.paused ? 'play' : 'pause')}</button>${[1, 2, 4, 8].map((v) => `<button class="${!g.paused && g.speed === v ? 'on' : ''}" data-act="speed" data-v="${v}">${v}×</button>`).join('')}`);
    const offers = s.contracts.filter((c) => c.state === 'oferta').length;
    const need = this.suggest();
    this.$('tabs').hidden = !!g.driven || g.tool !== 'nenhuma';
    const cl = this.$('hud').classList;
    cl.toggle('aberto', !!g.panel && !g.driven && g.tool === 'nenhuma');
    cl.toggle('ocupado', !!g.driven || g.tool !== 'nenhuma');
    this.set('tabs', TABS.map((t) => med('tab', t.id, t.name, `${g.panel === t.id ? 'on' : ''} ${need === t.id && g.panel !== t.id ? 'pulse' : ''}`, `data-v="${t.id}" title="${t.name} (${t.key})"`, t.id === 'missoes' && offers ? `<i class="dot">${offers}</i>` : '')).join(''));
    this.set('corner', `${med('map', 'mapa', 'Mapa', g.mapOpen ? 'on' : '', 'title="Mapa (M)"')}${med('camera', 'camera', 'Câmera', '', 'title="Trocar câmera (C)"')}${med('mute', 'som', g.options.sound.muted ? 'Mudo' : 'Som', '', 'title="Ligar ou desligar o som"')}${med('menu', 'menu', 'Menu', '', 'title="Menu (Esc)"')}`);
    const p = this.$('panel');
    p.hidden = !g.panel || !!g.driven;
    // No celular o painel sai da frente enquanto se constrói.
    p.classList.toggle('obra', g.tool !== 'nenhuma');
    if (g.panel) this.set('panel', `<button class="x" data-act="shut" aria-label="Fechar">${ic('fechar')}</button>${this.panelHtml(g.panel, s)}`);
    this.quest(s);
    this.bar(s);
    if (g.mapOpen) this.set('mapbar', g.draft
      ? `<b>Nova linha</b><span>${g.draft.length ? g.draft.map((i) => esc(s.stations.get(i)!.name)).join(' → ') : this.say('Clique nas estações, na ordem')}</span>${btn('draft-ok', 'Criar linha', 'main small', g.draft.length < 2 ? 'disabled' : '')}${btn('draft-off', 'Cancelar', 'small ghost')}`
      : `<b>Mapa da região</b><span class="lg"><i style="background:#6fc3e8"></i>viaduto <i style="background:#e08a3c"></i>túnel${s.works.length ? ' <i style="background:#e0a63a"></i>suas obras' : ''}</span><span>${this.say('Clique para ir até o lugar')}</span>${btn('map', 'Fechar', 'small main')}`);
  }

  /** Aba que o tutorial da primeira missão quer aberta agora. */
  private suggest(): Panel {
    const m = this.g.missions;
    if (!m?.state.started || m.state.index !== 0) return null;
    const i = m.goals.findIndex((q) => !q.done);
    if (i <= 2) return 'construir';
    if (i === 3) return this.g.sim!.lines.size ? 'trens' : 'linhas';
    return null;
  }

  private quest(s: Sim): void {
    const g = this.g;
    const q = this.$('quest');
    const m = g.missions?.state.started ? g.missions.current : null;
    const active = s.contracts.filter((c) => c.state === 'ativo');
    q.hidden = (!m && !active.length) || !!g.driven || (this.small && (g.tool !== 'nenhuma' || !!g.panel));
    if (q.hidden) return;
    this.set('quest', `
      ${m ? `<div class="paper qcard"><button class="qhead" data-act="talk" title="Ouvir de novo"><small>Capítulo ${g.missions!.state.index + 1}</small><b>${m.title}</b></button>
        <ul>${g.missions!.goals.map((o) => `<li class="${o.done ? 'done' : ''}"><i>${o.done ? '✓' : ''}</i><span>${o.text}</span>${o.max > 1 ? `<em>${int(o.value)}/${int(o.max)}</em>` : ''}</li>`).join('')}</ul>
        <p>${this.say(m.hints?.[g.missions!.goals.findIndex((o) => !o.done)] ?? m.hint)}</p>${m.cities.length ? `<button class="link" data-act="goto-mission">Ver no mapa</button>` : ''}</div>` : ''}
      ${active.map((c) => `<div class="paper qcard small"><div class="qhead"><small>${c.kind === 'obra' ? 'Pedido' : 'Contrato'} · ${this.left(c.deadline - s.time)}</small><b>${esc(c.title)}</b></div>${c.kind === 'grupo' ? `<div class="meter"><i style="width:${(c.done / c.people) * 100}%"></i></div><p>${int(c.done)} de ${int(c.people)} até ${esc(s.world.cities[c.to].name)}</p>` : c.kind === 'obra' ? `<div class="meter"><i style="width:${(c.done / c.people) * 100}%"></i></div><p>${WORK_BY_ID.get(c.need!)!.name}: ${c.done} de ${c.people} ${c.people > 1 ? 'quadras' : 'quadra'}</p><button class="link" data-act="work" data-v="${c.need}" data-id="${c.from}">Construir agora</button>` : `<p>Ligue ${esc(s.world.cities[c.from].name)} a ${esc(s.world.cities[c.to].name)}</p>`}</div>`).join('')}`);
  }

  private left(t: number): string {
    const d = Math.max(0, t) / DAY;
    return d >= 1 ? `${d.toLocaleString('pt-BR', { maximumFractionDigits: 1 })} dias` : `${Math.max(0, Math.round(d * 24))} h`;
  }

  // --- Barra de baixo ------------------------------------------------------

  private bar(s: Sim): void {
    const g = this.g;
    const el = this.$('bar');
    const t = g.driven;
    if (t) {
      el.hidden = false;
      if (el.className !== 'desk wood') {
        el.className = 'desk wood';
        for (const k of ['bar', 'd-gauge', 'd-lever', 'd-next']) this.cache.delete(k);
        el.innerHTML = '<div id="d-gauge"></div><div id="d-lever" class="lever"></div><div id="d-next" class="next"></div>';
      }
      this.desk(s, t);
      return;
    }
    if (g.tool === 'nenhuma') {
      el.hidden = true;
      el.className = '';
      this.cache.delete('bar');
      return;
    }
    el.hidden = false;
    if (el.className !== 'work paper') this.cache.delete('bar');
    el.className = 'work paper';
    const f = (n: string, v: string, bad = false): string => `<div class="fact ${bad ? 'bad' : ''}"><small>${n}</small><b>${v}</b></div>`;
    const ok = g.canConfirm ? btn('confirm', g.tool === 'remover' ? 'Remover' : 'Construir', 'main small') : '';
    if (g.tool === 'estacao') {
      const p = g.stationPlan;
      this.set('bar', `
        <div class="facts">${p ? `${f('Cidade', p.city ? esc(p.city.name) : 'Nenhuma', !p.city)}${f('Atendimento', `${Math.round(p.cover * 100)}%`)}${f('Preço', money(p.cost), !s.canPay(p.cost))}${p.lots ? f('Desapropria', `${p.lots} lotes`) : ''}` : f('Estação', 'Aponte o lugar no terreno')}</div>
        <p class="${p && !p.ok ? 'bad' : ''}">${p && !p.ok ? esc(p.error!) : p?.axis !== undefined ? `De frente para a rua, com a calçada ligada. ${p.exits === 1 ? 'A via só sai por uma ponta: a outra dá na igreja ou na prefeitura.' : g.touching ? 'Girar escolhe a outra rua.' : 'R escolhe a outra rua; F, o outro lado.'}` : g.touching ? 'Confira o lugar e toque em Construir. A plataforma também encaixa na ponta de uma via.' : 'Clique para construir. A plataforma também encaixa na ponta de uma via.'}</p>
        <div class="row">${ok}${btn('turn', '⟲ Girar', 'small', 'data-v="-1"')}${btn('turn', 'Girar ⟳', 'small', 'data-v="1"')}${btn('flip', 'Prédio do outro lado', 'small')}${btn('cancel', 'Sair', 'small ghost')}</div>`);
    } else if (g.tool === 'via') {
      const p = g.anchor ? g.plan : null;
      this.set('bar', `
        <div class="facts">${p && p.length ? `${f('Extensão', km(p.length))}${f('Curva permite', p.limit * 3.6 > 240 ? 'reta livre' : `${Math.round(p.limit * 3.6)} km/h`)}${f('Rampa', `${(p.maxGrade * 100).toFixed(1).replace('.', ',')}%`)}${p.bridge ? f('Viaduto', km(p.bridge)) : ''}${p.tunnel ? f('Túnel', km(p.tunnel)) : ''}${p.lots ? f('Desapropria', `${p.lots} lotes`) : ''}${f('Preço', money(p.cost), !s.canPay(p.cost))}` : f('Trilhos', this.say(g.anchor ? 'Clique onde o trecho termina' : 'Clique numa ponta de via ou plataforma'))}</div>
        <p class="${p && !p.ok ? 'bad' : ''}">${p && !p.ok ? esc(p.error!) : 'Pontos longe um do outro fazem curvas abertas, e curva aberta deixa o trem correr.'}</p>
        <div class="row">${ok}<div class="seg"><button class="${g.straight ? '' : 'on'}" data-act="grade" data-v="0">Acompanha o relevo</button><button class="${g.straight ? 'on' : ''}" data-act="grade" data-v="1">Grade reta</button></div>
        ${btn('lift', '▼', 'small', 'data-v="-2" title="Baixar o fim do trecho"')}<span class="lift">${g.lift > 0 ? '+' : ''}${g.lift} m</span>${btn('lift', '▲', 'small', 'data-v="2" title="Subir o fim do trecho"')}
        ${btn('undo', 'Desfazer', 'small', g.canUndo ? '' : 'disabled')}${btn('cancel', g.anchor ? 'Soltar' : 'Sair', 'small ghost')}</div>`);
    } else if (g.tool === 'bairro') {
      const p = g.blockPlan;
      const w = WORK_BY_ID.get(g.work)!;
      const fx: string[] = [];
      if (p?.city) {
        if (p.homes) fx.push(f('Moradores', `${p.homes > 0 ? '+' : '−'}${int(Math.abs(p.homes))}`));
        if (w.calm) fx.push(f('Satisfação', w.calm > 0 ? 'sobe' : 'cai', w.calm < 0));
        if (w.rent) fx.push(f('Aluguel', `${moneyShort(w.rent * LAND[levelOf(s.cities[p.city.id].pop)])} por dia`));
      }
      this.set('bar', `
        <div class="facts">${p?.city ? `${f(p.fresh ? 'Bairro novo' : 'Reforma', esc(p.city.name))}${fx.join('')}${p.razed.length ? f('Saem', `${p.razed.length} ${p.razed.length > 1 ? 'prédios' : 'prédio'}`) : ''}${f('Preço', money(p.cost), !s.canPay(p.cost))}` : f(w.name, this.say('Aponte a cidade'))}</div>
        <p class="${p && !p.ok ? 'bad' : ''}">${p && !p.ok ? esc(p.error!) : p?.fresh ? 'As ruas novas se ligam sozinhas às da cidade.' : p ? 'A quadra inteira é trocada.' : 'Ao lado da cidade abre um bairro; em cima de uma quadra, reforma.'}</p>
        <div class="row">${ok}<div class="kinds">${WORKS.map((q) => `<button class="${q.id === g.work ? 'on' : ''}" data-act="work" data-v="${q.id}" title="${q.name}" aria-label="${q.name}"><img src="./arte/ui/med_${q.id}.webp" alt="" draggable="false" /></button>`).join('')}</div>${btn('cancel', 'Sair', 'small ghost')}</div>`);
    } else {
      const e = g.hoverEdge !== null ? s.rails.edges.get(g.hoverEdge) : null;
      this.set('bar', `<div class="facts">${e ? `${f(e.station !== null ? 'Estação' : 'Trecho', e.station !== null ? esc(s.stations.get(e.station)!.name) : km(e.path.length))}${f('Volta', money(s.refund(e)))}` : f('Remover', 'Aponte um trecho ou uma estação')}</div><p>${e && s.refund(e) > e.cost * 0.9 ? 'Esta estação está atravessada nas ruas: o valor volta inteiro para refazê-la alinhada.' : 'Um terço do que foi gasto volta para o caixa.'}</p><div class="row">${ok}${btn('cancel', 'Sair', 'small ghost')}</div>`);
    }
  }

  private desk(s: Sim, t: TrainUnit): void {
    const line = s.lines.get(t.line!);
    const st = s.currentStation(t);
    const v = t.v * 3.6;
    const top = Math.max(80, Math.ceil((t.model.vmax * 3.6 + 8) / 40) * 40);
    // O mostrador vai de -135° a +135°, com oito divisões.
    const at = (k: number, r: number): [number, number] => {
      const a = (-225 + 270 * Math.min(1, Math.max(0, k))) * (Math.PI / 180);
      return [100 + Math.cos(a) * r, 100 + Math.sin(a) * r];
    };
    const arc = (a: number, b: number, r: number): string => {
      const [x0, y0] = at(a, r);
      const [x1, y1] = at(b, r);
      return `M${x0.toFixed(1)} ${y0.toFixed(1)}A${r} ${r} 0 ${b - a > 2 / 3 ? 1 : 0} 1 ${x1.toFixed(1)} ${y1.toFixed(1)}`;
    };
    const lim = Math.min(t.limit * 3.6, top) / top;
    const next = Math.min(t.nextLimit, t.model.vmax) * 3.6;
    const board = t.state === 'embarque';
    const d = t.toStop;
    const tip = at(v / top, 62);
    const back = at(v / top + 2 / 3, 14);
    this.set('d-gauge', `<div class="gauge" role="img" aria-label="Velocidade ${Math.round(v)} km/h, limite ${Math.round(lim * top)}"><svg viewBox="0 0 200 200">
        ${lim < 0.995 ? `<path d="${arc(lim, 1, 71)}" fill="none" stroke="#c0202c" stroke-width="6" opacity="0.85"/>` : ''}
        ${[0, 2, 4, 6, 8].map((i) => `<text x="${at(i / 8, 48)[0].toFixed(0)}" y="${(at(i / 8, 48)[1] + 4.5).toFixed(0)}" font-size="13">${Math.round((top * i) / 8)}</text>`).join('')}
        <text x="100" y="141" font-size="25">${Math.round(v)}</text><text x="100" y="154" font-size="10.5">km/h</text>
        <path d="M${back[0].toFixed(1)} ${back[1].toFixed(1)}L${tip[0].toFixed(1)} ${tip[1].toFixed(1)}" stroke="#8c1420" stroke-width="4.5" stroke-linecap="round"/><circle cx="100" cy="100" r="8.5" fill="#c9973f" stroke="#3b2508" stroke-width="1.5"/></svg></div>`);
    this.set('d-lever', `<div class="slot"><img src="./arte/ui/alavanca.webp" alt="" style="left:${50 + t.lever * 44}%" /><input type="range" min="-1" max="1" step="0.1" value="${t.lever}" data-lever aria-label="Alavanca: freio à esquerda, força à direita" /></div>
        <b>${t.emergency ? 'Emergência' : t.lever > 0.01 ? `Força ${Math.round(t.lever * 100)}%` : t.lever < -0.01 ? `Freio ${Math.round(-t.lever * 100)}%` : 'Alavanca solta'}</b>
        <div class="pulls">${med('brake', 'freio', 'Parar', '', 'title="Emergência (X)"')}${med('horn', 'apito', 'Apito', '', 'title="Apito (H)"')}${med('camera', 'camera', 'Câmera', '', 'title="Trocar câmera (C)"')}${med('undrive', 'maquinista', 'Sair', '', 'title="Devolver ao maquinista (Esc)"')}</div>`);
    this.set('d-next', `<small>${line ? esc(line.name) : ''}</small><b>${board ? `Embarque em ${esc(st?.name ?? '')}` : `Próxima: ${esc(st?.name ?? '')}`}</b>
        <span>${board ? `${s.aboard(t)} de ${t.seats} a bordo` : d < -14 ? 'Passou da marca: pare agora' : `${km(Math.max(0, d))} até a marca`}</span>
        ${board ? '' : `<div class="meter"><i style="width:${Math.max(0, Math.min(100, 100 - (Math.max(0, d) / Math.max(200, t.legDist)) * 100))}%"></i></div>`}
        <span class="${next < v - 2 ? 'warn' : ''}">${t.nextLimit < t.model.vmax - 0.5 && next < t.limit * 3.6 - 3 ? `Curva à frente: ${Math.round(next)} km/h` : t.waitingFor ? `Atenção: ${t.waitingFor}` : s.aboard(t) === 1 ? '1 passageiro a bordo' : `${int(s.aboard(t))} passageiros a bordo`}</span>`);
  }

  // --- Painéis -------------------------------------------------------------

  private panelHtml(p: NonNullable<Panel>, s: Sim): string {
    const g = this.g;
    if (p === 'construir') return `
      <h2>Construir</h2>
      <h3>Estações</h3><div class="meds">${STATION_SIZES.map((z, i) => `<button class="med ${g.tool === 'estacao' && g.size === i ? 'on' : ''}" data-act="size" data-v="${i}"><img src="./arte/ui/med_${['parada', 'estacao', 'terminal'][i]}.webp" alt="" draggable="false" /><span>${z.name.replace('Grande estação', 'Terminal')}</span><small>${z.length} m · cabem ${int(z.capacity)}</small><em>${moneyShort(z.cost)}</em></button>`).join('')}</div>
      <h3>Via</h3><div class="meds two"><button class="med ${g.tool === 'via' ? 'on' : ''}" data-act="tool" data-v="via"><img src="./arte/ui/med_trilhos.webp" alt="" draggable="false" /><span>Trilhos</span><em>R$ 95 por metro</em></button><button class="med ${g.tool === 'remover' ? 'on' : ''}" data-act="tool" data-v="remover"><img src="./arte/ui/med_remover.webp" alt="" draggable="false" /><span>Remover</span><small>volta um terço</small></button></div>
      <h3>Na cidade</h3>${this.worksHtml(s, null)}
      <p class="note">Viaduto custa cerca de 7 vezes o metro comum, e túnel, 10. Contornar o morro sai mais barato; atravessar, mais rápido.</p>`;
    if (p === 'linhas') {
      if (g.draft) return `
        <h2>Nova linha</h2><p>Escolha as estações na ordem em que o trem vai parar, aqui, no mapa ou no mundo.</p>
        <div class="chips">${g.draft.map((i, k) => `<button class="chip" data-act="pick" data-id="${i}">${k + 1}. ${esc(s.stations.get(i)!.name)} ✕</button>`).join('')}</div>
        <ul class="list">${[...s.stations.values()].filter((q) => !g.draft!.includes(q.id)).map((q) => `<li><button data-act="pick" data-id="${q.id}"><b>${esc(q.name)}</b><small>${STATION_SIZES[q.size].name}</small></button></li>`).join('') || (g.draft.length ? '' : '<li class="empty">Nenhuma estação ainda. Construa duas primeiro.</li>')}</ul>
        ${this.draftInfo(s)}<div class="row">${btn('draft-ok', 'Criar linha', 'main', g.draft.length < 2 ? 'disabled' : '')}${btn('map', 'Ver no mapa')}${btn('draft-off', 'Cancelar', 'ghost')}</div>`;
      return `<h2>Linhas</h2><div class="list">${[...s.lines.values()].map((l) => {
        const tr = [...s.trains.values()].filter((t) => t.line === l.id);
        return `<article class="item" style="--c:${l.color}"><input type="text" class="name" data-rename="linha" data-id="${l.id}" value="${esc(l.name)}" aria-label="Nome da linha" />
          <small>${l.stops.map((q) => esc(s.stations.get(q)?.name ?? '?')).join(' · ')}</small>
          <small>${km(s.linePath(l.stops).length)} · ${tr.length} ${tr.length === 1 ? 'trem' : 'trens'} · ${int(l.carried)} passageiros · ${moneyShort(l.income)}</small>
          <div class="row">${btn('shop', 'Comprar trem', 'small main', `data-id="${l.id}"`)}${btn('line-del', 'Encerrar', 'small ghost danger', `data-id="${l.id}"`)}</div></article>`;
      }).join('') || '<p class="empty">Nenhuma linha. Crie uma ligando duas ou mais estações com trilhos.</p>'}</div>${btn('draft', 'Nova linha', 'main wide')}`;
    }
    if (p === 'trens') return this.shop ? this.shopHtml(s) : this.trainsHtml(s);
    if (p === 'cidades') return this.stationId !== null && s.stations.has(this.stationId) ? this.stationHtml(s) : this.cityId !== null ? this.townHtml(s, this.cityId) : this.citiesHtml(s);
    if (p === 'financas') {
      const u = s.upkeep();
      const r = s.report;
      const row = (n: string, v: number): string => `<tr><td>${n}</td><td>${money(v)}</td></tr>`;
      return `<h2>Finanças</h2>
        <h3>Hoje</h3><table class="money">${row('Passagens', r.fares)}${s.rent() ? row('Aluguéis (no fim do dia)', s.rent()) : ''}${row('Obras e compras', -r.build)}${row('Outros', -r.other)}</table>
        <h3>Custo por dia</h3><table class="money">${row('Trens', -u.trains)}${row('Estações', -u.stations)}${row(`Via (${km(s.rails.totalLength())})`, -u.track)}${u.loan ? row('Juros', -u.loan) : ''}<tr class="sum"><td>Total</td><td>${money(-u.total)}</td></tr></table>
        <h3>Banco</h3><p>Dívida de <b>${money(s.loan)}</b>. Limite de ${money(s.loanLimit)}, que cresce com os passageiros. Juros de 0,8% ao dia.</p>
        <div class="row">${btn('borrow', 'Pegar R$ 200 mil', '', 'data-v="200000"')}${btn('borrow', 'Pagar R$ 200 mil', 'ghost', `data-v="-200000" ${s.loan ? '' : 'disabled'}`)}</div>
        ${s.history.length ? `<h3>Últimos dias</h3><table class="money days"><tr><th>Dia</th><th>Gente</th><th>Entrou</th><th>Custo</th></tr>${s.history.slice(-6).reverse().map((d) => `<tr><td>${d.day}</td><td>${int(d.people)}</td><td>${moneyShort(d.fares + (d.rent ?? 0))}</td><td>${moneyShort(-d.upkeep)}</td></tr>`).join('')}</table>` : ''}`;
    }
    const m = g.missions?.current;
    const offers = s.contracts.filter((c) => c.state === 'oferta');
    const asks = offers.filter((c) => c.kind === 'obra');
    const trips = offers.filter((c) => c.kind !== 'obra');
    const doing = s.contracts.filter((c) => c.kind === 'obra' && c.state === 'ativo');
    const card = (c: (typeof offers)[number]): string => `<article class="item ${c.need ? 'ask' : ''}">${c.need ? `<img src="./arte/ui/med_${c.need}.webp" alt="" />` : ''}<b>${esc(c.title)}</b><p>${esc(c.text)}</p><small>${money(c.reward)} · ${c.state === 'ativo' ? `faltam ${this.left(c.deadline - s.time)}` : `prazo de ${this.left(c.time)}`}</small><div class="row">${c.state === 'ativo' ? btn('work', 'Construir', 'small main', `data-v="${c.need}" data-id="${c.from}"`) : `${btn('take', 'Aceitar', 'small main', `data-id="${c.id}"`)}${btn('drop', 'Recusar', 'small ghost', `data-id="${c.id}"`)}`}${c.need && c.state !== 'ativo' ? btn('town', 'Ver a cidade', 'small', `data-id="${c.from}"`) : ''}</div></article>`;
    return `<h2>Missões</h2>
      ${m && g.missions!.state.started ? `<article class="item"><small>Capítulo ${g.missions!.state.index + 1} de ${MISSIONS.length}</small><b>${m.title}</b><p>${g.missions!.text(m.intro)}</p><small>Prêmio: ${money(m.reward)}</small><div class="row">${btn('talk', 'Ouvir de novo', 'small')}${m.cities.length ? btn('goto-mission', 'Ver no mapa', 'small') : ''}</div></article>` : g.card?.mode === 'livre' ? '<p>Mundo livre: aceite contratos quando aparecerem e faça a rede crescer do seu jeito.</p>' : '<p>A história terminou. A região agora é sua.</p>'}
      ${asks.length || doing.length ? `<h3>Pedidos das cidades</h3>${[...doing, ...asks].map(card).join('')}` : ''}
      <h3>Contratos de viagem</h3>${trips.map(card).join('') || `<p class="empty">${g.missions!.state.done.length || g.card?.mode === 'livre' ? 'Nenhuma oferta agora. Elas chegam ao longo dos dias.' : 'Os contratos e os pedidos começam depois do primeiro capítulo.'}</p>`}`;
  }

  private draftInfo(s: Sim): string {
    const d = this.g.draft!;
    if (d.length < 2) return '';
    const p = s.linePath(d);
    return p.missing ? `<p class="bad">Sem trilhos entre ${esc(s.stations.get(p.missing[0])!.name)} e ${esc(s.stations.get(p.missing[1])!.name)}.</p>` : `<p class="good">Caminho de ${km(p.length)}.</p>`;
  }

  private shopHtml(s: Sim): string {
    const line = this.shopLine !== null ? s.lines.get(this.shopLine) ?? null : null;
    const m = TRAIN_BY_ID.get(this.shopModel)!;
    const max = s.maxCars(m, line);
    this.shopCars = Math.max(m.minCars, Math.min(max, this.shopCars));
    const locked = !s.free && s.carried < m.unlock;
    const cost = trainPrice(m, this.shopCars);
    return `<h2>Comprar trem</h2>
      <div class="shop">${TRAINS.map((t) => {
        const lock = !s.free && s.carried < t.unlock;
        return `<button class="card pick train ${t.id === m.id ? 'on' : ''} ${lock ? 'lock' : ''}" data-act="shop-model" data-v="${t.id}"><img src="${this.g.thumbs.get(t.id) ?? ''}" alt="" /><b>${t.name}</b><small>${Math.round(t.vmax * 3.6)} km/h · desde ${moneyShort(trainPrice(t, t.minCars))}</small>${lock ? `<small>${ic('lock')} ${int(t.unlock)} passageiros</small>` : ''}</button>`;
      }).join('')}</div>
      <p>${m.blurb}</p>
      <div class="field"><span>${m.car ? 'Carros de passageiros' : 'Unidades'}</span><div class="step">${btn('shop-cars', '−', 'small', `data-v="-1" ${this.shopCars <= m.minCars ? 'disabled' : ''}`)}<b>${this.shopCars}</b>${btn('shop-cars', '+', 'small', `data-v="1" ${this.shopCars >= max ? 'disabled' : ''}`)}<small>${int(trainSeats(m, this.shopCars))} lugares${max < m.maxCars ? ` · a plataforma limita a ${max}` : ''}</small></div></div>
      <div class="field"><span>Linha</span><div class="chips">${[...s.lines.values()].map((l) => `<button class="chip ${this.shopLine === l.id ? 'on' : ''}" style="--c:${l.color}" data-act="shop-line" data-v="${l.id}">${esc(l.name)}</button>`).join('') || '<small>Crie uma linha antes para o trem já sair andando.</small>'}</div></div>
      <p class="fine">${m.car ? 'Vai uma máquina em cada ponta, para o trem não precisar virar. ' : ''}Custo de ${money(m.upkeep + m.carUpkeep * this.shopCars)} por dia.</p>
      <div class="row">${btn('buy', locked ? `Libera com ${int(m.unlock)} passageiros` : `Comprar por ${money(cost)}`, 'main', locked || !s.canPay(cost) ? 'disabled' : '')}${btn('shop-off', 'Voltar', 'ghost')}</div>`;
  }

  private trainState(s: Sim, t: TrainUnit): string {
    if (t.line === null) return 'Sem linha';
    if (t.state === 'deposito') return 'No depósito, esperando plataforma';
    if (t.state === 'sem-caminho') return 'Sem trilhos até a próxima parada';
    if (t.state === 'acidente') return 'Descarrilado: socorro a caminho';
    const st = s.currentStation(t);
    if (t.state === 'embarque') return `Embarcando em ${st?.name}`;
    if (t.blocked > 3) return `Parado: ${t.waitingFor}`;
    return `Para ${st?.name} · ${Math.round(t.v * 3.6)} km/h`;
  }

  private trainsHtml(s: Sim): string {
    const g = this.g;
    return `<h2>Trens</h2><div class="list">${[...s.trains.values()].map((t) => {
      const l = t.line !== null ? s.lines.get(t.line) : null;
      const on = g.selected === t.id;
      const n = s.aboard(t);
      return `<article class="item ${on ? 'open' : ''}" style="--c:${l?.color ?? '#999'}"><button class="head" data-act="train" data-id="${t.id}"><b>${esc(t.name)}</b><small>${esc(this.trainState(s, t))}</small><div class="meter"><i style="width:${(n / t.seats) * 100}%"></i></div><small>${int(n)} de ${int(t.seats)} lugares · rendeu ${moneyShort(t.income)}</small></button>
        ${on ? `<div class="row">${btn('follow', 'Seguir', 'small', `data-id="${t.id}"`)}${btn('drive', 'Dirigir', 'small main', `data-id="${t.id}" ${t.state === 'deposito' ? 'disabled' : ''}`)}${g.cam.mode !== 'livre' ? btn('camera', 'Trocar câmera', 'small') : ''}</div>
        <div class="field"><span>${t.model.car ? 'Carros' : 'Unidades'}</span><div class="step">${btn('cars', '−', 'small', `data-id="${t.id}" data-v="-1" ${t.cars <= t.model.minCars ? 'disabled' : ''}`)}<b>${t.cars}</b>${btn('cars', '+', 'small', `data-id="${t.id}" data-v="1" ${t.cars >= s.maxCars(t.model, l ?? null) ? 'disabled' : ''}`)}<small>${moneyShort(t.model.carCost)} cada</small></div></div>
        <div class="field"><span>Linha</span><div class="chips">${[...s.lines.values()].map((q) => `<button class="chip ${t.line === q.id ? 'on' : ''}" style="--c:${q.color}" data-act="assign" data-id="${t.id}" data-v="${q.id}">${esc(q.name)}</button>`).join('')}</div></div>
        <div class="row"><input type="text" class="name" data-rename="trem" data-id="${t.id}" value="${esc(t.name)}" aria-label="Nome do trem" />${btn('sell', 'Vender', 'small ghost danger', `data-id="${t.id}"`)}</div>` : ''}</article>`;
    }).join('') || '<p class="empty">Nenhum trem na frota.</p>'}</div>${btn('shop', 'Comprar trem', 'main wide')}`;
  }

  /** Medalhões das obras; com `city`, preços e exigências daquela cidade. */
  private worksHtml(s: Sim, city: number | null): string {
    const g = this.g;
    const pop = city !== null ? s.cities[city].pop : Infinity;
    const land = city !== null ? LAND[levelOf(pop)] : 1;
    return `<div class="meds four">${WORKS.map((w) => `<button class="med ${g.tool === 'bairro' && g.work === w.id ? 'on' : ''}" data-act="work" data-v="${w.id}" ${city !== null ? `data-id="${city}"` : ''} title="${w.blurb}" ${pop < w.pop ? 'disabled' : ''}><img src="./arte/ui/med_${w.id}.webp" alt="" draggable="false" /><span>${w.name}</span>${pop < w.pop ? `<small>${Math.round(w.pop / 1000)} mil hab.</small>` : `<em>${moneyShort(w.cost * land)}</em>`}</button>`).join('')}</div>`;
  }

  private townHtml(s: Sim, id: number): string {
    const c = s.world.cities[id];
    const q = s.cities[id];
    const limit = s.limit(id);
    const next = nextLevel(q.pop);
    const e = s.effect(id);
    const mine = s.works.filter((w) => w.c === id);
    const asks = s.contracts.filter((k) => k.kind === 'obra' && k.from === id && (k.state === 'oferta' || k.state === 'ativo'));
    const full = q.pop > limit * 0.95;
    return `<h2>${esc(c.name)}</h2>
      <p><b>${LEVELS[levelOf(q.pop)]}</b> de ${int(q.pop)} habitantes.${next ? ` Vira ${LEVELS[levelOf(q.pop) + 1].toLowerCase()} com ${int(next)}.` : ' Não há maior na região.'}</p>
      <div class="field"><span>Moradia: cabem ${int(limit)}${q.coming ? ` · ${int(q.coming)} de mudança` : ''}</span><div class="meter ${full ? 'low' : ''}"><i style="width:${Math.min(100, (q.pop / limit) * 100)}%"></i></div></div>
      ${full ? '<p class="bad">Cidade cheia: sem quadra nova de casas ou prédios, ela para de crescer.</p>' : ''}
      <div class="field"><span>Satisfação: ${Math.round(q.sat * 100)}%</span><div class="meter ${q.sat < 0.4 ? 'low' : ''}"><i style="width:${q.sat * 100}%"></i></div></div>
      ${asks.map((k) => `<article class="item"><small>${k.state === 'ativo' ? `Pedido aceito · ${this.left(k.deadline - s.time)}` : 'Pedido da prefeitura'}</small><b>${esc(k.title)}</b><small>Prêmio: ${money(k.reward)} · ${WORK_BY_ID.get(k.need!)!.name}: ${k.done} de ${k.people}</small><div class="row">${k.state === 'oferta' ? btn('take', 'Aceitar', 'small main', `data-id="${k.id}"`) : btn('work', 'Construir', 'small main', `data-v="${k.need}" data-id="${id}"`)}</div></article>`).join('')}
      <h3>Melhorar a cidade</h3>${this.worksHtml(s, id)}
      ${mine.length ? `<p class="note">${mine.length} ${mine.length > 1 ? 'obras suas' : 'obra sua'} aqui${s.rent(id) ? `, com ${money(s.rent(id))} de aluguel por dia` : ''}${e.draw > 0.005 ? ` e ${Math.round(e.draw * 100)}% mais movimento` : ''}.</p>` : '<p class="note">Escolha um tipo e aponte o terreno ao lado da cidade, para abrir um bairro, ou uma quadra, para reformar.</p>'}
      <div class="row">${btn('town', 'Todas as cidades', 'ghost')}</div>`;
  }

  private citiesHtml(s: Sim): string {
    return `<h2>Cidades</h2><div class="list">${s.world.cities.map((c) => {
      const q = s.cities[c.id];
      const st = [...s.stations.values()].filter((o) => o.city === c.id);
      const up = Math.round((q.pop / c.basePop - 1) * 100);
      return `<article class="item" style="--c:${q.connected ? '#1f5c5a' : '#7a1f2b'}"><button class="head" data-act="city" data-id="${c.id}"><b>${esc(c.name)}</b><small>${LEVELS[levelOf(q.pop)]} · ${int(q.pop)} habitantes${up > 0 ? ` (+${up}%)` : ''}</small></button>
        ${q.connected ? `<div class="field"><span>Satisfação</span><div class="meter ${q.sat < 0.4 ? 'low' : ''}"><i style="width:${q.sat * 100}%"></i></div></div><small>${int(q.yesterday)} viagens ontem · ${int(q.total)} no total</small>` : `<small>${esc(c.motto)}. Ainda sem trem.</small>`}
        <div class="row">${btn('town', 'Melhorar', `small ${s.contracts.some((k) => k.kind === 'obra' && k.from === c.id && k.state === 'oferta') ? 'main' : ''}`, `data-id="${c.id}"`)}</div>
        ${st.length ? `<div class="chips">${st.map((o) => `<button class="chip" data-act="station" data-id="${o.id}">${esc(o.name)} · ${int(s.waitingAt(o))}</button>`).join('')}</div>` : ''}</article>`;
    }).join('')}</div>`;
  }

  private stationHtml(s: Sim): string {
    const st = s.stations.get(this.stationId!)!;
    const z = STATION_SIZES[st.size];
    const n = s.waitingAt(st);
    const by = new Map<number, number>();
    for (const q of st.waiting) by.set(q.dest, (by.get(q.dest) ?? 0) + q.n);
    const lines = [...s.lines.values()].filter((l) => l.stops.includes(st.id));
    return `<h2>Estação</h2><input type="text" class="name big" data-rename="estacao" data-id="${st.id}" value="${esc(st.name)}" aria-label="Nome da estação" />
      <p>${z.name} de ${z.length} m${st.city !== null ? `, atende ${Math.round(st.cover * 100)}% de ${esc(s.world.cities[st.city].name)}` : ''}.</p>
      <div class="field"><span>Esperando: ${int(n)} de ${int(z.capacity)}</span><div class="meter ${n > z.capacity * 0.8 ? 'low' : ''}"><i style="width:${(n / z.capacity) * 100}%"></i></div></div>
      <table class="money">${[...by].sort((a, b) => b[1] - a[1]).slice(0, 8).map(([d, q]) => `<tr><td>para ${esc(s.world.cities[d].name)}</td><td>${int(q)}</td></tr>`).join('') || '<tr><td>Ninguém na plataforma agora</td><td></td></tr>'}</table>
      <small>${int(st.boarded)} embarques e ${int(st.arrived)} chegadas desde a abertura.</small>
      <h3>Linhas</h3><div class="chips">${lines.map((l) => `<span class="chip on" style="--c:${l.color}">${esc(l.name)}</span>`).join('') || '<small>Nenhuma linha para aqui ainda.</small>'}</div>
      <div class="row">${btn('station', 'Todas as cidades', 'ghost')}</div>`;
  }

  // --- Etiquetas no mundo --------------------------------------------------

  private clearTags(): void {
    this.labels.clear();
    this.floats = [];
    this.$('tags').innerHTML = '';
  }

  private tags(dt: number): void {
    const g = this.g;
    const s = g.sim!;
    const cam = g.cam.cam;
    const w = innerWidth;
    const h = innerHeight;
    const box = this.$('tags');
    box.hidden = g.mapOpen;
    box.classList.toggle('mute', g.tool !== 'nenhuma');
    if (g.mapOpen) return;
    const seen = new Set<string>();
    const inside = g.cam.mode === 'cabine' || g.cam.mode === 'passagem' || !!g.driven;
    const put = (key: string, x: number, y: number, z: number, cls: string, html: string, reach: number, act = ''): void => {
      V.set(x, y, z);
      const d = V.distanceTo(cam.position);
      if (d > reach) return;
      V.project(cam);
      if (V.z > 1 || Math.abs(V.x) > 1.1 || Math.abs(V.y) > 1.1) return;
      seen.add(key);
      let el = this.labels.get(key);
      if (!el) {
        el = document.createElement(act ? 'button' : 'div');
        this.labels.set(key, el);
        box.append(el);
      }
      if (el.className !== `tag ${cls}`) el.className = `tag ${cls}`;
      if (el.dataset.h !== html) {
        el.dataset.h = html;
        el.innerHTML = html;
        if (act) {
          el.dataset.act = act.split(':')[0];
          el.dataset.id = act.split(':')[1];
        }
      }
      el.style.transform = `translate(-50%,-100%) translate(${((V.x + 1) * w) / 2}px,${((1 - V.y) * h) / 2}px)`;
      el.style.zIndex = String(Math.max(1, 5000 - Math.round(d / 4)));
    };
    if (!inside) for (const c of s.world.cities) {
      const q = s.cities[c.id];
      put(`c${c.id}`, c.x, c.y + (c.tier >= 2 ? 130 : 52), c.z, `city t${c.tier} ${q.connected ? 'on' : ''}`, `<b>${esc(c.name)}</b><small>${int(q.pop / 1000)} mil hab.</small>`, 9000, `city:${c.id}`);
    }
    for (const st of s.stations.values()) {
      const n = s.waitingAt(st);
      const k = g.draft?.indexOf(st.id) ?? -1;
      put(`s${st.id}`, st.x, st.y + (st.size === 2 ? 22 : 13), st.z, `station ${k >= 0 ? 'on' : ''}`, `${k >= 0 ? `<i>${k + 1}</i>` : ''}<b>${esc(st.name)}</b><small>${int(n)} esperando</small>`, inside ? 900 : g.draft ? 9000 : 2400, g.draft ? `pick:${st.id}` : `station:${st.id}`);
    }
    if (!inside) for (const v of g.stage.trains.values()) if (v.group.visible) {
      const l = v.t.line !== null ? s.lines.get(v.t.line) : null;
      put(`t${v.t.id}`, v.pos.x, v.pos.y + 8, v.pos.z, 'train', `<i style="background:${l?.color ?? '#888'}"></i>${esc(v.t.name)}`, g.selected === v.t.id ? 4000 : 1500, `follow:${v.t.id}`);
    }
    for (const [k, el] of this.labels) if (!seen.has(k)) {
      el.remove();
      this.labels.delete(k);
    }
    this.floats = this.floats.filter((f) => {
      f.t += dt;
      if (f.t > 2.6) {
        f.el.remove();
        return false;
      }
      V.copy(f.p).project(cam);
      f.el.style.opacity = V.z > 1 ? '0' : String(Math.min(1, (2.6 - f.t) * 1.4));
      f.el.style.transform = `translate(-50%,-100%) translate(${((V.x + 1) * w) / 2}px,${((1 - V.y) * h) / 2 - f.t * 34}px)`;
      return true;
    });
  }
}
const V = new THREE.Vector3();
