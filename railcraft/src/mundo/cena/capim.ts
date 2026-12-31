// Capim e florzinhas só em volta da câmera, para o chão não parecer tapete de perto.

import * as THREE from 'three';
import type { Rails } from '../malha';

const MAX = 3000;
const GAP = 1.55;

function blades(): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = 256;
  c.height = 128;
  const g = c.getContext('2d')!;
  let s = 3;
  const r = (): number => ((s = (s * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 90; i += 1) {
    const x = 10 + r() * 236;
    const h = 45 + r() * 74;
    const lean = (r() - 0.5) * 40;
    const v = r();
    g.strokeStyle = `rgb(${70 + v * 70},${108 + v * 62},${32 + v * 26})`;
    g.lineWidth = 2 + r() * 2.4;
    g.beginPath();
    g.moveTo(x, 128);
    g.quadraticCurveTo(x, 128 - h * 0.6, x + lean, 128 - h);
    g.stroke();
  }
  for (let i = 0; i < 7; i += 1) {
    g.fillStyle = ['#f3d24a', '#fff4e0', '#e58ab0'][i % 3];
    g.beginPath();
    g.arc(20 + r() * 216, 14 + r() * 40, 3.6, 0, 7);
    g.fill();
  }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

export class Grass {
  readonly mesh: THREE.InstancedMesh;
  private last = new THREE.Vector3(1e9, 0, 0);
  reach = 48;

  /** `paved`: rua, calçada ou largo, onde nada nasce. */
  constructor(private rails: Rails, private paved: (x: number, z: number) => boolean = () => false) {
    const pos: number[] = [];
    const uv: number[] = [];
    const nor: number[] = [];
    const idx: number[] = [];
    for (let k = 0; k < 3; k += 1) {
      const a = (k * Math.PI) / 3;
      const x = Math.cos(a) * 0.75;
      const z = Math.sin(a) * 0.75;
      const o = pos.length / 3;
      pos.push(-x, 0, -z, x, 0, z, x, 0.72, z, -x, 0.72, -z);
      uv.push(0, 0, 1, 0, 1, 1, 0, 1);
      // Normal para cima: o capim recebe a mesma luz do chão.
      for (let i = 0; i < 4; i += 1) nor.push(0, 1, 0);
      idx.push(o, o + 1, o + 2, o, o + 2, o + 3, o, o + 2, o + 1, o, o + 3, o + 2);
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3));
    g.setIndex(idx);
    this.mesh = new THREE.InstancedMesh(g, new THREE.MeshLambertMaterial({ map: blades(), alphaTest: 0.35 }), MAX);
    this.mesh.count = 0;
    this.mesh.frustumCulled = false;
    this.mesh.receiveShadow = true;
  }

  reset(): void {
    this.last.set(1e9, 0, 0);
  }

  update(cam: THREE.Vector3, ahead: THREE.Vector3): void {
    const w = this.rails.world;
    const high = cam.y - Math.max(0, w.heightFast(cam.x, cam.z));
    this.mesh.visible = high < 42 && this.reach > 0;
    if (!this.mesh.visible) return;
    // Centro um pouco à frente do olhar, onde o capim é visto.
    const cx = cam.x + ahead.x * this.reach * 0.55;
    const cz = cam.z + ahead.z * this.reach * 0.55;
    if (Math.hypot(cx - this.last.x, cz - this.last.z) < 6) return;
    this.last.set(cx, 0, cz);
    const segs = this.rails.segsNear(cx - this.reach, cz - this.reach, cx + this.reach, cz + this.reach, 40);
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const p = new THREE.Vector3();
    const s = new THREE.Vector3();
    const col = new THREE.Color();
    let n = 0;
    const R = Math.ceil(this.reach / GAP);
    const ix = Math.round(cx / GAP);
    const iz = Math.round(cz / GAP);
    for (let i = -R; i <= R && n < MAX; i += 1) for (let j = -R; j <= R && n < MAX; j += 1) {
      const a = ix + i;
      const b = iz + j;
      const h = Math.abs(Math.sin(a * 127.1 + b * 311.7) * 43758.5453) % 1;
      const h2 = Math.abs(Math.sin(a * 269.5 + b * 183.3) * 43758.5453) % 1;
      if (h < 0.3) continue;
      const x = (a + h2 - 0.5) * GAP;
      const z = (b + h - 0.5) * GAP;
      const d = Math.hypot(x - cx, z - cz);
      if (d > this.reach) continue;
      const nat = w.height(x, z);
      if (nat < 2.4) continue;
      const y = segs.length ? this.rails.ground(x, z, segs) : nat;
      if (Math.abs(y - nat) > 0.3) continue;
      if (w.cityAt(x, z, 640) && this.paved(x, z)) continue;
      const k = (0.45 + h2 * 0.6) * Math.min(1, (this.reach - d) / 14);
      m.compose(p.set(x, y - 0.05, z), q.setFromAxisAngle(up, h * 6.28), s.set(k, k * (0.6 + h * 0.6), k));
      this.mesh.setMatrixAt(n, m);
      this.mesh.setColorAt(n, col.setRGB(0.62 + h2 * 0.22, 0.72 + h * 0.16, 0.6));
      n += 1;
    }
    this.mesh.count = n;
    this.mesh.instanceMatrix.needsUpdate = true;
    if (this.mesh.instanceColor) this.mesh.instanceColor.needsUpdate = true;
  }
}
