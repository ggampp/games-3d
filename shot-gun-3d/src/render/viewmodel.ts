import * as THREE from 'three';
import type { WeaponId } from '../weapons/catalog.ts';
import { buildWeaponModel, U } from './weapon-models.ts';
import type { WeaponModel } from './weapon-models.ts';
import { loadGlbWeapon } from './weapon-glb.ts';
import { PlayerArm } from './player-arms.ts';

type V3 = [number, number, number];

/**
 * Escala do viewmodel inteiro. Tudo é modelado em "metros de arma" e encolhido
 * para perto da câmera: a perspectiva fica igual, mas a arma quase não entra
 * nas paredes quando o jogador encosta nelas.
 */
const VM_SCALE = 0.5;
/** Onde fica o centro da arma (espaço da câmera, antes da escala). */
const BASE: V3 = [0.14, -0.15, -0.46];

/**
 * Pose por arma. `gun` desloca/gira a arma dentro do rig (metros);
 * `right`/`left` são o ponto de pega de cada mão e o eixo do que ela segura
 * (cabo, telha), em VOXELS do modelo (`weapon-models.ts`).
 */
interface HandPose {
  at: V3;
  axis: V3;
}
interface WeaponPose {
  gun: { p: V3; r: V3 };
  right: HandPose;
  left: HandPose | null;
}

const POSES: Record<WeaponId, WeaponPose> = {
  bullet: {
    gun: { p: [0.01, 0.0, -0.06], r: [0.02, 0.06, 0] },
    right: { at: [0, -2, 6.5], axis: [0, 1, -0.5] },
    left: null,
  },
  shotgun: {
    gun: { p: [0, 0, 0], r: [0.015, 0.05, 0] },
    right: { at: [0, 2, 8], axis: [0, 1, -0.5] },
    left: { at: [0, 2, -11], axis: [0, 0.05, -1] },
  },
  rifle: {
    gun: { p: [0, 0, -0.02], r: [0.015, 0.05, 0] },
    right: { at: [0, 2, 9], axis: [0, 1, -0.5] },
    left: { at: [0, 2, -7], axis: [0, 0.05, -1] },
  },
  bomb: {
    gun: { p: [0, 0.03, -0.06], r: [0.15, 0, -0.3] },
    right: { at: [-0.5, -1.5, -0.3], axis: [0, 1, 0] },
    left: null,
  },
  laser: {
    gun: { p: [0, 0, -0.02], r: [0.015, 0.05, 0] },
    right: { at: [0, -3, 5.5], axis: [0, 1, -0.45] },
    left: { at: [0, 4, -11], axis: [0, 0.05, -1] },
  },
  machinegun: {
    // Girada para dentro: os canos aparecem ao lado do corpo.
    gun: { p: [0.02, -0.025, -0.02], r: [0.03, 0.16, 0] },
    right: { at: [0, -3, 7], axis: [0, 1, -0.45] },
    left: { at: [0, -3, -10], axis: [0, 1, 0.05] },
  },
  hook: {
    gun: { p: [0, 0, -0.02], r: [0.015, 0.05, 0] },
    right: { at: [0, -4, 5.5], axis: [0, 1, -0.45] },
    left: { at: [0, 3, -8], axis: [0, 0.05, -1] },
  },
  detonator: {
    gun: { p: [-0.03, 0.0, -0.04], r: [0.25, 0.35, 0] },
    right: { at: [7, -1.5, 0], axis: [0, 1, 0.15] },
    left: { at: [-7, -1.5, 0], axis: [0, 1, 0.15] },
  },
};

/** Ombros fora da tela (espaço do rig): os braços saem do canto; o cotovelo é calculado entre ombro e punho. */
const RIGHT_ELBOW: V3 = [0.2, -0.24, 0.48];
const LEFT_ELBOW: V3 = [-0.2, -0.36, 0.12];

/* Braços e mãos ficam em player-arms.ts (dois ossos + dedos articulados). */

/* (mão e braço antigos removidos: ver player-arms.ts) */

export interface ViewmodelMotion {
  swayX: number;
  swayY: number;
  /** 0..1 velocidade no chão. */
  speed: number;
  running: boolean;
  crouched: boolean;
  grounded: boolean;
}

export class Viewmodel {
  /** Vai na câmera. A posição é controlada aqui (não mexer de fora). */
  readonly group = new THREE.Group();
  private rig = new THREE.Group();
  private guns = new Map<WeaponId, WeaponModel>();
  /** Armas cujo modelo GLB já carregou e substituiu o voxel. */
  private glbs = new Set<WeaponId>();
  private right: PlayerArm;
  private left: PlayerArm;
  private fill: THREE.PointLight;
  private kick = 0;
  private pump = 0;
  private throwT = 0;
  private switchT = 0;
  private bob = 0;
  private time = 0;
  private runBlend = 0;
  private airBlend = 0;
  private active: WeaponId = 'shotgun';
  private spinV = 0;
  /** Metralhadora: canos girando (o jogo liga enquanto o gatilho está apertado). */
  spinning = false;
  private debugTurn = 0;
  private tmpA = new THREE.Vector3();
  private tmpB = new THREE.Vector3();
  private tmpE = new THREE.Vector3();

  /** 0..1 durante a recarga: a arma desce e gira. */
  reloadT = 0;

  constructor() {
    this.group.name = 'viewmodel';
    this.group.scale.setScalar(VM_SCALE);
    this.group.add(this.rig);

    const ids: WeaponId[] = ['bullet', 'shotgun', 'rifle', 'bomb', 'laser', 'machinegun', 'hook', 'detonator'];
    for (const id of ids) {
      const model = buildWeaponModel(id);
      model.root.visible = id === this.active;
      model.root.traverse((o) => { if (o instanceof THREE.Mesh) { o.castShadow = false; o.frustumCulled = false; } });
      this.guns.set(id, model);
      this.rig.add(model.root);
    }

    this.right = new PlayerArm(this.rig, false);
    this.left = new PlayerArm(this.rig, true);

    // Luz de preenchimento curta: ilumina a arma e as mãos mesmo na sombra.
    this.fill = new THREE.PointLight(0xfff0dd, 0.22, 0.9, 1.5);
    this.fill.position.set(-0.1, 0.25, 0.1);
    this.group.add(this.fill);
    this.applyPose();
    void this.loadGlbs();
  }

  /** Ids das armas exibindo o modelo GLB (diagnóstico). */
  glbLoadedIds(): WeaponId[] {
    return [...this.glbs];
  }

  /**
   * Troca cada modelo voxel pelo GLB gerado assim que ele carrega; se algum
   * falhar, aquela arma continua voxel. As peças móveis do voxel são
   * escondidas junto — o recuo/bombeamento do rig e das mãos seguem valendo.
   */
  private async loadGlbs(): Promise<void> {
    await Promise.all([...this.guns].map(async ([id, model]) => {
      try {
        const glb = await loadGlbWeapon(id, model.root);
        for (const child of model.root.children) child.visible = false;
        model.root.add(glb);
        this.glbs.add(id);
      } catch (err) {
        console.warn(`GLB da arma ${id} não carregou; mantendo o modelo voxel`, err);
      }
    }));
  }

  setWeapon(id: WeaponId): void {
    if (id !== this.active) this.switchT = 1;
    this.active = id;
    for (const [wid, g] of this.guns) g.root.visible = wid === id;
    this.pump = 0;
    this.throwT = 0;
    this.applyPose();
  }

  cloneForWorld(id: WeaponId): THREE.Object3D | null {
    const src = this.guns.get(id);
    if (!src) return null;
    const clone = src.root.clone(true);
    clone.visible = true;
    clone.position.set(0, 0, 0);
    clone.rotation.set(0, 0, 0);
    clone.traverse((obj) => {
      if (!(obj instanceof THREE.Mesh)) return;
      obj.frustumCulled = true;
      obj.castShadow = true;
    });
    return clone;
  }

  fireKick(): void {
    this.kick = this.active === 'machinegun' ? Math.min(1, this.kick + 0.35) : 1;
    if (this.active === 'shotgun' || this.active === 'rifle') this.pump = 1;
    if (this.active === 'bomb' || this.active === 'detonator') this.throwT = 1;
  }

  /** Ajuste fino pelo console (diagnóstico): pose por arma, base e cotovelos. */
  debugPose(id: WeaponId, patch: Partial<WeaponPose> & { base?: V3; rightElbow?: V3; leftElbow?: V3; turn?: number }): void {
    const { base, rightElbow, leftElbow, turn, ...rest } = patch;
    if (turn !== undefined) this.debugTurn = turn;
    if (base) BASE.splice(0, 3, ...base);
    if (rightElbow) RIGHT_ELBOW.splice(0, 3, ...rightElbow);
    if (leftElbow) LEFT_ELBOW.splice(0, 3, ...leftElbow);
    Object.assign(POSES[id], rest);
    this.applyPose();
  }

  private applyPose(): void {
    const pose = POSES[this.active];
    this.left.visible = pose.left !== null;
  }

  update(dt: number, motion?: ViewmodelMotion): void {
    const mv = motion ?? { swayX: 0, swayY: 0, speed: 0, running: false, crouched: false, grounded: true };
    this.time += dt;
    this.kick = Math.max(0, this.kick - dt * 6);
    this.switchT = Math.max(0, this.switchT - dt * 3.2);
    this.throwT = Math.max(0, this.throwT - dt * 2.4);
    // Bombeamento: espera o recuo e puxa a telha para trás.
    if (this.pump > 0) this.pump = Math.max(0, this.pump - dt * (this.active === 'rifle' ? 2.6 : 1.9));
    const pumpK = this.pump > 0 && this.pump < 0.8 ? Math.sin(((0.8 - this.pump) / 0.8) * Math.PI) : 0;

    const moving = mv.grounded ? mv.speed : 0;
    this.bob += dt * (6 + moving * 6) * (moving > 0.05 ? 1 : 0.3);
    this.runBlend += ((mv.running && moving > 0.4 ? 1 : 0) - this.runBlend) * Math.min(1, dt * 8);
    this.airBlend += ((mv.grounded ? 0 : 1) - this.airBlend) * Math.min(1, dt * 6);

    const r = Math.sin(this.reloadT * Math.PI);
    const sw = this.switchT * this.switchT;
    const breathe = Math.sin(this.time * 1.6) * 0.004;
    const bobX = Math.cos(this.bob) * 0.012 * moving;
    const bobY = Math.abs(Math.sin(this.bob)) * 0.014 * moving;

    const x = BASE[0] + mv.swayX + bobX - this.runBlend * 0.03;
    const y = BASE[1] + mv.swayY - bobY + breathe - (mv.crouched ? 0.012 : 0) - sw * 0.28 - this.runBlend * 0.04 + this.airBlend * 0.015;
    const z = BASE[2] + this.kick * 0.07;
    this.group.position.set(x * VM_SCALE, y * VM_SCALE, z * VM_SCALE);

    this.rig.rotation.x = this.kick * 0.14 + r * 0.5 - sw * 0.6 - this.runBlend * 0.32 - this.throwT * 0.5;
    this.rig.rotation.y = this.runBlend * 0.55 + this.debugTurn;
    this.rig.rotation.z = r * 0.35 + this.runBlend * 0.25 + bobX * 1.5;

    const pose = POSES[this.active];
    // A arma acompanha um pouco o bombeamento / arremesso.
    const model = this.guns.get(this.active);
    if (!model) return;
    const gun = model.root;
    // Peças móveis: telha, alavanca, canos e pistão.
    const parts = model.parts;
    if (parts.pump) parts.pump.position.z = pumpK * 0.075;
    if (parts.lever) parts.lever.rotation.x = pumpK * 0.7;
    if (parts.plunger) parts.plunger.position.y = 3 * U - Math.sin(Math.min(1, this.throwT) * Math.PI) * 0.06;
    this.spinV += ((this.spinning ? 26 : 0) - this.spinV) * Math.min(1, dt * (this.spinning ? 5 : 1.6));
    if (parts.spin) parts.spin.rotation.z += this.spinV * dt;
    gun.position.set(...pose.gun.p);
    gun.rotation.set(...pose.gun.r);
    if (this.active === 'shotgun') gun.rotation.z -= pumpK * 0.06;
    if (this.active === 'bomb') gun.position.z -= this.throwT * 0.08;
    gun.updateMatrix();

    // Mãos e cotovelos: o indicador puxa o gatilho no recuo, a mão abre ao
    // arremessar e na recarga, e o cotovelo direito dobra absorvendo o coice.
    const throwing = this.active === 'bomb' || this.active === 'detonator';
    const throwOpen = throwing ? Math.sin(Math.min(1, this.throwT) * Math.PI) : 0;
    this.right.bend = 1 + this.kick * 0.5 + throwOpen * 0.3;
    this.right.setGrip((0.94 + this.kick * 0.06) * (1 - throwOpen * 0.75), 0.22 + this.kick * 0.78);
    this.left.bend = 1 + pumpK * 0.35 + r * 0.25;
    this.left.setGrip(1 - r * 0.7 - throwOpen * 0.4);

    const at = this.tmpA.set(...pose.right.at).multiplyScalar(U);
    if (this.active === 'rifle') at.y -= pumpK * 0.03; // alavanca
    at.applyMatrix4(gun.matrix);
    this.right.place(at, this.tmpB.set(...pose.right.axis).transformDirection(gun.matrix), this.tmpE.set(...RIGHT_ELBOW));
    if (pose.left) {
      const la = this.tmpA.set(...pose.left.at).multiplyScalar(U);
      if (this.active === 'shotgun') la.z += pumpK * 0.075; // telha da escopeta
      la.y -= r * 0.12; // solta para recarregar
      la.x -= r * 0.04;
      la.applyMatrix4(gun.matrix);
      this.left.place(la, this.tmpB.set(...pose.left.axis).transformDirection(gun.matrix), this.tmpE.set(...LEFT_ELBOW));
    }
  }
}
