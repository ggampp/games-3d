// Mapa da região: relevo pintado, malha, linhas, cidades, estações e trens.
// Arrastar move, roda aproxima, clique escolhe estação ou leva a câmera ao lugar.

import { HALF } from '../gera';
import { PONTE, TUNEL } from '../malha';
import type { Sim, Station } from '../sim';

export class RegionMap {
  private ctx: CanvasRenderingContext2D;
  private cx = 0;
  private cz = 0;
  private zoom = 1;
  private drag: { x: number; y: number; moved: number } | null = null;
  private pts = new Map<number, { x: number; y: number }>();
  private pinch = 0;
  base: HTMLCanvasElement | null = null;
  picks: number[] = [];
  view: { x: number; z: number; yaw: number } | null = null;
  highlight: number[] = [];
  onStation: (s: Station) => void = () => {};
  onPlace: (x: number, z: number) => void = () => {};

  constructor(readonly canvas: HTMLCanvasElement, private sim: () => Sim | null) {
    this.ctx = canvas.getContext('2d')!;
    canvas.addEventListener('pointerdown', (e) => {
      try {
        canvas.setPointerCapture(e.pointerId);
      } catch {
        // Segue sem captura.
      }
      this.pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
      this.drag = { x: e.clientX, y: e.clientY, moved: this.pts.size > 1 ? 99 : 0 };
      this.pinch = 0;
    });
    canvas.addEventListener('pointermove', (e) => {
      const p = this.pts.get(e.pointerId);
      if (!p || !this.drag) return;
      const dx = e.clientX - p.x;
      const dy = e.clientY - p.y;
      p.x = e.clientX;
      p.y = e.clientY;
      this.drag.moved += Math.hypot(dx, dy);
      const s = this.scale();
      if (this.pts.size === 2) {
        const [a, b] = [...this.pts.values()];
        const d = Math.hypot(a.x - b.x, a.y - b.y);
        if (this.pinch) this.zoom = Math.min(9, Math.max(1, (this.zoom * d) / this.pinch));
        this.pinch = d;
      }
      if (this.drag.moved > 5) {
        this.cx -= dx / s;
        this.cz -= dy / s;
        this.clampView();
      }
    });
    const up = (e: PointerEvent): void => {
      const d = this.drag;
      this.pts.delete(e.pointerId);
      if (d && d.moved <= 5 && e.type === 'pointerup') this.click(e.clientX, e.clientY);
      if (!this.pts.size) this.drag = null;
    };
    canvas.addEventListener('pointerup', up);
    canvas.addEventListener('pointercancel', up);
    canvas.addEventListener('wheel', (e) => {
      e.preventDefault();
      const r = canvas.getBoundingClientRect();
      const [wx, wz] = this.world(e.clientX - r.left, e.clientY - r.top);
      this.zoom = Math.min(9, Math.max(1, this.zoom * Math.exp(-e.deltaY * 0.0014)));
      const [nx, nz] = this.world(e.clientX - r.left, e.clientY - r.top);
      this.cx += wx - nx;
      this.cz += wz - nz;
      this.clampView();
    }, { passive: false });
  }

  private clampView(): void {
    const m = HALF * (1 - 0.6 / this.zoom);
    this.cx = Math.max(-m, Math.min(m, this.cx));
    this.cz = Math.max(-m, Math.min(m, this.cz));
  }
  private scale(): number {
    return (Math.min(this.canvas.clientWidth, this.canvas.clientHeight) / (HALF * 2)) * this.zoom;
  }
  private world(x: number, y: number): [number, number] {
    const s = this.scale();
    return [this.cx + (x - this.canvas.clientWidth / 2) / s, this.cz + (y - this.canvas.clientHeight / 2) / s];
  }

  private click(x: number, y: number): void {
    const r = this.canvas.getBoundingClientRect();
    const [wx, wz] = this.world(x - r.left, y - r.top);
    const sim = this.sim();
    if (!sim) return;
    let best: Station | null = null;
    let bd = 22 / this.scale();
    for (const s of sim.stations.values()) {
      const d = Math.hypot(s.x - wx, s.z - wz);
      if (d < bd) {
        bd = d;
        best = s;
      }
    }
    if (best) this.onStation(best);
    else if (Math.abs(wx) < HALF && Math.abs(wz) < HALF) this.onPlace(wx, wz);
  }

  focus(x: number, z: number, zoom = 2.6): void {
    this.cx = x;
    this.cz = z;
    this.zoom = zoom;
    this.clampView();
  }

  draw(time: number): void {
    const sim = this.sim();
    const c = this.canvas;
    const w = c.clientWidth;
    const h = c.clientHeight;
    if (!sim || !w) return;
    const dpr = Math.min(2, devicePixelRatio);
    if (c.width !== Math.round(w * dpr) || c.height !== Math.round(h * dpr)) {
      c.width = Math.round(w * dpr);
      c.height = Math.round(h * dpr);
    }
    const g = this.ctx;
    g.setTransform(dpr, 0, 0, dpr, 0, 0);
    g.fillStyle = '#b89f74';
    g.fillRect(0, 0, w, h);
    const s = this.scale();
    const X = (x: number): number => (x - this.cx) * s + w / 2;
    const Y = (z: number): number => (z - this.cz) * s + h / 2;
    if (this.base) g.drawImage(this.base, X(-HALF), Y(-HALF), HALF * 2 * s, HALF * 2 * s);
    g.fillStyle = 'rgba(246,236,210,0.12)';
    g.fillRect(0, 0, w, h);
    // Áreas de atendimento das cidades.
    for (const q of sim.world.cities) {
      const st = sim.cities[q.id];
      g.beginPath();
      const reach = sim.plans[q.id].reach;
      g.arc(X(q.x), Y(q.z), reach * s, 0, 7);
      g.fillStyle = st.connected ? 'rgba(23,78,76,0.24)' : 'rgba(122,31,43,0.18)';
      g.fill();
      // A planta de verdade, com as obras da companhia em destaque.
      g.save();
      g.translate(X(q.x), Y(q.z));
      g.rotate(-q.rot);
      const grid = sim.plans[q.id].grid;
      for (const b of sim.plans[q.id].blocks) {
        const [i, j] = b.key.split(',').map(Number);
        g.fillStyle = b.kind ? '#e0a63a' : b.fixed ? '#8c3b32' : st.connected ? '#2f7a74' : '#a0606a';
        g.fillRect((i * grid.px - b.hw) * s, (j * grid.pz - b.hd) * s, b.hw * 2 * s, b.hd * 2 * s);
      }
      g.restore();
      if (this.highlight.includes(q.id)) {
        g.lineWidth = 3;
        g.strokeStyle = '#ffd97a';
        g.beginPath();
        g.arc(X(q.x), Y(q.z), reach * s + 6 + Math.sin(time * 3.2) * 3, 0, 7);
        g.stroke();
      }
    }
    const path = (pts: { x: number; z: number }[], from = 0, to = pts.length - 1): void => {
      g.beginPath();
      for (let i = from; i <= to; i += 1) i === from ? g.moveTo(X(pts[i].x), Y(pts[i].z)) : g.lineTo(X(pts[i].x), Y(pts[i].z));
    };
    g.lineJoin = g.lineCap = 'round';
    for (const e of sim.rails.edges.values()) {
      const p = e.path.pts;
      path(p);
      g.lineWidth = Math.max(3.4, 9 * s);
      g.strokeStyle = '#2a211b';
      g.stroke();
      g.lineWidth = Math.max(1.4, 4 * s);
      g.strokeStyle = '#f1e6c8';
      g.setLineDash([6, 5]);
      g.stroke();
      g.setLineDash([]);
      let i = 0;
      while (i < e.modes.length) {
        let j = i;
        while (j + 1 < e.modes.length && e.modes[j + 1] === e.modes[i]) j += 1;
        if (e.modes[i] === PONTE || e.modes[i] === TUNEL) {
          path(p, Math.max(0, i - 1), Math.min(p.length - 1, j + 1));
          g.lineWidth = Math.max(4, 10 * s);
          g.strokeStyle = e.modes[i] === PONTE ? '#6fc3e8' : '#e08a3c';
          g.stroke();
        }
        i = j + 1;
      }
    }
    // Linhas em faixas paralelas.
    let k = 0;
    for (const l of sim.lines.values()) {
      const r = sim.linePath(l.stops);
      g.strokeStyle = l.color;
      g.lineWidth = Math.max(3, 7 * s);
      g.globalAlpha = 0.9;
      const off = ((k % 3) - 1) * 3;
      k += 1;
      g.save();
      g.translate(off, off);
      for (const d of r.edges) {
        path(sim.rails.edges.get(d.edge)!.path.pts);
        g.stroke();
      }
      g.restore();
      g.globalAlpha = 1;
    }
    for (const t of sim.trains.values()) {
      if (t.state === 'deposito') continue;
      const p = sim.pose(t, t.length / 2);
      g.beginPath();
      g.arc(X(p.x), Y(p.z), t.manual ? 7 : 5.5, 0, 7);
      g.fillStyle = t.manual ? '#ffd97a' : '#f6efdc';
      g.fill();
      g.lineWidth = 2.4;
      g.strokeStyle = (t.line !== null && sim.lines.get(t.line)?.color) || '#23302f';
      g.stroke();
    }
    for (const st of sim.stations.values()) {
      const on = this.picks.indexOf(st.id);
      const x = X(st.x);
      const y = Y(st.z);
      const r = 5 + st.size * 1.6;
      g.beginPath();
      g.rect(x - r, y - r, r * 2, r * 2);
      g.fillStyle = on >= 0 ? '#ffd97a' : '#fffaf0';
      g.fill();
      g.lineWidth = 2.6;
      g.strokeStyle = '#174e4c';
      g.stroke();
      if (on >= 0) {
        g.fillStyle = '#23302f';
        g.font = '800 13px "Alegreya Sans", sans-serif';
        g.textAlign = 'center';
        g.textBaseline = 'middle';
        g.fillText(String(on + 1), x, y + 0.5);
      }
    }
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    for (const q of sim.world.cities) {
      const big = q.tier >= 2;
      g.font = `400 ${big ? 16 : 13}px Bevan, Georgia, serif`;
      const y = Y(q.z) - sim.plans[q.id].reach * s - 14;
      const pop = `${Math.round(sim.cities[q.id].pop / 1000).toLocaleString('pt-BR')} mil`;
      const tw = Math.max(g.measureText(q.name).width, 40) + 18;
      g.fillStyle = sim.cities[q.id].connected ? 'rgba(23,78,76,0.94)' : 'rgba(110,30,40,0.92)';
      g.beginPath();
      g.roundRect(X(q.x) - tw / 2, y - 17, tw, 33, 6);
      g.fill();
      g.fillStyle = '#f6ecd2';
      g.fillText(q.name, X(q.x), y - 5);
      g.font = '700 13px "Alegreya Sans", sans-serif';
      g.fillStyle = '#e6d9b6';
      g.fillText(pop, X(q.x), y + 9);
    }
    if (this.view) {
      g.save();
      g.translate(X(this.view.x), Y(this.view.z));
      g.rotate(-this.view.yaw);
      g.beginPath();
      g.moveTo(0, -11);
      g.lineTo(7, 8);
      g.lineTo(0, 4);
      g.lineTo(-7, 8);
      g.closePath();
      g.fillStyle = '#ffffff';
      g.strokeStyle = '#7a1f2b';
      g.lineWidth = 2;
      g.fill();
      g.stroke();
      g.restore();
    }
  }
}
