// Câmera do mundo aberto: arrasta o chão, gira, aproxima no cursor, segue trens,
// entra na cabine e filma a passagem.

import * as THREE from 'three';
import { clamp } from '../../core/math';
import { BUILD_HALF } from '../gera';

export type CamMode = 'livre' | 'seguir' | 'cabine' | 'passagem';
export const CAM_LABEL: Record<CamMode, string> = { livre: 'Livre', seguir: 'Seguir', cabine: 'Cabine', passagem: 'Passagem' };

export interface Subject {
  pos: THREE.Vector3;
  dir: THREE.Vector3;
  nose: THREE.Vector3;
  speed: number;
  ahead(d: number): THREE.Vector3 | null;
}

export interface Hooks {
  move?(x: number, y: number): void;
  click?(x: number, y: number, touch: boolean): void;
  pick(x: number, y: number): THREE.Vector3 | null;
}

export class WorldCamera {
  readonly cam = new THREE.PerspectiveCamera(42, 1, 1, 14000);
  mode: CamMode = 'livre';
  readonly target = new THREE.Vector3();
  yaw = 0.5;
  pitch = 0.62;
  dist = 520;
  readonly focus = new THREE.Vector3();
  hooks: Hooks = { pick: () => null };
  groundAt: (x: number, z: number) => number = () => 0;
  keys = new Set<string>();
  /** Desloca o centro da vista, em pixels, para fugir do painel aberto. */
  shift = 0;
  /** O mesmo para cima, quando a mesa de condução toma o pé da tela. */
  rise = 0;
  private shifted = 0;
  private risen = 0;
  /** Destino de voo suave. */
  private fly: { to: THREE.Vector3; dist: number; pitch: number } | null = null;
  private smooth = { dist: 520, yaw: 0.5, pitch: 0.62 };
  private pointers = new Map<number, { x: number; y: number; button: number }>();
  private moved = 0;
  private grab: THREE.Vector3 | null = null;
  private pinch = 0;
  private look = { yaw: 0, pitch: 0 };
  private spot: THREE.Vector3 | null = null;
  private ray = new THREE.Raycaster();

  constructor(private dom: HTMLElement) {
    dom.addEventListener('pointerdown', (e) => this.down(e));
    dom.addEventListener('pointermove', (e) => this.drag(e));
    dom.addEventListener('pointerup', (e) => this.up(e));
    dom.addEventListener('pointercancel', (e) => this.up(e));
    dom.addEventListener('wheel', (e) => this.wheel(e), { passive: false });
    dom.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  /** Solta teclas e dedos quando o jogo sai da frente. */
  release(): void {
    this.keys.clear();
    this.pointers.clear();
    this.grab = null;
    this.pinch = 0;
  }

  setMode(m: CamMode): void {
    if (m === this.mode) return;
    if (m === 'seguir') {
      this.dist = clamp(this.dist, 40, 160);
      this.pitch = clamp(this.pitch, 0.16, 0.6);
    } else if (this.mode !== 'livre' && m === 'livre') this.dist = Math.max(this.dist, 160);
    this.mode = m;
    this.look = { yaw: 0, pitch: 0 };
    this.spot = null;
    this.fly = null;
  }

  go(x: number, z: number, dist = this.dist, pitch = this.pitch, now = false): void {
    if (this.mode !== 'livre') this.setMode('livre');
    const to = new THREE.Vector3(x, this.groundAt(x, z), z);
    if (now) {
      this.target.copy(to);
      this.dist = this.smooth.dist = dist;
      this.pitch = this.smooth.pitch = pitch;
      this.smooth.yaw = this.yaw;
      this.fly = null;
    } else this.fly = { to, dist, pitch };
  }

  rayAt(x: number, y: number): THREE.Raycaster {
    const r = this.dom.getBoundingClientRect();
    this.ray.setFromCamera(new THREE.Vector2(((x - r.left) / r.width) * 2 - 1, -((y - r.top) / r.height) * 2 + 1), this.cam);
    return this.ray;
  }

  /** Gesto que começa numa placa sobre o mundo: arrastar move a vista; um toque curto chama `tap`. */
  begin(e: PointerEvent, tap: () => void): void {
    this.down(e);
    this.tap = tap;
  }
  private tap: (() => void) | null = null;

  private down(e: PointerEvent): void {
    this.tap = null;
    try {
      this.dom.setPointerCapture(e.pointerId);
    } catch {
      // Sem captura o gesto segue enquanto o ponteiro estiver sobre a tela.
    }
    this.pointers.set(e.pointerId, { x: e.clientX, y: e.clientY, button: e.button });
    this.fly = null;
    if (this.pointers.size === 1) {
      this.moved = 0;
      this.grab = e.button === 0 && this.mode === 'livre' && !e.shiftKey ? this.hooks.pick(e.clientX, e.clientY) : null;
    } else {
      this.grab = null;
      this.moved = 99;
      this.pinch = 0;
    }
  }

  private drag(e: PointerEvent): void {
    const p = this.pointers.get(e.pointerId);
    if (!p) {
      this.hooks.move?.(e.clientX, e.clientY);
      return;
    }
    const dx = e.clientX - p.x;
    const dy = e.clientY - p.y;
    p.x = e.clientX;
    p.y = e.clientY;
    this.moved += Math.hypot(dx, dy);
    if (this.pointers.size === 2) {
      const [a, b] = [...this.pointers.values()];
      const d = Math.hypot(a.x - b.x, a.y - b.y);
      if (this.pinch) this.dist *= this.pinch / Math.max(1, d);
      this.pinch = d;
      this.turn(dx / 2, dy / 2);
      return;
    }
    if (this.moved < 6) return;
    if (this.grab) {
      // O ponto agarrado fica sob o ponteiro.
      const ray = this.rayAt(e.clientX, e.clientY).ray;
      if (ray.direction.y < -0.02) {
        const t = (this.grab.y - ray.origin.y) / ray.direction.y;
        const hit = ray.at(Math.min(t, 9000), new THREE.Vector3());
        const lim = this.dist * 0.6;
        this.target.x += clamp(this.grab.x - hit.x, -lim, lim);
        this.target.z += clamp(this.grab.z - hit.z, -lim, lim);
        this.place();
      }
    } else this.turn(dx, dy);
  }

  private turn(dx: number, dy: number): void {
    if (this.mode === 'cabine') {
      this.look.yaw = clamp(this.look.yaw - dx * 0.004, -2, 2);
      this.look.pitch = clamp(this.look.pitch - dy * 0.003, -0.5, 0.5);
    } else if (this.mode !== 'passagem') {
      this.yaw -= dx * 0.0052;
      this.pitch = clamp(this.pitch + dy * 0.0042, 0.06, 1.5);
    }
  }

  private up(e: PointerEvent): void {
    const p = this.pointers.get(e.pointerId);
    if (!p) return;
    this.pointers.delete(e.pointerId);
    if (this.moved < 6 && p.button === 0 && e.type === 'pointerup') {
      if (this.tap) this.tap();
      else this.hooks.click?.(e.clientX, e.clientY, e.pointerType === 'touch');
    }
    this.tap = null;
    this.grab = null;
    this.pinch = 0;
  }

  wheel(e: WheelEvent): void {
    e.preventDefault();
    this.fly = null;
    const f = Math.exp(clamp(e.deltaY, -240, 240) * 0.0013);
    if (this.mode === 'livre') {
      const hit = f < 1 ? this.hooks.pick(e.clientX, e.clientY) : null;
      const before = this.dist;
      this.dist = clamp(this.dist * f, 14, 5200);
      if (hit) {
        const k = 1 - this.dist / before;
        this.target.x += (hit.x - this.target.x) * k;
        this.target.z += (hit.z - this.target.z) * k;
      }
    } else if (this.mode === 'seguir') this.dist = clamp(this.dist * f, 14, 900);
  }

  private place(): void {
    const s = this.smooth;
    const cp = Math.cos(s.pitch);
    this.cam.position.set(this.target.x + Math.sin(s.yaw) * cp * s.dist, this.target.y + Math.sin(s.pitch) * s.dist, this.target.z + Math.cos(s.yaw) * cp * s.dist);
    const floor = Math.max(0, this.groundAt(this.cam.position.x, this.cam.position.z)) + 2.2;
    if (this.cam.position.y < floor) this.cam.position.y = floor;
    this.cam.lookAt(this.target.x, this.target.y + Math.min(3, s.dist * 0.02), this.target.z);
    this.cam.updateMatrixWorld();
  }

  update(dt: number, sub: Subject | null): void {
    const k = 1 - Math.exp(-dt * 9);
    if (!sub && this.mode !== 'livre') this.setMode('livre');
    let v = 0;
    let h = 0;
    if (this.keys.has('KeyW') || this.keys.has('ArrowUp')) v += 1;
    if (this.keys.has('KeyS') || this.keys.has('ArrowDown')) v -= 1;
    if (this.keys.has('KeyD') || this.keys.has('ArrowRight')) h += 1;
    if (this.keys.has('KeyA') || this.keys.has('ArrowLeft')) h -= 1;
    if (this.keys.has('KeyQ')) this.yaw -= dt * 1.4;
    if (this.keys.has('KeyE')) this.yaw += dt * 1.4;
    if ((v || h) && this.mode === 'livre') {
      this.fly = null;
      const s = dt * (this.dist * 0.85 + 30);
      this.target.x += (-Math.sin(this.yaw) * v + Math.cos(this.yaw) * h) * s;
      this.target.z += (-Math.cos(this.yaw) * v - Math.sin(this.yaw) * h) * s;
    }
    if (this.fly) {
      const q = 1 - Math.exp(-dt * 3.2);
      this.target.lerp(this.fly.to, q);
      this.dist += (this.fly.dist - this.dist) * q;
      this.pitch += (this.fly.pitch - this.pitch) * q;
      if (this.target.distanceTo(this.fly.to) < 2) this.fly = null;
    }
    this.smooth.dist += (this.dist - this.smooth.dist) * k;
    this.smooth.yaw += (this.yaw - this.smooth.yaw) * k;
    this.smooth.pitch += (this.pitch - this.smooth.pitch) * k;
    const c = this.cam;
    let fov = 42;
    if (this.mode === 'cabine' && sub) {
      const flat = new THREE.Vector3(sub.dir.x, 0, sub.dir.z).normalize();
      c.position.copy(sub.nose).addScaledVector(flat, 0.8);
      c.position.y += 2.7;
      const yaw = Math.atan2(flat.x, flat.z) + this.look.yaw;
      const pitch = -0.05 + this.look.pitch + sub.dir.y * 0.8;
      c.lookAt(c.position.x + Math.sin(yaw) * Math.cos(pitch), c.position.y + Math.sin(pitch), c.position.z + Math.cos(yaw) * Math.cos(pitch));
      fov = 64;
      this.focus.copy(c.position).addScaledVector(flat, 60);
      this.target.copy(sub.pos);
    } else if (this.mode === 'passagem' && sub) {
      if (!this.spot || this.spot.distanceTo(sub.pos) > 260) {
        const a = sub.ahead(clamp(sub.speed * 7, 50, 190)) ?? sub.nose;
        const side = Math.sin(a.x * 0.07 + a.z * 0.05) > 0 ? 1 : -1;
        this.spot = new THREE.Vector3(a.x + sub.dir.z * 11 * side, 0, a.z - sub.dir.x * 11 * side);
        this.spot.y = Math.max(a.y - 3, this.groundAt(this.spot.x, this.spot.z)) + 2.2;
      }
      c.position.copy(this.spot);
      c.lookAt(sub.pos.x, sub.pos.y + 1.6, sub.pos.z);
      fov = clamp(3800 / Math.max(60, this.spot.distanceTo(sub.pos)), 22, 50);
      this.focus.copy(sub.pos);
      this.target.copy(sub.pos);
    } else {
      if (this.mode === 'seguir' && sub) this.target.lerp(V.copy(sub.pos), 1 - Math.exp(-dt * 12));
      else {
        this.target.x = clamp(this.target.x, -BUILD_HALF, BUILD_HALF);
        this.target.z = clamp(this.target.z, -BUILD_HALF, BUILD_HALF);
        this.target.y += (Math.max(0, this.groundAt(this.target.x, this.target.z)) - this.target.y) * k;
      }
      this.place();
      this.focus.copy(this.target);
    }
    if (Math.abs(c.fov - fov) > 0.05) c.fov = fov;
    const height = c.position.y - Math.max(0, this.groundAt(c.position.x, c.position.z));
    c.near = this.mode === 'cabine' || this.mode === 'passagem' ? 0.5 : clamp(Math.min(this.smooth.dist, height * 2) * 0.03, 0.6, 14);
    this.shifted += (this.shift - this.shifted) * k;
    const w = this.dom.clientWidth || innerWidth;
    const hh = this.dom.clientHeight || innerHeight;
    this.risen += (this.rise - this.risen) * k;
    if (Math.abs(this.shifted) > 0.5 || this.risen > 0.5) c.setViewOffset(w, hh, -this.shifted, this.risen, w, hh);
    else if (c.view) c.clearViewOffset();
    c.updateProjectionMatrix();
    c.updateMatrixWorld();
  }
}
const V = new THREE.Vector3();
