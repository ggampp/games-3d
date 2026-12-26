// Simulação determinística, independente de renderização.
// Ordem por passo: comandos → rotas → limites e freios → avanço → paradas e voltas → eventos.

import { BlockTable } from './blocks';
import { STEP } from '../core/clock';
import { Emitter } from '../core/events';
import { clamp, rng } from '../core/math';
import { RAIL_LIMITS, TrackAnchor } from '../rail/layout';
import { DirSeg, NetNode, NetPos, Network, SwitchNode, hop, resolveAnchor } from '../rail/network';
import { Passenger, Train, interiorNodes, moveTrain, poseBack, seats } from './train';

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
  | { type: 'rerail'; train: string }
  | { type: 'route'; train: string; route: { id: string; stops: string[] } | null }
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
  derailed: { train: Train; speed: number };
  rerailed: { train: Train };
  routeBlocked: { train: Train; stop: StopRt };
  exchange: { train: Train; stop: StopRt; kind: 'embarque' | 'desembarque' };
}

/** Aceleração lateral, em m/s², a partir da qual a composição sai dos trilhos. */
export const DERAIL_LATERAL = 7.5;
/** No máximo esta fração do limite quando o trem dirige sozinho numa rota. */
const ROUTE_LATERAL = 0.5;
const WAITING_MAX = 12;

interface RoutePlan {
  dist: number;
  /** Agulhas de ponta no caminho, na ordem em que aparecem. */
  choices: { node: SwitchNode; exit: 0 | 1; dist: number }[];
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
  private blocks = new BlockTable();
  readonly waitingFor = new Map<string, string>();
  /** Descarrilar ao entrar rápido demais nas curvas. */
  derailEnabled = true;
  /** Passageiros esperando em cada estação. */
  waiting = new Map<string, Passenger[]>();
  /** Total entregue no destino nesta sessão. */
  delivered = 0;
  private spawnTimer = 4;
  private random = rng(20261212);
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
    // Quem esperava numa estação removida vai embora; rotas perdem as paradas que sumiram.
    const alive = new Set(this.stops.filter((x) => x.kind === 'estacao').map((x) => x.id));
    for (const id of [...this.waiting.keys()]) if (!alive.has(id)) this.waiting.delete(id);
    for (const list of this.waiting.values()) {
      for (let i = list.length - 1; i >= 0; i -= 1) if (!alive.has(list[i].dest)) list.splice(i, 1);
    }
    const destinations = new Map(this.stops.map(st => [st.id, this.lineOf(st)]));
    for (const tr of this.trains) {
      tr.riders = tr.riders.filter((p) => alive.has(p.dest) && destinations.get(p.dest) === tr.lineId);
      if (tr.route?.stops.some(id => alive.has(id) && destinations.get(id) !== tr.lineId)) tr.route = null;
      if (tr.route) {
        const current = tr.route.stops[tr.route.index];
        tr.route.stops = tr.route.stops.filter((id) => alive.has(id));
        if (tr.route.stops.length < 2) tr.route = null;
        else tr.route.index = Math.max(0, tr.route.stops.indexOf(current));
      }
    }
  }

  /** Circuito a que uma estação pertence (passageiros só viajam dentro dele). */
  private lineOf(stop: StopRt): string {
    return this.net.segments.get(stop.pos.seg)?.lineId ?? '';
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
      case 'rerail':
        if (tr.derailed) {
          tr.derailed = false;
          tr.derailTime = 0;
          tr.overspeed = 0;
          tr.lateral = 0;
          tr.v = 0;
          tr.throttle = 0;
          tr.brake = 0;
          tr.emergency = false;
          this.events.emit('rerailed', { train: tr });
        }
        break;
      case 'route':
        tr.route = cmd.route && cmd.route.stops.length >= 2 ? { id: cmd.route.id, stops: [...cmd.route.stops], index: 0 } : null;
        tr.routeBlocked = false;
        tr.assist.state = 'procurando';
        tr.assist.target = null;
        tr.assist.wait = 0;
        // Com rota, o trem parte sozinho.
        if (tr.route && !tr.emergency && !tr.derailed) {
          tr.brake = 0;
          tr.throttle = Math.max(tr.throttle, 0.4);
        }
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
    this.waitingFor.clear();
    if (!this.blocks.reset(this.net, this.trains)) {
      for (const tr of this.trains) {
        tr.v = tr.lastDs = 0;
        this.waitingFor.set(tr.id, 'Conflito de posição. Reatribua a via na Oficina.');
      }
      return;
    }
    for (const tr of this.trains) this.stepTrain(tr, dt);
    this.stepPassengers(dt);
    this.time += dt;
    this.steps += 1;
  }

  private stepTrain(tr: Train, dt: number): void {
    if (tr.path.length === 0) return;
    if (tr.derailed) {
      // Fora dos trilhos: parado até ser recolocado.
      tr.v = 0;
      tr.lastDs = 0;
      tr.accel = 0;
      tr.derailTime += dt;
      return;
    }
    const loco = tr.loco;
    const net = this.net;
    const vBefore = tr.v;
    let sense: 1 | -1 = tr.v > 0.001 ? 1 : tr.v < -0.001 ? -1 : tr.reverser;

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
    // --- Rota: alinha as agulhas até a próxima estação e inverte se ela ficou para trás.
    const as = tr.assist;
    const lineLength = net.lines.get(tr.lineId)?.length ?? 900;
    let wanted: string | null = null;
    if (tr.route) {
      wanted = tr.route.stops[tr.route.index] ?? null;
      const targetStop = this.stops.find((x) => x.id === wanted);
      if (!targetStop) {
        tr.route = null;
        wanted = null;
      } else if (as.state !== 'aguardando') {
        const ahead = this.plan(tr, sense, targetStop);
        if (ahead) {
          tr.routeBlocked = false;
          const first = ahead.choices[0];
          if (first && first.dist < 200 && first.node.state !== first.exit && !this.lockedBy(first.node.id)) {
            first.node.state = first.exit;
            this.events.emit('switchChanged', { node: first.node, by: 'trem' });
          }
          // O trem da rota anda sozinho: retoma o regulador se estiver parado e solto.
          if (thr === 0 && vAbs < 0.05 && tr.brake === 0 && !tr.emergency) tr.throttle = Math.max(tr.throttle, as.resumeThrottle);
        } else if (this.plan(tr, (sense * -1) as 1 | -1, targetStop)) {
          tr.routeBlocked = false;
          if (Math.abs(v) < 0.02) {
            // A estação ficou para trás (ramal, fim de linha): segue de ré.
            v = 0;
            tr.reverser = (tr.reverser * -1) as 1 | -1;
            tr.atBuffer = false;
            sense = tr.reverser;
            if (!tr.emergency && tr.brake === 0) tr.throttle = Math.max(tr.throttle, as.resumeThrottle);
          } else {
            const mag = Math.max(0, Math.abs(v) - loco.serviceBrake * dt);
            v = Math.sign(v) * mag;
          }
        } else if (!tr.routeBlocked) {
          tr.routeBlocked = true;
          this.events.emit('routeBlocked', { train: tr, stop: targetStop });
        }
      }
    }

    const route = this.route(tr, sense, Math.max(900, lineLength + 80));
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

    // Numa rota o trem se dirige: respeita as curvas à frente com folga.
    if (tr.route) capTo(Math.sqrt(ROUTE_LATERAL * DERAIL_LATERAL * this.radiusAhead(tr, route)));

    if (as.enabled || tr.route) {
      if (as.state === 'aguardando') {
        v = 0;
        as.wait -= dt;
        if (as.wait <= 1e-9) {
          const stop = this.stops.find((s) => s.id === as.target);
          if (as.target) as.served.set(as.target, 0);
          // Rota: passa para a próxima estação da lista, em ciclo.
          if (tr.route && as.target === tr.route.stops[tr.route.index]) tr.route.index = (tr.route.index + 1) % tr.route.stops.length;
          as.state = 'procurando';
          as.target = null;
          const auto = !as.manualHold && tr.brake === 0 && !tr.emergency;
          if (auto) tr.throttle = Math.max(tr.throttle, as.resumeThrottle);
          as.manualHold = false;
          if (stop) this.events.emit('stopDeparted', { train: tr, stop, auto });
        }
      } else {
        const ev = route.events.find((e) => e.type === 'parada' && (wanted ? e.stop.id === wanted : !as.served.has(e.stop.id)));
        if (!ev || ev.type !== 'parada') {
          as.state = 'procurando';
          as.target = null;
        } else {
          const d = ev.dist;
          const mag = Math.abs(v);
          if (as.target !== ev.stop.id) {
            // Parada nova: confere se ainda dá para frear a tempo.
            if (d < 1.5 && mag < 0.05) {
              if (wanted) {
                // A rota começa nesta estação: embarca aqui antes de seguir.
                v = 0;
                as.target = ev.stop.id;
                as.state = 'aguardando';
                as.wait = ev.stop.wait;
                as.manualHold = false;
                tr.throttle = 0;
                this.events.emit('stopArrived', { train: tr, stop: ev.stop, error: d });
              } else {
                // Já está parado sobre o marcador: só rearma depois de sair da zona.
                as.served.set(ev.stop.id, 0);
              }
            } else if ((mag * mag) / (2 * decelMax * 0.9) > d + 0.5) {
              // Sem distância para frear: uma parada avulsa fica para a próxima passagem;
              // numa rota o trem volta a procurá-la.
              if (!wanted) {
                as.served.set(ev.stop.id, 0);
                this.events.emit('stopMissed', { train: tr, stop: ev.stop });
              }
            } else {
              as.target = ev.stop.id;
              as.state = 'aproximando';
            }
          }
          if (as.target === ev.stop.id && as.state !== 'aguardando') {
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

    if (v && this.trains.some((other) => other !== tr && other.lineId === tr.lineId)) {
      const conflict = this.blocks.reserve(net, tr, route.spans, v * v / (2 * profileA) + 8);
      if (conflict) {
        const free = Math.max(0, conflict.distance - 2);
        capTo(limit(free));
        // Uma agulha pode mudar durante a aproximação. Nunca ultrapasse o sinal.
        v = Math.sign(v) * Math.min(Math.abs(v), free / dt);
        this.waitingFor.set(tr.id, 'Aguardando ' + conflict.owner.name);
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

    // --- Curvas: aceleração lateral, aviso e descarrilamento.
    const speed = Math.abs(v);
    if (speed > 1) {
      const radius = this.radiusAt(tr, 0);
      tr.lateral = (speed * speed) / radius;
      if (this.derailEnabled && tr.lateral > DERAIL_LATERAL) {
        tr.overspeed += dt;
        if (tr.overspeed > 0.3) {
          tr.derailed = true;
          tr.derailTime = 0;
          tr.derailSide = this.curveSide(tr);
          tr.v = 0;
          tr.lastDs = 0;
          tr.throttle = 0;
          tr.assist.state = 'procurando';
          tr.assist.target = null;
          this.events.emit('derailed', { train: tr, speed });
        }
      } else {
        tr.overspeed = Math.max(0, tr.overspeed - dt * 2);
      }
    } else {
      tr.lateral = 0;
      tr.overspeed = 0;
    }

    // Rearma paradas depois que a composição deixou a zona.
    if (moved !== 0 && as.served.size > 0) {
      for (const [id, dist] of as.served) {
        const total = dist + Math.abs(moved);
        if (total > tr.length + 25) as.served.delete(id);
        else as.served.set(id, total);
      }
    }
  }

  /** Raio da curva, em planta, `back` metros atrás da cabeça (três pontos sobre o caminho). */
  private radiusAt(tr: Train, back: number): number {
    const a = poseBack(this.net, tr, back).pos;
    const b = poseBack(this.net, tr, back + 7).pos;
    const c = poseBack(this.net, tr, back + 14).pos;
    return circumradius(a.x, a.z, b.x, b.z, c.x, c.z);
  }

  /** Lado de fora da curva sob a locomotiva: é para lá que o trem tomba. */
  private curveSide(tr: Train): 1 | -1 {
    const a = poseBack(this.net, tr, 14).pos;
    const b = poseBack(this.net, tr, 7).pos;
    const c = poseBack(this.net, tr, 0).pos;
    const cross = (b.x - a.x) * (c.z - b.z) - (b.z - a.z) * (c.x - b.x);
    // cross > 0: a via vira para a direita de quem anda (z cresce para a direita de +x).
    return cross > 0 ? 1 : -1;
  }

  /** Menor raio nos próximos 60 m da rota prevista. */
  private radiusAhead(tr: Train, route: Route): number {
    const pts: { x: number; z: number }[] = [];
    let left = 60;
    for (const span of route.spans) {
      const seg = this.net.segments.get(span.seg)!;
      const len = span.to - span.from;
      for (let d = 0; d <= Math.min(len, left); d += 6) {
        const p = seg.path.pointAt(span.dir > 0 ? span.from + d : span.to - d);
        pts.push({ x: p.x, z: p.z });
      }
      left -= len;
      if (left <= 0) break;
    }
    let min = this.radiusAt(tr, 0);
    for (let i = 0; i + 2 < pts.length; i += 1) {
      min = Math.min(min, circumradius(pts[i].x, pts[i].z, pts[i + 1].x, pts[i + 1].z, pts[i + 2].x, pts[i + 2].z));
    }
    return min;
  }

  /**
   * Caminho mais curto da ponta que lidera até uma estação, explorando as duas saídas
   * de cada agulha de ponta. Devolve as escolhas de agulha, ou null se não há caminho.
   */
  plan(tr: Train, sense: 1 | -1, target: StopRt): RoutePlan | null {
    if (tr.path.length === 0) return null;
    let start: DirSeg;
    let s0: number;
    if (sense > 0) {
      start = tr.path[tr.path.length - 1];
      s0 = tr.headS;
    } else {
      const first = tr.path[0];
      start = { seg: first.seg, dir: (first.dir * -1) as 1 | -1 };
      s0 = this.net.segments.get(first.seg)!.length - tr.tailS;
    }
    let best: RoutePlan | null = null;
    const visit = (cur: DirSeg, from: number, acc: number, choices: RoutePlan['choices'], seen: Set<string>, depth: number): void => {
      if (depth > 40 || (best && acc >= best.dist)) return;
      const key = `${cur.seg}|${cur.dir}`;
      if (seen.has(key)) return;
      const seg = this.net.segments.get(cur.seg)!;
      const L = seg.length;
      if (target.pos.seg === cur.seg) {
        const along = (cur.dir > 0 ? target.pos.s : L - target.pos.s) - from;
        if (along >= -0.05) {
          const dist = acc + Math.max(along, 0);
          if (!best || dist < best.dist) best = { dist, choices };
          return;
        }
      }
      const next = new Set(seen).add(key);
      const node = this.net.nodes.get(cur.dir > 0 ? seg.b : seg.a)!;
      const end = acc + (L - from);
      if (node.type === 'end') return;
      if (node.type === 'joint') {
        const h = hop(this.net, cur);
        if (h.next) visit(h.next, 0, end, choices, next, depth + 1);
        return;
      }
      const arriving = cur.dir > 0 ? 'b' : 'a';
      const facing = node.trunk.seg === cur.seg && node.trunk.end === arriving;
      if (!facing) {
        visit({ seg: node.trunk.seg, dir: node.trunk.end === 'a' ? 1 : -1 }, 0, end, choices, next, depth + 1);
        return;
      }
      for (const exit of [0, 1] as const) {
        const e = node.exits[exit];
        visit({ seg: e.seg, dir: e.end === 'a' ? 1 : -1 }, 0, end, [...choices, { node, exit, dist: end }], next, depth + 1);
      }
    };
    visit(start, s0, 0, [], new Set(), 0);
    return best;
  }

  /** Distância da estação atrás da cabeça ao longo do caminho ocupado, ou null se ela não está sob o trem. */
  private stationUnder(tr: Train, stop: StopRt): number | null {
    let behind = 0;
    for (let i = tr.path.length - 1; i >= 0; i -= 1) {
      const entry = tr.path[i];
      const L = this.net.segments.get(entry.seg)!.length;
      const top = i === tr.path.length - 1 ? tr.headS : L;
      if (entry.seg === stop.pos.seg) {
        const at = entry.dir > 0 ? stop.pos.s : L - stop.pos.s;
        const d = behind + (top - at);
        if (d >= -12 && d <= tr.length + 2) return d;
      }
      behind += top;
    }
    return null;
  }

  /** Passageiros: chegam às estações com destino, embarcam e descem com o trem parado. */
  private stepPassengers(dt: number): void {
    const stations = this.stops.filter((x) => x.kind === 'estacao');
    this.spawnTimer -= dt;
    if (this.spawnTimer <= 0) {
      this.spawnTimer = 2.5 + this.random() * 4.5;
      if (stations.length >= 2) {
        const origin = stations[Math.floor(this.random() * stations.length)];
        const others = stations.filter((x) => x.id !== origin.id && this.lineOf(x) === this.lineOf(origin));
        const list = this.waiting.get(origin.id) ?? [];
        if (others.length > 0 && list.length < WAITING_MAX) {
          list.push({ dest: others[Math.floor(this.random() * others.length)].id });
          this.waiting.set(origin.id, list);
        }
      }
    }
    for (const tr of this.trains) {
      if (tr.derailed || Math.abs(tr.v) > 0.05 || tr.path.length === 0) {
        tr.exchange = 0.6;
        continue;
      }
      const stop = stations.find((x) => this.stationUnder(tr, x) !== null);
      if (!stop) continue;
      tr.exchange -= dt;
      if (tr.exchange > 0) continue;
      tr.exchange = 0.35;
      // Primeiro desce quem chegou; depois sobe quem espera, enquanto houver lugar.
      const out = tr.riders.findIndex((p) => p.dest === stop.id);
      if (out >= 0) {
        tr.riders.splice(out, 1);
        tr.delivered += 1;
        this.delivered += 1;
        this.events.emit('exchange', { train: tr, stop, kind: 'desembarque' });
        continue;
      }
      const list = this.waiting.get(stop.id);
      if (!list || list.length === 0 || tr.riders.length >= seats(tr)) continue;
      // Numa rota, só embarca quem vai para uma estação que ela atende.
      const pick = list.findIndex((p) => !tr.route || tr.route.stops.includes(p.dest));
      if (pick < 0) continue;
      tr.riders.push(list.splice(pick, 1)[0]);
      this.events.emit('exchange', { train: tr, stop, kind: 'embarque' });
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

function circumradius(ax: number, az: number, bx: number, bz: number, cx: number, cz: number): number {
  const ab = Math.hypot(bx - ax, bz - az);
  const bc = Math.hypot(cx - bx, cz - bz);
  const ca = Math.hypot(ax - cx, az - cz);
  const area2 = Math.abs((bx - ax) * (cz - az) - (bz - az) * (cx - ax));
  return area2 < 1e-6 ? 1e6 : (ab * bc * ca) / (2 * area2);
}
