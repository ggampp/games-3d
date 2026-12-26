// Malhas da via: lastro, trilhos, dormentes instanciados, pontes, plataformas,
// batentes e aparelhos de mudança de via. Tudo sai da mesma linha central da rede.

import * as THREE from 'three';
import { Vec3, leftOf } from '../core/math';
import type { Polyline } from '../rail/curve';
import type { Network, SwitchNode } from '../rail/network';
import type { StopData } from '../project/project';
import { resolveAnchor } from '../rail/network';
import { Terrain, WATER_FLOOR, bridgeSpans } from '../world/terrain';

export const GAUGE = 1.6;
export const RAIL_TOP = 0.2;

interface Frame {
  p: Vec3;
  t: Vec3;
  n: Vec3;
}

function frames(path: Polyline, from: number, to: number, step: number): Frame[] {
  const out: Frame[] = [];
  const len = to - from;
  const count = Math.max(1, Math.ceil(len / step));
  for (let i = 0; i <= count; i += 1) {
    const s = from + (len * i) / count;
    const a = path.pointAt(Math.max(0, s - 0.6));
    const b = path.pointAt(Math.min(path.length, s + 0.6));
    const t = new THREE.Vector3(b.x - a.x, b.y - a.y, b.z - a.z).normalize();
    out.push({ p: path.pointAt(s), t: { x: t.x, y: t.y, z: t.z }, n: leftOf(t) });
  }
  return out;
}

class Ribbon {
  private pos: number[] = [];
  private col: number[] = [];
  private idx: number[] = [];

  /** Extruda uma seção transversal (lateral, altura, cor) ao longo dos quadros. */
  add(fr: Frame[], profile: { l: number; y: number; c: THREE.Color }[], closed = false): void {
    const base = this.pos.length / 3;
    const m = profile.length;
    for (let i = 0; i < fr.length; i += 1) {
      const f = fr[i];
      const shade = 0.93 + 0.07 * Math.sin(i * 12.9898 + f.p.x * 0.37);
      for (const q of profile) {
        this.pos.push(f.p.x + f.n.x * q.l, f.p.y + q.y, f.p.z + f.n.z * q.l);
        this.col.push(q.c.r * shade, q.c.g * shade, q.c.b * shade);
      }
    }
    const last = closed ? m : m - 1;
    for (let i = 0; i < fr.length - 1; i += 1) {
      for (let j = 0; j < last; j += 1) {
        const a = base + i * m + j;
        const b = base + i * m + ((j + 1) % m);
        const c = a + m;
        const d = b + m;
        this.idx.push(a, c, b, b, c, d);
      }
    }
  }

  build(): THREE.BufferGeometry {
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(this.pos, 3));
    geo.setAttribute('color', new THREE.Float32BufferAttribute(this.col, 3));
    geo.setIndex(this.idx);
    geo.computeVertexNormals();
    return geo;
  }
}

function basis(f: Frame, lateral: number, up: number, sx: number, sy: number, sz: number, out: THREE.Matrix4): THREE.Matrix4 {
  const x = new THREE.Vector3(f.n.x, 0, f.n.z);
  const z = new THREE.Vector3(f.t.x, f.t.y, f.t.z);
  const y = new THREE.Vector3().crossVectors(z, x).normalize();
  out.makeBasis(x.multiplyScalar(sx), y.clone().multiplyScalar(sy), z.multiplyScalar(sz));
  out.setPosition(f.p.x + f.n.x * lateral, f.p.y + up, f.p.z + f.n.z * lateral);
  return out;
}

function beamMatrix(a: THREE.Vector3, b: THREE.Vector3, thick: number): THREE.Matrix4 {
  const dir = new THREE.Vector3().subVectors(b, a);
  const len = dir.length();
  const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir.normalize());
  return new THREE.Matrix4().compose(new THREE.Vector3().addVectors(a, b).multiplyScalar(0.5), q, new THREE.Vector3(thick, len, thick));
}

export function makeLabel(text: string, kind: 'estacao' | 'parada' = 'estacao'): THREE.Sprite {
  const canvas = document.createElement('canvas');
  const ctx = canvas.getContext('2d')!;
  const font = '600 44px "Barlow Condensed", "Segoe UI", sans-serif';
  ctx.font = font;
  const w = Math.ceil(ctx.measureText(text.toUpperCase()).width) + 64;
  canvas.width = w;
  canvas.height = 84;
  ctx.font = font;
  ctx.fillStyle = kind === 'estacao' ? '#174e4c' : '#7a1f2b';
  ctx.beginPath();
  ctx.roundRect(2, 2, w - 4, 80, 12);
  ctx.fill();
  ctx.strokeStyle = '#f1e6c8';
  ctx.lineWidth = 4;
  ctx.beginPath();
  ctx.roundRect(8, 8, w - 16, 68, 8);
  ctx.stroke();
  ctx.fillStyle = '#f6ecd2';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(text.toUpperCase(), w / 2, 44);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, depthWrite: false, transparent: true }));
  const h = kind === 'estacao' ? 1.7 : 1.4;
  sprite.scale.set((h * w) / 84, h, 1);
  return sprite;
}

interface SwitchView {
  node: SwitchNode;
  arrow: THREE.Mesh;
  lantern: THREE.Mesh;
  hit: THREE.Mesh;
}

export class TrackView {
  readonly group = new THREE.Group();
  private switches: SwitchView[] = [];
  private disposables: { dispose(): void }[] = [];
  private lanternMats = {
    reta: new THREE.MeshStandardMaterial({ color: 0xf4ead0, emissive: 0xf4ead0, emissiveIntensity: 0.35, roughness: 0.5 }),
    desviada: new THREE.MeshStandardMaterial({ color: 0xe0a030, emissive: 0xe0a030, emissiveIntensity: 0.5, roughness: 0.5 }),
    bloqueada: new THREE.MeshStandardMaterial({ color: 0xb3261e, emissive: 0xb3261e, emissiveIntensity: 0.7, roughness: 0.5 }),
  };
  private arrowMat = new THREE.MeshBasicMaterial({ color: 0xf6ecd2, transparent: true, opacity: 0.92, depthWrite: false });

  wires = false;

  rebuild(net: Network, terrain: Terrain, stops: StopData[]): void {
    this.clear();
    const ballast = new Ribbon();
    const rails = new Ribbon();
    const deck = new Ribbon();
    const platforms = new Ribbon();
    const cBallastTop = new THREE.Color(0x8b8478);
    const cBallastSide = new THREE.Color(0x777064);
    const cRailTop = new THREE.Color(0xb9bcc0);
    const cRailSide = new THREE.Color(0x5a4a40);
    const cDeck = new THREE.Color(0x5b2a2e);
    const cPlat = new THREE.Color(0xb9b2a4);
    const cPlatEdge = new THREE.Color(0xf1e6c8);
    const cPlatSide = new THREE.Color(0x8a8378);

    const sleeperMats: THREE.Matrix4[] = [];
    const beams: THREE.Matrix4[] = [];
    const overhead: THREE.Matrix4[] = [];
    const piers: THREE.Matrix4[] = [];
    const tmp = new THREE.Matrix4();

    for (const seg of net.segments.values()) {
      const fr = frames(seg.path, 0, seg.length, 1.6);
      if (this.wires) {
        let previous: THREE.Vector3 | undefined;
        for (const f of frames(seg.path, 0, seg.length, 12)) {
          const base = new THREE.Vector3(f.p.x - f.n.x * 3.6, f.p.y - 0.5, f.p.z - f.n.z * 3.6);
          const top = base.clone().add(new THREE.Vector3(0, 7.6, 0));
          const contact = new THREE.Vector3(f.p.x, f.p.y + 6, f.p.z);
          if (previous) overhead.push(beamMatrix(previous, contact, 0.055));
          if (previous || seg.kind === 'ramal') {
            overhead.push(beamMatrix(base, top, 0.21), beamMatrix(top, contact, 0.13));
          }
          previous = contact;
        }
      }
      ballast.add(fr, [
        { l: -2.75, y: -0.56, c: cBallastSide },
        { l: -1.8, y: -0.05, c: cBallastTop },
        { l: 1.8, y: -0.05, c: cBallastTop },
        { l: 2.75, y: -0.56, c: cBallastSide },
      ]);
      for (const side of [-1, 1]) {
        const c = (side * GAUGE) / 2;
        rails.add(fr, [
          { l: c - 0.055, y: 0.02, c: cRailSide },
          { l: c - 0.04, y: RAIL_TOP, c: cRailTop },
          { l: c + 0.04, y: RAIL_TOP, c: cRailTop },
          { l: c + 0.055, y: 0.02, c: cRailSide },
        ]);
      }
      const sf = frames(seg.path, 0.3, Math.max(0.31, seg.length - 0.3), 0.66);
      for (const f of sf) sleeperMats.push(basis(f, 0, -0.06, 2.7, 0.17, 0.25, tmp).clone());
    }

    // Pontes: tabuleiro e treliças onde a via passa sobre água ou vão.
    for (const span of bridgeSpans(terrain, net)) {
      const seg = net.segments.get(span.seg)!;
      const fr = frames(seg.path, span.from, span.to, 2);
      deck.add(
        fr,
        [
          { l: -3.2, y: -0.5, c: cDeck },
          { l: 3.2, y: -0.5, c: cDeck },
          { l: 3.2, y: -1.2, c: cDeck },
          { l: -3.2, y: -1.2, c: cDeck },
        ],
        true,
      );
      const panels = Math.max(2, Math.round((span.to - span.from) / 4.5));
      const pf = frames(seg.path, span.from, span.to, (span.to - span.from) / panels);
      for (const side of [-1, 1]) {
        const lower = pf.map((f) => new THREE.Vector3(f.p.x + f.n.x * 3.1 * side, f.p.y - 0.6, f.p.z + f.n.z * 3.1 * side));
        const upper = lower.map((v, i) => {
          const k = i / (lower.length - 1);
          return new THREE.Vector3(v.x, v.y + 1.4 + Math.sin(k * Math.PI) * 3.4, v.z);
        });
        for (let i = 0; i < lower.length - 1; i += 1) {
          beams.push(beamMatrix(lower[i], lower[i + 1], 0.32), beamMatrix(upper[i], upper[i + 1], 0.32));
          beams.push(beamMatrix(lower[i], upper[i], 0.2));
          beams.push(i % 2 ? beamMatrix(lower[i], upper[i + 1], 0.16) : beamMatrix(upper[i], lower[i + 1], 0.16));
        }
        beams.push(beamMatrix(lower[lower.length - 1], upper[upper.length - 1], 0.2));
      }
      for (const f of [fr[0], fr[fr.length - 1]]) {
        const ground = Math.max(WATER_FLOOR, terrain.heightAt(f.p.x, f.p.z) - 1);
        const top = f.p.y - 1.2;
        const h = Math.max(0.5, top - ground);
        const m = basis({ p: f.p, t: { x: f.t.x, y: 0, z: f.t.z }, n: f.n }, 0, top - h / 2, 7.4, h, 2.6, tmp).clone();
        piers.push(m);
      }
    }

    // Plataformas das estações e marcadores de parada.
    for (const stop of stops) {
      const pos = resolveAnchor(net, stop.anchor);
      if (!pos) continue;
      const seg = net.segments.get(pos.seg)!;
      const side = stop.side ?? 1;
      if (stop.kind === 'estacao') {
        const from = Math.max(0, pos.s - 60);
        const to = Math.min(seg.length, pos.s + 4);
        if (to - from > 6) {
          const fr = frames(seg.path, from, to, 2);
          const a = 1.72 * side;
          const b = 5.6 * side;
          platforms.add(fr, [
            { l: a, y: -0.5, c: cPlatSide },
            { l: a, y: 0.62, c: cPlatEdge },
            { l: a + 0.35 * side, y: 0.62, c: cPlatEdge },
            { l: a + 0.36 * side, y: 0.62, c: cPlat },
            { l: b, y: 0.62, c: cPlat },
            { l: b, y: -0.5, c: cPlatSide },
          ]);
        }
      }
      // Placas de estações vizinhas ficam em pontos diferentes da plataforma para não se cobrirem.
      const back = stop.kind === 'estacao' ? (stops.indexOf(stop) % 2 ? 40 : 12) : 0;
      const ls = Math.max(0, pos.s - back);
      const f = frames(seg.path, ls, Math.min(seg.length, ls + 0.01), 1)[0];
      const label = makeLabel(stop.name, stop.kind);
      const lateral = (stop.kind === 'estacao' ? 3.8 : 3) * side;
      label.position.set(f.p.x + f.n.x * lateral, f.p.y + (stop.kind === 'estacao' ? 4.6 : 3.6), f.p.z + f.n.z * lateral);
      this.group.add(label);
      this.disposables.push(label.material.map!, label.material);
      const postGeo = new THREE.CylinderGeometry(0.09, 0.09, stop.kind === 'estacao' ? 3.9 : 3, 6);
      const post = new THREE.Mesh(postGeo, new THREE.MeshStandardMaterial({ color: 0x3b3d40, roughness: 0.7 }));
      post.position.set(label.position.x, f.p.y + (stop.kind === 'estacao' ? 1.95 : 1.5), label.position.z);
      post.castShadow = true;
      this.group.add(post);
      this.disposables.push(postGeo, post.material as THREE.Material);
    }

    const add = (geo: THREE.BufferGeometry, material: THREE.Material, cast: boolean): void => {
      const m = new THREE.Mesh(geo, material);
      m.castShadow = cast;
      m.receiveShadow = true;
      this.group.add(m);
      this.disposables.push(geo, material);
    };
    add(ballast.build(), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 1 }), false);
    add(rails.build(), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.38, metalness: 0.55 }), true);
    add(deck.build(), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.7 }), true);
    add(platforms.build(), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.9 }), true);

    const instance = (geo: THREE.BufferGeometry, material: THREE.Material, mats: THREE.Matrix4[]): void => {
      if (mats.length === 0) {
        geo.dispose();
        material.dispose();
        return;
      }
      const im = new THREE.InstancedMesh(geo, material, mats.length);
      mats.forEach((m, i) => im.setMatrixAt(i, m));
      im.castShadow = true;
      im.receiveShadow = true;
      im.computeBoundingSphere();
      this.group.add(im);
      this.disposables.push(im, geo, material);
    };
    instance(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial({ color: 0x465355 }), overhead);
    instance(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial({ color: 0x4a382b, roughness: 0.95 }), sleeperMats);
    instance(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial({ color: 0x6d2430, roughness: 0.55, metalness: 0.2 }), beams);
    instance(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial({ color: 0x8f8980, roughness: 0.95 }), piers);

    this.buildFixtures(net);
  }

  private buildFixtures(net: Network): void {
    const iron = new THREE.MeshStandardMaterial({ color: 0x33363a, roughness: 0.6, metalness: 0.3 });
    const red = new THREE.MeshStandardMaterial({ color: 0xb3261e, roughness: 0.6 });
    const white = new THREE.MeshStandardMaterial({ color: 0xf0ead8, roughness: 0.7 });
    this.disposables.push(iron, red, white);
    const arrowShape = new THREE.Shape();
    arrowShape.moveTo(-0.5, 0);
    arrowShape.lineTo(0.5, 0);
    arrowShape.lineTo(0.5, 5.2);
    arrowShape.lineTo(1.3, 5.2);
    arrowShape.lineTo(0, 7.6);
    arrowShape.lineTo(-1.3, 5.2);
    arrowShape.lineTo(-0.5, 5.2);
    arrowShape.closePath();
    const arrowGeo = new THREE.ShapeGeometry(arrowShape);
    arrowGeo.rotateX(-Math.PI / 2);
    arrowGeo.rotateY(Math.PI);
    const postGeo = new THREE.CylinderGeometry(0.1, 0.14, 2.6, 8);
    const lanternGeo = new THREE.BoxGeometry(0.7, 0.7, 0.7);
    const hitGeo = new THREE.SphereGeometry(5.5, 10, 8);
    const hitMat = new THREE.MeshBasicMaterial();
    this.disposables.push(arrowGeo, postGeo, lanternGeo, hitGeo, hitMat);

    for (const node of net.switches) {
      const left = leftOf(node.dir);
      // O aparelho fica do lado oposto ao desvio.
      const sx = node.pos.x - left.x * node.side * 3.3;
      const sz = node.pos.z - left.z * node.side * 3.3;
      const post = new THREE.Mesh(postGeo, iron);
      post.position.set(sx, node.pos.y + 1.2, sz);
      post.castShadow = true;
      const lantern = new THREE.Mesh(lanternGeo, this.lanternMats.reta);
      lantern.position.set(sx, node.pos.y + 2.75, sz);
      lantern.rotation.y = Math.PI / 4;
      lantern.castShadow = true;
      const arrow = new THREE.Mesh(arrowGeo, this.arrowMat);
      arrow.position.set(node.pos.x + node.dir.x * 3, node.pos.y + 0.34, node.pos.z + node.dir.z * 3);
      arrow.renderOrder = 3;
      const hit = new THREE.Mesh(hitGeo, hitMat);
      hit.position.set(node.pos.x + node.dir.x * 4, node.pos.y + 1, node.pos.z + node.dir.z * 4);
      hit.userData.switchId = node.id;
      // Invisível para o renderizador (inclusive no passe de profundidade), mas ainda atingível por raio.
      hit.visible = false;
      this.group.add(post, lantern, arrow, hit);
      this.switches.push({ node, arrow, lantern, hit });
    }

    for (const node of net.nodes.values()) {
      if (node.type !== 'end') continue;
      const g = new THREE.Group();
      const beam = new THREE.Mesh(new THREE.BoxGeometry(3, 0.5, 0.4), red);
      beam.position.y = 1.25;
      const stripe = new THREE.Mesh(new THREE.BoxGeometry(0.8, 0.52, 0.42), white);
      stripe.position.y = 1.25;
      const p1 = new THREE.Mesh(new THREE.BoxGeometry(0.3, 1.5, 0.3), iron);
      p1.position.set(-0.8, 0.75, 0.2);
      const p2 = p1.clone();
      p2.position.x = 0.8;
      const brace = new THREE.Mesh(new THREE.BoxGeometry(2.2, 0.25, 1.6), iron);
      brace.position.set(0, 0.25, 0.7);
      g.add(beam, stripe, p1, p2, brace);
      g.traverse((o) => {
        o.castShadow = true;
      });
      g.position.set(node.pos.x, node.pos.y, node.pos.z);
      g.rotation.y = Math.atan2(node.dir.x, node.dir.z);
      this.group.add(g);
      this.disposables.push(beam.geometry, stripe.geometry, p1.geometry, brace.geometry);
    }
    this.updateSwitches(new Set());
  }

  /** Atualiza seta e lanterna de cada agulha. Forma e posição mudam junto com a cor. */
  updateSwitches(locked: Set<string>): void {
    for (const v of this.switches) {
      const base = Math.atan2(v.node.dir.x, v.node.dir.z);
      const turn = v.node.state === 1 ? 0.3 * v.node.side : 0;
      v.arrow.rotation.y = base + turn;
      v.lantern.material = locked.has(v.node.id)
        ? this.lanternMats.bloqueada
        : v.node.state === 1
          ? this.lanternMats.desviada
          : this.lanternMats.reta;
      v.lantern.rotation.y = v.node.state === 1 ? 0 : Math.PI / 4;
    }
  }

  setArrowsVisible(visible: boolean): void {
    for (const v of this.switches) v.arrow.visible = visible;
  }

  pickSwitch(raycaster: THREE.Raycaster): string | null {
    const hits = raycaster.intersectObjects(
      this.switches.map((s) => s.hit),
      false,
    );
    return hits.length ? (hits[0].object.userData.switchId as string) : null;
  }

  clear(): void {
    for (const d of this.disposables) d.dispose();
    this.disposables = [];
    this.switches = [];
    this.group.clear();
  }
}
