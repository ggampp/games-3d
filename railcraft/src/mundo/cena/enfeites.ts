// Vida fora das cidades: fazendas no campo, farol na costa e navios no mar.

import * as THREE from 'three';
import { rng } from '../../core/math';
import { HALF, World } from '../gera';
import type { Rails } from '../malha';
import { Model, Pool } from './modelos';

interface Spot {
  x: number;
  y: number;
  z: number;
  rot: number;
}

export class Extras {
  readonly group = new THREE.Group();
  private farms: Spot[] = [];
  private alive: Spot[] = [];
  private near: Pool;
  private far: Pool;
  private ships: { m: THREE.Group; z: number; v: number; x: number }[] = [];
  private last = new THREE.Vector3(1e9, 0, 0);

  constructor(private world: World, private rails: Rails, farm: { near: Model; far: Model }, light: Model, ship: Model) {
    const r = rng(world.seed * 17 + 3);
    for (let i = 0; i < 1400 && this.farms.length < 80; i += 1) {
      const x = (r() - 0.5) * 9400;
      const z = (r() - 0.5) * 9400;
      const h = world.height(x, z);
      if (h < 5 || h > 85 || world.forest(x, z) > 0.12) continue;
      if (Math.abs(world.height(x + 14, z) - world.height(x - 14, z)) > 2.4 || Math.abs(world.height(x, z + 14) - world.height(x, z - 14)) > 2.4) continue;
      if (world.cities.some((c) => Math.hypot(c.x - x, c.z - z) < c.radius * 1.12 + 260)) continue;
      if (this.farms.some((f) => Math.hypot(f.x - x, f.z - z) < 420)) continue;
      this.farms.push({ x, y: h - 0.5, z, rot: r() * 6.28 });
    }
    this.near = new Pool(farm.near, 24);
    this.far = new Pool(farm.far, 90, false);
    this.group.add(this.near.group, this.far.group);
    // Farol no ponto da costa mais perto da vila de pescadores.
    if (!light.missing) {
      const c = world.cities[7];
      let z = c.z;
      while (z < HALF && world.height(c.x + 260, z) > 2.6) z += 6;
      this.put(light, c.x + 260, world.height(c.x + 260, z - 10) - 0.4, z - 10, 0);
    }
    if (!ship.missing) for (let i = 0; i < 4; i += 1) {
      const m = this.put(ship, 0, -0.6, 0, Math.PI / 2);
      this.ships.push({ m, z: 4720 + i * 130 + r() * 60, v: (i % 2 ? -1 : 1) * (2.6 + r() * 1.6), x: (r() - 0.5) * 9000 });
    }
    this.clear();
  }

  private put(src: Model, x: number, y: number, z: number, rot: number): THREE.Group {
    const g = new THREE.Group();
    for (const p of src.parts) {
      const m = new THREE.Mesh(p.geo, p.mat);
      m.castShadow = m.receiveShadow = true;
      g.add(m);
    }
    g.position.set(x, y, z);
    g.rotation.y = rot;
    this.group.add(g);
    return g;
  }

  paved: (x: number, z: number) => boolean = () => false;
  /** Ferrovia e bairro novo têm preferência: fazenda no caminho some. */
  clear(): void {
    this.alive = this.farms.filter((f) => !this.paved(f.x, f.z) && !this.rails.segsNear(f.x, f.z, f.x, f.z, 40).some((s) => Math.hypot((s.ax + s.bx) / 2 - f.x, (s.az + s.bz) / 2 - f.z) < 32));
    this.last.set(1e9, 0, 0);
  }

  update(cam: THREE.Vector3, dt: number, time: number): void {
    for (const s of this.ships) {
      s.x += s.v * dt;
      if (Math.abs(s.x) > 5600) s.x = -Math.sign(s.x) * 5600;
      s.m.position.set(s.x, -0.7 + Math.sin(time * 0.5 + s.z) * 0.18, s.z);
      s.m.rotation.set(Math.sin(time * 0.4 + s.z) * 0.012, s.v > 0 ? Math.PI / 2 : -Math.PI / 2, 0);
      s.m.visible = s.m.position.distanceToSquared(cam) < 5000 * 5000;
    }
    if (cam.distanceToSquared(this.last) < 60 * 60) return;
    this.last.copy(cam);
    this.near.begin();
    this.far.begin();
    const m = new THREE.Matrix4();
    const q = new THREE.Quaternion();
    const up = new THREE.Vector3(0, 1, 0);
    const one = new THREE.Vector3(1, 1, 1);
    const p = new THREE.Vector3();
    for (const f of this.alive) {
      const d = Math.hypot(f.x - cam.x, f.y - cam.y, f.z - cam.z);
      if (d > 3200) continue;
      m.compose(p.set(f.x, f.y, f.z), q.setFromAxisAngle(up, f.rot), one);
      (d < 300 ? this.near : this.far).add(m);
    }
    this.near.end();
    this.far.end();
  }
}
