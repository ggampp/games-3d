import { describe, expect, it } from 'vitest';
import * as THREE from 'three';
import { fitGlbWeapon, GLB_WEAPONS } from './weapon-glb.ts';
import { WEAPONS } from '../weapons/catalog.ts';

function boxMesh(w: number, h: number, d: number, x = 0, y = 0, z = 0): THREE.Mesh {
  const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d));
  m.position.set(x, y, z);
  return m;
}

describe('modelos GLB das armas', () => {
  it('toda arma do catalogo tem um GLB', () => {
    for (const w of WEAPONS) expect(GLB_WEAPONS[w.id]).toBeDefined();
  });

  it('encaixa um modelo com cano em +X no volume voxel, com a boca para -Z', () => {
    // Volume tipo escopeta voxel: comprimento em Z, centro deslocado.
    const target = new THREE.Group();
    target.add(boxMesh(0.06, 0.18, 0.63, 0, 0.03, -0.02));

    // GLB normalizado tipo escopeta: comprimento em X, boca em +X.
    const glb = new THREE.Group();
    glb.add(boxMesh(2, 0.4, 0.12));
    const muzzle = boxMesh(0.05, 0.05, 0.05, 0.95, 0, 0);
    glb.add(muzzle);

    const fitted = fitGlbWeapon(glb, target, GLB_WEAPONS.shotgun);
    const host = new THREE.Group();
    host.add(fitted);
    host.updateMatrixWorld(true);

    const box = new THREE.Box3().setFromObject(fitted);
    const size = box.getSize(new THREE.Vector3());
    const center = box.getCenter(new THREE.Vector3());
    expect(size.z).toBeCloseTo(0.63, 5);
    expect(center.y).toBeCloseTo(0.03, 5);
    expect(center.z).toBeCloseTo(-0.02, 5);

    const muzzlePos = muzzle.getWorldPosition(new THREE.Vector3());
    expect(muzzlePos.z).toBeLessThan(center.z - 0.2);
    expect(Math.abs(muzzlePos.x - center.x)).toBeLessThan(0.05);
  });

  it('encaixa a dinamite pela altura, sem girar', () => {
    const target = new THREE.Group();
    target.add(boxMesh(0.06, 0.24, 0.06, 0, 0.05, 0));

    const glb = new THREE.Group();
    glb.add(boxMesh(0.8, 2, 0.8, 0.1, -0.2, 0));

    const fitted = fitGlbWeapon(glb, target, GLB_WEAPONS.bomb);
    const box = new THREE.Box3().setFromObject(fitted);
    expect(box.getSize(new THREE.Vector3()).y).toBeCloseTo(0.24, 5);
    expect(box.getCenter(new THREE.Vector3()).y).toBeCloseTo(0.05, 5);
  });
});
