// Interface em HTML/CSS. Lê o estado publicado pelo jogo e devolve ações.
// Valores que mudam o tempo todo são atualizados no lugar; os painéis só são
// remontados quando a sua estrutura muda, e nunca no meio de um gesto.

import { CAMERA_LABELS, CAMERA_ORDER } from '../render/cameras';
import { CARS, LIVERIES, LOCOS, MAX_CARS } from '../sim/catalog';
import { OBJECT_TYPES } from '../world/objects';
import { icon } from './icons';
import { MapView } from './map';
import './styles.css';
import type { Actions, Mode, Tool, ViewState } from './types';

const $ = <T extends HTMLElement>(id: string): T => document.getElementById(id) as T;
const esc = (s: string): string => s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]!);

const MODES: { id: Mode; label: string; icon: string }[] = [
  { id: 'conducao', label: 'Condução', icon: 'drive' },
  { id: 'mapa', label: 'Mapa', icon: 'map' },
  { id: 'oficina', label: 'Oficina', icon: 'build' },
];
const TOOLS: { id: Tool; label: string; icon: string }[] = [
  { id: 'selecionar', label: 'Selecionar', icon: 'select' },
  { id: 'trilho', label: 'Trilho', icon: 'track' },
  { id: 'desvio', label: 'Desvio', icon: 'turnout' },
  { id: 'relevo', label: 'Relevo', icon: 'terrain' },
  { id: 'cenario', label: 'Cenário', icon: 'scenery' },
];
const BRUSHES = [
  { id: 'elevar', label: 'Elevar' },
  { id: 'rebaixar', label: 'Rebaixar' },
  { id: 'nivelar', label: 'Nivelar' },
  { id: 'agua', label: 'Água' },
];

export class UI {
  readonly map = new MapView();
  private panel = $('panel');
  private panelKey = '';
  private busy = false;
  private pendingState: ViewState | null = null;
  private state: ViewState | null = null;
  private sliderHeld: string | null = null;
  private coachHandlers: { ok: () => void; skip: () => void } | null = null;

  constructor(private actions: Actions) {
    this.buildChrome();
    this.panel.addEventListener('pointerdown', () => {
      this.busy = true;
    });
    window.addEventListener('pointerup', () => {
      if (!this.busy) return;
      setTimeout(() => {
        this.busy = false;
        if (this.pendingState) this.render(this.pendingState);
      }, 60);
    });
    this.panel.addEventListener('click', (ev) => this.onPanelClick(ev));
    this.panel.addEventListener('input', (ev) => this.onPanelInput(ev));
    this.panel.addEventListener('change', (ev) => this.onPanelChange(ev));
    $('coach-ok').addEventListener('click', () => this.coachHandlers?.ok());
    $('coach-skip').addEventListener('click', () => this.coachHandlers?.skip());
    $('project-name').addEventListener('click', () => actions.rename());
    $('show-ui').addEventListener('click', () => actions.hideUi());
    // A dica flutua logo acima da barra de condução, qualquer que seja a altura dela.
    const transport = $('transport');
    new ResizeObserver(() => document.documentElement.style.setProperty('--tp-h', `${transport.offsetHeight}px`)).observe(transport);
  }

  // --- Estrutura fixa ---------------------------------------------------------

  private buildChrome(): void {
    const a = this.actions;
    const modes = $('modes');
    modes.innerHTML =
      MODES.map((m) => `<button class="mode-btn" data-mode="${m.id}" aria-pressed="false">${icon(m.icon)}<span>${m.label}</span></button>`).join('') +
      `<div class="mode-sep"></div>
       <button class="mode-btn" id="btn-camera" title="Trocar câmera (C)">${icon('camera')}<span id="lbl-camera">Órbita</span></button>
       <button class="mode-btn" id="btn-panel" aria-pressed="true" title="Mostrar ou recolher o painel">${icon('info')}<span>Painel</span></button>`;
    modes.querySelectorAll<HTMLButtonElement>('[data-mode]').forEach((b) => b.addEventListener('click', () => a.setMode(b.dataset.mode as Mode)));
    $('btn-camera').addEventListener('click', () => a.cycleCamera());
    // Em telas estreitas o painel vira uma gaveta recolhível; começa fechada para mostrar a maquete.
    const panelBtn = $('btn-panel');
    const setDrawer = (open: boolean): void => {
      this.panel.classList.toggle('collapsed', !open);
      panelBtn.setAttribute('aria-pressed', String(open));
    };
    if (window.matchMedia('(max-width: 880px)').matches) setDrawer(false);
    panelBtn.addEventListener('click', () => setDrawer(this.panel.classList.contains('collapsed')));

    const top = $('tools-top');
    top.innerHTML = `
      <button class="icon-btn" id="btn-time" title="Horário"></button>
      <button class="icon-btn" id="btn-sound" title="Som"></button>
      <button class="icon-btn" id="btn-photo" title="Fotografar a cena">${icon('photo')}<span class="lbl">Foto</span></button>
      <button class="icon-btn" id="btn-hide" title="Ocultar controles (F9)">${icon('hide')}</button>
      <button class="icon-btn" id="btn-settings" title="Preferências">${icon('gear')}</button>
      <button class="icon-btn" id="btn-full" title="Tela cheia">${icon('full')}</button>`;
    $('btn-time').addEventListener('click', () => a.toggleTime());
    $('btn-sound').addEventListener('click', () => a.toggleMute());
    $('btn-photo').addEventListener('click', () => a.photo());
    $('btn-hide').addEventListener('click', () => a.hideUi());
    $('btn-settings').addEventListener('click', () => a.openSettings());
    $('btn-full').addEventListener('click', () => a.fullscreen());

    const tp = $('transport');
    tp.innerHTML = `
      <div class="tp-group">
        <button class="play-btn pulse" id="btn-play"></button>
        <div class="seg" role="group" aria-label="Velocidade do tempo">
          <button data-scale="0.5">0,5×</button><button data-scale="1">1×</button><button data-scale="2">2×</button>
        </div>
      </div>
      <div class="tp-group" id="train-chips"></div>
      <div class="tp-group">
        <div class="gauge"><b id="g-speed">0</b><span id="g-unit">km/h</span></div>
      </div>
      <div class="tp-group tp-grow">
        <div class="levers">
          <div class="lever"><label for="rng-throttle">Regulador</label><input id="rng-throttle" type="range" min="0" max="100" step="1" /><output id="out-throttle">0%</output></div>
          <div class="lever brake"><label for="rng-brake">Freio</label><input id="rng-brake" type="range" min="0" max="100" step="1" /><output id="out-brake">0%</output></div>
        </div>
      </div>
      <div class="tp-group">
        <button class="cab-btn" id="btn-rev" title="Inverter o sentido (R)"></button>
        <button class="cab-btn" id="btn-horn" title="Apito (H)">${icon('horn')}<span>Apito</span></button>
        <button class="cab-btn" id="btn-bell" title="Sino (B)" aria-pressed="false">${icon('bell')}<span>Sino</span></button>
        <button class="cab-btn" id="btn-lights" title="Luzes (L)" aria-pressed="false">${icon('light')}<span>Luzes</span></button>
        <button class="cab-btn" id="btn-assist" title="Parada assistida (P)" aria-pressed="false">${icon('assist')}<span>Assistida</span></button>
      </div>
      <div class="tp-group">
        <div class="tp-status" id="tp-status"></div>
        <button class="cab-btn stop" id="btn-stop" title="Freio de emergência (X)" aria-pressed="false"></button>
      </div>`;
    $('btn-play').addEventListener('click', () => a.togglePause());
    tp.querySelectorAll<HTMLButtonElement>('[data-scale]').forEach((b) => b.addEventListener('click', () => a.setScale(Number(b.dataset.scale))));
    const bindRange = (id: string, fn: (v: number) => void): void => {
      const input = $<HTMLInputElement>(id);
      input.addEventListener('pointerdown', () => {
        this.sliderHeld = id;
      });
      input.addEventListener('input', () => {
        this.fill(input);
        fn(Number(input.value) / 100);
      });
      const release = (): void => {
        if (this.sliderHeld === id) this.sliderHeld = null;
      };
      input.addEventListener('pointerup', release);
      input.addEventListener('blur', release);
      // A barra de espaço deve pausar, não mexer no controle deslizante.
      input.addEventListener('keydown', (e) => {
        if (e.code === 'Space') e.preventDefault();
      });
    };
    bindRange('rng-throttle', (v) => a.setThrottle(v));
    bindRange('rng-brake', (v) => a.setBrake(v));
    $('btn-rev').addEventListener('click', () => a.toggleReverser());
    $('btn-horn').addEventListener('click', () => a.horn());
    $('btn-bell').addEventListener('click', () => a.toggleBell());
    $('btn-lights').addEventListener('click', () => a.toggleLights());
    $('btn-assist').addEventListener('click', () => a.toggleAssist());
    $('btn-stop').addEventListener('click', () => a.emergency());
  }

  private fill(input: HTMLInputElement): void {
    const min = Number(input.min || 0);
    const max = Number(input.max || 100);
    input.style.setProperty('--fill', `${((Number(input.value) - min) / (max - min)) * 100}%`);
  }

  // --- Atualização -----------------------------------------------------------

  render(s: ViewState): void {
    this.state = s;
    const t = s.trains.find((x) => x.id === s.activeId) ?? s.trains[0];
    document.querySelectorAll<HTMLButtonElement>('#modes [data-mode]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.mode === s.mode)));
    $('lbl-camera').textContent = CAMERA_LABELS[s.camera];
    $('project-name').textContent = s.projectName;
    const save = $('save-state');
    if (save.dataset.text !== s.save.text) {
      save.dataset.text = s.save.text;
      save.dataset.state = s.save.state;
      save.innerHTML = `${icon(s.save.state === 'falha' ? 'warn' : s.save.state === 'salvo' ? 'check' : 'save')}<span>${esc(s.save.text)}</span>`;
    }
    this.setHtml('btn-time', `${icon(s.time === 'dia' ? 'sun' : 'dusk')}<span class="lbl">${s.time === 'dia' ? 'Dia' : 'Entardecer'}</span>`);
    this.setHtml('btn-sound', icon(s.muted ? 'mute' : 'sound'));
    $('btn-sound').setAttribute('aria-label', s.muted ? 'Ligar o som' : 'Silenciar');

    // Barra de condução.
    const inBuild = s.mode === 'oficina';
    const play = $('btn-play');
    this.setHtml(
      'btn-play',
      inBuild
        ? `${icon('lock')}<span>Tempo parado</span>`
        : s.paused
          ? `${icon('play')}<span>${s.everStarted ? 'Continuar' : 'Iniciar'}</span>`
          : `${icon('pause')}<span>Pausar</span>`,
    );
    play.classList.toggle('pulse', !s.everStarted && !inBuild);
    (play as HTMLButtonElement).disabled = inBuild;
    document.querySelectorAll<HTMLButtonElement>('#transport [data-scale]').forEach((b) => b.setAttribute('aria-pressed', String(Number(b.dataset.scale) === s.scale)));

    const chipsKey = s.trains.map((x) => `${x.id}:${x.name}:${x.locoName}:${x.cars.length}`).join('|') + s.activeId;
    const chips = $('train-chips');
    if (chips.dataset.key !== chipsKey) {
      chips.dataset.key = chipsKey;
      chips.innerHTML = s.trains
        .map(
          (x) =>
            `<button class="train-chip" data-train="${x.id}" aria-pressed="${x.id === s.activeId}" title="Selecionar trem (Tab)"><i>${x.index}</i><span>${esc(x.name)}<small>${esc(x.locoName)} · ${x.cars.length} ${x.cars.length === 1 ? 'carro' : 'carros'}</small></span></button>`,
        )
        .join('');
      chips.querySelectorAll<HTMLButtonElement>('[data-train]').forEach((b) => b.addEventListener('click', () => this.actions.selectTrain(b.dataset.train!)));
    }

    if (t) {
      const factor = s.units === 'mph' ? 2.236936 : 3.6;
      $('g-speed').textContent = String(Math.round(t.speed * factor));
      $('g-unit').textContent = s.units === 'mph' ? 'mph' : 'km/h';
      const thr = $<HTMLInputElement>('rng-throttle');
      const brk = $<HTMLInputElement>('rng-brake');
      if (this.sliderHeld !== 'rng-throttle') thr.value = String(Math.round(t.throttle * 100));
      if (this.sliderHeld !== 'rng-brake') brk.value = String(Math.round(t.brake * 100));
      this.fill(thr);
      this.fill(brk);
      thr.disabled = t.emergency || inBuild;
      brk.disabled = t.emergency || inBuild;
      $('out-throttle').textContent = `${Math.round(t.throttle * 100)}%`;
      $('out-brake').textContent = `${Math.round(t.brake * 100)}%`;
      this.setHtml('btn-rev', `${icon(t.reverser > 0 ? 'forward' : 'reverse')}<span>${t.reverser > 0 ? 'Frente' : 'Ré'}</span>`);
      $('btn-bell').setAttribute('aria-pressed', String(t.bell));
      $('btn-lights').setAttribute('aria-pressed', String(t.lights));
      $('btn-assist').setAttribute('aria-pressed', String(t.assist));
      const stop = $('btn-stop');
      stop.setAttribute('aria-pressed', String(t.emergency));
      this.setHtml('btn-stop', `${icon('stop')}<span>${t.emergency ? (t.speed < 0.02 ? 'Rearmar' : 'Parando') : 'Emergência'}</span>`);
      const status = t.emergency
        ? `<b>Emergência</b>${t.speed < 0.02 ? 'Aperte Rearmar para soltar o freio.' : 'Freio aplicado até parar.'}`
        : t.brake > 0 && t.throttle > 0
          ? '<b>Freio aplicado</b>A tração fica cortada enquanto houver freio.'
          : t.assist
            ? `<b>Parada assistida</b>${esc(t.assistText)}`
            : `<b>${esc(t.lineName)}</b>${t.laps} ${t.laps === 1 ? 'volta' : 'voltas'}`;
      this.setHtml('tp-status', status);
      for (const id of ['btn-rev', 'btn-horn', 'btn-bell', 'btn-lights', 'btn-assist', 'btn-stop']) ($(id) as HTMLButtonElement).disabled = inBuild;
    }

    // Painel da tarefa.
    this.panel.dataset.mode = s.mode;
    const { key, html, live } = this.panelContent(s);
    if (key !== this.panelKey) {
      if (this.busy) {
        this.pendingState = s;
      } else {
        this.pendingState = null;
        this.panelKey = key;
        const focus = document.activeElement instanceof HTMLElement && this.panel.contains(document.activeElement) ? this.focusKey(document.activeElement) : null;
        const scroll = this.panel.scrollTop;
        this.panel.innerHTML = html;
        const mount = this.panel.querySelector('[data-mount="map"]');
        if (mount) mount.replaceWith(this.map.root);
        this.panel.querySelectorAll<HTMLInputElement>('input[type="range"]').forEach((r) => this.fill(r));
        this.panel.scrollTop = scroll;
        if (focus) this.panel.querySelector<HTMLElement>(focus)?.focus();
      }
    }
    for (const [k, v] of Object.entries(live)) {
      const node = this.panel.querySelector<HTMLElement>(`[data-live="${k}"]`);
      if (node && node.textContent !== v) node.textContent = v;
    }
  }

  private focusKey(node: HTMLElement): string | null {
    const act = node.dataset.act;
    if (!act) return node.id ? `#${node.id}` : null;
    return `[data-act="${act}"]${node.dataset.arg !== undefined ? `[data-arg="${node.dataset.arg}"]` : ''}`;
  }

  private setHtml(id: string, html: string): void {
    const node = $(id);
    if (node.dataset.html !== html) {
      node.dataset.html = html;
      node.innerHTML = html;
    }
  }

  // --- Painéis ---------------------------------------------------------------

  private panelContent(s: ViewState): { key: string; html: string; live: Record<string, string> } {
    const t = s.trains.find((x) => x.id === s.activeId) ?? s.trains[0];
    const live: Record<string, string> = {};
    const fmtDist = (m: number): string => (m >= 1000 ? `${(m / 1000).toFixed(1).replace('.', ',')} km` : `${Math.round(m)} m`);
    live.nextDist = s.next ? fmtDist(s.next.dist) : '—';
    live.nextLabel = s.next ? s.next.label : 'Via livre à frente';
    if (t) {
      const factor = s.units === 'mph' ? 2.236936 : 3.6;
      live.fSpeed = `${Math.round(t.speed * factor)} ${s.units === 'mph' ? 'mph' : 'km/h'}`;
      live.fLaps = String(t.laps);
      live.fDist = `${Math.round(t.lineDist)} / ${Math.round(t.lineLength)} m`;
      live.fOdo = fmtDist(t.odometer);
      live.fSense = t.reverser > 0 ? 'Para a frente' : 'Ré';
      live.assist = t.assist ? t.assistText : 'Desligada';
    }

    const switches = s.switches.length
      ? s.switches
          .map(
            (w) => `<div class="switch-item">
              <div><b>${esc(w.name)}</b>
                <span class="${w.locked ? 'locked' : ''}">${
                  w.locked
                    ? `${icon('lock')}Bloqueada por ${esc(w.locked)}`
                    : w.state === 1
                      ? `${icon('turnout')}Desviada — entra no desvio`
                      : `${icon('forward')}Reta — segue pela linha`
                }</span></div>
              <button class="btn small ghost" data-act="toggleSwitch" data-arg="${w.id}">Mudar</button>
            </div>`,
          )
          .join('')
      : '<p class="note">Esta maquete ainda não tem desvios. Crie um na Oficina.</p>';

    if (s.mode === 'conducao') {
      const card = `<div class="card"><h3>${esc(s.card.title)}</h3>
        <ol class="steps">${s.card.steps.map((st, i) => `<li class="${st.state}"><i>${st.state === 'feito' ? '✓' : i + 1}</i><span>${esc(st.text)}</span></li>`).join('')}</ol>
        ${s.card.done ? '<button class="btn small ghost" data-act="resetCard">Repetir o cartão</button>' : ''}</div>`;
      const cams = CAMERA_ORDER.map((c) => `<button class="btn small ghost" data-act="setCamera" data-arg="${c}" aria-pressed="${s.camera === c}">${CAMERA_LABELS[c]}</button>`).join('');
      const html = `
        <section class="sec"><h2>Cartão de operação <small>opcional</small></h2>${card}</section>
        <section class="sec"><h2>A seguir</h2>
          <p class="strong"><span data-live="nextLabel"></span> · <b data-live="nextDist"></b></p>
          <p>Parada assistida: <span data-live="assist"></span></p></section>
        <section class="sec"><h2>Desvios</h2>${switches}</section>
        <section class="sec"><h2>Câmera <small>C alterna</small></h2><div class="grid3">${cams}</div></section>
        <section class="sec"><h2>Atalhos</h2>
          <p class="note"><kbd>W</kbd>/<kbd>S</kbd> regulador · <kbd>D</kbd>/<kbd>A</kbd> freio · <kbd>R</kbd> inverter · <kbd>X</kbd> emergência · <kbd>Espaço</kbd> pausa · <kbd>Tab</kbd> trocar trem · <kbd>H</kbd> apito · <kbd>P</kbd> assistida · <kbd>V</kbd> mapa</p></section>`;
      return { key: `c|${JSON.stringify([s.card, s.switches, s.camera])}`, html, live };
    }

    if (s.mode === 'mapa') {
      const personal = s.stops.filter((x) => x.kind === 'parada');
      const html = `
        <section class="sec"><h2>Mapa <small>mesma rede do mundo 3D</small></h2>
          <div data-mount="map"></div>
          <div class="map-legend">
            <span><svg viewBox="0 0 14 14"><rect x="2" y="2" width="10" height="10" rx="2" fill="#174e4c"/></svg>Estação</span>
            <span><svg viewBox="0 0 14 14"><path d="M7 1l6 6-6 6-6-6z" fill="#7a1f2b"/></svg>Parada sua</span>
            <span><svg viewBox="0 0 14 14"><path d="M7 2l5 10H2z" fill="#f4ead0" stroke="#174e4c" stroke-width="1.5"/></svg>Agulha</span>
            <span><svg viewBox="0 0 14 14"><path d="M1 7h12" stroke="#e0a030" stroke-width="4" stroke-linecap="round"/></svg>Caminho previsto</span>
          </div>
          <p class="note">Toque na via para criar uma parada de 8 s. Toque num losango para removê-la.</p></section>
        <section class="sec"><h2>${t ? esc(t.name) : 'Trem'}</h2>
          <div class="facts">
            <div>Sentido<b data-live="fSense"></b></div><div>Velocidade<b data-live="fSpeed"></b></div>
            <div>Voltas<b data-live="fLaps"></b></div><div>No circuito<b data-live="fDist"></b></div>
            <div>Percorrido<b data-live="fOdo"></b></div><div>A seguir<b><span data-live="nextLabel"></span> · <span data-live="nextDist"></span></b></div>
          </div></section>
        <section class="sec"><h2>Desvios</h2>${switches}</section>
        ${
          personal.length
            ? `<section class="sec"><h2>Suas paradas</h2>${personal
                .map((p) => `<div class="switch-item"><div><b>${esc(p.name)}</b><span>Espera de 8 s</span></div><button class="btn small ghost" data-act="removeStop" data-arg="${p.id}">${icon('trash')}Remover</button></div>`)
                .join('')}</section>`
            : ''
        }`;
      return { key: `m|${JSON.stringify([s.switches, s.stops, t?.name])}`, html, live };
    }

    // Oficina
    const e = s.editor;
    const tabs = TOOLS.map((x) => `<button class="btn ghost" data-act="setTool" data-arg="${x.id}" aria-pressed="${e.tool === x.id}">${icon(x.icon)}<span>${x.label}</span></button>`).join('');
    const issues = e.issues.map((i) => `<p class="issue">${icon('warn')}<span>${esc(i)}</span></p>`).join('');
    let opts = '';
    if (e.tool === 'selecionar') {
      opts = e.selection
        ? `<p class="strong">${esc(e.selection.label)}</p><p class="note">${esc(e.selection.detail)}</p>
           <div class="grid2">
             <button class="btn small ghost" data-act="rotateSelection" data-arg="-1">${icon('rotate')}Girar (Q)</button>
             <button class="btn small ghost" data-act="rotateSelection" data-arg="1">${icon('rotate')}Girar (E)</button>
             <button class="btn small ghost" data-act="scaleSelection" data-arg="-1">${icon('minus')}Menor</button>
             <button class="btn small ghost" data-act="scaleSelection" data-arg="1">${icon('plus')}Maior</button>
             <button class="btn small ghost" data-act="duplicateSelection">${icon('copy')}Duplicar</button>
             <button class="btn small danger" data-act="deleteSelection">${icon('trash')}Excluir</button>
           </div>`
        : '<p class="note">Clique numa peça para selecionar. Arraste pela base para mover; <kbd>Q</kbd>/<kbd>E</kbd> giram, <kbd>Del</kbd> exclui, <kbd>Esc</kbd> cancela o gesto.</p>';
    } else if (e.tool === 'trilho') {
      const sel =
        e.selection?.kind === 'ponto'
          ? `<p class="strong">${esc(e.selection.label)}</p><p class="note">${esc(e.selection.detail)}</p>
             <div class="grid2">
               <button class="btn small ghost" data-act="raisePoint" data-arg="1">${icon('plus')}Subir 0,5 m</button>
               <button class="btn small ghost" data-act="raisePoint" data-arg="-1">${icon('minus')}Descer 0,5 m</button>
               <button class="btn small danger" data-act="deleteSelection">${icon('trash')}Remover ponto</button>
             </div>`
          : '';
      opts = e.drawing
        ? `<p class="strong">Novo circuito: ${e.drawPoints} ${e.drawPoints === 1 ? 'ponto' : 'pontos'}</p>
           <p class="note">Clique no chão para marcar pontos. Com quatro ou mais, clique no primeiro ponto para fechar. <kbd>Esc</kbd> cancela.</p>
           <button class="btn small ghost block" data-act="cancelDrawing">Cancelar desenho</button>`
        : `<p class="note">Arraste um ponto para remodelar a curva. Clique na linha para inserir um ponto. O raio mínimo é de 30 m e a rampa máxima, 4%.</p>
           ${sel}
           <button class="btn small block" data-act="startDrawing">${icon('plus')}Novo circuito</button>
           <div style="height:8px"></div>
           ${e.lines
             .map(
               (l) =>
                 `<div class="switch-item"><div><b>${esc(l.name)}</b><span>${Math.round(l.length)} m${l.train ? ` · ${esc(l.train)}` : ' · sem trem'}</span></div>${
                   e.lines.length > 1 ? `<button class="btn small ghost" data-act="removeLine" data-arg="${l.id}" title="Remover circuito">${icon('trash')}</button>` : ''
                 }</div>`,
             )
             .join('')}`;
    } else if (e.tool === 'desvio') {
      const min = e.turnout.kind === 'passagem' ? 90 : 60;
      const max = e.turnout.kind === 'passagem' ? 320 : 260;
      const sel =
        e.selection?.kind === 'desvio'
          ? `<p class="strong">${esc(e.selection.label)}</p><p class="note">${esc(e.selection.detail)}</p><button class="btn small danger block" data-act="deleteSelection">${icon('trash')}Remover desvio</button><div style="height:8px"></div>`
          : '';
      opts = `${sel}
        <div class="grid2">
          <button class="btn small ghost" data-act="turnoutKind" data-arg="ramal" aria-pressed="${e.turnout.kind === 'ramal'}">Ramal com batente</button>
          <button class="btn small ghost" data-act="turnoutKind" data-arg="passagem" aria-pressed="${e.turnout.kind === 'passagem'}">Passagem com retorno</button>
          <button class="btn small ghost" data-act="turnoutSide" data-arg="1" aria-pressed="${e.turnout.side === 1}">Lado esquerdo</button>
          <button class="btn small ghost" data-act="turnoutSide" data-arg="-1" aria-pressed="${e.turnout.side === -1}">Lado direito</button>
        </div>
        <div class="row"><label for="rng-tlen">Comprimento</label><input id="rng-tlen" type="range" min="${min}" max="${max}" step="5" value="${e.turnout.length}" data-act="turnoutLength" data-unit=" m"/><output>${e.turnout.length} m</output></div>
        <p class="note">Passe o cursor sobre a linha para ver agulhas e batente antes de aplicar; clique para criar. O lado vale para o sentido crescente da linha.</p>
        ${e.turnouts.map((x) => `<div class="switch-item"><div><b>${esc(x.name)}</b><span>${x.kind === 'ramal' ? 'Ramal terminal' : 'Via de passagem'}</span></div></div>`).join('')}`;
    } else if (e.tool === 'relevo') {
      opts = `<div class="grid2">${BRUSHES.map((b) => `<button class="btn small ghost" data-act="brushKind" data-arg="${b.id}" aria-pressed="${e.brush.kind === b.id}">${b.label}</button>`).join('')}</div>
        <div class="row"><label for="rng-brad">Raio</label><input id="rng-brad" type="range" min="4" max="40" step="1" value="${e.brush.radius}" data-act="brushRadius" data-unit=" m"/><output>${e.brush.radius} m</output></div>
        <div class="row"><label for="rng-bstr">Força</label><input id="rng-bstr" type="range" min="10" max="100" step="5" value="${Math.round(e.brush.strength * 100)}" data-act="brushStrength" data-unit="%"/><output>${Math.round(e.brush.strength * 100)}%</output></div>
        <p class="note">Arraste sobre o relevo. <kbd>Shift</kbd>+roda ajusta o raio. Nivelar usa a altura do ponto onde o gesto começa. O leito da via é preservado; sobre água a via ganha ponte.</p>`;
    } else {
      const groups = ['Edificações', 'Vegetação', 'Detalhes'] as const;
      opts =
        groups
          .map(
            (g) =>
              `<p class="note" style="margin-bottom:4px">${g}</p><div class="piece-grid">${OBJECT_TYPES.filter((o) => o.group === g)
                .map((o) => `<button class="btn ghost" data-act="objectType" data-arg="${o.id}" aria-pressed="${e.objectType === o.id}">${esc(o.name)}</button>`)
                .join('')}</div>`,
          )
          .join('') +
        `<p class="note">Clique para colocar; arraste para distribuir cópias em série. <kbd>Q</kbd>/<kbd>E</kbd> giram a prévia. ${e.objects} peças na maquete.</p>
         <div class="row"><label for="rng-forest">Mata</label><input id="rng-forest" type="range" min="0" max="100" step="5" value="${Math.round(e.forest * 100)}" data-act="forest" data-unit="%"/><output>${Math.round(e.forest * 100)}%</output></div>`;
    }

    const fleet = s.trains
      .map((x) => {
        const locos = Object.values(LOCOS).map((l) => `<option value="${l.id}" ${l.id === x.loco ? 'selected' : ''}>${esc(l.name)}</option>`).join('');
        const liveries = LIVERIES.map((l) => `<option value="${l.id}" ${l.id === x.livery ? 'selected' : ''}>${esc(l.name)}</option>`).join('');
        const lines = e.lines.map((l) => `<option value="${l.id}" ${l.id === x.lineId ? 'selected' : ''} ${l.train && l.id !== x.lineId ? 'disabled' : ''}>${esc(l.name)}</option>`).join('');
        const cars = Object.values(CARS).map((c) => `<option value="${c.id}">${esc(c.name)}</option>`).join('');
        return `<div class="card" style="margin-bottom:8px"><h3>${x.index} · ${esc(x.name)}</h3>
          <div class="row"><label>Locomotiva</label><select data-act="setLoco" data-arg="${x.id}">${locos}</select></div>
          <div class="row"><label>Pintura</label><select data-act="setLivery" data-arg="${x.id}">${liveries}</select></div>
          <div class="row"><label>Via</label><select data-act="assignLine" data-arg="${x.id}">${lines}</select></div>
          <div class="row"><label>${x.cars.length} ${x.cars.length === 1 ? 'carro' : 'carros'}</label><select id="car-${x.id}">${cars}</select></div>
          <div class="grid2">
            <button class="btn small ghost" data-act="addCar" data-arg="${x.id}" ${x.cars.length >= MAX_CARS ? 'disabled' : ''}>${icon('plus')}Engatar</button>
            <button class="btn small ghost" data-act="removeCar" data-arg="${x.id}" ${x.cars.length === 0 ? 'disabled' : ''}>${icon('minus')}Desengatar</button>
          </div>
          <p class="note">Composição com ${Math.round(x.length)} m.</p></div>`;
      })
      .join('');

    const html = `
      <section class="sec"><h2>Oficina <small>tempo congelado</small></h2>
        <div class="tool-tabs">${tabs}</div>
        <div class="grid2" style="margin-top:8px">
          <button class="btn small ghost" data-act="undo" ${e.undo ? '' : 'disabled'} title="${e.undo ? `Desfazer: ${esc(e.undo)}` : 'Nada para desfazer'}">${icon('undo')}Desfazer</button>
          <button class="btn small ghost" data-act="redo" ${e.redo ? '' : 'disabled'} title="${e.redo ? `Refazer: ${esc(e.redo)}` : 'Nada para refazer'}">${icon('redo')}Refazer</button>
        </div>
        ${issues}
        ${e.hint ? `<p class="note">${esc(e.hint)}</p>` : ''}
      </section>
      <section class="sec"><h2>${TOOLS.find((x) => x.id === e.tool)!.label}</h2>${opts}</section>
      <section class="sec"><h2>Frota</h2>${fleet}</section>
      <section class="sec"><h2>Arquivos</h2>
        <p class="note">${esc(s.save.text)}. O projeto fica neste navegador; exporte para guardar uma cópia fora dele.</p>
        <div class="grid2">
          <button class="btn small ghost" data-act="newProject">${icon('file')}Nova maquete</button>
          <button class="btn small ghost" data-act="duplicateProject">${icon('copy')}Duplicar</button>
          <button class="btn small ghost" data-act="importProject">Importar JSON</button>
          <button class="btn small ghost" data-act="exportProject">Exportar JSON</button>
          <button class="btn small ghost" data-act="restoreInitial">Restaurar inicial</button>
          <button class="btn small ghost" data-act="openBackups">Cópias guardadas</button>
        </div></section>`;
    return {
      key: `o|${JSON.stringify([e, s.save.text, s.trains.map((x) => [x.id, x.loco, x.livery, x.lineId, x.cars.length, Math.round(x.length)])])}`,
      html,
      live,
    };
  }

  private onPanelClick(ev: Event): void {
    const btn = (ev.target as HTMLElement).closest<HTMLElement>('button[data-act]');
    if (!btn || (btn as HTMLButtonElement).disabled) return;
    const a = this.actions;
    const arg = btn.dataset.arg ?? '';
    switch (btn.dataset.act) {
      case 'toggleSwitch': return a.toggleSwitch(arg);
      case 'setCamera': return a.setCamera(arg as never);
      case 'resetCard': return a.resetCard();
      case 'removeStop': return a.removeStop(arg);
      case 'setTool': return a.setTool(arg as Tool);
      case 'undo': return a.undo();
      case 'redo': return a.redo();
      case 'rotateSelection': return a.rotateSelection(Number(arg) as 1 | -1);
      case 'scaleSelection': return a.scaleSelection(Number(arg) as 1 | -1);
      case 'duplicateSelection': return a.duplicateSelection();
      case 'deleteSelection': return a.deleteSelection();
      case 'raisePoint': return a.raisePoint(Number(arg) as 1 | -1);
      case 'startDrawing': return a.startDrawing();
      case 'cancelDrawing': return a.cancelDrawing();
      case 'removeLine': return a.removeLine(arg);
      case 'turnoutKind': return a.setTurnout({ kind: arg as 'ramal' | 'passagem' });
      case 'turnoutSide': return a.setTurnout({ side: Number(arg) as 1 | -1 });
      case 'brushKind': return a.setBrush({ kind: arg as never });
      case 'objectType': return a.setObjectType(arg);
      case 'addCar': return a.addCar(arg, (document.getElementById(`car-${arg}`) as HTMLSelectElement | null)?.value ?? 'passageiros');
      case 'removeCar': return a.removeCar(arg);
      case 'newProject': return a.newProject();
      case 'duplicateProject': return a.duplicateProject();
      case 'importProject': return a.importProject();
      case 'exportProject': return a.exportProject();
      case 'restoreInitial': return a.restoreInitial();
      case 'openBackups': return a.openBackups();
    }
  }

  private onPanelInput(ev: Event): void {
    const input = ev.target as HTMLInputElement;
    if (input.type !== 'range' || !input.dataset.act) return;
    this.fill(input);
    const v = Number(input.value);
    const out = input.parentElement?.querySelector('output');
    if (out) out.textContent = `${v}${input.dataset.unit ?? ''}`;
    const a = this.actions;
    switch (input.dataset.act) {
      case 'turnoutLength': return a.setTurnout({ length: v });
      case 'brushRadius': return a.setBrush({ radius: v });
      case 'brushStrength': return a.setBrush({ strength: v / 100 });
    }
  }

  private onPanelChange(ev: Event): void {
    const node = ev.target as HTMLInputElement | HTMLSelectElement;
    const act = node.dataset.act;
    const arg = node.dataset.arg ?? '';
    const a = this.actions;
    if (act === 'forest') a.setForest(Number(node.value) / 100);
    else if (act === 'setLoco') a.setLoco(arg, node.value);
    else if (act === 'setLivery') a.setLivery(arg, node.value);
    else if (act === 'assignLine') a.assignLine(arg, node.value);
  }

  // --- Avisos, dicas e diálogos ------------------------------------------------

  toast(text: string, tone: 'info' | 'aviso' | 'erro' | 'ok' = 'info', ms = 4600): void {
    const box = $('toasts');
    const last = box.lastElementChild as HTMLElement | null;
    if (last && last.dataset.text === text) return;
    const node = document.createElement('div');
    node.className = `toast ${tone}`;
    node.dataset.text = text;
    node.innerHTML = `${icon(tone === 'ok' ? 'check' : tone === 'info' ? 'info' : 'warn')}<span>${esc(text)}</span>`;
    box.appendChild(node);
    while (box.children.length > 3) box.firstElementChild!.remove();
    setTimeout(() => {
      node.classList.add('out');
      setTimeout(() => node.remove(), 320);
    }, ms);
  }

  coach(text: string | null, handlers?: { ok: () => void; skip: () => void }): void {
    const box = $('coach');
    if (!text) {
      box.hidden = true;
      return;
    }
    $('coach-text').innerHTML = text;
    this.coachHandlers = handlers ?? null;
    box.hidden = false;
  }

  setLoading(done: number, total: number, text?: string): void {
    $('loading-bar').style.width = `${Math.round((done / Math.max(total, 1)) * 100)}%`;
    if (text) $('loading-text').textContent = text;
  }
  hideLoading(): void {
    $('loading').classList.add('done');
    setTimeout(() => $('loading').remove(), 700);
  }

  setHidden(hidden: boolean): void {
    $('ui').classList.toggle('hidden', hidden);
    $('show-ui').hidden = !hidden;
    if (hidden) $('coach').hidden = true;
  }

  perf(text: string | null): void {
    const node = $('perf');
    node.hidden = text === null;
    if (text !== null) node.textContent = text;
  }

  private open(html: string): HTMLDialogElement {
    const dlg = $<HTMLDialogElement>('dialog');
    dlg.innerHTML = `<div class="dlg">${html}</div>`;
    if (!dlg.open) dlg.showModal();
    return dlg;
  }

  confirm(title: string, text: string, okLabel: string, danger = false): Promise<boolean> {
    return new Promise((resolve) => {
      const dlg = this.open(`<h2>${esc(title)}</h2><p>${esc(text)}</p>
        <div class="dlg-actions"><button class="btn ghost" data-r="0">Cancelar</button><button class="btn ${danger ? 'danger' : ''}" data-r="1">${esc(okLabel)}</button></div>`);
      const done = (v: boolean): void => {
        dlg.close();
        dlg.onclose = null;
        resolve(v);
      };
      dlg.querySelectorAll<HTMLButtonElement>('[data-r]').forEach((b) => b.addEventListener('click', () => done(b.dataset.r === '1')));
      dlg.onclose = () => resolve(false);
    });
  }

  prompt(title: string, label: string, value: string): Promise<string | null> {
    return new Promise((resolve) => {
      const dlg = this.open(`<h2>${esc(title)}</h2>
        <div class="row"><label for="dlg-in">${esc(label)}</label><input id="dlg-in" type="text" maxlength="60" value="${esc(value)}"/></div>
        <div class="dlg-actions"><button class="btn ghost" data-r="0">Cancelar</button><button class="btn" data-r="1">Salvar</button></div>`);
      const input = dlg.querySelector<HTMLInputElement>('#dlg-in')!;
      input.select();
      const done = (ok: boolean): void => {
        const v = input.value.trim();
        dlg.onclose = null;
        dlg.close();
        resolve(ok && v ? v : null);
      };
      input.addEventListener('keydown', (e) => {
        if (e.key === 'Enter') done(true);
      });
      dlg.querySelectorAll<HTMLButtonElement>('[data-r]').forEach((b) => b.addEventListener('click', () => done(b.dataset.r === '1')));
      dlg.onclose = () => resolve(null);
    });
  }

  /** Lista de escolha (cópias guardadas). Devolve a chave escolhida ou null. */
  choose(title: string, text: string, items: { key: string; label: string; detail: string }[]): Promise<string | null> {
    return new Promise((resolve) => {
      const list = items.length
        ? `<ul>${items.map((i) => `<li><span><b>${esc(i.label)}</b><br/>${esc(i.detail)}</span><button class="btn small" data-key="${esc(i.key)}">Abrir</button></li>`).join('')}</ul>`
        : '<p>Nenhuma cópia guardada ainda. Elas são criadas antes de restaurar, importar ou começar outra maquete.</p>';
      const dlg = this.open(`<h2>${esc(title)}</h2><p>${esc(text)}</p>${list}<div class="dlg-actions"><button class="btn ghost" data-r="0">Fechar</button></div>`);
      const done = (v: string | null): void => {
        dlg.onclose = null;
        dlg.close();
        resolve(v);
      };
      dlg.querySelectorAll<HTMLButtonElement>('[data-key]').forEach((b) => b.addEventListener('click', () => done(b.dataset.key!)));
      dlg.querySelector<HTMLButtonElement>('[data-r]')!.addEventListener('click', () => done(null));
      dlg.onclose = () => resolve(null);
    });
  }

  settings(s: ViewState): void {
    const a = this.actions;
    const check = (key: string, label: string, on: boolean): string =>
      `<div class="row"><label for="set-${key}" style="min-width:0;flex:1">${label}</label><input id="set-${key}" type="checkbox" data-set="${key}" ${on ? 'checked' : ''} style="width:22px;height:22px"/></div>`;
    const dlg = this.open(`<h2>Preferências</h2>
      <div class="row"><label for="set-quality">Qualidade</label><select id="set-quality" data-set="quality">
        ${[['economica', 'Econômica'], ['equilibrada', 'Equilibrada'], ['alta', 'Alta']].map(([v, l]) => `<option value="${v}" ${s.settings.quality === v ? 'selected' : ''}>${l}</option>`).join('')}</select></div>
      <div class="row"><label for="set-units">Unidades</label><select id="set-units" data-set="units">
        <option value="kmh" ${s.units === 'kmh' ? 'selected' : ''}>km/h</option><option value="mph" ${s.units === 'mph' ? 'selected' : ''}>mph</option></select></div>
      ${check('dof', 'Foco seletivo (efeito de miniatura)', s.settings.dof)}
      ${check('shadows', 'Sombras', s.settings.shadows)}
      ${check('reducedMotion', 'Movimento reduzido (sem transições de câmera)', s.settings.reducedMotion)}
      ${check('perf', 'Medidor de quadros', s.settings.perf)}
      <p>O foco seletivo é desligado na cabine e na Oficina para manter a leitura.</p>
      <div class="dlg-actions"><button class="btn" data-r="1">Fechar</button></div>`);
    dlg.querySelectorAll<HTMLInputElement | HTMLSelectElement>('[data-set]').forEach((node) =>
      node.addEventListener('change', () => {
        const key = node.dataset.set as 'quality';
        a.setSetting(key, node instanceof HTMLInputElement && node.type === 'checkbox' ? node.checked : node.value);
      }),
    );
    dlg.querySelector<HTMLButtonElement>('[data-r]')!.addEventListener('click', () => dlg.close());
  }

  get current(): ViewState | null {
    return this.state;
  }
}
