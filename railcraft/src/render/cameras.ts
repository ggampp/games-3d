// Câmeras e gestos: órbita, acompanhamento, cabine, vista superior ortográfica,
// câmera de passagem e vista da bancada. Clique e arrasto se separam por 6 px.

import * as THREE from 'three';
import { clamp } from '../core/math';

export type CameraMode = 'orbita' | 'acompanhar' | 'cabine' | 'superior' | 'passagem' | 'bancada';

export const CAMERA_LABELS: Record<CameraMode, string> = {
  orbita: 'Órbita',
  acompanhar: 'Acompanhar',
  cabine: 'Cabine',
  superior: 'Vista superior',
  passagem: 'Passagem',
  bancada: 'Bancada',
};
export const CAMERA_ORDER: CameraMode[] = ['orbita', 'acompanhar', 'cabine', 'superior', 'passagem', 'bancada'];

export interface Subject {
  locoPos: THREE.Vector3;
  locoDir: THREE.Vector3;
  headPos: THREE.Vector3;
  tailPos: THREE.Vector3;
  speed: number;
  /** Ponto da rota prevista `dist` metros à frente da ponta que lidera. */
  ahead(dist: number): { pos: THREE.Vector3; dir: THREE.Vector3 } | null;
}

export interface PointerHooks {
  /** Devolve true para consumir o gesto (ferramentas da oficina). */
  down?(ev: PointerEvent): boolean;
  move?(ev: PointerEvent, dragging: boolean): void;
  up?(ev: PointerEvent, wasClick: boolean): void;
  click?(ev: PointerEvent): void;
  wheel?(ev: WheelEvent): boolean;
}

export interface CameraState {
  mode: CameraMode;
  target: [number, number, number];
  yaw: number;
  pitch: number;
  dist: number;
  zoom: number;
}

const DRAG_THRESHOLD = 6;

export class CameraRig {
  readonly persp = new THREE.PerspectiveCamera(42, 1, 1, 4200);
  readonly ortho = new THREE.OrthographicCamera(-100, 100, 100, -100, 1, 2000);
  mode: CameraMode = 'orbita';
  readonly target = new THREE.Vector3(-10, 0, 78);
  yaw = 0.42;
  pitch = 0.32;
  dist = 78;
  /** Meia altura visível da vista superior, em metros. */
  zoom = 120;
  /** Ponto de interesse, usado pelo foco seletivo e pelas sombras. */
  readonly focus = new THREE.Vector3();
  reducedMotion = false;
  /** Meio tamanho do terreno, em metros: limita deslocamento e zoom. */
  bounds = { halfW: 200, halfD: 150 };
  hooks: PointerHooks = {};
  groundAt: (x: number, z: number) => number = () => 0;

  private lookYaw = 0;
  private lookPitch = 0;
  private passSpot: THREE.Vector3 | null = null;
  private blend = 1;
  private fromPos = new THREE.Vector3();
  private fromQuat = new THREE.Quaternion();
  private pointers = new Map<number, { x: number; y: number; button: number }>();
  private dragDist = 0;
  private consumed = false;
  private pinch = 0;
  private mid = { x: 0, y: 0 };
  private raycaster = new THREE.Raycaster();

  constructor(private dom: HTMLElement) {
    dom.addEventListener('pointerdown', (e) => this.onDown(e));
    dom.addEventListener('pointermove', (e) => this.onMove(e));
    dom.addEventListener('pointerup', (e) => this.onUp(e));
    dom.addEventListener('pointercancel', (e) => this.onUp(e));
    dom.addEventListener('wheel', (e) => this.onWheel(e), { passive: false });
    dom.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  get active(): THREE.Camera {
    return this.mode === 'superior' ? this.ortho : this.persp;
  }

  get state(): CameraState {
    return { mode: this.mode, target: [this.target.x, this.target.y, this.target.z], yaw: this.yaw, pitch: this.pitch, dist: this.dist, zoom: this.zoom };
  }

  restore(s: CameraState): void {
    this.target.set(s.target[0], s.target[1], s.target[2]);
    this.yaw = s.yaw;
    this.pitch = s.pitch;
    this.dist = s.dist;
    this.zoom = s.zoom;
    this.setMode(s.mode);
  }

  setMode(mode: CameraMode): void {
    if (mode === this.mode) return;
    const wasPersp = this.mode !== 'superior';
    this.fromPos.copy(this.persp.position);
    this.fromQuat.copy(this.persp.quaternion);
    if (mode === 'bancada') {
      this.target.set(0, 0, 10);
      this.dist = Math.max(this.bounds.halfW * 3.2, this.bounds.halfD * 4.2);
      this.pitch = 0.5;
      this.yaw = 0.08;
    } else if (this.mode === 'bancada' && (mode === 'orbita' || mode === 'acompanhar')) {
      this.dist = 90;
      this.pitch = 0.34;
    } else if (this.mode === 'superior' && mode === 'orbita') {
      this.dist = clamp(this.zoom * 1.7, 40, 420);
      this.pitch = 0.6;
    }
    this.mode = mode;
    this.lookYaw = 0;
    this.lookPitch = 0;
    this.passSpot = null;
    this.blend = wasPersp && mode !== 'superior' && !this.reducedMotion ? 0 : 1;
  }

  setAspect(w: number, h: number): void {
    this.persp.aspect = w / Math.max(h, 1);
    this.persp.updateProjectionMatrix();
    this.updateOrtho();
  }

  private updateOrtho(): void {
    const aspect = this.persp.aspect;
    this.ortho.left = -this.zoom * aspect;
    this.ortho.right = this.zoom * aspect;
    this.ortho.top = this.zoom;
    this.ortho.bottom = -this.zoom;
    this.ortho.updateProjectionMatrix();
  }

  /** Enquadra um ponto (seleção de trem, início de sessão). */
  lookAt(point: THREE.Vector3): void {
    this.target.copy(point);
  }

  rayFrom(ev: { clientX: number; clientY: number }): THREE.Raycaster {
    const r = this.dom.getBoundingClientRect();
    const ndc = new THREE.Vector2(((ev.clientX - r.left) / r.width) * 2 - 1, -((ev.clientY - r.top) / r.height) * 2 + 1);
    this.raycaster.setFromCamera(ndc, this.active);
    return this.raycaster;
  }

  update(dt: number, subject: Subject | null): void {
    const cam = this.persp;
    const desired = new THREE.Vector3();
    const look = new THREE.Vector3();
    const k = 1 - Math.exp(-dt * 5);

    if (this.mode === 'acompanhar' && subject) this.target.lerp(subject.locoPos, this.reducedMotion ? 1 : 1 - Math.exp(-dt * 6));

    if (this.mode === 'superior') {
      this.target.x = clamp(this.target.x, -this.bounds.halfW - 30, this.bounds.halfW + 30);
      this.target.z = clamp(this.target.z, -this.bounds.halfD - 30, this.bounds.halfD + 30);
      this.ortho.position.set(this.target.x, 600, this.target.z);
      this.ortho.up.set(0, 0, -1);
      this.ortho.lookAt(this.target.x, 0, this.target.z);
      this.updateOrtho();
      this.focus.set(this.target.x, 0, this.target.z);
      return;
    }

    if (this.mode === 'cabine' && subject) {
      const d = subject.locoDir;
      const flat = new THREE.Vector3(d.x, 0, d.z).normalize();
      desired.copy(subject.headPos).addScaledVector(flat, 0.9);
      desired.y += 2.75;
      const yaw = Math.atan2(flat.x, flat.z) + this.lookYaw;
      const pitch = -0.05 + this.lookPitch + d.y * 0.6;
      look.set(Math.sin(yaw) * Math.cos(pitch), Math.sin(pitch), Math.cos(yaw) * Math.cos(pitch)).multiplyScalar(40).add(desired);
      cam.fov = 64;
      this.focus.copy(desired).addScaledVector(flat, 45);
    } else if (this.mode === 'passagem' && subject) {
      const spot = this.passSpot;
      const moving = Math.abs(subject.speed) > 0.3;
      const away = spot ? spot.distanceTo(subject.tailPos) : Infinity;
      const passed = spot ? new THREE.Vector3().subVectors(subject.tailPos, spot).dot(subject.locoDir) * Math.sign(subject.speed || 1) > 25 : true;
      if (!spot || (moving && passed && away > 55) || spot.distanceTo(subject.locoPos) > 330) {
        const a = subject.ahead(moving ? 115 : 38);
        if (a) {
          const side = Math.sin(a.pos.x * 0.07 + a.pos.z * 0.05) > 0 ? 1 : -1;
          const left = new THREE.Vector3(a.dir.z, 0, -a.dir.x).normalize();
          // Fica dentro da faixa livre ao lado da via, onde não há árvores na frente.
          const p = a.pos.clone().addScaledVector(left, side * 6.4);
          p.y = Math.max(a.pos.y, this.groundAt(p.x, p.z)) + 1.9;
          this.passSpot = p;
          this.blend = 1;
        } else if (!spot) {
          this.passSpot = subject.locoPos.clone().add(new THREE.Vector3(14, 4, 14));
        }
      }
      desired.copy(this.passSpot!);
      look.copy(subject.locoPos);
      look.y += 1.6;
      cam.fov = 30;
      this.focus.copy(subject.locoPos);
    } else {
      const span = Math.max(this.bounds.halfW, this.bounds.halfD * 1.3);
      const maxDist = this.mode === 'bancada' ? span * 5 : span * 3.6;
      this.dist = clamp(this.dist, 9, maxDist);
      this.pitch = clamp(this.pitch, 0.05, 1.5);
      this.target.x = clamp(this.target.x, -this.bounds.halfW - 60, this.bounds.halfW + 60);
      this.target.z = clamp(this.target.z, -this.bounds.halfD - 60, this.bounds.halfD + 60);
      if (this.mode !== 'acompanhar') {
        const gy = this.groundAt(this.target.x, this.target.z);
        this.target.y += (Math.max(gy, -1) - this.target.y) * k;
      }
      const cp = Math.cos(this.pitch);
      desired.set(
        this.target.x + Math.sin(this.yaw) * cp * this.dist,
        this.target.y + Math.sin(this.pitch) * this.dist,
        this.target.z + Math.cos(this.yaw) * cp * this.dist,
      );
      // Correção de obstáculo: a câmera nunca entra no relevo.
      const floor = this.groundAt(desired.x, desired.z) + 1.6;
      if (desired.y < floor) desired.y = floor;
      look.copy(this.target);
      look.y += this.mode === 'acompanhar' ? 1.8 : 0.6;
      cam.fov = this.mode === 'bancada' ? 34 : 42;
      this.focus.copy(this.target);
    }

    if (this.blend < 1) {
      this.blend = Math.min(1, this.blend + dt / 0.55);
      const e = this.blend * this.blend * (3 - 2 * this.blend);
      cam.position.lerpVectors(this.fromPos, desired, e);
      const m = new THREE.Matrix4().lookAt(desired, look, new THREE.Vector3(0, 1, 0));
      const q = new THREE.Quaternion().setFromRotationMatrix(m);
      cam.quaternion.slerpQuaternions(this.fromQuat, q, e);
    } else {
      cam.position.copy(desired);
      cam.up.set(0, 1, 0);
      cam.lookAt(look);
    }
    cam.updateProjectionMatrix();
  }

  // --- Gestos --------------------------------------------------------------

  private onDown(ev: PointerEvent): void {
    try {
      this.dom.setPointerCapture(ev.pointerId);
    } catch {
      // Ponteiro sem captura: o gesto segue sem ela.
    }
    this.pointers.set(ev.pointerId, { x: ev.clientX, y: ev.clientY, button: ev.button });
    this.blend = 1;
    if (this.pointers.size === 1) {
      this.dragDist = 0;
      this.consumed = ev.button === 0 && !!this.hooks.down?.(ev);
    } else if (this.pointers.size === 2) {
      // Segundo dedo: o gesto passa a ser de navegação.
      this.consumed = false;
      const [a, b] = [...this.pointers.values()];
      this.pinch = Math.hypot(a.x - b.x, a.y - b.y);
      this.mid = { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 };
      this.dragDist = DRAG_THRESHOLD + 1;
    }
  }

  private onMove(ev: PointerEvent): void {
    const p = this.pointers.get(ev.pointerId);
    if (!p) {
      this.hooks.move?.(ev, false);
      return;
    }
    const dx = ev.clientX - p.x;
    const dy = ev.clientY - p.y;
    p.x = ev.clientX;
    p.y = ev.clientY;
    this.dragDist += Math.hypot(dx, dy);
    const dragging = this.dragDist > DRAG_THRESHOLD;
    if (this.consumed) {
      this.hooks.move?.(ev, dragging);
      return;
    }
    if (this.pointers.size === 2) {
      const [a, b] = [...this.pointers.values()];
      const d = Math.hypot(a.x - b.x, a.y - b.y);
      const mid = { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 };
      if (this.pinch > 0) this.zoomBy(this.pinch / Math.max(d, 1));
      this.pan(mid.x - this.mid.x, mid.y - this.mid.y);
      this.pinch = d;
      this.mid = mid;
      return;
    }
    if (!dragging) return;
    const secondary = p.button === 2 || p.button === 1 || ev.shiftKey;
    if (this.mode === 'superior' || secondary) this.pan(dx, dy);
    else this.rotate(dx, dy);
  }

  private onUp(ev: PointerEvent): void {
    const p = this.pointers.get(ev.pointerId);
    if (!p) return;
    this.pointers.delete(ev.pointerId);
    const wasClick = this.dragDist <= DRAG_THRESHOLD && ev.type === 'pointerup';
    if (this.consumed) {
      this.hooks.up?.(ev, wasClick);
      this.consumed = false;
      return;
    }
    if (wasClick && p.button === 0 && this.pointers.size === 0) this.hooks.click?.(ev);
    this.pinch = 0;
  }

  private onWheel(ev: WheelEvent): void {
    ev.preventDefault();
    if (this.hooks.wheel?.(ev)) return;
    const factor = Math.exp(clamp(ev.deltaY, -240, 240) * 0.0014);
    if (this.mode === 'superior') {
      // Zoom no cursor: o ponto sob o ponteiro fica parado.
      const r = this.dom.getBoundingClientRect();
      const nx = ((ev.clientX - r.left) / r.width) * 2 - 1;
      const ny = ((ev.clientY - r.top) / r.height) * 2 - 1;
      const before = this.zoom;
      this.zoom = clamp(this.zoom * factor, 18, Math.max(this.bounds.halfD, this.bounds.halfW / this.persp.aspect) * 1.3);
      const dz = before - this.zoom;
      this.target.x += nx * dz * this.persp.aspect;
      this.target.z += ny * dz;
    } else {
      this.zoomBy(factor);
    }
  }

  private zoomBy(factor: number): void {
    if (this.mode === 'superior') this.zoom = clamp(this.zoom * factor, 18, Math.max(this.bounds.halfD, this.bounds.halfW / this.persp.aspect) * 1.3);
    else if (this.mode !== 'cabine' && this.mode !== 'passagem') this.dist *= factor;
  }

  private rotate(dx: number, dy: number): void {
    if (this.mode === 'cabine') {
      this.lookYaw = clamp(this.lookYaw - dx * 0.004, -1.9, 1.9);
      this.lookPitch = clamp(this.lookPitch - dy * 0.003, -0.5, 0.5);
      return;
    }
    if (this.mode === 'passagem') return;
    this.yaw -= dx * 0.0055;
    this.pitch += dy * 0.0045;
  }

  private pan(dx: number, dy: number): void {
    if (this.mode === 'superior') {
      const r = this.dom.getBoundingClientRect();
      const scale = (this.zoom * 2) / r.height;
      this.target.x -= dx * scale;
      this.target.z -= dy * scale;
      return;
    }
    if (this.mode === 'cabine' || this.mode === 'passagem') return;
    if (this.mode === 'acompanhar') this.mode = 'orbita';
    const scale = this.dist * 0.0016;
    const sin = Math.sin(this.yaw);
    const cos = Math.cos(this.yaw);
    this.target.x += (-dx * cos - dy * sin) * scale;
    this.target.z += (dx * sin - dy * cos) * scale;
  }
}
