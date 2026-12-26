import * as THREE from 'three';

/**
 * Braços do jogador no viewmodel: braço de dois ossos (manga + antebraço com
 * cotovelo de verdade) e mão de luva sem dedos com dedos articulados em três
 * segmentos. A mão segura um cabo que passa pelo eixo Y local dela; `curl`
 * 0..1 fecha os dedos em volta do cabo, e o indicador pode ficar estendido
 * no gatilho e puxar no disparo. O viewmodel comanda força da pegada,
 * abertura na recarga/arremesso e quanto o cotovelo dobra no recuo.
 */

/** As armas são menores que as reais; a mão acompanha. */
export const HAND_SCALE = 0.78;

const SKIN = new THREE.MeshStandardMaterial({ color: 0xa8704e, roughness: 0.75, metalness: 0, flatShading: true });
const GLOVE = new THREE.MeshStandardMaterial({ color: 0x4a2e1c, roughness: 0.68, metalness: 0.02, flatShading: true });
const SLEEVE = new THREE.MeshStandardMaterial({ color: 0x8b6b4a, roughness: 0.92, metalness: 0, flatShading: true });
const CUFF = new THREE.MeshStandardMaterial({ color: 0x5e4630, roughness: 0.9, metalness: 0, flatShading: true });

function box(
  parent: THREE.Object3D,
  w: number, h: number, d: number,
  x: number, y: number, z: number,
  mat: THREE.Material,
  name: string,
): THREE.Mesh {
  const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
  mesh.position.set(x, y, z);
  mesh.name = name;
  parent.add(mesh);
  return mesh;
}

interface Finger {
  root: THREE.Group;
  mid: THREE.Group;
  tip: THREE.Group;
}

/**
 * Mão com dedos articulados em torno de um cabo no eixo Y local.
 * Costas da mão em +X, dedos dão a volta pela frente (−Z), punho em +Z.
 * As juntas giram em Y (o eixo do cabo): proximal atravessa a frente,
 * medial e distal enrolam para o lado −X e de volta à palma.
 */
export class HandRig {
  readonly group = new THREE.Group();
  private fingers: Finger[] = [];
  private thumb: Finger;

  constructor() {
    const g = this.group;
    const t = 0.019;
    const d = 0.021 + t / 2;
    // costas da mão + palma (a parte que encosta no cabo fica escondida nele)
    box(g, 0.032, 0.088, 0.078, d + 0.006, -0.001, 0.026, GLOVE, 'back');
    box(g, 0.05, 0.082, 0.022, 0.006, -0.002, d + 0.01, GLOVE, 'palm');
    box(g, 0.036, 0.07, 0.03, 0.012, -0.012, 0.062, GLOVE, 'heel');

    const ys = [0.03, 0.009, -0.012, -0.032];
    const lens = [0.95, 1.05, 0.95, 0.72];
    ys.forEach((y, i) => {
      const w = i === 3 ? 0.016 : 0.019;
      const root = new THREE.Group();
      root.name = `finger-${i}`;
      root.position.set(d + 0.002, y, -0.01);
      g.add(root);
      box(root, t + 0.005, w + 0.002, 0.02, 0, 0, -0.004, GLOVE, `knuckle-${i}`);
      const l1 = 0.036 * lens[i];
      box(root, t, w, l1, -0.001, 0, -0.006 - l1 / 2, SKIN, `prox-${i}`);
      const mid = new THREE.Group();
      mid.position.set(0, 0, -0.006 - l1);
      root.add(mid);
      const l2 = 0.028 * lens[i];
      box(mid, t - 0.002, w - 0.001, l2, 0, 0, -l2 / 2, SKIN, `mid-${i}`);
      const tip = new THREE.Group();
      tip.name = `fingerTip-${i}`;
      tip.position.set(0, 0, -l2);
      mid.add(tip);
      const l3 = 0.02 * lens[i];
      box(tip, t - 0.004, w - 0.003, l3, 0, 0, -l3 / 2, SKIN, `dist-${i}`);
      this.fingers.push({ root, mid, tip });
    });

    // Polegar: nasce do lado −X, por cima dos dedos.
    const troot = new THREE.Group();
    troot.name = 'thumb';
    troot.position.set(-d + 0.008, 0.045, 0.034);
    g.add(troot);
    box(troot, 0.024, 0.024, 0.03, 0, 0, -0.01, GLOVE, 'thumb-base');
    box(troot, 0.021, 0.021, 0.032, 0, 0, -0.032, SKIN, 'thumb-prox');
    const tmid = new THREE.Group();
    tmid.position.set(0, 0, -0.048);
    troot.add(tmid);
    box(tmid, 0.019, 0.019, 0.026, 0, 0, -0.013, SKIN, 'thumb-dist');
    const ttip = new THREE.Group();
    ttip.position.set(0, 0, -0.026);
    tmid.add(ttip);
    this.thumb = { root: troot, mid: tmid, tip: ttip };

    // pulso / punho da luva
    const cuff = new THREE.Mesh(new THREE.CylinderGeometry(0.036, 0.038, 0.045, 8), GLOVE);
    cuff.rotation.x = Math.PI / 2;
    cuff.position.set(0.016, -0.006, 0.086);
    g.add(cuff);
    g.traverse((o) => { if (o instanceof THREE.Mesh) { o.castShadow = false; o.frustumCulled = false; } });
    this.setGrip(1);
  }

  /**
   * Fecha (1) ou abre (0) a mão. `indexCurl`, quando dado, controla só o
   * indicador (0 = estendido no gatilho, 1 = puxado/segurando junto).
   */
  setGrip(curl: number, indexCurl?: number): void {
    const c = THREE.MathUtils.clamp(curl, 0, 1);
    this.fingers.forEach((f, i) => {
      const k = i === 0 && indexCurl !== undefined ? THREE.MathUtils.clamp(indexCurl, 0, 1) : c;
      f.root.rotation.y = k * 0.38;
      f.mid.rotation.y = k * 1.45;
      f.tip.rotation.y = k * 0.95;
    });
    this.thumb.root.rotation.y = -0.3 + c * 0.55;
    this.thumb.mid.rotation.y = c * 0.7;
  }

  /** Posição da ponta do dedo `i` no espaço do pai da mão (diagnóstico/teste). */
  fingertip(i: number, out = new THREE.Vector3()): THREE.Vector3 {
    this.group.updateWorldMatrix(true, true);
    return this.fingers[i].tip.getWorldPosition(out);
  }
}

const UP = new THREE.Vector3(0, 1, 0);
/** Cilindro de altura 1 esticado de `a` até `b` (topo do cilindro em `a`). */
function stretch(mesh: THREE.Mesh, a: THREE.Vector3, b: THREE.Vector3): void {
  const dir = a.clone().sub(b);
  const len = dir.length();
  mesh.position.copy(a).add(b).multiplyScalar(0.5);
  mesh.scale.set(1, Math.max(len, 1e-4), 1);
  mesh.quaternion.setFromUnitVectors(UP, dir.normalize());
}

/**
 * Braço de dois ossos: manga do ombro (âncora fora da tela) ao cotovelo e
 * antebraço de pele do cotovelo ao punho, com dobra de manga enrolada.
 * O cotovelo sai da reta punho–âncora para baixo e para fora; `bend`
 * (1 = normal) controla quanto ele dobra — o viewmodel aumenta no recuo.
 */
export class PlayerArm {
  readonly hand: HandRig;
  /** Multiplicador da dobra do cotovelo. */
  bend = 1;
  private upper: THREE.Mesh;
  private forearm: THREE.Mesh;
  private roll: THREE.Mesh;
  private elbowCap: THREE.Mesh;
  private readonly mirror: boolean;
  private elbowPos = new THREE.Vector3();

  constructor(parent: THREE.Group, mirror: boolean) {
    this.mirror = mirror;
    this.hand = new HandRig();
    this.hand.group.scale.set(mirror ? -HAND_SCALE : HAND_SCALE, HAND_SCALE, HAND_SCALE);
    this.upper = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.049, 1, 9), SLEEVE);
    this.forearm = new THREE.Mesh(new THREE.CylinderGeometry(0.024, 0.034, 1, 9), SKIN);
    this.roll = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.042, 1, 9), CUFF);
    this.elbowCap = new THREE.Mesh(new THREE.SphereGeometry(0.04, 8, 6), SLEEVE);
    for (const o of [this.upper, this.forearm, this.roll, this.elbowCap]) {
      o.frustumCulled = false;
      o.castShadow = false;
      parent.add(o);
    }
    parent.add(this.hand.group);
  }

  set visible(v: boolean) {
    this.hand.group.visible = v;
    this.upper.visible = v;
    this.forearm.visible = v;
    this.roll.visible = v;
    this.elbowCap.visible = v;
  }

  setGrip(curl: number, indexCurl?: number): void {
    this.hand.setGrip(curl, indexCurl);
  }

  /** Posição atual do cotovelo (diagnóstico/teste). */
  get elbow(): THREE.Vector3 {
    return this.elbowPos;
  }

  /** Posiciona a mão em `at` segurando `axis`, com o braço vindo de `anchor` (ombro fora da tela). */
  place(at: THREE.Vector3, axis: THREE.Vector3, anchor: THREE.Vector3): void {
    const hand = this.hand.group;
    const y = axis.clone().normalize();
    const toAnchor = anchor.clone().sub(at);
    const z = toAnchor.clone().addScaledVector(y, -toAnchor.dot(y)).normalize();
    const x = new THREE.Vector3().crossVectors(y, z).normalize();
    // A mão esquerda é a direita espelhada pelo scale.x = -1; a rotação é a mesma.
    hand.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z));
    hand.position.copy(at);
    const wrist = new THREE.Vector3(0.016 * (this.mirror ? -1 : 1), -0.006, 0.1)
      .multiplyScalar(HAND_SCALE).applyQuaternion(hand.quaternion).add(at);

    // Cotovelo: meio do caminho, empurrado para baixo e para fora.
    const dist = wrist.distanceTo(anchor);
    const side = this.mirror ? -1 : 1;
    const bendDir = new THREE.Vector3(side * 0.55, -1, 0.3).normalize();
    const elbow = wrist.clone().lerp(anchor, 0.52).addScaledVector(bendDir, dist * 0.17 * this.bend);
    this.elbowPos.copy(elbow);

    stretch(this.forearm, wrist, elbow);
    const past = anchor.clone().addScaledVector(anchor.clone().sub(elbow).normalize(), 0.25);
    stretch(this.upper, elbow, past);
    // Dobra da manga enrolada no topo do antebraço.
    stretch(this.roll, elbow.clone().lerp(wrist, 0.03), elbow.clone().lerp(wrist, 0.24));
    this.elbowCap.position.copy(elbow);
  }
}
