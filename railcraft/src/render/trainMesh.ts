// Veículos: carroceria gerada (GLB) quando existe, ou procedural com truques e
// rodas que giram pela distância percorrida. A pose vem dos dois truques sobre o caminho.

import * as THREE from 'three';
import type { Network } from '../rail/network';
import { LIVERIES, VehicleSpec } from '../sim/catalog';
import { Train, poseBack, vehicleOffsets } from '../sim/train';
import type { Assets } from './assets';
import { RAIL_TOP } from './trackMesh';

const WHEEL_R = 0.46;

const std = (color: number, rough = 0.6, metal = 0.1): THREE.MeshStandardMaterial =>
  new THREE.MeshStandardMaterial({ color, roughness: rough, metalness: metal });

function part(geo: THREE.BufferGeometry, material: THREE.Material, x: number, y: number, z: number): THREE.Mesh {
  const m = new THREE.Mesh(geo, material);
  m.position.set(x, y, z);
  m.castShadow = true;
  m.receiveShadow = true;
  return m;
}
const block = (w: number, h: number, d: number, material: THREE.Material, y: number, z = 0, x = 0): THREE.Mesh =>
  part(new THREE.BoxGeometry(w, h, d), material, x, y + h / 2, z);

interface Built {
  group: THREE.Group;
  wheels: THREE.Object3D[];
}

function bogie(z: number, dark: THREE.Material, steel: THREE.Material, wheels: THREE.Object3D[]): THREE.Group {
  const g = new THREE.Group();
  g.position.z = z;
  g.add(block(2.3, 0.3, 3.1, dark, 0.42));
  const wheelGeo = new THREE.CylinderGeometry(WHEEL_R, WHEEL_R, 0.16, 14);
  wheelGeo.rotateZ(Math.PI / 2);
  const axleGeo = new THREE.CylinderGeometry(0.09, 0.09, 1.9, 6);
  axleGeo.rotateZ(Math.PI / 2);
  for (const az of [-0.95, 0.95]) {
    const set = new THREE.Group();
    set.position.set(0, WHEEL_R, az);
    set.add(part(wheelGeo, steel, -0.8, 0, 0), part(wheelGeo, steel, 0.8, 0, 0), part(axleGeo, dark, 0, 0, 0));
    // Raio pintado, para a rotação ser visível de perto.
    set.add(part(new THREE.BoxGeometry(0.02, 0.7, 0.1), dark, -0.89, 0, 0), part(new THREE.BoxGeometry(0.02, 0.7, 0.1), dark, 0.89, 0, 0));
    wheels.push(set);
    g.add(set);
  }
  return g;
}

function proceduralVehicle(spec: VehicleSpec, liveryId: string): Built {
  const livery = LIVERIES.find((l) => l.id === liveryId) ?? LIVERIES[0];
  const group = new THREE.Group();
  const wheels: THREE.Object3D[] = [];
  const body = std(livery.body, 0.55);
  const band = std(livery.band, 0.55);
  const roof = std(livery.roof, 0.7);
  const dark = std(0x26282b, 0.7, 0.2);
  const steel = std(0x8d9196, 0.35, 0.6);
  const glass = std(0x1d2a33, 0.2, 0.3);
  const L = spec.length;
  const W = spec.width;
  group.add(bogie(spec.bogie, dark, steel, wheels), bogie(-spec.bogie, dark, steel, wheels));
  group.add(block(W - 0.3, 0.35, L - 0.5, dark, 0.95));
  group.add(block(0.5, 0.3, 0.5, dark, 0.85, L / 2 - 0.1), block(0.5, 0.3, 0.5, dark, 0.85, -L / 2 + 0.1));

  if (spec.id === 'tanque') {
    const tank = new THREE.CylinderGeometry(1.23, 1.23, L - 1, 20);
    tank.rotateX(Math.PI / 2);
    group.add(part(tank, body, 0, 2.45, 0), block(1, 0.27, 1, dark, 3.66));
    for (const z of [-3.6, 0, 3.6]) group.add(part(new THREE.TorusGeometry(1.24, 0.065, 6, 20), band, 0, 2.45, z));
  } else if (spec.id === 'toras' || spec.id === 'plataforma') {
    group.add(block(W, 0.32, L - 0.4, band, 1.12));
    if (spec.id === 'toras') {
      const logs = new THREE.CylinderGeometry(0.38, 0.4, L - 1, 10);
      logs.rotateX(Math.PI / 2);
      const wood = std(0x90522c);
      for (const x of [-0.8, 0, 0.8]) group.add(part(logs, wood, x, 1.84, 0));
      for (const x of [-0.4, 0.4]) group.add(part(logs, wood, x, 2.54, 0));
      for (const x of [-1.3, 1.3]) for (const z of [-4, 0, 4]) group.add(block(0.13, 1.9, 0.17, steel, 1.3, z, x));
    }
  } else if (spec.id === 'cais') {
    group.add(block(W, 0.35, L - 0.3, band, 1.15), block(W, 2.4, 3, body, 1.5));
    group.add(block(W + 0.2, 0.15, 3.3, roof, 3.85), block(W + 0.02, 0.85, 3.04, glass, 2.9));
    for (const z of [-3.25, 3.25]) group.add(block(W - 0.65, 1.24, 3.5, band, 1.5, z), block(W - 0.6, 0.1, 3.6, roof, 2.74, z));
  } else if (spec.id === 'litoral') {
    group.add(block(W, 1.3, L - 0.3, band, 1.15), block(W, 1.45, L - 0.3, body, 2.45), block(W, 0.24, L - 0.2, roof, 3.9));
    for (const sign of [-1, 1]) {
      group.add(block(W - 0.4, 0.95, 0.1, glass, 2.74, sign * (L / 2 - 0.15)));
      group.add(block(W + 0.03, 0.95, 2.1, glass, 2.74, sign * 6.7));
    }
    for (let i = -6; i <= 6; i++) group.add(block(W + 0.05, 0.82, 0.25, steel, 2.8, i * 0.68));
  } else if (spec.id === 'cafeeira') {
    const boiler = new THREE.CylinderGeometry(1.05, 1.05, L * 0.56, 16);
    boiler.rotateX(Math.PI / 2);
    group.add(part(boiler, body, 0, 2.55, L * 0.14));
    group.add(block(W - 0.2, 1.5, L * 0.36, body, 1.3, L * 0.1));
    group.add(block(W, 2.6, L * 0.22, body, 1.3, -L * 0.34));
    group.add(block(W + 0.2, 0.2, L * 0.26, roof, 3.9, -L * 0.34));
    group.add(part(new THREE.CylinderGeometry(0.32, 0.42, 1.2, 10), dark, 0, 3.9, L * 0.36));
    group.add(part(new THREE.SphereGeometry(0.5, 10, 8), std(0xc9a45a, 0.3, 0.8), 0, 3.6, L * 0.14));
    group.add(block(W - 0.6, 0.12, L * 0.36, band, 2.8, L * 0.1));
  } else if (spec.kind === 'locomotiva') {
    group.add(block(W - 0.5, 1.9, L * 0.62, band, 1.3, -L * 0.12));
    group.add(block(W - 0.5, 0.7, L * 0.62, body, 2.5, -L * 0.12));
    group.add(block(W, 2.9, 3.2, body, 1.3, L * 0.3));
    group.add(block(W - 0.1, 1, 3.22, band, 1.3, L * 0.3));
    group.add(block(W + 0.1, 0.25, 3.5, roof, 4.2, L * 0.3));
    group.add(block(W - 0.9, 1.5, 1.6, band, 1.3, L * 0.44));
    group.add(block(W - 0.6, 0.9, 0.08, glass, 3, L * 0.3 + 1.62));
    group.add(block(W - 0.4, 0.2, L * 0.62, roof, 3.2, -L * 0.12));
  } else if (spec.id === 'passageiros') {
    group.add(block(W, 1.2, L - 0.3, band, 1.3));
    group.add(block(W, 1.45, L - 0.3, body, 2.5));
    const arch = new THREE.CylinderGeometry(W / 2 + 0.05, W / 2 + 0.05, L - 0.2, 14, 1, false, 0, Math.PI);
    arch.rotateX(Math.PI / 2);
    arch.rotateZ(Math.PI / 2);
    arch.scale(1, 0.42, 1);
    group.add(part(arch, roof, 0, 3.95, 0));
    const n = Math.floor((L - 3) / 1.7);
    for (let i = 0; i < n; i += 1) {
      const z = -((n - 1) * 1.7) / 2 + i * 1.7;
      group.add(block(W + 0.04, 0.85, 1.1, glass, 2.75, z));
    }
  } else if (spec.id === 'gondola') {
    group.add(block(W, 1.2, L - 0.3, body, 1.3));
    group.add(block(W - 0.3, 0.5, L - 0.8, std(0xb89b6a, 0.95), 2.2));
    for (let i = 0; i < 6; i += 1) group.add(block(W + 0.08, 1.2, 0.14, band, 1.3, -L / 2 + 1 + i * ((L - 2) / 5)));
  } else {
    group.add(block(W, 2.5, L - 0.3, band, 1.3));
    group.add(block(W + 0.1, 0.2, L - 0.1, roof, 3.8));
    group.add(block(W + 0.06, 2.1, 2.2, body, 1.45));
  }
  return { group, wheels };
}

interface VehicleView {
  group: THREE.Group;
  wheels: THREE.Object3D[];
  front: number;
  rear: number;
}

export class TrainView {
  readonly group = new THREE.Group();
  private vehicles: VehicleView[] = [];
  private lamp: THREE.Mesh;
  private beam: THREE.SpotLight;
  private marker: THREE.Mesh;
  private owned: THREE.Material[] = [];
  private ownedGeo: THREE.BufferGeometry[] = [];
  /** Centro e direção da locomotiva no último quadro (câmeras e áudio). */
  readonly locoPos = new THREE.Vector3();
  readonly locoDir = new THREE.Vector3(0, 0, 1);
  readonly headPos = new THREE.Vector3();
  readonly tailPos = new THREE.Vector3();
  key = '';

  constructor(
    public train: Train,
    private assets: Assets,
  ) {
    this.lamp = new THREE.Mesh(
      new THREE.SphereGeometry(0.22, 10, 8),
      new THREE.MeshStandardMaterial({ color: 0xfff2c4, emissive: 0xffe9a8, emissiveIntensity: 0 }),
    );
    this.beam = new THREE.SpotLight(0xffe7b0, 0, 150, 0.36, 0.6, 1.1);
    this.marker = new THREE.Mesh(
      new THREE.ConeGeometry(0.9, 1.6, 4),
      new THREE.MeshBasicMaterial({ color: 0xf6ecd2, transparent: true, opacity: 0.9, depthTest: false }),
    );
    this.marker.rotation.x = Math.PI;
    this.marker.renderOrder = 5;
    this.marker.visible = false;
    this.group.add(this.marker);
    this.build();
  }

  static keyOf(train: Train): string {
    return `${train.def.loco}|${train.def.cars.join(',')}|${train.def.livery}`;
  }

  private build(): void {
    this.key = TrainView.keyOf(this.train);
    const livery = LIVERIES.find((l) => l.id === this.train.def.livery) ?? LIVERIES[0];
    const offsets = vehicleOffsets(this.train);
    offsets.forEach((off, index) => {
      const template = this.assets.vehicle(off.spec);
      let built: Built;
      if (template) {
        const clone = template.clone(true);
        if (livery.tint !== 0xffffff) {
          const tint = new THREE.Color(livery.tint);
          clone.traverse((o) => {
            const m = o as THREE.Mesh;
            if (!m.isMesh) return;
            const material = (m.material as THREE.MeshStandardMaterial).clone();
            material.color.multiply(tint);
            m.material = material;
            this.owned.push(material);
          });
        }
        built = { group: new THREE.Group().add(clone) as THREE.Group, wheels: [] };
      } else {
        built = proceduralVehicle(off.spec, this.train.def.livery);
        built.group.traverse((o) => {
          const m = o as THREE.Mesh;
          if (m.isMesh) {
            this.owned.push(m.material as THREE.Material);
            this.ownedGeo.push(m.geometry);
          }
        });
      }
      if (index === 0) {
        this.lamp.position.set(0, Math.min(3.3, off.spec.height * 0.8), off.spec.length / 2 + 0.05);
        this.beam.position.set(0, 3.2, off.spec.length / 2);
        this.beam.target.position.set(0, 0.5, off.spec.length / 2 + 40);
        built.group.add(this.lamp, this.beam, this.beam.target);
      }
      this.group.add(built.group);
      this.vehicles.push({ group: built.group, wheels: built.wheels, front: off.front, rear: off.rear });
    });
  }

  /** Reconstrói os veículos se a composição ou a pintura mudou. */
  refresh(): void {
    if (TrainView.keyOf(this.train) === this.key) return;
    for (const v of this.vehicles) this.group.remove(v.group);
    this.disposeOwned();
    this.vehicles = [];
    this.build();
  }

  update(net: Network, alpha: number): void {
    const tr = this.train;
    if (tr.path.length === 0) {
      this.group.visible = false;
      return;
    }
    this.group.visible = true;
    const back = (1 - alpha) * tr.lastDs;
    const x = new THREE.Vector3();
    const y = new THREE.Vector3();
    const z = new THREE.Vector3();
    const m = new THREE.Matrix4();
    const tilt = new THREE.Quaternion();
    const euler = new THREE.Euler();
    const spin = (tr.travel - back) / WHEEL_R;
    this.vehicles.forEach((v, i) => {
      const pf = poseBack(net, tr, v.front + back).pos;
      const pr = poseBack(net, tr, v.rear + back).pos;
      z.set(pf.x - pr.x, pf.y - pr.y, pf.z - pr.z).normalize();
      x.set(z.z, 0, -z.x).normalize();
      y.crossVectors(z, x);
      m.makeBasis(x, y, z);
      v.group.quaternion.setFromRotationMatrix(m);
      v.group.position.set((pf.x + pr.x) / 2, (pf.y + pr.y) / 2 + RAIL_TOP, (pf.z + pr.z) / 2);
      if (tr.derailed) {
        // Tombo para o lado de fora da curva, cada veículo num ângulo, em sanfona.
        const t = Math.min(1, tr.derailTime / 0.7);
        const p = t * t * (3 - 2 * t);
        const side = tr.derailSide;
        const roll = -side * (0.42 + 0.14 * ((i * 5) % 3)) * p;
        const yaw = (i % 2 ? 1 : -1) * 0.16 * p;
        v.group.position.addScaledVector(x, side * (1.1 + 0.55 * (i % 3)) * p);
        v.group.position.y -= 0.12 * p;
        v.group.quaternion.multiply(tilt.setFromEuler(euler.set(0, yaw, roll, 'YXZ')));
      }
      for (const w of v.wheels) w.rotation.x = spin;
      if (i === 0) {
        this.locoPos.copy(v.group.position);
        this.locoDir.copy(z);
      }
    });
    const h = poseBack(net, tr, back).pos;
    const t = poseBack(net, tr, tr.length + back).pos;
    this.headPos.set(h.x, h.y + RAIL_TOP, h.z);
    this.tailPos.set(t.x, t.y + RAIL_TOP, t.z);
    this.marker.position.set(this.locoPos.x, this.locoPos.y + 7.4 + Math.sin(performance.now() / 320) * 0.25, this.locoPos.z);
  }

  setLights(on: boolean, dusk: boolean): void {
    (this.lamp.material as THREE.MeshStandardMaterial).emissiveIntensity = on ? 3 : 0;
    this.beam.intensity = on ? (dusk ? 260 : 60) : 0;
  }

  setSelected(selected: boolean): void {
    this.marker.visible = selected;
  }

  private disposeOwned(): void {
    for (const m of this.owned) m.dispose();
    for (const g of this.ownedGeo) g.dispose();
    this.owned = [];
    this.ownedGeo = [];
  }

  dispose(): void {
    this.disposeOwned();
    this.lamp.geometry.dispose();
    (this.lamp.material as THREE.Material).dispose();
    this.marker.geometry.dispose();
    (this.marker.material as THREE.Material).dispose();
    this.beam.dispose();
  }
}
