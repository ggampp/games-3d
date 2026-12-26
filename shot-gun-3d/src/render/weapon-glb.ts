import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import type { WeaponId } from '../weapons/catalog.ts';

/**
 * Modelos GLB gerados por IA (`public/assets/models/weapons/`, otimizados por
 * `scripts/optimize_weapon_glbs.py` a partir de `generated_models/`).
 *
 * Cada GLB vem normalizado (maior eixo ≈ 2) e com orientação própria,
 * conferida na prévia do gerador: `rotY` gira o modelo para o padrão do
 * viewmodel (cano para −Z, cima +Y). O encaixe iguala o volume do modelo
 * voxel correspondente (`weapon-models.ts`), então poses das mãos, recuo e
 * bombeamento continuam valendo sem ajuste. Se o GLB falhar, o voxel fica.
 */
export interface GlbWeaponSpec {
  rotY: number;
  /** Eixo cujo tamanho é igualado ao do modelo voxel. */
  match: 'z' | 'y';
}

export const GLB_WEAPONS: Record<WeaponId, GlbWeaponSpec> = {
  // Cano ao longo de +Z (boca voltada para a câmera na prévia).
  bullet: { rotY: Math.PI, match: 'z' },
  // Cano ao longo de X, boca em +X.
  shotgun: { rotY: Math.PI / 2, match: 'z' },
  rifle: { rotY: Math.PI / 2, match: 'z' },
  // Dinamite em pé: iguala pela altura.
  bomb: { rotY: 0, match: 'y' },
  laser: { rotY: Math.PI, match: 'z' },
  // Cano ao longo de X, boca em −X.
  machinegun: { rotY: -Math.PI / 2, match: 'z' },
  hook: { rotY: Math.PI, match: 'z' },
  // Caixa com o pistão para cima: iguala pela altura.
  detonator: { rotY: 0, match: 'y' },
};

/** Caixa envolvente de `root` no espaço local dele (ignora pose/mundo). */
function localBox(root: THREE.Object3D): THREE.Box3 {
  root.updateWorldMatrix(true, true);
  const inv = root.matrixWorld.clone().invert();
  const tmp = new THREE.Matrix4();
  const box = new THREE.Box3();
  box.makeEmpty();
  root.traverse((o) => {
    if (!(o instanceof THREE.Mesh)) return;
    const geo = o.geometry as THREE.BufferGeometry;
    geo.computeBoundingBox();
    if (!geo.boundingBox) return;
    box.union(geo.boundingBox.clone().applyMatrix4(tmp.multiplyMatrices(inv, o.matrixWorld)));
  });
  return box;
}

/**
 * Gira, escala e centra `object` para ocupar o volume de `targetRoot`
 * (o modelo voxel) no espaço local dele. Retorna o grupo pronto para
 * ser filho de `targetRoot`.
 */
export function fitGlbWeapon(
  object: THREE.Object3D,
  targetRoot: THREE.Object3D,
  spec: GlbWeaponSpec,
): THREE.Group {
  const holder = new THREE.Group();
  holder.rotation.y = spec.rotY;
  holder.add(object);
  holder.updateMatrixWorld(true);

  const src = new THREE.Box3().setFromObject(holder);
  const srcSize = src.getSize(new THREE.Vector3());
  const srcCenter = src.getCenter(new THREE.Vector3());
  const dst = localBox(targetRoot);
  const dstSize = dst.getSize(new THREE.Vector3());
  const dstCenter = dst.getCenter(new THREE.Vector3());

  const srcLen = spec.match === 'z' ? srcSize.z : srcSize.y;
  const dstLen = spec.match === 'z' ? dstSize.z : dstSize.y;
  const scale = srcLen > 0 ? dstLen / srcLen : 1;
  holder.scale.setScalar(scale);

  const outer = new THREE.Group();
  outer.add(holder);
  outer.position.copy(dstCenter).sub(srcCenter.multiplyScalar(scale));
  return outer;
}

const loader = new GLTFLoader();

/** Carrega o GLB da arma já encaixado no volume do seu modelo voxel. */
export async function loadGlbWeapon(id: WeaponId, targetRoot: THREE.Object3D): Promise<THREE.Group> {
  const url = `${import.meta.env.BASE_URL}assets/models/weapons/${id}.glb`;
  const gltf = await loader.loadAsync(url);
  const fitted = fitGlbWeapon(gltf.scene, targetRoot, GLB_WEAPONS[id]);
  fitted.name = `glb:${id}`;
  fitted.traverse((o) => {
    if (o instanceof THREE.Mesh) {
      o.castShadow = false;
      o.frustumCulled = false;
    }
  });
  return fitted;
}
