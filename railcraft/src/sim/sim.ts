// Simulação determinística, independente de renderização.
// Ordem por passo: comandos → rotas → limites e freios → avanço → paradas e voltas → eventos.

import { STEP } from '../core/clock';
import { Emitter } from '../core/events';
import { clamp } from '../core/math';
import { RAIL_LIMITS, TrackAnchor } from '../rail/layout';
import { DirSeg, NetNode, NetPos, Network, SwitchNode, hop, resolveAnchor } from '../rail/network';
import { Train, interiorNodes, moveTrain } from './train';

export interface StopDef {
  id: string;
  name: string;
  kind: 'estacao' | 'parada';
  anchor: TrackAnchor;
  /** Espera em segundos simulados. */
  wait: number;
}
export interface StopRt extends StopDef {
  pos: NetPos;
}

export type RouteEvent =
  | { type: 'parada'; dist: number; stop: StopRt }
  | { type: 'agulha'; dist: number; node: SwitchNode; facing: boolean; exit: 0 | 1 }
  | { type: 'fim'; dist: number; node: NetNode };

export interface RouteSpan {
  seg: string;
  /** Faixa em coordenadas do trecho (from < to). */
  from: number;
  to: number;
  /** Sentido de marcha sobre o trecho (+1 = de a para b). */
  dir: 1 | -1;
}
export interface Route {
  spans: RouteSpan[];
  events: RouteEvent[];
  endDist: number | null;
}

export type Command =
  | { type: 'throttle'; train: string; value: number }
  | { type: 'brake'; train: string; value: number }
  | { type: 'reverser'; train: string; value: 1 | -1 }
  | { type: 'emergency'; train: string }
  | { type: 'reset'; train: string }
  | { type: 'assist'; train: string; value: boolean }
  | { type: 'lights'; train: string; value: boolean }
  | { type: 'bell'; train: string; value: boolean }
  | { type: 'horn'; train: string }
  | { type: 'switch'; node: string; state?: 0 | 1 };

export interface SimEvents {
  switchChanged: { node: SwitchNode; by: 'jogador' | 'trem' };
  switchBlocked: { node: SwitchNode; train: Train; text: string };
  stopArrived: { train: Train; stop: StopRt; error: number };
  stopDeparted: { train: Train; stop: StopRt; auto: boolean };
  stopMissed: { train: Train; stop: StopRt };
  bufferReached: { train: Train; node: NetNode };
  lap: { train: Train; laps: number };
  reverser: { train: Train; ok: boolean; text: string };
  emergency: { train: Train; on: boolean };
  horn: { train: Train };
  started: { train: Train };
}

const G = 9.81;
const ROLL = 0.02;
const AERO = 0.000326;

export class Sim {
  net: Network;
  trains: Train[] = [];
  stops: StopRt[] = [];
  readonly events = new Emitter<SimEvents>();
  time = 0;
  steps = 0;
  private queue: Command[] = [];

  constructor(net: Network) {
    this.net = net;
  }

  setStops(defs: StopDef[]): void {
    this.stops = [];
    for (const d of defs) {
      const pos = resolveAnchor(this.net, d.anchor);
      if (pos) this.stops.push({ ...d, pos });
    }
  }

  train(id: string): Train | undefined {
    return this.trains.find((t) => t.id === id);
  }

  command(cmd: Command): void {
    this.queue.push(cmd);
  }

  /** Trem cuja composição cobre a agulha, se houver. */
  lockedBy(nodeId: string): Train | null {
    for (const tr of this.trains) if (interiorNodes(this.net, tr).includes(nodeId)) return tr;
    return null;
  }

  /** Aplica os comandos pendentes em ordem. Vale também com o relógio pausado. */
  flush(): void {
    const queue = this.queue;
    this.queue = [];
    for (const cmd of queue) this.apply(cmd);
  }

  private apply(cmd: Command): void {
    if (cmd.type === 'switch') {
      this.applySwitch(cmd.node, cmd.state);
      return;
    }
    const tr = this.train(cmd.train);
    if (!tr) return;
    switch (cmd.type) {
      case 'throttle':
        if (tr.emergency) return;
        tr.throttle = clamp(cmd.value, 0, 1);
        break;
      case 'brake':
        tr.brake = clamp(cmd.value, 0, 1);
        if (tr.brake > 0 && tr.assist.state === 'aguardando') tr.assist.manualHold = true;
        break;
      case 'reverser': {
        if (cmd.value === tr.reverser) return;
        if (Math.abs(tr.v) > 0.02) {
          this.events.emit('reverser', { train: tr, ok: false, text: 'Pare o trem antes de inverter o sentido.' });
        } else if (tr.throttle > 0) {
          this.events.emit('reverser', { train: tr, ok: false, text: 'Zere o regulador antes de inverter o sentido.' });
        } else {
          tr.reverser = cmd.value;
          tr.atBuffer = false;
          tr.assist.state = 'procurando';
          tr.assist.target = null;
          this.events.emit('reverser', {
            train: tr,
            ok: true,
            text: cmd.value > 0 ? 'Sentido: para a frente.' : 'Sentido: ré.',
          });
        }
        break;
      }
      case 'emergency':
        if (!tr.emergency) {
          tr.emergency = true;
          tr.throttle = 0;
          this.events.emit('emergency', { train: tr, on: true });
        }
        break;
      case 'reset':
        if (tr.emergency && Math.abs(tr.v) < 0.02) {
          tr.emergency = false;
          tr.brake = 0;
          this.events.emit('emergency', { train: tr, on: false });
        }
        break;
      case 'assist':
        tr.assist.enabled = cmd.value;
        tr.assist.state = 'procurando';
        tr.assist.target = null;
        tr.assist.wait = 0;
        break;
      case 'lights':
        tr.lights = cmd.value;
        break;
      case 'bell':
        tr.bell = cmd.value;
        break;
      case 'horn':
        this.events.emit('horn', { train: tr });
        break;
    }
  }

  private applySwitch(nodeId: string, state?: 0 | 1): void {
    const node = this.net.nodes.get(nodeId);
    if (!node || node.type !== 'switch') return;
    const next = state ?? ((1 - node.state) as 0 | 1);
    if (next === node.state) return;
    const holder = this.lockedBy(nodeId);
    if (holder) {
      this.events.emit('switchBlocked', {
        node,
        train: holder,
        text: `${node.name} bloqueada: ${holder.name} ainda está sobre a agulha. Ela libera quando o último eixo sair.`,
      });
      return;
    }
    node.state = next;
    this.events.emit('switchChanged', { node, by: 'jogador' });
    // Na passagem, alinha a agulha parceira para o mesmo caminho, se estiver livre.
    const partnerId = nodeId.endsWith(':in') ? nodeId.replace(/:in$/, ':out') : nodeId.replace(/:out$/, ':in');
    const partner = this.net.nodes.get(partnerId);
    if (partner && partner !== node && partner.type === 'switch' && partner.state !== next && !this.lockedBy(partnerId)) {
      partner.state = next;
      this.events.emit('switchChanged', { node: partner, by: 'jogador' });
    }
  }

  /**
   * Caminho previsto à frente da ponta que lidera no sentido `sense`
   * (+1 = cabeça, -1 = cauda), seguindo as agulhas como estão agora.
   */
  route(tr: Train, sense: 1 | -1, maxDist: number): Route {
    const spans: RouteSpan[] = [];
    const events: RouteEvent[] = [];
    let endDist: number | null = null;
    if (tr.path.length === 0) return { spans, events, endDist };
    let cur: DirSeg;
    let s: number;
    if (sense > 0) {
      cur = tr.path[tr.path.length - 1];
      s = tr.headS;
    } else {
      const first = tr.path[0];
      cur = { seg: first.seg, dir: (first.dir * -1) as 1 | -1 };
      s = this.net.segments.get(first.seg)!.length - tr.tailS;
    }
    let acc = 0;
    for (let i = 0; i < 48 && acc < maxDist; i += 1) {
      const seg = this.net.segments.get(cur.seg)!;
      const L = seg.length;
      const a = cur.dir > 0 ? s : L - s;
      const b = cur.dir > 0 ? L : 0;
      spans.push({ seg: cur.seg, from: Math.min(a, b), to: Math.max(a, b), dir: cur.dir });
      for (const stop of this.stops) {
        if (stop.pos.seg !== cur.seg) continue;
        const along = (cur.dir > 0 ? stop.pos.s : L - stop.pos.s) - s;
        if (along >= -0.05) events.push({ type: 'parada', dist: acc + Math.max(along, 0), stop });
      }
      const h = hop(this.net, cur);
      acc += L - s;
      if (h.node.type === 'switch') {
        events.push({
          type: 'agulha',
          dist: acc,
          node: h.node,
          facing: h.facing,
          exit: (h.facing ? h.node.state : h.exitIndex) as 0 | 1,
        });
      }
      if (!h.next) {
        endDist = acc;
        events.push({ type: 'fim', dist: acc, node: h.node });
        break;
      }
      cur = h.next;
      s = 0;
    }
    events.sort((x, y) => x.dist - y.dist);
    return { spans, events, endDist };
  }

  /** Avança um passo fixo de 1/60 s. */
  step(): void {
    this.flush();
    const dt = STEP;
    for (const tr of this.trains) this.stepTrain(tr, dt);
    this.time += dt;
    this.steps += 1;
  }

  private stepTrain(tr: Train, dt: number): void {
    if (tr.path.length === 0) return;
    const loco = tr.loco;
    const net = this.net;
    const vBefore = tr.v;
    const sense: 1 | -1 = tr.v > 0.001 ? 1 : tr.v < -0.001 ? -1 : tr.reverser;

    // --- Condução manual: tração, arrasto, inclinação e freio.
    const vAbs = Math.abs(tr.v);
    const thr = tr.emergency || tr.brake > 0 ? 0 : tr.throttle;
    const knee = loco.maxSpeed * 0.36;
    const power = Math.min(1, knee / Math.max(vAbs, 0.01)) * clamp((loco.maxSpeed * 1.02 - vAbs) / (loco.maxSpeed * 0.08), 0, 1);
    const traction = thr * loco.accel * power * tr.reverser;
    const head = this.headHeight(tr, 0);
    const tail = this.headHeight(tr, tr.length);
    const grade = (-G * (head - tail)) / Math.max(tr.length, 1);
    const resist = ROLL + AERO * vAbs * vAbs;
    const brake = tr.emergency ? loco.emergencyBrake : tr.brake * loco.serviceBrake;
    let v = tr.v;
    if (vAbs < 1e-4) {
      // Parado: freio de estacionamento automático enquanto o regulador está zerado.
      const net0 = traction + grade;
      if (thr === 0 || Math.sign(net0) !== tr.reverser || Math.abs(net0) <= resist + brake) v = 0;
      else v = (net0 - Math.sign(net0) * (resist + brake)) * dt;
    } else {
      const sign = Math.sign(v);
      const next = v + (traction + grade - sign * (resist + brake)) * dt;
      // Arrasto e freio nunca invertem o movimento.
      v = Math.sign(next) !== sign ? 0 : next;
    }

    // --- Limites automáticos: fim de via (sempre) e parada assistida.
    const route = this.route(tr, sense, 900);
    const decelMax = loco.emergencyBrake;
    const profileA = loco.serviceBrake * 0.85;
    const limit = (d: number): number => Math.sqrt(2 * profileA * Math.max(d, 0));
    const capTo = (cap: number): void => {
      const mag = Math.abs(v);
      if (mag > cap) v = Math.sign(v) * Math.max(cap, mag - decelMax * dt);
    };

    if (route.endDist !== null) {
      const d = route.endDist - RAIL_LIMITS.bufferMargin;
      const toward = Math.sign(v) === sense || (v === 0 && thr > 0 && tr.reverser === sense);
      if (toward) {
        capTo(limit(d));
        if (d <= 0.04) {
          v = 0;
          if (!tr.atBuffer) {
            tr.atBuffer = true;
            const fim = route.events.find((e) => e.type === 'fim');
            if (fim && fim.type === 'fim') this.events.emit('bufferReached', { train: tr, node: fim.node });
          }
        }
      }
      if (d > 6) tr.atBuffer = false;
    } else {
      tr.atBuffer = false;
    }

    const as = tr.assist;
    if (as.enabled) {
      if (as.state === 'aguardando') {
        v = 0;
        as.wait -= dt;
        if (as.wait <= 1e-9) {
          const stop = this.stops.find((s) => s.id === as.target);
          if (as.target) as.served.set(as.target, 0);
          as.state = 'procurando';
          as.target = null;
          const auto = !as.manualHold && tr.brake === 0 && !tr.emergency;
          if (auto) tr.throttle = Math.max(tr.throttle, as.resumeThrottle);
          as.manualHold = false;
          if (stop) this.events.emit('stopDeparted', { train: tr, stop, auto });
        }
      } else {
        const ev = route.events.find((e) => e.type === 'parada' && !as.served.has(e.stop.id));
        if (!ev || ev.type !== 'parada') {
          as.state = 'procurando';
          as.target = null;
        } else {
          const d = ev.dist;
          const mag = Math.abs(v);
          if (as.target !== ev.stop.id) {
            // Parada nova: confere se ainda dá para frear a tempo.
            if (d < 1.5 && mag < 0.05) {
              // Já está parado sobre o marcador: só rearma depois de sair da zona.
              as.served.set(ev.stop.id, 0);
            } else if ((mag * mag) / (2 * decelMax * 0.9) > d + 0.5) {
              as.served.set(ev.stop.id, 0);
              this.events.emit('stopMissed', { train: tr, stop: ev.stop });
            } else {
              as.target = ev.stop.id;
              as.state = 'aproximando';
            }
          }
          if (as.target === ev.stop.id) {
            if (as.state !== 'freando' && d <= (mag * mag) / (2 * profileA) + 4) {
              as.state = 'freando';
              as.resumeThrottle = clamp(tr.throttle, 0.25, 0.6);
            }
            if (as.state === 'freando') {
              const cap = limit(d);
              if (mag > cap) {
                capTo(cap);
              } else if (mag < Math.min(cap, 2) && tr.brake === 0 && !tr.emergency) {
                // Rasteja até o marcador se o trem parou curto.
                v = sense * Math.min(mag + 0.4 * dt, cap, 2);
              }
              if (d < 0.03 || (Math.abs(v) < 0.03 && d < 0.3)) {
                v = 0;
                as.state = 'aguardando';
                as.wait = ev.stop.wait;
                as.manualHold = tr.brake > 0;
                tr.throttle = 0;
                this.events.emit('stopArrived', { train: tr, stop: ev.stop, error: d });
              }
            }
          }
        }
      }
    }

    // --- Avanço da composição pelo caminho ocupado.
    const wasStopped = Math.abs(vBefore) < 1e-4;
    let moved = 0;
    if (v !== 0) {
      moved = moveTrain(net, tr, v * dt, {
        headNode: (node, s) => this.onHeadNode(tr, node, s),
        aligned: (node) => this.events.emit('switchChanged', { node, by: 'trem' }),
        hitEnd: () => {
          v = 0;
        },
      });
    }
    tr.v = v;
    tr.lastDs = moved;
    tr.accel = (v - vBefore) / dt;
    tr.odometer += Math.abs(moved);
    tr.travel += moved;
    tr.lapNet += moved;
    if (wasStopped && Math.abs(v) > 1e-4) this.events.emit('started', { train: tr });

    // Rearma paradas depois que a composição deixou a zona.
    if (moved !== 0 && as.served.size > 0) {
      for (const [id, dist] of as.served) {
        const total = dist + Math.abs(moved);
        if (total > tr.length + 25) as.served.delete(id);
        else as.served.set(id, total);
      }
    }
  }

  private onHeadNode(tr: Train, node: NetNode, sense: 1 | -1): void {
    const line = this.net.lines.get(tr.lineId);
    if (!line || node.id !== line.lapNode) return;
    // Só conta a volta depois de percorrer quase o circuito inteiro desde a última,
    // o que evita contagem dupla em manobras sobre a referência.
    void sense;
    if (!tr.lapArmed) {
      // Primeira passagem pela referência: começa a medir o circuito a partir daqui.
      tr.lapArmed = true;
      tr.lapNet = 0;
    } else if (Math.abs(tr.lapNet) >= line.length * 0.8) {
      tr.laps += 1;
      tr.lapNet = 0;
      this.events.emit('lap', { train: tr, laps: tr.laps });
    }
  }

  private headHeight(tr: Train, back: number): number {
    let i = tr.path.length - 1;
    let s = tr.headS - back;
    while (s < 0 && i > 0) {
      i -= 1;
      s += this.net.segments.get(tr.path[i].seg)!.length;
    }
    const entry = tr.path[i];
    const seg = this.net.segments.get(entry.seg)!;
    return seg.path.pointAt(entry.dir > 0 ? s : seg.length - s).y;
  }
}
