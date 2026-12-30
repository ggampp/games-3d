import { clamp, lerp, quatYPR, Rng, rotate, smooth, type Quat, type V3 } from '../core/util.ts';
import type { Cidade } from '../city/cidade.ts';
import { Dano } from '../crash/dano.ts';
import { molde } from '../crash/forma.ts';
import { TODOS } from '../drive/carros.ts';
import { reais } from '../missions/motor.ts';
import type { Palco } from '../render/palco.ts';
import type { Som } from '../audio/som.ts';
import { aparelho, noApp } from '../core/aparelho.ts';
import { botao, el } from '../ui/tela.ts';
import { choquesAte, leQuadro, type Fita, type Pose } from './fita.ts';

export type CamReplay = 'auto' | 'orbita' | 'livre' | 'pista' | 'roda' | 'capo' | 'atingido';
const NOMES: Record<CamReplay, string> = { auto: 'Automática', orbita: 'Órbita', livre: 'Livre', pista: 'Beira da pista', roda: 'Na roda', capo: 'No capô', atingido: 'Carro atingido' };

/** Sala de replay: vai e volta no tempo, troca de câmera e grava vídeo. */
export class Cabine {
  q = 0; vel = 1; tocando = true; cam: CamReplay = 'auto';
  raiz = el('div', 'replay'); private placar = el('div', 'placar');
  private cache = new Map<number, Map<number, Pose>>(); private danos = new Map<number, Dano>(); private feitos = -1; private giros = new Map<number, number>();
  private ang = 0.6; private elev = 0.32; private dist = 9; private livre: V3 | null = null; private arrasta: { x: number; y: number } | null = null;
  private bola = el('b'); private bToca!: HTMLButtonElement; private bCams = new Map<CamReplay, HTMLButtonElement>(); private bVel = new Map<number, HTMLButtonElement>();
  private gravando: MediaRecorder | null = null; private bGrava!: HTMLButtonElement;
  private atingido: number; private teclas = new Set<string>(); private fim = new AbortController();
  private pistas: V3[] = [];
  readonly f: Fita; readonly sai: () => void; private pal: Palco; private cid: Cidade; private som: Som;

  constructor(pai: HTMLElement, f: Fita, pal: Palco, cid: Cidade, som: Som, sai: () => void, favorita: (() => void) | null) {
    this.f = f; this.sai = sai; this.pal = pal; this.cid = cid; this.som = som;
    // Quem levou o choque logo depois da batida.
    this.atingido = f.marcas.find((m) => m.q >= f.batida - 2 && m.e.t === 'choque' && (m.e.id & 0xffff) !== f.foco)?.e.t === 'choque' ? ((f.marcas.find((m) => m.q >= f.batida - 2 && m.e.t === 'choque' && (m.e.id & 0xffff) !== f.foco)!.e as { id: number }).id & 0xffff) : f.foco;
    for (let q = 0; q < f.quadros.length; q += 80) { const p = this.pose(q, f.foco); if (p) { const v = cid.viaPerto(p.p[0], p.p[2], p.p[1]); if (v) { const a = cid.ponto(v.via, Math.min(v.via.len, v.s + 14), (v.lado >= 0 ? -1 : 1) * (v.via.meia + 1.5)); this.pistas.push([a.x, a.y + 1.5, a.z]); } else this.pistas.push([p.p[0] + 9, p.p[1] + 2, p.p[2] + 9]); } }
    const tr = el('div', 'trilho'), N = f.quadros.length;
    for (const m of f.marcas) { const g = m.e.t; if (g !== 'batida' && g !== 'explosao' && g !== 'peca') continue; const i = el('i', g === 'peca' ? '' : 'boom'); i.style.left = `${(m.q / N) * 100}%`; tr.append(i); }
    tr.append(this.bola);
    const vai = (e: PointerEvent) => { const r = tr.getBoundingClientRect(); this.pula(clamp((e.clientX - r.left) / r.width, 0, 1) * (N - 1)); };
    tr.onpointerdown = (e) => { tr.setPointerCapture(e.pointerId); vai(e); tr.onpointermove = vai; }; tr.onpointerup = () => { tr.onpointermove = null; };
    this.bToca = botao('Pausar', () => this.toca(!this.tocando));
    const linha = el('div', 'linha', botao('⏮', () => this.pula(0), 'liso mini'), this.bToca);
    for (const v of [0.1, 0.25, 0.5, 1, 2]) { const b = botao(`${String(v).replace('.', ',')}×`, () => { this.vel = v; this.marca(); }, 'mini'); this.bVel.set(v, b); linha.append(b); }
    linha.append(el('span', 'gap'));
    for (const c of Object.keys(NOMES) as CamReplay[]) { const b = botao(NOMES[c], () => { this.cam = c; this.livre = null; this.marca(); }, 'mini'); this.bCams.set(c, b); linha.append(b); }
    linha.append(el('span', 'gap'));
    // Dentro do aplicativo não há pasta de downloads; na TV, nem onde ver depois.
    this.bGrava = botao('Baixar vídeo', () => this.video(), 'mini'); if (!noApp && aparelho !== 'tv') linha.append(this.bGrava, botao('Foto', () => this.foto(), 'mini liso'));
    if (favorita) { const b = botao(f.favorita ? '★ Favorita' : '☆ Favoritar', () => { favorita(); b.textContent = f.favorita ? '★ Favorita' : '☆ Favoritar'; }, 'mini liso'); linha.append(b); }
    linha.append(botao('Sair', sai, 'liso'));
    this.raiz.append(tr, linha);
    const i = f.info;
    this.placar.append(el('b', '', reais(i.prejuizo)), `${i.forca.toFixed(0)} km/h no choque`, el('br'), `${i.atingidos} carro${i.atingidos === 1 ? '' : 's'} · ${i.pecas} peça${i.pecas === 1 ? '' : 's'} · voo de ${i.voo.toFixed(1).replace('.', ',')} m`, el('br'), i.lugar);
    pai.append(this.raiz, this.placar); if (aparelho === 'tv') this.bToca.focus();
    const o = { signal: this.fim.signal }, cv = pal.r.domElement;
    cv.addEventListener('pointerdown', (e) => { this.arrasta = { x: e.clientX, y: e.clientY }; if (this.cam !== 'livre' && this.cam !== 'orbita') { this.cam = 'orbita'; this.marca(); } }, o);
    addEventListener('pointerup', () => { this.arrasta = null; }, o);
    addEventListener('pointermove', (e) => { if (!this.arrasta) return; this.ang -= (e.clientX - this.arrasta.x) * 0.006; this.elev = clamp(this.elev + (e.clientY - this.arrasta.y) * 0.004, -0.1, 1.4); this.arrasta = { x: e.clientX, y: e.clientY }; }, o);
    cv.addEventListener('wheel', (e) => { this.dist = clamp(this.dist * (1 + e.deltaY * 0.001), 3, 60); }, { ...o, passive: true });
    addEventListener('keydown', (e) => { this.teclas.add(e.code); if (e.code === 'Space') { e.preventDefault(); this.toca(!this.tocando); } if (aparelho === 'tv') return; if (e.code === 'ArrowLeft') this.pula(this.q - 6); if (e.code === 'ArrowRight') this.pula(this.q + 6); }, o);
    addEventListener('keyup', (e) => this.teclas.delete(e.code), o);
    this.pula(0); this.marca();
  }
  private marca() { for (const [k, b] of this.bCams) b.classList.toggle('on', k === this.cam); for (const [k, b] of this.bVel) b.classList.toggle('on', k === this.vel); this.bToca.textContent = this.tocando ? 'Pausar' : 'Tocar'; }
  toca(s: boolean) { this.tocando = s; if (s && this.q >= this.f.quadros.length - 2) this.pula(0); this.marca(); }
  pula(q: number) { this.q = clamp(q, 0, this.f.quadros.length - 1); this.feitos = -1; this.pal.fx.limpa(); }

  private quadro(i: number) { let m = this.cache.get(i); if (!m) { if (this.cache.size > 90) this.cache.clear(); this.cache.set(i, (m = leQuadro(this.f.quadros[i]))); } return m; }
  private pose(q: number, id: number): Pose | null {
    const i = Math.floor(q), k = q - i, a = this.quadro(clamp(i, 0, this.f.quadros.length - 1)).get(id), b = this.quadro(clamp(i + 1, 0, this.f.quadros.length - 1)).get(id);
    if (!a) return b ?? null; if (!b || k === 0) return a;
    if (Math.abs(a.p[0] - b.p[0]) + Math.abs(a.p[2] - b.p[2]) > 8) return a;
    const s = a.q[0] * b.q[0] + a.q[1] * b.q[1] + a.q[2] * b.q[2] + a.q[3] * b.q[3] < 0 ? -1 : 1, r = a.q.map((v, n) => lerp(v * s, b.q[n], k)), n = Math.hypot(...r);
    return { id, p: [lerp(a.p[0], b.p[0], k), lerp(a.p[1], b.p[1], k), lerp(a.p[2], b.p[2], k)], q: r.map((v) => v / n) as Quat };
  }
  /** Refaz a lataria de todos no instante pedido. */
  private refaz(q: number) { this.danos.clear(); for (const [id, l] of choquesAte(this.f, q)) this.dano(id, l); this.feitos = q; }
  private dano(id: number, l: Parameters<Dano['aplica']>[0][] = []) { let d = this.danos.get(id); if (!d) { const a = this.f.atores.find((x) => x.id === id); if (!a || a.peca >= 0) return null; this.danos.set(id, (d = new Dano(molde(TODOS[a.fi])))); for (const c of l) d.aplica(c); } return d; }

  passo(dt: number) {
    const N = this.f.quadros.length;
    if (this.tocando) { this.q += dt * 60 * this.vel; if (this.q >= N - 1) { this.q = N - 1; this.tocando = false; this.marca(); if (this.gravando) this.gravando.stop(); } }
    const agora = Math.floor(this.q);
    if (this.feitos < 0 || agora < this.feitos) this.refaz(agora);
    else if (agora > this.feitos) {
      for (const m of this.f.marcas) if (m.q > this.feitos && m.q <= agora) {
        const e = m.e;
        if (e.t === 'choque') { const id = e.id & 0xffff; this.dano(id)?.aplica(e.c); }
        if (e.t === 'voltou') this.dano(e.id & 0xffff)?.limpa();
        this.pal.acontece([e.t === 'mureta' ? { ...e } : e], this.f.foco, this.alvo(), (id) => { const k = id & 0xffff, a = this.f.atores.find((q) => q.id === k && q.peca < 0), p = a && this.pose(agora, k), n = a && this.pose(Math.min(N - 1, agora + 1), k); return a ? { cor: a.cor, v: p && n ? [(n.p[0] - p.p[0]) * 60, 0, (n.p[2] - p.p[2]) * 60] : [0, 0, 0] } : null; });
        this.soa(e);
      }
      this.feitos = agora;
    }
    const F = this.pal.frota; F.inicio();
    for (const a of this.f.atores) {
      const p = this.pose(this.q, a.id); if (!p) continue;
      if (a.peca >= 0) { F.peca({ id: a.id, fi: a.fi, cor: a.cor, peca: a.peca, p: p.p, q: p.q }); continue; }
      const n = this.pose(Math.min(N - 1, this.q + 1), a.id), v = n ? Math.hypot(n.p[0] - p.p[0], n.p[2] - p.p[2]) * 60 : 0, g = (this.giros.get(a.id) ?? 0) + (this.tocando ? (v * dt * this.vel) / TODOS[a.fi].roda : 0);
      this.giros.set(a.id, g);
      const d = this.dano(a.id, a.antes); if (!d) continue;
      F.carro({ id: a.id, fi: a.fi, cor: a.cor, p: p.p, q: p.q, dano: d, vira: 0, giro: g, v, freio: false }, this.q / 60);
      const f = rotate(p.q, [0, 0, 1]), c = this.pal.chaoDe(p.p); F.chao(p.p[0], c, p.p[2], Math.atan2(f[0], f[2]), a.fi, p.p[1] - c);
    }
    F.fim();
    this.filma(dt);
    this.bola.style.left = `${(this.q / Math.max(1, N - 1)) * 100}%`;
  }
  private soa(e: Fita['marcas'][number]['e']) {
    const o = this.pal.cam.position, d = 'p' in e && e.p ? Math.hypot(e.p[0] - o.x, e.p[1] - o.y, e.p[2] - o.z) : 0, tom = 0.5 + 0.5 * Math.min(1, this.vel);
    if (e.t === 'batida') { this.som.um('batida_forte', { dist: d * 0.4, tom }); this.som.um('grave_impacto', { tom }); }
    if (e.t === 'choque' && e.c.f > 8) this.som.um('batida_media', { dist: d, vol: 0.7, tom, espera: 0.1 });
    if (e.t === 'vidro') this.som.um('vidro_quebra', { dist: d, tom }); if (e.t === 'peca') this.som.um('peca_cai', { dist: d, tom, espera: 0.2 }); if (e.t === 'explosao') this.som.um('explosao', { dist: d * 0.4, tom }); if (e.t === 'agua') this.som.um('cai_na_baia', { dist: d, tom });
  }
  private alvo(id = this.f.foco): V3 { const p = this.pose(this.q, id) ?? this.pose(this.f.batida, id); return p ? [p.p[0], p.p[1] + 0.8, p.p[2]] : [0, 5, 0]; }

  private filma(dt: number) {
    let o = this.alvo(), c = this.cam, fov = 52, p: V3;
    const b = this.f.batida, t = this.q;
    if (c === 'auto') { // antes: beira da pista; no choque: perto e girando; depois: afasta
      if (t < b - 45) c = 'pista'; else { const k = t - b, a = 0.9 + k * 0.004, d = 6 + smooth(0, 220, k) * 9; p = [o[0] + Math.sin(a) * d, o[1] + 1 + smooth(0, 260, k) * 4, o[2] + Math.cos(a) * d]; this.poe(p, o, 50); return; }
    }
    if (c === 'atingido') { o = this.alvo(this.atingido); }
    if (c === 'pista') { p = this.pistas[clamp(Math.floor((t + 40) / 80), 0, this.pistas.length - 1)] ?? [o[0] + 8, o[1] + 2, o[2] + 8]; const d = Math.hypot(p[0] - o[0], p[2] - o[2]); fov = clamp(2 * Math.atan(5.5 / Math.max(d, 4)) * 57.3, 14, 70); this.poe(p, o, fov); return; }
    if (c === 'roda' || c === 'capo') {
      const q = this.pose(t, this.f.foco); if (q) { const m = TODOS[this.f.atores.find((a) => a.id === this.f.foco)?.fi ?? 0], l: V3 = c === 'roda' ? [m.larg / 2 + 0.75, 0.55, -m.comp * 0.28] : [0, m.alt * 0.9, m.comp * 0.1], z: V3 = c === 'roda' ? [m.larg / 2 - 0.1, 0.45, 6] : [0, m.alt * 0.6, 12], a = rotate(q.q, l), e = rotate(q.q, z); this.pal.fixa([q.p[0] + a[0], q.p[1] + a[1], q.p[2] + a[2]], [q.p[0] + e[0], q.p[1] + e[1], q.p[2] + e[2]], 74); return; }
    }
    if (c === 'livre') {
      const s = Math.sin(this.ang), k = Math.cos(this.ang), v = 16 * dt * (this.teclas.has('ShiftLeft') ? 3 : 1);
      this.livre ??= [this.pal.cam.position.x, this.pal.cam.position.y, this.pal.cam.position.z];
      const L = this.livre, f = (this.teclas.has('KeyW') ? 1 : 0) - (this.teclas.has('KeyS') ? 1 : 0), l = (this.teclas.has('KeyD') ? 1 : 0) - (this.teclas.has('KeyA') ? 1 : 0);
      L[0] += (-s * f + k * l) * v; L[2] += (-k * f - s * l) * v; L[1] += ((this.teclas.has('KeyE') ? 1 : 0) - (this.teclas.has('KeyQ') ? 1 : 0)) * v - Math.sin(this.elev) * f * v;
      this.pal.fixa(L, [L[0] - s * 10, L[1] - Math.tan(this.elev) * 10, L[2] - k * 10], 60); return;
    }
    const e = Math.cos(this.elev) * this.dist;
    this.poe([o[0] + Math.sin(this.ang) * e, o[1] + Math.sin(this.elev) * this.dist, o[2] + Math.cos(this.ang) * e], o, 52);
  }
  private poe(p: V3, o: V3, fov: number) { const li = this.cid.alcance(o[0], o[2], p[0], p[2], o[1] + 0.6); if (li < 1) p = [lerp(o[0], p[0], li * 0.9), p[1], lerp(o[2], p[2], li * 0.9)]; const c = this.cid.chao(p[0], p[2], p[1] + 1).y + 0.5; this.pal.fixa([p[0], Math.max(p[1], c), p[2]], o, fov); }

  private baixa(b: Blob, nome: string) { const a = document.createElement('a'); a.href = URL.createObjectURL(b); a.download = nome; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 4000); }
  foto() { this.pal.r.render(this.pal.cena, this.pal.cam); this.pal.r.domElement.toBlob((b) => b && this.baixa(b, `ate-o-limite-${Date.now()}.png`)); }
  /** Grava o que está na tela do começo ao fim. Há formato que o navegador diz aceitar e grava vazio: aí tenta o próximo. */
  video(n = 0) {
    if (this.gravando) { this.cancela = true; this.gravando.stop(); return; }
    const l = typeof MediaRecorder === 'undefined' ? [] : ['video/mp4;codecs=avc1.640033', 'video/webm;codecs=vp9', 'video/webm;codecs=vp8', 'video/webm'].filter((t) => MediaRecorder.isTypeSupported(t)), tipo = l[n];
    if (!tipo) { this.bGrava.textContent = 'Navegador sem gravação'; return; }
    this.pal.grava(true); this.cancela = false;
    const g = new MediaRecorder(this.pal.r.domElement.captureStream(60), { mimeType: tipo, videoBitsPerSecond: 14e6 }), p: Blob[] = [];
    let tam = 0; const ini = performance.now();
    g.ondataavailable = (e) => { if (e.data.size) { p.push(e.data); tam += e.data.size; } };
    g.onstop = () => { this.gravando = null; this.pal.grava(false); this.bGrava.textContent = 'Baixar vídeo'; 
      // Com a placa ocupada o H.264 pode entregar quase só o cabeçalho: vale como vazio, enquanto houver outro formato para tentar.
      const magro = tam < 25 * (performance.now() - ini) && n + 1 < l.length && !this.cancela;
      if (tam && !magro) this.baixa(new Blob(p, { type: tipo }), `ate-o-limite-${Date.now()}.${tipo.includes('mp4') ? 'mp4' : 'webm'}`); else if (!this.cancela) this.video(n + 1); };
        this.pula(0); this.tocando = true; this.marca(); this.gravando = g; this.bGrava.textContent = 'Gravando… parar'; g.start(400);
  }
  private cancela = false;
  fecha() { this.cancela = true; this.gravando?.stop(); this.fim.abort(); this.raiz.remove(); this.placar.remove(); this.pal.fx.limpa(); }
}
export const semente = (n: number) => new Rng(n);
export { quatYPR };
