// Ferramentas interativas da oficina. Todas compartilham prévia, validação e histórico:
// um gesto só entra no projeto depois de conferido, e vira uma única entrada de desfazer.

import * as THREE from 'three';
import { Vec3, clamp, newId } from '../core/math';
import { cloneProject, Project } from '../project/project';
import { Polyline, sampleClosed, sampleOpen } from '../rail/curve';
import { RAIL_LIMITS, RailLayout, Turnout } from '../rail/layout';
import { defaultSpurPoints, passingPath, spurPath } from '../rail/network';
import type { CameraRig } from '../render/cameras';
import type { Stage } from '../render/stage';
import type { Sim } from '../sim/sim';
import type { EditorInfo, Tool } from '../ui/types';
import { OBJECT_BY_ID, OBJECT_LIMIT, SceneObject, placementIssue } from '../world/objects';
import { MAX_BRIDGE_SPAN, Rect, Terrain, unionRect } from '../world/terrain';
import type { History } from './history';
import { Snapshot, accommodatePoint, anchorStation, applyRail, capture, checkRail, longestBridge, snapshotEntry, syncStations, terrainEntry } from './ops';

export interface EditorHost {
  project: Project;
  sim: Sim;
  terrain: Terrain;
  stage: Stage;
  rig: CameraRig;
  history: History;
  toast(text: string, tone?: 'info' | 'aviso' | 'erro' | 'ok'): void;
  sound(name: 'ferramenta' | 'erro' | 'confirma' | 'clique'): void;
  /** O traçado mudou: refaz leito, via, mapa e agenda o salvamento. */
  railChanged(): void;
  objectsChanged(): void;
  terrainChanged(rect: Rect | null, final: boolean): void;
}

type Selection = { kind: 'objeto'; id: string } | { kind: 'ponto'; key: string } | { kind: 'desvio'; id: string } | null;

interface Handle {
  key: string;
  owner: 'linha' | 'ramal';
  id: string;
  index: number;
  mesh: THREE.Mesh;
}

const COLORS = { ok: 0xf6ecd2, bad: 0xd8392b, pick: 0xe0a030, point: 0x174e4c };

/** O que as ferramentas estão mostrando, em planta, para o mapa 2D desenhar. */
export interface Overlay2D {
  lines: { pts: Vec3[]; color: number }[];
  ring: { x: number; z: number; r: number; color: number } | null;
  sel: { x: number; z: number; r: number } | null;
  handles: { x: number; z: number; selected: boolean; spur: boolean }[];
  /** Pontos já marcados de um circuito em desenho. */
  points: Vec3[];
}

function lineObject(color: number): THREE.Line {
  const geo = new THREE.BufferGeometry();
  const mat = new THREE.LineBasicMaterial({ color, depthTest: false, transparent: true, opacity: 0.95 });
  const line = new THREE.Line(geo, mat);
  line.renderOrder = 10;
  line.frustumCulled = false;
  return line;
}
function setLine(line: THREE.Line, pts: Vec3[], lift = 0.7): void {
  const arr = new Float32Array(pts.length * 3);
  pts.forEach((p, i) => {
    arr[i * 3] = p.x;
    arr[i * 3 + 1] = p.y + lift;
    arr[i * 3 + 2] = p.z;
  });
  line.geometry.setAttribute('position', new THREE.BufferAttribute(arr, 3));
  line.geometry.computeBoundingSphere();
  line.visible = pts.length > 1;
  line.userData.pts = pts;
}

export class EditorTools {
  tool: Tool = 'selecionar';
  active = false;
  brush: EditorInfo['brush'] = { kind: 'elevar', radius: 14, strength: 0.5 };
  objectType = 'arvore';
  turnout: EditorInfo['turnout'] = { kind: 'ramal', side: 1, length: 120 };
  issues: string[] = [];
  /**
   * Ponto do terreno informado pelo mapa 2D. Quando preenchido, substitui o raio da
   * câmera: as mesmas ferramentas servem à cena 3D e ao mapa.
   */
  flat: THREE.Vector3 | null = null;
  /** Tolerância de clique do mapa, em metros (depende do zoom). */
  flatTol = 4;
  private selection: Selection = null;
  private group = new THREE.Group();
  private handles: Handle[] = [];
  private handleGeo = new THREE.SphereGeometry(1, 14, 10);
  private handleMat = new THREE.MeshBasicMaterial({ color: COLORS.point, depthTest: false, transparent: true, opacity: 0.95 });
  private handleSel = new THREE.MeshBasicMaterial({ color: COLORS.pick, depthTest: false });
  private spurMat = new THREE.MeshBasicMaterial({ color: 0x7a1f2b, depthTest: false, transparent: true, opacity: 0.95 });
  private preview = lineObject(COLORS.ok);
  private preview2 = lineObject(COLORS.ok);
  private ring: THREE.Mesh;
  private selRing: THREE.Mesh;
  private ghost: THREE.Object3D | null = null;
  private ghostType = '';
  private ghostRot = 0;
  // Estado do gesto em curso.
  private drag:
    | { kind: 'ponto'; handle: Handle; working: RailLayout; before: Snapshot; moved: boolean; adjusted: number }
    | { kind: 'objeto'; id: string; start: SceneObject; before: Snapshot; offset: THREE.Vector3; moved: boolean }
    | { kind: 'relevo'; before: Float32Array; rect: Rect | null; level: number; last: THREE.Vector3 | null }
    | { kind: 'cenario'; before: Snapshot; placed: number; last: THREE.Vector3 | null }
    | null = null;
  private drawing: Vec3[] | null = null;
  private hover: THREE.Vector3 | null = null;
  private pendingTurnout: { rail: RailLayout; ok: boolean; reason: string | null } | null = null;

  constructor(private host: EditorHost) {
    const ringGeo = new THREE.RingGeometry(0.94, 1, 48);
    ringGeo.rotateX(-Math.PI / 2);
    this.ring = new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ color: COLORS.ok, depthTest: false, transparent: true, opacity: 0.9, side: THREE.DoubleSide }));
    this.ring.renderOrder = 9;
    this.ring.visible = false;
    this.selRing = new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ color: COLORS.pick, depthTest: false, side: THREE.DoubleSide }));
    this.selRing.renderOrder = 9;
    this.selRing.visible = false;
    this.preview.visible = false;
    this.preview2.visible = false;
    this.group.add(this.preview, this.preview2, this.ring, this.selRing);
    this.group.visible = false;
    host.stage.overlay.add(this.group);
  }

  // --- Ciclo de vida -----------------------------------------------------------

  enter(): void {
    this.active = true;
    this.group.visible = true;
    this.setTool(this.tool);
  }

  leave(): void {
    this.cancelGesture();
    this.active = false;
    this.group.visible = false;
    this.selection = null;
    this.issues = [];
    this.clearGhost();
  }

  setTool(tool: Tool): void {
    this.cancelGesture();
    this.tool = tool;
    this.selection = null;
    this.issues = [];
    this.drawing = null;
    this.pendingTurnout = null;
    this.preview.visible = false;
    this.preview2.visible = false;
    this.ring.visible = false;
    this.selRing.visible = false;
    this.clearGhost();
    this.rebuildHandles();
  }

  /** Reconstrói as alças depois que o traçado mudou (edição, desfazer, importação). */
  refresh(): void {
    if (this.selection?.kind === 'objeto' && !this.host.project.objects.some((o) => o.id === (this.selection as { id: string }).id)) this.selection = null;
    if (this.selection?.kind === 'desvio' && !this.host.project.rail.turnouts.some((t) => t.id === (this.selection as { id: string }).id)) this.selection = null;
    this.rebuildHandles();
  }

  info(): Pick<EditorInfo, 'tool' | 'issues' | 'hint' | 'brush' | 'objectType' | 'selection' | 'turnout' | 'drawing' | 'drawPoints'> {
    return {
      tool: this.tool,
      issues: this.issues,
      hint: '',
      brush: { ...this.brush },
      objectType: this.objectType,
      selection: this.selectionInfo(),
      turnout: { ...this.turnout },
      drawing: !!this.drawing,
      drawPoints: this.drawing?.length ?? 0,
    };
  }

  private selectionInfo(): EditorInfo['selection'] {
    const sel = this.selection;
    const p = this.host.project;
    if (!sel) return null;
    if (sel.kind === 'objeto') {
      const o = p.objects.find((x) => x.id === sel.id);
      const t = o && OBJECT_BY_ID.get(o.type);
      if (!o || !t) return null;
      return { kind: 'objeto', label: t.name, detail: `Área ocupada: raio de ${(t.radius * o.scale).toFixed(1)} m · escala ${Math.round(o.scale * 100)}%` };
    }
    if (sel.kind === 'ponto') {
      const h = this.handles.find((x) => x.key === sel.key);
      if (!h) return null;
      const pt = this.pointOf(p.rail, h);
      const owner = h.owner === 'linha' ? p.rail.lines.find((l) => l.id === h.id)?.name : p.rail.turnouts.find((t) => t.id === h.id)?.name;
      return { kind: 'ponto', label: `${owner ?? 'Via'} · ponto ${h.index + 1}`, detail: `Altura do trilho: ${pt ? pt.y.toFixed(1).replace('.', ',') : '0'} m` };
    }
    const t = p.rail.turnouts.find((x) => x.id === sel.id);
    return t ? { kind: 'desvio', label: t.name, detail: t.kind === 'ramal' ? 'Ramal terminal com batente' : `Via de passagem de ${Math.round(t.length)} m` } : null;
  }

  // --- Alças do traçado ---------------------------------------------------------

  private pointOf(rail: RailLayout, h: { owner: 'linha' | 'ramal'; id: string; index: number }): Vec3 | undefined {
    if (h.owner === 'linha') return rail.lines.find((l) => l.id === h.id)?.points[h.index];
    return rail.turnouts.find((t) => t.id === h.id)?.points?.[h.index];
  }

  private rebuildHandles(): void {
    for (const h of this.handles) this.group.remove(h.mesh);
    this.handles = [];
    if (!this.active || this.tool !== 'trilho') return;
    const rail = this.host.project.rail;
    const add = (owner: 'linha' | 'ramal', id: string, index: number, p: Vec3): void => {
      const key = `${owner}:${id}:${index}`;
      const mesh = new THREE.Mesh(this.handleGeo, owner === 'linha' ? this.handleMat : this.spurMat);
      mesh.position.set(p.x, p.y + 0.9, p.z);
      mesh.renderOrder = 12;
      this.group.add(mesh);
      this.handles.push({ key, owner, id, index, mesh });
    };
    for (const line of rail.lines) line.points.forEach((p, i) => add('linha', line.id, i, p));
    for (const t of rail.turnouts) if (t.kind === 'ramal' && t.points) t.points.forEach((p, i) => add('ramal', t.id, i, p));
    this.paintHandles();
  }

  private paintHandles(): void {
    const selKey = this.selection?.kind === 'ponto' ? this.selection.key : null;
    for (const h of this.handles) h.mesh.material = h.key === selKey ? this.handleSel : h.owner === 'linha' ? this.handleMat : this.spurMat;
  }

  /** Mantém alças e anéis legíveis em qualquer distância de câmera. */
  frame(): void {
    if (!this.active) return;
    const rig = this.host.rig;
    const size = rig.mode === 'superior' ? rig.zoom * 0.022 : clamp(rig.dist * 0.014, 0.8, 7);
    for (const h of this.handles) h.mesh.scale.setScalar(size);
    const sel = this.selection;
    if (sel?.kind === 'objeto') {
      const o = this.host.project.objects.find((x) => x.id === sel.id);
      const t = o && OBJECT_BY_ID.get(o.type);
      if (o && t) {
        this.selRing.visible = true;
        this.selRing.position.set(o.x, this.host.terrain.heightAt(o.x, o.z) + 0.4, o.z);
        this.selRing.scale.setScalar(t.radius * o.scale);
      }
    } else {
      this.selRing.visible = false;
    }
  }

  // --- Gestos -------------------------------------------------------------------

  private ground(ev: { clientX: number; clientY: number }): THREE.Vector3 | null {
    if (this.flat) return new THREE.Vector3(this.flat.x, this.host.terrain.heightAt(this.flat.x, this.flat.z), this.flat.z);
    const ray = this.host.rig.rayFrom(ev);
    const hit = this.host.stage.pickGround(ray);
    if (hit) return hit;
    const plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0);
    return ray.ray.intersectPlane(plane, new THREE.Vector3());
  }

  private pickHandle(ev: PointerEvent): Handle | null {
    if (this.flat) {
      let best: Handle | null = null;
      let bestD = Math.max(this.flatTol, 3);
      for (const h of this.handles) {
        const d = Math.hypot(h.mesh.position.x - this.flat.x, h.mesh.position.z - this.flat.z);
        if (d < bestD) {
          bestD = d;
          best = h;
        }
      }
      return best;
    }
    const hits = this.host.rig.rayFrom(ev).intersectObjects(
      this.handles.map((h) => h.mesh),
      false,
    );
    return hits.length ? (this.handles.find((h) => h.mesh === hits[0].object) ?? null) : null;
  }

  /** Início de gesto com o botão principal. Devolve true se a ferramenta consome o arrasto. */
  down(ev: PointerEvent): boolean {
    if (!this.active) return false;
    const host = this.host;
    if (this.tool === 'trilho' && !this.drawing) {
      const h = this.pickHandle(ev);
      if (h) {
        this.selection = { kind: 'ponto', key: h.key };
        this.paintHandles();
        this.drag = { kind: 'ponto', handle: h, working: cloneProject(host.project.rail), before: capture(host.project, host.sim), moved: false, adjusted: 0 };
        return true;
      }
      return false;
    }
    if (this.tool === 'selecionar') {
      const id = this.flat ? this.pickObjectFlat() : host.stage.pickObject(host.rig.rayFrom(ev));
      if (id) {
        const o = host.project.objects.find((x) => x.id === id)!;
        const g = this.ground(ev);
        this.selection = { kind: 'objeto', id };
        this.drag = {
          kind: 'objeto',
          id,
          start: { ...o },
          before: capture(host.project, host.sim),
          offset: g ? new THREE.Vector3(o.x - g.x, 0, o.z - g.z) : new THREE.Vector3(),
          moved: false,
        };
        return true;
      }
      return false;
    }
    if (this.tool === 'relevo') {
      const g = this.ground(ev);
      if (!g) return false;
      this.drag = { kind: 'relevo', before: host.terrain.base.slice(), rect: null, level: host.terrain.baseAt(g.x, g.z), last: null };
      this.dab(g);
      return true;
    }
    if (this.tool === 'cenario') {
      const g = this.ground(ev);
      if (!g) return false;
      this.drag = { kind: 'cenario', before: capture(host.project, host.sim), placed: 0, last: null };
      this.placeAt(g, true);
      return true;
    }
    return false;
  }

  move(ev: PointerEvent, dragging: boolean): void {
    if (!this.active) return;
    const g = this.ground(ev);
    this.hover = g;
    const host = this.host;
    const d = this.drag;
    if (d && dragging && g) {
      if (d.kind === 'ponto') {
        d.moved = true;
        // Recomeça do traçado original a cada movimento: os vizinhos se ajustam em função
        // de onde o ponto está agora e voltam ao lugar se o jogador recuar.
        d.working = cloneProject(host.project.rail);
        const pt = this.pointOf(d.working, d.handle);
        if (pt) {
          pt.x = clamp(g.x, -host.terrain.halfW + 8, host.terrain.halfW - 8);
          pt.z = clamp(g.z, -host.terrain.halfD + 8, host.terrain.halfD - 8);
          const origin = this.pointOf(host.project.rail, d.handle) ?? pt;
          d.adjusted = accommodatePoint(d.working, d.handle, this.bench(), 'planta', origin).adjusted;
          for (const h of this.handles) {
            const p = this.pointOf(d.working, h);
            if (p) h.mesh.position.set(p.x, p.y + 0.9, p.z);
          }
          this.previewRail(d.working, d.handle.owner === 'linha' ? d.handle.id : (d.working.turnouts.find((t) => t.id === d.handle.id)?.lineId ?? ''));
        }
      } else if (d.kind === 'objeto') {
        const o = host.project.objects.find((x) => x.id === d.id);
        if (o) {
          d.moved = true;
          o.x = g.x + d.offset.x;
          o.z = g.z + d.offset.z;
          const view = host.stage.objects.get(o.id);
          if (view) host.stage.placeObject(view, o, host.terrain);
          const issue = placementIssue(OBJECT_BY_ID.get(o.type)!, o.x, o.z, o.scale, host.sim.net, host.terrain);
          this.issues = issue ? [issue] : [];
          (this.selRing.material as THREE.MeshBasicMaterial).color.set(issue ? COLORS.bad : COLORS.pick);
        }
      } else if (d.kind === 'relevo') {
        if (!d.last || d.last.distanceTo(g) > this.brush.radius * 0.22) this.dab(g);
      } else if (d.kind === 'cenario') {
        this.placeAt(g, false);
      }
    }
    // Prévia sob o cursor, sem gesto em curso.
    if (this.tool === 'relevo' && g) {
      this.ring.visible = true;
      this.ring.position.set(g.x, g.y + 0.5, g.z);
      this.ring.scale.setScalar(this.brush.radius);
    } else if (this.tool === 'cenario' && g) {
      this.updateGhost(g);
    } else if (this.tool === 'desvio' && g && !d) {
      this.previewTurnout(g);
    } else if (this.tool === 'trilho' && this.drawing && g) {
      this.previewDrawing(g);
    }
  }

  up(_ev: PointerEvent, wasClick: boolean): void {
    const d = this.drag;
    this.drag = null;
    if (!d) return;
    const host = this.host;
    if (d.kind === 'ponto') {
      this.preview.visible = false;
      this.preview2.visible = false;
      if (!d.moved || wasClick) {
        this.issues = [];
        this.rebuildHandles();
        return;
      }
      if (this.commitRail('Mover ponto da via', d.working, d.before) && d.adjusted > 0) this.neighboursNote(d.adjusted, 'o raio mínimo de 30 m');
    } else if (d.kind === 'objeto') {
      const o = host.project.objects.find((x) => x.id === d.id);
      (this.selRing.material as THREE.MeshBasicMaterial).color.set(COLORS.pick);
      if (!o || !d.moved || wasClick) return;
      const issue = placementIssue(OBJECT_BY_ID.get(o.type)!, o.x, o.z, o.scale, host.sim.net, host.terrain);
      if (issue) {
        Object.assign(o, d.start);
        host.toast(`Movimento desfeito: ${issue}`, 'aviso');
        host.sound('erro');
        this.issues = [];
        host.objectsChanged();
        return;
      }
      this.issues = [];
      // A estação leva a parada e a plataforma junto.
      if (o.type === 'estacao') anchorStation(host.project, host.sim.net, o.id);
      this.stations();
      host.history.push(snapshotEntry('Mover peça', host.project, host.sim, d.before, capture(host.project, host.sim), () => this.afterUndo()));
      host.objectsChanged();
    } else if (d.kind === 'relevo') {
      if (!d.rect) return;
      const rect = d.rect;
      const span = longestBridge(host.terrain, host.sim);
      if (span > MAX_BRIDGE_SPAN) {
        host.terrain.base.set(d.before);
        host.terrainChanged(null, true);
        host.toast(`Gesto cancelado: a via precisaria de uma ponte de ${Math.round(span)} m (máximo ${MAX_BRIDGE_SPAN} m).`, 'aviso');
        host.sound('erro');
        return;
      }
      const helper = new Terrain(host.terrain.halfW * 2, host.terrain.halfD * 2);
      helper.base.set(d.before);
      const patch = { rect, before: helper.copyRect(rect), after: host.terrain.copyRect(rect) };
      const labels = { elevar: 'Elevar relevo', rebaixar: 'Rebaixar relevo', nivelar: 'Nivelar relevo', agua: 'Pintar água' };
      host.history.push(terrainEntry(labels[this.brush.kind], host.terrain, patch, () => host.terrainChanged(null, true)));
      host.terrainChanged(rect, true);
    } else if (d.kind === 'cenario') {
      if (d.placed === 0) return;
      const label = d.placed > 1 ? `Distribuir ${d.placed} peças` : 'Colocar peça';
      if (this.stations()) host.toast('Estação ligada à via: ganhou plataforma e parada.', 'ok');
      host.history.push(snapshotEntry(label, host.project, host.sim, d.before, capture(host.project, host.sim), () => this.afterUndo()));
      host.sound('ferramenta');
      host.objectsChanged();
    }
  }

  /** Clique simples (sem arrasto) que nenhuma ferramenta consumiu no pointerdown. */
  click(ev: PointerEvent): void {
    if (!this.active) return;
    const host = this.host;
    const g = this.ground(ev);
    if (this.tool === 'selecionar') {
      this.selection = null;
      return;
    }
    if (!g) return;
    if (this.tool === 'trilho') {
      if (this.drawing) {
        const first = this.drawing[0];
        if (this.drawing.length >= 4 && first && Math.hypot(first.x - g.x, first.z - g.z) < 9) {
          this.finishDrawing();
          return;
        }
        this.drawing.push({ x: clamp(g.x, -host.terrain.halfW + 8, host.terrain.halfW - 8), y: 0, z: clamp(g.z, -host.terrain.halfD + 8, host.terrain.halfD - 8) });
        host.sound('clique');
        this.previewDrawing(g);
        return;
      }
      // Clique na linha: insere um ponto sem mudar a forma.
      let best: { lineId: string; s: number; d: number; loop: Polyline } | null = null;
      for (const line of host.project.rail.lines) {
        const loop = sampleClosed(line.points);
        const n = loop.nearest({ x: g.x, y: 0, z: g.z });
        if (n.d < 5 && (!best || n.d < best.d)) best = { lineId: line.id, s: n.s, d: n.d, loop };
      }
      if (best) {
        const before = capture(host.project, host.sim);
        const rail = cloneProject(host.project.rail);
        const line = rail.lines.find((l) => l.id === best!.lineId)!;
        if (line.points.length >= 64) {
          host.toast('Este circuito já tem o máximo de 64 pontos.', 'aviso');
          return;
        }
        const index = line.points.filter((p) => best!.loop.nearest(p).s <= best!.s).length;
        line.points.splice(index, 0, best.loop.pointAt(best.s));
        if (this.commitRail('Inserir ponto na via', rail, before)) this.selection = { kind: 'ponto', key: `linha:${line.id}:${index}` };
        this.paintHandles();
      } else {
        this.selection = null;
        this.paintHandles();
      }
      return;
    }
    if (this.tool === 'desvio') {
      // Clique numa agulha existente seleciona o desvio.
      for (const sw of host.sim.net.switches) {
        if (Math.hypot(sw.pos.x - g.x, sw.pos.z - g.z) < 7) {
          this.selection = { kind: 'desvio', id: sw.turnoutId };
          return;
        }
      }
      this.previewTurnout(g);
      const cand = this.pendingTurnout;
      if (!cand) return;
      if (!cand.ok) {
        host.toast(cand.reason ?? 'Desvio inválido neste ponto.', 'aviso');
        host.sound('erro');
        return;
      }
      const before = capture(host.project, host.sim);
      const added = cand.rail.turnouts[cand.rail.turnouts.length - 1];
      if (this.commitRail(`Criar ${added.name}`, cand.rail, before)) this.selection = { kind: 'desvio', id: added.id };
      this.preview.visible = false;
      this.pendingTurnout = null;
    }
  }

  wheel(ev: WheelEvent): boolean {
    if (!this.active || this.tool !== 'relevo' || !ev.shiftKey) return false;
    this.brush.radius = clamp(Math.round(this.brush.radius - Math.sign(ev.deltaY || ev.deltaX) * 2), 4, 40);
    this.ring.scale.setScalar(this.brush.radius);
    return true;
  }

  /** Esc: cancela o gesto em curso sem deixar rastro no histórico. */
  cancelGesture(): boolean {
    const d = this.drag;
    this.drag = null;
    const host = this.host;
    if (this.drawing) {
      this.drawing = null;
      this.preview.visible = false;
      this.issues = [];
      return true;
    }
    if (!d) return false;
    if (d.kind === 'ponto') {
      this.preview.visible = false;
      this.preview2.visible = false;
      this.issues = [];
      this.rebuildHandles();
    } else if (d.kind === 'objeto') {
      const o = host.project.objects.find((x) => x.id === d.id);
      if (o) Object.assign(o, d.start);
      this.issues = [];
      host.objectsChanged();
    } else if (d.kind === 'relevo') {
      host.terrain.base.set(d.before);
      host.terrainChanged(null, true);
    } else if (d.kind === 'cenario') {
      host.project.objects = cloneProject(d.before.objects);
      host.objectsChanged();
    }
    return true;
  }

  private bench(): { width: number; depth: number } {
    return { width: this.host.terrain.halfW * 2, depth: this.host.terrain.halfD * 2 };
  }

  private neighboursNote(count: number, limit: string): void {
    this.host.toast(`${count === 1 ? 'Um ponto vizinho acompanhou' : `${count} pontos vizinhos acompanharam`} para manter ${limit}.`, 'info');
  }

  /** Atualiza as paradas das estações antes de fechar a entrada de histórico. */
  private stations(): boolean {
    const changed = syncStations(this.host.project, this.host.sim.net);
    this.host.sim.setStops(this.host.project.stops);
    return changed;
  }

  /** Peça sob o ponto do mapa: a de centro mais próximo dentro da própria área ocupada. */
  private pickObjectFlat(): string | null {
    if (!this.flat) return null;
    let best: string | null = null;
    let bestScore = 1;
    for (const o of this.host.project.objects) {
      const t = OBJECT_BY_ID.get(o.type);
      if (!t) continue;
      const reach = Math.max(t.radius * o.scale * 0.85, this.flatTol);
      const score = Math.hypot(o.x - this.flat.x, o.z - this.flat.z) / reach;
      if (score < bestScore) {
        bestScore = score;
        best = o.id;
      }
    }
    return best;
  }

  /** Prévia em planta das ferramentas, para o mapa 2D. */
  overlay2d(): Overlay2D {
    const out: Overlay2D = { lines: [], ring: null, sel: null, handles: [], points: [] };
    if (!this.active) return out;
    for (const line of [this.preview, this.preview2]) {
      const pts = line.userData.pts as Vec3[] | undefined;
      if (line.visible && pts && pts.length > 1) out.lines.push({ pts, color: (line.material as THREE.LineBasicMaterial).color.getHex() });
    }
    if (this.ring.visible) {
      out.ring = { x: this.ring.position.x, z: this.ring.position.z, r: this.ring.scale.x, color: (this.ring.material as THREE.MeshBasicMaterial).color.getHex() };
    }
    const sel = this.selection;
    if (sel?.kind === 'objeto') {
      const o = this.host.project.objects.find((x) => x.id === sel.id);
      const t = o && OBJECT_BY_ID.get(o.type);
      if (o && t) out.sel = { x: o.x, z: o.z, r: t.radius * o.scale };
    }
    const selKey = sel?.kind === 'ponto' ? sel.key : null;
    for (const h of this.handles) {
      out.handles.push({ x: h.mesh.position.x, z: h.mesh.position.z, selected: h.key === selKey, spur: h.owner === 'ramal' });
    }
    if (this.drawing) out.points = this.drawing;
    return out;
  }

  // --- Trilho -------------------------------------------------------------------

  private previewRail(rail: RailLayout, lineId: string): void {
    const line = rail.lines.find((l) => l.id === lineId);
    const check = checkRail(this.host.sim, rail, this.host.terrain);
    this.issues = check.issues.slice(0, 3).map((i) => i.message);
    const color = check.ok ? COLORS.ok : COLORS.bad;
    (this.preview.material as THREE.LineBasicMaterial).color.set(color);
    (this.preview2.material as THREE.LineBasicMaterial).color.set(color);
    if (!line || line.points.length < 3) return;
    const loop = sampleClosed(line.points);
    setLine(this.preview, loop.resample(2));
    const extra: Vec3[] = [];
    for (const t of rail.turnouts.filter((x) => x.lineId === lineId)) {
      const s = t.at * loop.length;
      const path = t.kind === 'passagem' ? passingPath(loop, s, t) : spurPath(loop, s, t);
      const pts = path.resample(2);
      // Liga os trechos com um salto invisível repetindo a ponta.
      if (extra.length) extra.push(extra[extra.length - 1], pts[0]);
      extra.push(...pts);
    }
    setLine(this.preview2, extra);
  }

  private commitRail(label: string, rail: RailLayout, before: Snapshot): boolean {
    const host = this.host;
    const check = checkRail(host.sim, rail, host.terrain);
    if (!check.ok) {
      this.issues = [];
      host.toast(`Alteração recusada: ${check.reason}`, 'aviso');
      host.sound('erro');
      this.rebuildHandles();
      return false;
    }
    const lost = host.project.rail.turnouts.filter((t) => !rail.turnouts.some((x) => x.id === t.id)).map((t) => t.id);
    const displaced = host.sim.trains.filter((tr) => tr.path.some((d) => lost.includes(host.sim.net.segments.get(d.seg)?.trackId ?? '')));
    applyRail(host.project, host.sim, rail);
    this.stations();
    for (const tr of displaced) host.toast(`${tr.name} foi reposicionado na linha principal.`, 'info');
    host.history.push(snapshotEntry(label, host.project, host.sim, before, capture(host.project, host.sim), () => this.afterUndo()));
    this.issues = [];
    host.sound('ferramenta');
    host.railChanged();
    this.rebuildHandles();
    return true;
  }

  private afterUndo(): void {
    this.host.railChanged();
    this.host.objectsChanged();
    this.refresh();
  }

  startDrawing(): void {
    this.setTool('trilho');
    this.drawing = [];
    this.selection = null;
    this.host.toast('Novo circuito: clique no chão para marcar os pontos.', 'info');
  }

  cancelDrawing(): void {
    this.drawing = null;
    this.preview.visible = false;
    this.issues = [];
  }

  private previewDrawing(cursor: THREE.Vector3): void {
    if (!this.drawing) return;
    const pts = [...this.drawing, { x: cursor.x, y: 0, z: cursor.z }];
    const first = this.drawing[0];
    const closing = this.drawing.length >= 4 && first && Math.hypot(first.x - cursor.x, first.z - cursor.z) < 9;
    const curve = closing ? sampleClosed(this.drawing) : pts.length >= 2 ? sampleOpen(pts) : null;
    (this.preview.material as THREE.LineBasicMaterial).color.set(closing ? COLORS.pick : COLORS.ok);
    if (curve) setLine(this.preview, curve.resample(2).map((p) => ({ x: p.x, y: this.host.terrain.heightAt(p.x, p.z), z: p.z })));
    this.issues = this.drawing.length < 4 ? [] : closing ? [] : ['Clique no primeiro ponto para fechar o circuito.'];
  }

  private finishDrawing(): void {
    const host = this.host;
    const pts = this.drawing;
    this.drawing = null;
    this.preview.visible = false;
    if (!pts) return;
    const before = capture(host.project, host.sim);
    const rail = cloneProject(host.project.rail);
    const n = rail.lines.length + 1;
    rail.lines.push({ id: newId('linha'), name: `Circuito ${n}`, points: pts });
    this.commitRail(`Criar Circuito ${n}`, rail, before);
  }

  raisePoint(dir: 1 | -1): void {
    const sel = this.selection;
    if (sel?.kind !== 'ponto') return;
    const h = this.handles.find((x) => x.key === sel.key);
    if (!h) return;
    const before = capture(this.host.project, this.host.sim);
    const rail = cloneProject(this.host.project.rail);
    const pt = this.pointOf(rail, h);
    if (!pt) return;
    const origin = { ...pt };
    pt.y = clamp(Math.round((pt.y + dir * 0.5) * 2) / 2, -1, 30);
    const adjusted = accommodatePoint(rail, h, this.bench(), 'altura', origin).adjusted;
    if (this.commitRail(dir > 0 ? 'Subir ponto da via' : 'Descer ponto da via', rail, before) && adjusted > 0) this.neighboursNote(adjusted, 'a rampa máxima de 4%');
  }

  removeLine(id: string): void {
    const host = this.host;
    const before = capture(host.project, host.sim);
    const rail = cloneProject(host.project.rail);
    rail.lines = rail.lines.filter((l) => l.id !== id);
    rail.turnouts = rail.turnouts.filter((t) => t.lineId !== id);
    this.commitRail('Remover circuito', rail, before);
  }

  // --- Desvio -------------------------------------------------------------------

  private previewTurnout(g: THREE.Vector3): void {
    const host = this.host;
    let best: { lineId: string; s: number; d: number; loop: Polyline } | null = null;
    for (const line of host.project.rail.lines) {
      const loop = sampleClosed(line.points);
      const n = loop.nearest({ x: g.x, y: 0, z: g.z });
      if (n.d < 12 && (!best || n.d < best.d)) best = { lineId: line.id, s: n.s, d: n.d, loop };
    }
    if (!best) {
      this.preview.visible = false;
      this.pendingTurnout = null;
      this.issues = [];
      return;
    }
    const rail = cloneProject(host.project.rail);
    const count = rail.turnouts.filter((t) => t.kind === this.turnout.kind).length + 1;
    const t: Turnout = {
      id: newId('desvio'),
      name: this.turnout.kind === 'ramal' ? `Ramal ${count}` : `Passagem ${String.fromCharCode(65 + (count % 26))}`,
      lineId: best.lineId,
      kind: this.turnout.kind,
      at: best.s / best.loop.length,
      side: this.turnout.side,
      length: this.turnout.length,
    };
    if (t.kind === 'ramal') t.points = defaultSpurPoints(best.loop, best.s, t.side, t.length);
    rail.turnouts.push(t);
    const check = checkRail(host.sim, rail, host.terrain);
    this.pendingTurnout = { rail, ok: check.ok, reason: check.reason };
    this.issues = check.issues.slice(0, 2).map((i) => i.message);
    const path = t.kind === 'passagem' ? passingPath(best.loop, best.s, t) : spurPath(best.loop, best.s, t);
    (this.preview.material as THREE.LineBasicMaterial).color.set(check.ok ? COLORS.ok : COLORS.bad);
    const pts = path.resample(2);
    // Marca o batente (ou a agulha de retorno) com um traço transversal na ponta.
    const end = pts[pts.length - 1];
    const dir = path.tangentAt(path.length);
    const cross = [
      { x: end.x + dir.z * 3, y: end.y, z: end.z - dir.x * 3 },
      { x: end.x - dir.z * 3, y: end.y, z: end.z + dir.x * 3 },
    ];
    setLine(this.preview, [...pts, cross[0], cross[1]]);
  }

  // --- Relevo -------------------------------------------------------------------

  private dab(g: THREE.Vector3): void {
    const d = this.drag;
    if (!d || d.kind !== 'relevo') return;
    const t = this.host.terrain;
    const strength = this.brush.kind === 'elevar' || this.brush.kind === 'rebaixar' ? this.brush.strength * 1.4 : this.brush.strength;
    const rect = t.brush(this.brush.kind, g.x, g.z, this.brush.radius, strength, d.level);
    d.rect = unionRect(d.rect, rect);
    d.last = g.clone();
    this.host.terrainChanged(rect, false);
  }

  // --- Cenário e seleção ----------------------------------------------------------

  private clearGhost(): void {
    if (this.ghost) this.group.remove(this.ghost);
    this.ghost = null;
    this.ghostType = '';
  }

  private updateGhost(g: THREE.Vector3): void {
    const host = this.host;
    if (this.ghostType !== this.objectType) {
      this.clearGhost();
      this.ghost = host.stage.makeGhost(this.objectType);
      this.ghostType = this.objectType;
      this.group.add(this.ghost);
    }
    const type = OBJECT_BY_ID.get(this.objectType)!;
    const issue = placementIssue(type, g.x, g.z, 1, host.sim.net, host.terrain);
    this.ghost!.position.set(g.x, host.terrain.heightAt(g.x, g.z), g.z);
    this.ghost!.rotation.y = this.ghostRot;
    this.ring.visible = true;
    this.ring.position.set(g.x, g.y + 0.4, g.z);
    this.ring.scale.setScalar(type.radius);
    (this.ring.material as THREE.MeshBasicMaterial).color.set(issue ? COLORS.bad : COLORS.ok);
    if (!this.drag) this.issues = issue ? [issue] : [];
  }

  private placeAt(g: THREE.Vector3, first: boolean): void {
    const d = this.drag;
    if (!d || d.kind !== 'cenario') return;
    const host = this.host;
    const type = OBJECT_BY_ID.get(this.objectType)!;
    if (!first && d.last && d.last.distanceTo(g) < type.spacing) return;
    if (host.project.objects.length >= OBJECT_LIMIT) {
      if (first) host.toast(`A maquete chegou ao limite de ${OBJECT_LIMIT} peças.`, 'aviso');
      return;
    }
    const issue = placementIssue(type, g.x, g.z, 1, host.sim.net, host.terrain);
    if (issue) {
      if (first) {
        host.toast(issue, 'aviso');
        host.sound('erro');
      }
      return;
    }
    // Variação leve em séries, para a fileira não parecer carimbada.
    const jitter = d.placed > 0 && type.group === 'Vegetação' ? (Math.sin(g.x * 12.9 + g.z * 78.2) * 0.5 + 0.5) * 0.3 - 0.15 : 0;
    const rot = type.group === 'Vegetação' ? this.ghostRot + d.placed * 1.3 : this.ghostRot;
    host.project.objects.push({ id: newId('obj'), type: type.id, x: g.x, z: g.z, rot, scale: 1 + jitter });
    d.placed += 1;
    d.last = g.clone();
    host.objectsChanged();
  }

  rotate(dir: 1 | -1): void {
    const step = (Math.PI / 12) * dir;
    if (this.tool === 'cenario') {
      this.ghostRot += step;
      if (this.ghost) this.ghost.rotation.y = this.ghostRot;
      return;
    }
    this.editSelected('Girar peça', (o) => {
      o.rot += step;
    });
  }

  scale(dir: 1 | -1): void {
    this.editSelected('Dimensionar peça', (o) => {
      o.scale = clamp(Math.round((o.scale + dir * 0.1) * 10) / 10, 0.5, 2.5);
    });
  }

  private editSelected(label: string, fn: (o: SceneObject) => void): void {
    const sel = this.selection;
    const host = this.host;
    if (sel?.kind !== 'objeto') return;
    const o = host.project.objects.find((x) => x.id === sel.id);
    if (!o) return;
    const before = capture(host.project, host.sim);
    const prev = { ...o };
    fn(o);
    const issue = placementIssue(OBJECT_BY_ID.get(o.type)!, o.x, o.z, o.scale, host.sim.net, host.terrain);
    if (issue) {
      Object.assign(o, prev);
      host.toast(issue, 'aviso');
      return;
    }
    host.history.push(snapshotEntry(label, host.project, host.sim, before, capture(host.project, host.sim), () => this.afterUndo()));
    host.objectsChanged();
  }

  duplicate(): void {
    const sel = this.selection;
    const host = this.host;
    if (sel?.kind !== 'objeto') return;
    const o = host.project.objects.find((x) => x.id === sel.id);
    const type = o && OBJECT_BY_ID.get(o.type);
    if (!o || !type) return;
    if (host.project.objects.length >= OBJECT_LIMIT) {
      host.toast(`A maquete chegou ao limite de ${OBJECT_LIMIT} peças.`, 'aviso');
      return;
    }
    const before = capture(host.project, host.sim);
    for (const [dx, dz] of [[1, 0], [0, 1], [-1, 0], [0, -1], [1, 1], [-1, -1]]) {
      const x = o.x + dx * type.spacing;
      const z = o.z + dz * type.spacing;
      if (placementIssue(type, x, z, o.scale, host.sim.net, host.terrain)) continue;
      const copy: SceneObject = { ...o, id: newId('obj'), x, z };
      host.project.objects.push(copy);
      this.selection = { kind: 'objeto', id: copy.id };
      this.stations();
      host.history.push(snapshotEntry('Duplicar peça', host.project, host.sim, before, capture(host.project, host.sim), () => this.afterUndo()));
      host.objectsChanged();
      return;
    }
    host.toast('Não há espaço livre ao lado para a cópia.', 'aviso');
  }

  deleteSelection(): void {
    const sel = this.selection;
    const host = this.host;
    if (!sel) return;
    const before = capture(host.project, host.sim);
    if (sel.kind === 'objeto') {
      host.project.objects = host.project.objects.filter((o) => o.id !== sel.id);
      this.selection = null;
      this.stations();
      host.history.push(snapshotEntry('Excluir peça', host.project, host.sim, before, capture(host.project, host.sim), () => this.afterUndo()));
      host.objectsChanged();
    } else if (sel.kind === 'ponto') {
      const h = this.handles.find((x) => x.key === sel.key);
      if (!h) return;
      const rail = cloneProject(host.project.rail);
      if (h.owner === 'linha') {
        const line = rail.lines.find((l) => l.id === h.id)!;
        if (line.points.length <= 4) {
          host.toast('Um circuito precisa de pelo menos quatro pontos.', 'aviso');
          return;
        }
        line.points.splice(h.index, 1);
      } else {
        const t = rail.turnouts.find((x) => x.id === h.id)!;
        if (!t.points || t.points.length <= 1) {
          host.toast('O ramal precisa de pelo menos um ponto além da agulha.', 'aviso');
          return;
        }
        t.points.splice(h.index, 1);
      }
      this.selection = null;
      this.commitRail('Remover ponto da via', rail, before);
    } else {
      const rail = cloneProject(host.project.rail);
      const t = rail.turnouts.find((x) => x.id === sel.id);
      rail.turnouts = rail.turnouts.filter((x) => x.id !== sel.id);
      this.selection = null;
      this.commitRail(`Remover ${t?.name ?? 'desvio'}`, rail, before);
    }
  }

  setTurnout(patch: Partial<EditorInfo['turnout']>): void {
    Object.assign(this.turnout, patch);
    const min = this.turnout.kind === 'passagem' ? RAIL_LIMITS.minPassingLength : RAIL_LIMITS.minSpurLength;
    const max = this.turnout.kind === 'passagem' ? RAIL_LIMITS.maxPassingLength : RAIL_LIMITS.maxSpurLength;
    this.turnout.length = clamp(this.turnout.length, min, max);
    if (this.hover && this.tool === 'desvio') this.previewTurnout(this.hover);
  }

  setObjectType(type: string): void {
    if (!OBJECT_BY_ID.has(type)) return;
    this.objectType = type;
    this.tool = 'cenario';
    if (this.hover) this.updateGhost(this.hover);
  }
}
