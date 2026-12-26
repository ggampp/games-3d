import { describe, expect, it } from 'vitest';
import * as THREE from 'three';
import { HandRig, PlayerArm } from './player-arms.ts';

describe('braços do jogador', () => {
  it('o cotovelo sai da reta punho–ombro e dobra mais com bend maior', () => {
    const rig = new THREE.Group();
    const arm = new PlayerArm(rig, false);
    const at = new THREE.Vector3(0.05, -0.05, -0.3);
    const axis = new THREE.Vector3(0, 1, -0.5);
    const anchor = new THREE.Vector3(0.2, -0.24, 0.48);

    arm.bend = 1;
    arm.place(at, axis, anchor);
    const e1 = arm.elbow.clone();
    // Distância do cotovelo à reta punho-âncora.
    const line = anchor.clone().sub(at);
    const off = e1.clone().sub(at).addScaledVector(line, -e1.clone().sub(at).dot(line) / line.lengthSq());
    expect(off.length()).toBeGreaterThan(0.03);
    expect(e1.y).toBeLessThan(at.clone().lerp(anchor, 0.52).y);

    arm.bend = 1.6;
    arm.place(at, axis, anchor);
    expect(arm.elbow.distanceTo(e1)).toBeGreaterThan(0.01);
    expect(arm.elbow.y).toBeLessThan(e1.y);
  });

  it('os dedos enrolam com a pegada e o indicador responde sozinho', () => {
    const hand = new HandRig();
    hand.setGrip(0);
    const openMid = hand.fingertip(1);
    const openIdx = hand.fingertip(0);
    hand.setGrip(1);
    const closedMid = hand.fingertip(1);
    // Fechado, a ponta gira para o lado −X e volta em direção à palma (+Z).
    expect(closedMid.x).toBeLessThan(openMid.x - 0.02);
    expect(closedMid.z).toBeGreaterThan(openMid.z + 0.02);

    hand.setGrip(1, 0);
    const triggerIdx = hand.fingertip(0);
    // Indicador estendido no gatilho fica bem mais à frente (−Z) que o fechado.
    expect(triggerIdx.z).toBeLessThan(openIdx.z + 0.01);
    expect(triggerIdx.distanceTo(openIdx)).toBeLessThan(0.02);
  });
});
