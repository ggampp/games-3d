// Simulação da companhia: estações, linhas, trens, passageiros, dinheiro e cidades.
// Independe do Three.js; roda igual no navegador e nos testes.

import { Emitter } from '../core/events';
import { Vec3, clamp, leftOf, rng, smootherstep } from '../core/math';
import {
  COUPLING, DAY, DEMOLITION, LINE_COLORS, STATION_SIZES, TRACK_UPKEEP, TRAIN_BY_ID, TrainModel, consist, money, trainLength, trainPrice, trainSeats,
} from './catalogo';
import { CityPlan, Lot, builtFraction, planCity } from './cidade';
import { BUILD_HALF, City, World } from './gera';
import { Anchor, BED_DROP, DirEdge, Edge, PRICE, Plan, Rails, SOLO, Side, TRACK_OFF } from './malha';
import { Effects, LAND, NEW_BLOCK, WORKS, WORK_BY_ID, Work, WorkKind, applyWork, effects, layout, levelOf, LEVELS } from './urbano';
import { Axis, FRONT, Pad, Spot, YARD, axisOf, inTown, padHits, padInTown, spots, toLocal, toWorld, wayOut } from './ruas';

export interface Group {
  dest: number;
  n: number;
  /** Cidade de origem e hora em que a viagem começou. */
  origin: number;
  since: number;
  age: number;
  contract?: number;
}
export interface RiderGroup extends Group {
  alight: number;
}

export interface Station {
  id: number;
  name: string;
  city: number | null;
  edge: number;
  size: number;
  x: number;
  y: number;
  z: number;
  dx: number;
  dz: number;
  /** Lado do prédio: +1 à esquerda de (dx, dz). */
  side: Side;
  /** Encostada na rua: distância do eixo da via até a guia. Sem isto, tem largo próprio e avenida. */
  front?: number;
  cover: number;
  waiting: Group[];
  boarded: number;
  arrived: number;
}

export interface Line {
  id: number;
  name: string;
  color: string;
  stops: number[];
  carried: number;
  income: number;
}

interface PathItem {
  edge: number;
  dir: Side;
  start: number;
  len: number;
}

export type TrainState = 'deposito' | 'embarque' | 'andando' | 'acidente' | 'sem-caminho';

export interface TrainUnit {
  id: number;
  name: string;
  model: TrainModel;
  cars: number;
  length: number;
  seats: number;
  line: number | null;
  state: TrainState;
  /** Índice da próxima (ou atual) parada e sentido na lista da linha. */
  stop: number;
  heading: Side;
  path: PathItem[];
  head: number;
  v: number;
  accel: number;
  xover: { from: number; to: number } | null;
  dwell: number;
  riders: RiderGroup[];
  manual: boolean;
  /** Alavanca do jogador, -1 (freio) a 1 (força). */
  lever: number;
  emergency: boolean;
  blocked: number;
  waitingFor: string;
  over: number;
  odometer: number;
  income: number;
  delivered: number;
  legStart: number;
  legDist: number;
  legTime: number;
  legClean: boolean;
  limit: number;
  nextLimit: number;
  target: number;
  /** Distância até o ponto de parada da próxima estação. */
  toStop: number;
  flash: number;
  bought: number;
}

export interface Contract {
  id: number;
  /** 'obra': a cidade `from` pede `people` quadras do tipo `need`. */
  kind: 'grupo' | 'ligacao' | 'obra';
  need?: WorkKind;
  title: string;
  text: string;
  from: number;
  to: number;
  people: number;
  done: number;
  reward: number;
  /** Prazo em segundos de jogo depois de aceito. */
  time: number;
  deadline: number;
  state: 'oferta' | 'ativo' | 'feito' | 'perdido';
  offeredAt: number;
}

export interface DayReport {
  day: number;
  fares: number;
  upkeep: number;
  build: number;
  other: number;
  people: number;
  /** Aluguel das obras nas cidades. */
  rent?: number;
}

export interface SimEvents {
  toast: { text: string; kind: 'ok' | 'erro' | 'info' | 'dinheiro'; x?: number; z?: number };
  arrive: { train: number; station: number };
  depart: { train: number; station: number };
  delivered: { city: number; n: number; fare: number; train: number };
  built: { what: 'via' | 'estacao' | 'bairro'; cost: number };
  /** Quarteirão novo ou reformado: chão, ruas e árvores mudam neste retângulo. */
  town: { city: number; x: number; z: number; reach: number };
  /** A cidade mudou de porte. */
  level: { city: number; level: number; prize: number };
  rails: null;
  lots: { city: number };
  derail: { train: number };
  day: DayReport;
  manualStop: { train: number; error: number; time: number; dist: number; clean: boolean; from: number; to: number };
  contract: { c: Contract };
  milestone: { text: string };
}

interface Hit {
  razed: Lot[];
  list: [number, number][];
  cost: number;
  standing: number;
  blocked: string | null;
}

export interface StationPlan {
  ok: boolean;
  error?: string;
  x: number;
  y: number;
  z: number;
  dx: number;
  dz: number;
  size: number;
  side: Side;
  city: City | null;
  cover: number;
  cost: number;
  lots: number;
  pts: Vec3[];
  snap?: { node: number; side: Side };
  /** Encaixada na malha da cidade: direção da rua e distância até a guia. */
  axis?: Axis;
  front?: number;
  /** Pontas por onde a via consegue deixar o bairro. */
  exits?: number;
  /** Prédios de pé que sairiam, para a prévia. */
  razed: Lot[];
}

export const STEP_S = 1 / 30;
const BRAKE = 0.72;
/** Onde o trem espera pela vaga da estação, antes dela. */
const SIGNAL_DIST = 96;
const PATIENCE = 420;

export interface CityState {
  pop: number;
  sat: number;
  /** Movimento do dia (embarques + chegadas) e do dia anterior. */
  today: number;
  yesterday: number;
  total: number;
  connected: boolean;
  /** Gente que vem morar nas quadras novas, aos poucos. */
  coming?: number;
  /** Maior porte já alcançado. */
  level?: number;
}

/** Prévia de uma obra na cidade. */
export interface BlockPlan {
  ok: boolean;
  error?: string;
  kind: WorkKind;
  city: City | null;
  i: number;
  j: number;
  /** Quarteirão novo (com ruas) ou reforma de quadra. */
  fresh: boolean;
  x: number;
  z: number;
  cost: number;
  /** Moradores a mais (ou a menos) que a cidade comporta. */
  homes: number;
  razed: Lot[];
  lots: { x: number; z: number; rot: number; hw: number; hd: number; h: number }[];
}

export class Sim {
  readonly events = new Emitter<SimEvents>();
  readonly rails: Rails;
  readonly plans: CityPlan[];
  /** Lotes desapropriados por cidade. */
  readonly gone: Set<number>[];
  readonly stations = new Map<number, Station>();
  readonly lines = new Map<number, Line>();
  readonly trains = new Map<number, TrainUnit>();
  readonly cities: CityState[];
  readonly contracts: Contract[] = [];
  /** Obras da companhia nas cidades, na ordem em que foram feitas. */
  readonly works: Work[] = [];
  private births: { city: number; at: number }[] = [];
  private fx: (Effects | null)[] = [];
  readonly history: DayReport[] = [];
  company = 'Companhia Linha da Serra';
  time = DAY * 0.32;
  money = 1_100_000;
  loan = 0;
  carried = 0;
  derailments = 0;
  bestSpeed = 0;
  /** Sem limite de dinheiro. */
  free = false;
  private today: DayReport = { day: 1, fares: 0, upkeep: 0, build: 0, other: 0, people: 0 };
  private seq = 1;
  private rand: () => number;
  private spawnAcc = 0;
  private routes = new Map<number, Map<number, { line: number; alight: number }[]>>();
  private netKey = '';
  private lanes = new Map<number, { t: TrainUnit; a: number; b: number }[]>();
  private holds = new Map<string, number>();
  private tick = 0;

  constructor(readonly world: World) {
    this.rails = new Rails(world);
    this.plans = world.cities.map(planCity);
    this.gone = world.cities.map(() => new Set());
    this.cities = world.cities.map((c) => ({ pop: c.basePop, sat: 0.6, today: 0, yesterday: 0, total: 0, connected: false, level: levelOf(c.basePop) }));
    this.rand = rng(world.seed * 13 + 7);
  }

  get day(): number {
    return Math.floor(this.time / DAY) + 1;
  }
  get report(): DayReport {
    return this.today;
  }
  get loanLimit(): number {
    return 600_000 + Math.min(2_400_000, this.carried * 90);
  }

  private id(): number {
    this.seq += 1;
    return this.seq;
  }
  canPay(cost: number): boolean {
    return this.free || this.money >= cost;
  }
  pay(cost: number, kind: 'build' | 'upkeep' | 'other'): void {
    if (!this.free) this.money -= cost;
    this.today[kind] += cost;
  }
  earn(v: number, kind: 'fares' | 'other' = 'other'): void {
    this.money += v;
    if (kind === 'fares') this.today.fares += v;
    else this.today.other -= v;
  }

  // --- Obras ---------------------------------------------------------------

  lotStanding(city: number, i: number): boolean {
    const plan = this.plans[city];
    const born = plan.lots[i].born;
    if (born !== undefined) return this.time >= born && !this.gone[city].has(i);
    return plan.lots[i].at <= builtFraction(this.cities[city].pop, this.world.cities[city].basePop) && !this.gone[city].has(i);
  }

  /** Prédios atingidos por uma faixa de `half` metros em torno dos pontos. */
  private lotsHit(pts: Vec3[], half: number, modes?: Uint8Array): Hit {
    const solid = modes ? pts.filter((_, i) => modes[i] === SOLO || modes[i] === 1) : pts;
    return this.taken((c) => {
      const near = solid.filter((p) => Math.hypot(p.x - c.x, p.z - c.z) < this.span(c) + half);
      if (!near.length) return null;
      return (l) => {
        const r = Math.hypot(l.hw, l.hd);
        const cs = Math.cos(l.rot);
        const sn = Math.sin(l.rot);
        return near.some((p) => {
          const dx = p.x - l.x;
          const dz = p.z - l.z;
          if (Math.abs(dx) > r + half || Math.abs(dz) > r + half) return false;
          const u = dx * cs - dz * sn;
          const v = dx * sn + dz * cs;
          return Math.hypot(Math.max(0, Math.abs(u) - l.hw), Math.max(0, Math.abs(v) - l.hd)) < half;
        });
      };
    });
  }

  /** Prédios dentro da área exata de uma estação. */
  private padTaken(p: Pad): Hit {
    const reach = Math.hypot(p.half, p.front) + 45;
    return this.taken((c) => (Math.hypot(p.x - c.x, p.z - c.z) > this.span(c) + reach ? null : (l) => Math.abs(l.x - p.x) < reach && Math.abs(l.z - p.z) < reach && padHits(p, l)));
  }

  private taken(test: (c: City) => ((l: Lot) => boolean) | null): Hit {
    const list: [number, number][] = [];
    let standing = 0;
    let cost = 0;
    let blocked: string | null = null;
    const razed: Lot[] = [];
    this.world.cities.forEach((c, ci) => {
      const hits = test(c);
      if (!hits) return;
      this.plans[ci].lots.forEach((l, i) => {
        if (this.gone[ci].has(i) || !hits(l)) return;
        if (l.type === 'igreja' || l.type === 'prefeitura') blocked = l.type === 'igreja' ? 'A igreja é patrimônio da cidade' : 'A prefeitura não sai do lugar';
        list.push([ci, i]);
        if (this.lotStanding(ci, i)) {
          standing += 1;
          razed.push(l);
          cost += DEMOLITION[l.type.split('_')[0]] ?? 20_000;
        }
      });
    });
    return { list, cost, standing, blocked, razed };
  }

  /** Até onde a cidade vai hoje, contando os bairros novos. */
  span(c: City): number {
    return Math.max(c.radius * 1.25, this.plans[c.id].reach + 20);
  }

  pad(s: { x: number; z: number; dx: number; dz: number; side: Side; size: number; front?: number }): Pad {
    return { x: s.x, z: s.z, dx: s.dx, dz: s.dz, side: s.side, half: STATION_SIZES[s.size].length / 2, front: s.front ?? YARD };
  }

  /** Cidade cujos quarteirões contêm o ponto. */
  private townAt(x: number, z: number, margin = 12): City | null {
    return this.world.cities.find((c, i) => Math.hypot(c.x - x, c.z - z) < this.span(c) + 90 && inTown(c, this.plans[i], x, z, margin)) ?? null;
  }

  /** Dentro da cidade a via segue as ruas: reta pelo miolo das quadras, e curva só depois do último quarteirão. */
  private followStreets(from: Anchor, to: Anchor): { from: Anchor; to: Anchor; lead: [number, number] } {
    const lead: [number, number] = [0, 0];
    const free = (a: Anchor): boolean => a.node === undefined && a.edge === undefined && !a.dir;
    /** Ponta solta no bairro: vai para o miolo da quadra, apontada para `other` pela rua mais a jeito. */
    const settle = (a: Anchor, other: Anchor): Anchor => {
      const c = free(a) ? this.townAt(a.x, a.z, 0) : null;
      if (!c) return a;
      const g = this.plans[c.id].grid;
      const [u, v] = toLocal(c, a.x, a.z);
      const [ou, ov] = toLocal(c, other.x, other.z);
      const along = Math.abs(ou - u) >= Math.abs(ov - v) * 0.8;
      const [x, z] = along ? toWorld(c, u, Math.round(v / g.pz) * g.pz) : toWorld(c, Math.round(u / g.px) * g.px, v);
      const sg = along ? Math.sign(ou - u) || 1 : Math.sign(ov - v) || 1;
      const [ex, ez] = along ? toWorld(c, sg, 0) : toWorld(c, 0, sg);
      return { x, z, dir: [ex - c.x, ez - c.z], y: c.y + BED_DROP + 0.1 };
    };
    from = settle(from, to);
    const A = this.rails.exit(from, to.x, to.z);
    const ca = A ? this.townAt(A.x, A.z) : null;
    if (A && ca && axisOf(ca, A.dx, A.dz) !== null) {
      const out = wayOut(ca, this.plans[ca.id], A.x, A.z, A.dx, A.dz);
      const t = (to.x - A.x) * A.dx + (to.z - A.z) * A.dz;
      if (free(to) && (this.townAt(to.x, to.z, 0) === ca || t < out + 30)) {
        // O fim ainda está no bairro: segue reto até a altura do ponto indicado.
        const d = Math.max(40, t);
        return { from, to: { x: A.x + A.dx * d, z: A.z + A.dz * d }, lead };
      }
      const same = !free(to) && this.townAt(to.x, to.z) === ca;
      if (!same) lead[0] = out;
    }
    to = settle(to, from);
    const B = this.rails.exit(to, from.x, from.z);
    const cb = B ? this.townAt(B.x, B.z) : null;
    if (B && cb && cb !== ca && axisOf(cb, B.dx, B.dz) !== null) lead[1] = wayOut(cb, this.plans[cb.id], B.x, B.z, B.dx, B.dz);
    return { from, to, lead };
  }

  planTrack(from: Anchor, to: Anchor, straight = false, lift = 0): Plan & { lots: number; razed: Lot[] } {
    const f = this.followStreets(from, to);
    let p = this.rails.plan(f.from, f.to, straight, lift, f.lead);
    // Duas pontas já fixas podem não deixar espaço para a reta inteira: encurta antes de desistir.
    if (!p.ok && (f.to.node !== undefined || f.to.edge !== undefined)) for (const k of [0.6, 0.3, 0]) {
      const q = this.rails.plan(f.from, f.to, straight, lift, [f.lead[0] * k, f.lead[1] * k]);
      if (!q.ok) continue;
      p = q;
      break;
    }
    if (!p.pts.length || !p.ok) return { ...p, lots: 0, razed: [] };
    const hit = this.lotsHit(p.pts, 8.5, p.modes);
    const cost = p.cost + hit.cost;
    if (hit.blocked) return { ...p, ok: false, error: hit.blocked, cost, lots: hit.standing, razed: hit.razed };
    if (!this.canPay(cost)) return { ...p, ok: false, error: `Faltam ${money(cost - this.money)}`, cost, lots: hit.standing, razed: hit.razed };
    return { ...p, cost, lots: hit.standing, razed: hit.razed };
  }

  buildTrack(plan: Plan): Edge | null {
    if (!plan.ok) return null;
    const hit = this.lotsHit(plan.pts, 8.5, plan.modes);
    const edge = this.rails.build(plan, (old, a, b) => this.remapSplit(old, a, b));
    this.demolish(hit.list);
    this.pay(plan.cost, 'build');
    this.changed();
    this.events.emit('built', { what: 'via', cost: plan.cost });
    return edge;
  }

  private demolish(list: [number, number][]): void {
    const hit = new Set<number>();
    for (const [c, i] of list) {
      this.gone[c].add(i);
      hit.add(c);
    }
    for (const city of hit) this.events.emit('lots', { city });
  }

  private remapSplit(old: Edge, a: Edge, b: Edge): void {
    for (const t of this.trains.values()) {
      const path: PathItem[] = [];
      for (const it of t.path) {
        if (it.edge !== old.id) {
          path.push(it);
          continue;
        }
        const [p, q] = it.dir === 1 ? [a, b] : [b, a];
        path.push({ edge: p.id, dir: it.dir, start: it.start, len: p.path.length }, { edge: q.id, dir: it.dir, start: it.start + p.path.length, len: it.len - p.path.length });
      }
      t.path = path;
    }
    this.holds.clear();
  }

  /** Lugar de frente para a rua mais perto do ponto, ou null quando ali é campo aberto. */
  private streetSpot(x: number, z: number, size: number, flip: boolean, axis: Axis | null): { c: City; s: Spot } | null {
    const c = this.world.cities.find((q) => Math.hypot(q.x - x, q.z - z) < this.span(q) + 190);
    if (!c) return null;
    let list = spots(c, this.plans[c.id], x, z, size);
    if (axis !== null) list = list.filter((q) => q.axis === axis);
    // Sem escolha do jogador, a plataforma aponta para onde a linha deve ir: a estação mais próxima de
    // outra cidade ou, na primeira obra, a cidade vizinha. No empate, ao longo do quarteirão, onde a via
    // passa pelos fundos das casas em vez de atravessá-las.
    const near2 = (l: { x: number; z: number }[]): { x: number; z: number } | undefined => l.sort((a, b) => Math.hypot(a.x - x, a.z - z) - Math.hypot(b.x - x, b.z - z))[0];
    const goal = near2([...this.stations.values()].filter((q) => q.city !== c.id)) ?? near2(this.world.cities.filter((q) => q !== c))!;
    const gl = Math.hypot(goal.x - x, goal.z - z) || 1;
    const score = (q: Spot): number => q.dist + (axis !== null ? 0 : (q.axis === 1 ? 12 : 0) + (Math.abs((q.dx * (goal.x - x) + q.dz * (goal.z - z)) / gl) < 0.5 ? 45 : 0));
    list.sort((a, b) => score(a) - score(b));
    const near = list.slice(0, 7);
    if (!near.length) return null;
    const bad = (q: Spot): number => {
      const pad = this.pad({ ...q, size, front: FRONT[size] });
      if (this.padTaken(pad).blocked) return 1;
      for (const k of [-1, -0.5, 0, 0.5, 1]) {
        const px = q.x + q.dx * pad.half * k;
        const pz = q.z + q.dz * pad.half * k;
        if (this.world.height(px, pz) < 1.2) return 1;
        if (this.rails.segsNear(px, pz, px, pz, 30).some((g) => Math.hypot((g.ax + g.bx) / 2 - px, (g.az + g.bz) / 2 - pz) < 27)) return 1;
      }
      return 0;
    };
    let s = near.find((q) => q.dist < near[0].dist + 75 && !bad(q)) ?? near[0];
    if (flip) s = list.filter((q) => q.axis === s.axis && q.face !== s.face).sort((a, b) => Math.hypot(a.x - s.x, a.z - s.z) - Math.hypot(b.x - s.x, b.z - s.z))[0] ?? s;
    return { c, s };
  }

  /** `axis` escolhe a direção da rua dentro da cidade; `angle` vale em campo aberto. */
  planStation(x: number, z: number, angle: number, size: number, side: Side = 1, axis: Axis | null = null): StationPlan {
    const S = STATION_SIZES[size];
    let street: { c: City; s: Spot } | null = null;
    let dx = Math.sin(angle);
    let dz = Math.cos(angle);
    let snap: StationPlan['snap'];
    let y: number | null = null;
    // Encaixa na ponta solta de uma via próxima.
    for (const n of this.rails.nodes.values()) {
      const links = this.rails.links(n.id);
      if (links.length !== 1) continue;
      const out = (links[0].side * -1) as Side;
      const cx = n.x + (n.dx * out * S.length) / 2;
      const cz = n.z + (n.dz * out * S.length) / 2;
      if (Math.min(Math.hypot(cx - x, cz - z), Math.hypot(n.x - x, n.z - z)) < 70) {
        if (this.rails.edges.get(links[0].edge)!.station !== null) continue;
        dx = n.dx * out;
        dz = n.dz * out;
        x = cx;
        z = cz;
        y = n.y;
        snap = { node: n.id, side: out };
        break;
      }
    }
    if (!snap) {
      const near = this.streetSpot(x, z, size, side === -1, axis);
      // Entra na malha quem aponta para o bairro, encosta nele ou o invadiria.
      if (near && (this.townAt(x, z, 0) || near.s.dist < 48 || padInTown(near.c, this.plans[near.c.id], { x, z, dx, dz, side: 1, half: S.length / 2, front: YARD }) || padInTown(near.c, this.plans[near.c.id], { x, z, dx, dz, side: -1, half: S.length / 2, front: YARD }))) {
        street = near;
        ({ x, z, dx, dz, side } = near.s);
        y = near.c.y + BED_DROP;
      }
    }
    const pts: Vec3[] = [];
    const n = Math.round(S.length / 8);
    let sum = 0;
    let lo = 1e9;
    let hi = -1e9;
    for (let i = 0; i <= n; i += 1) {
      const q = (i / n - 0.5) * S.length;
      const h = this.world.height(x + dx * q, z + dz * q);
      sum += h;
      lo = Math.min(lo, h);
      hi = Math.max(hi, h);
      pts.push({ x: x + dx * q, y: 0, z: z + dz * q });
    }
    const mean = sum / (n + 1);
    y ??= Math.max(mean, 3) + BED_DROP;
    for (const p of pts) p.y = y;
    let city: City | null = null;
    let cover = 0;
    for (const c of this.world.cities) {
      const d = Math.hypot(c.x - x, c.z - z);
      const wide = Math.max(c.radius * 1.12, this.plans[c.id].reach) + 330;
      const k = clamp(1.25 - (0.8 * d) / wide, 0, 1);
      if (d < wide && k > cover) {
        cover = k;
        city = c;
      }
    }
    // O prédio olha para a cidade; `side` = -1 inverte. Na malha, olha para a rua.
    if (city && !street) {
      const toward = dz * (city.x - x) - dx * (city.z - z) >= 0 ? 1 : -1;
      side = (side * toward) as Side;
    }
    const front = street ? FRONT[size] : undefined;
    const hit = this.padTaken(this.pad({ x, z, dx, dz, side, size, front }));
    let exits: number | undefined;
    if (street) {
      exits = 0;
      for (const q of [1, -1]) {
        const out = wayOut(street.c, this.plans[street.c.id], x + (dx * q * S.length) / 2, z + (dz * q * S.length) / 2, dx * q, dz * q);
        const lane: Vec3[] = [];
        for (let d = 8; d <= out; d += 8) lane.push({ x: x + dx * q * (S.length / 2 + d), y: 0, z: z + dz * q * (S.length / 2 + d) });
        if (!this.lotsHit(lane, 8.5).blocked) exits += 1;
      }
    }
    const earth = Math.round((hi - lo + Math.abs(y - BED_DROP - mean)) * S.length * 22);
    const cost = S.cost + earth + hit.cost;
    const plan: StationPlan = { ok: false, x, y, z, dx, dz, size, side, city, cover, cost, lots: hit.standing, razed: hit.razed, pts, snap, axis: street?.s.axis, front, exits };
    const fail = (error: string): StationPlan => ({ ...plan, error });
    if (Math.abs(x) > BUILD_HALF - 200 || Math.abs(z) > BUILD_HALF - 200) return fail('Fora da região da companhia');
    if (lo < 1.2) return fail('Não dá para apoiar a estação na água');
    if (Math.max(hi - (y - BED_DROP), y - BED_DROP - lo) > 9) return fail('Terreno íngreme demais para a plataforma');
    for (const p of pts) {
      for (const g of this.rails.segsNear(p.x, p.z, p.x, p.z, 30)) {
        if (snap && this.rails.links(snap.node).some((l) => l.edge === g.edge) && Math.hypot(p.x - pts[0].x, p.z - pts[0].z) < 90) continue;
        if (Math.hypot((g.ax + g.bx) / 2 - p.x, (g.az + g.bz) / 2 - p.z) < 27) return fail('Perto demais de outra via');
      }
    }
    if (hit.blocked) return fail(hit.blocked);
    if (exits === 0) return fail('Cercada pela igreja e pela prefeitura: a via não teria por onde sair');
    if (!city) return fail('Longe das cidades: ninguém viria até aqui');
    if (!this.canPay(cost)) return fail(`Faltam ${money(cost - this.money)}`);
    return { ...plan, ok: true };
  }

  buildStation(p: StationPlan): Station | null {
    if (!p.ok) return null;
    const hit = this.padTaken(this.pad(p));
    const first = p.pts[0];
    const last = p.pts[p.pts.length - 1];
    let a: number;
    let sa: Side = 1;
    if (p.snap) {
      a = p.snap.node;
      sa = p.snap.side;
    } else a = this.rails.addNode(first.x, first.y, first.z, p.dx, p.dz).id;
    const b = this.rails.addNode(last.x, last.y, last.z, p.dx, p.dz).id;
    const id = this.id();
    const edge = this.rails.insertEdge({ a, sa, b, sb: -1, pts: p.pts, modes: new Uint8Array(p.pts.length), station: id, cost: p.cost });
    const same = [...this.stations.values()].filter((s) => s.city === p.city!.id).length;
    const st: Station = {
      id, name: same === 0 ? p.city!.name : `${p.city!.name} ${['Norte', 'Sul', 'Leste', 'Oeste', 'Nova', 'Velha'][(same - 1) % 6]}`, city: p.city!.id, edge: edge.id,
      size: p.size, x: p.x, y: p.y, z: p.z, dx: p.dx, dz: p.dz, side: p.side, front: p.front, cover: p.cover, waiting: [], boarded: 0, arrived: 0,
    };
    this.stations.set(id, st);
    this.demolish(hit.list);
    this.pay(p.cost, 'build');
    this.changed();
    this.events.emit('built', { what: 'estacao', cost: p.cost });
    return st;
  }

  /** Quanto volta ao remover. Estação de jogo antigo atravessada nas ruas devolve tudo, para refazer alinhada. */
  refund(e: Edge): number {
    const st = e.station !== null ? this.stations.get(e.station) : null;
    const c = st && !st.front ? this.world.cities.find((q) => Math.hypot(q.x - st.x, q.z - st.z) < this.span(q) + 60) : null;
    const old = !!st && !!c && axisOf(c, st.dx, st.dz) === null && padInTown(c, this.plans[c.id], this.pad(st));
    return e.cost * (old ? 1 : PRICE.refund);
  }

  // --- Obras na cidade -----------------------------------------------------

  /** Efeito somado das obras de uma cidade. */
  effect(city: number): Effects {
    return (this.fx[city] ??= effects(this.plans[city], this.works.filter((w) => w.c === city)));
  }
  /** Moradores de uma quadra de casas nesta cidade. */
  unit(city: number): number {
    return Math.round(this.world.cities[city].basePop / this.plans[city].grid.base.size);
  }
  /** Quantos moradores cabem hoje. */
  limit(city: number): number {
    return Math.round(this.world.cities[city].basePop * 1.5 + this.effect(city).homes * this.unit(city));
  }
  /** Aluguel do dia. Sem trem, a cidade paga menos da metade. */
  rent(city?: number): number {
    const one = (i: number): number => Math.round(this.effect(i).rent * LAND[levelOf(this.cities[i].pop)] * (0.55 + 0.6 * this.cities[i].sat) * (this.cities[i].connected ? 1 : 0.4));
    return city !== undefined ? one(city) : this.cities.reduce((s, _, i) => s + one(i), 0);
  }

  private settle(i: number, n: number): void {
    const c = this.cities[i];
    const k = Math.min(c.coming ?? 0, Math.round(n));
    c.coming = (c.coming ?? 0) - k;
    c.pop += k;
  }
  private promote(i: number): void {
    const c = this.cities[i];
    const now = levelOf(c.pop);
    if (now <= (c.level ?? 0)) return;
    c.level = now;
    const prize = [0, 150_000, 400_000, 900_000][now];
    this.earn(prize);
    this.events.emit('level', { city: i, level: now, prize });
  }
  /** Prédios das obras que ficaram prontos desde a última olhada. */
  private raise(): void {
    if (!this.births.length) return;
    const ready = new Set(this.births.filter((b) => b.at <= this.time).map((b) => b.city));
    if (!ready.size) return;
    this.births = this.births.filter((b) => b.at > this.time);
    for (const city of ready) this.events.emit('lots', { city });
  }

  /** Obra no quarteirão apontado: reforma, se ele existe; senão, um novo encostado na cidade. */
  planBlock(x: number, z: number, kind: WorkKind): BlockPlan {
    const def = WORK_BY_ID.get(kind)!;
    const none: BlockPlan = { ok: false, error: 'Aponte uma quadra da cidade ou o terreno ao lado dela', kind, city: null, i: 0, j: 0, fresh: false, x, z, cost: 0, homes: 0, razed: [], lots: [] };
    const c = this.world.cities.reduce((a, b) => (Math.hypot(a.x - x, a.z - z) - this.span(a) < Math.hypot(b.x - x, b.z - z) - this.span(b) ? a : b));
    if (Math.hypot(c.x - x, c.z - z) > this.span(c) + 260) return none;
    const plan = this.plans[c.id];
    const g = plan.grid;
    const [u, v] = toLocal(c, x, z);
    let i = Math.round(u / g.px);
    let j = Math.round(v / g.pz);
    const has = (a: number, b: number): boolean => g.has.has(`${a},${b}`);
    const fresh = !has(i, j);
    if (fresh) {
      // O terreno livre mais perto do ponteiro que toque a cidade por um lado inteiro.
      let best = 170;
      let at: [number, number] | null = null;
      for (let a = i - 2; a <= i + 2; a += 1) for (let b = j - 2; b <= j + 2; b += 1) {
        if (has(a, b) || !(has(a + 1, b) || has(a - 1, b) || has(a, b + 1) || has(a, b - 1))) continue;
        const d = Math.hypot(a * g.px - u, b * g.pz - v);
        if (d < best) {
          best = d;
          at = [a, b];
        }
      }
      if (!at) return none;
      [i, j] = at;
    }
    const [bx, bz] = toWorld(c, i * g.px, j * g.pz);
    const key = `${i},${j}`;
    const land = LAND[levelOf(this.cities[c.id].pop)];
    const razed = fresh ? [] : plan.lots.filter((l, n) => l.cell === key && this.lotStanding(c.id, n));
    const last = [...this.works].reverse().find((w) => w.c === c.id && w.i === i && w.j === j);
    const before = last ? WORK_BY_ID.get(last.k)!.homes : fresh ? 0 : 1;
    let cost = def.cost * land + razed.reduce((s, l) => s + (DEMOLITION[l.type.split('_')[0]] ?? 20_000) * 0.5, 0);
    let lo = 1e9;
    let hi = -1e9;
    if (fresh) {
      let earth = 0;
      for (let a = -3; a <= 3; a += 1) for (let b = -3; b <= 3; b += 1) {
        const h = this.world.height(...toWorld(c, i * g.px + (a * (g.px + 16)) / 6, j * g.pz + (b * (g.pz + 16)) / 6));
        lo = Math.min(lo, h);
        hi = Math.max(hi, h);
        earth += Math.abs(h - c.y) / 49;
      }
      cost += NEW_BLOCK * land + earth * 9000;
    }
    cost = Math.round(cost / 1000) * 1000;
    const lots = layout(c, plan, i, j, kind).lots.filter((l) => !this.lotBlocked(l));
    const out: BlockPlan = { ok: false, kind, city: c, i, j, fresh, x: bx, z: bz, cost, homes: Math.round((def.homes - before) * this.unit(c.id)), razed, lots };
    const fail = (error: string): BlockPlan => ({ ...out, error });
    if (Math.abs(bx) > BUILD_HALF - 120 || Math.abs(bz) > BUILD_HALF - 120) return fail('Fora da região da companhia');
    if (this.cities[c.id].pop < def.pop) return fail(`${def.name} só em cidade com ${Math.round(def.pop / 1000)} mil habitantes`);
    if (fresh) {
      if (lo < 1.4) return fail('Perto demais da água');
      if (Math.max(hi - c.y, c.y - lo) > 11) return fail('Terreno íngreme demais para um bairro');
      // Estação fora da malha fica torta em relação às ruas novas e as cortaria no meio.
      const cell = { x: bx, z: bz, rot: c.rot, hw: (g.px + g.sw) / 2, hd: (g.pz + g.sw) / 2 } as Lot;
      const loose = [...this.stations.values()].find((q) => q.front === undefined && padHits(this.pad(q), cell));
      if (loose) return fail(`A estação ${loose.name} está no caminho das ruas novas`);
      for (const q of this.rails.segsNear(bx, bz, bx, bz, 110)) {
        const [a, b] = toLocal(c, (q.ax + q.bx) / 2, (q.az + q.bz) / 2);
        if (Math.abs(a - i * g.px) > g.px / 2 + 8 || Math.abs(b - j * g.pz) > g.pz / 2 + 8) continue;
        const d = (q.ay + q.by) / 2 - BED_DROP - c.y;
        if (q.wl < 0 ? d > -8 && d < 5 : Math.abs(d) > 1.1) return fail('A ferrovia passa em outra altura aqui: o bairro não encaixa');
      }
    } else {
      const b = plan.blocks.find((q) => q.key === key)!;
      if (b.fixed) return fail('Esta quadra já serve à cidade inteira');
      if (last?.k === kind) return fail(`Esta quadra já é de ${def.name.toLowerCase()}`);
    }
    if (kind !== 'praca' && !lots.length) return fail('A ferrovia ocupa esta quadra: não sobra lugar para prédio');
    if (!this.canPay(cost)) return fail(`Faltam ${money(cost - this.money)}`);
    return { ...out, ok: true };
  }

  /** O lote cai em cima de estação ou trilho? */
  private lotBlocked(l: { x: number; z: number; rot: number; hw: number; hd: number }): boolean {
    for (const s of this.stations.values()) if (Math.hypot(s.x - l.x, s.z - l.z) < 260 && padHits(this.pad(s), l as Lot)) return true;
    const cs = Math.cos(l.rot);
    const sn = Math.sin(l.rot);
    return this.rails.segsNear(l.x, l.z, l.x, l.z, 50).some((q) => {
      if (q.wl < 0) return false;
      const dx = (q.ax + q.bx) / 2 - l.x;
      const dz = (q.az + q.bz) / 2 - l.z;
      return Math.hypot(Math.max(0, Math.abs(dx * cs - dz * sn) - l.hw), Math.max(0, Math.abs(dx * sn + dz * cs) - l.hd)) < 8.5;
    });
  }

  buildBlock(p: BlockPlan): boolean {
    if (!p.ok || !p.city) return false;
    const c = p.city.id;
    const w: Work = { c, i: p.i, j: p.j, k: p.kind, t: Math.round(this.time * 10) / 10 };
    this.works.push(w);
    this.place(w, true);
    this.pay(p.cost, 'build');
    const s = this.cities[c];
    if (p.homes > 0) {
      s.coming = (s.coming ?? 0) + p.homes;
      this.settle(c, p.homes * 0.25);
    }
    const [x, z, reach] = [p.x, p.z, Math.hypot(this.plans[c].grid.px, this.plans[c].grid.pz) / 2 + 100];
    this.events.emit('town', { city: c, x, z, reach });
    this.events.emit('lots', { city: c });
    this.events.emit('built', { what: 'bairro', cost: p.cost });
    for (const q of this.contracts) if (q.kind === 'obra' && q.state === 'ativo' && q.from === c && q.need === p.kind) q.done = Math.min(q.people, q.done + 1);
    this.promote(c);
    return true;
  }

  /** Aplica uma obra à planta e ao terreno; `mark` tira os lotes que a ferrovia impede. */
  private place(w: Work, mark: boolean): void {
    const c = this.world.cities[w.c];
    const plan = this.plans[w.c];
    const g = plan.grid;
    if (!g.has.has(`${w.i},${w.j}`)) {
      const [x, z] = toWorld(c, w.i * g.px, w.j * g.pz);
      this.world.level(x, z, g.px / 2, g.pz / 2, c.rot, c.y);
    }
    const r = applyWork(c, plan, w);
    for (const i of r.out) this.gone[w.c].add(i);
    for (let i = r.first; i < plan.lots.length; i += 1) {
      const l = plan.lots[i];
      if (mark && this.lotBlocked(l)) this.gone[w.c].add(i);
      if (l.born! > this.time) this.births.push({ city: w.c, at: l.born! });
    }
    this.fx[w.c] = null;
  }

  removeEdge(id: number): string | null {
    const e = this.rails.edges.get(id);
    if (!e) return 'Trecho não encontrado';
    for (const t of this.trains.values()) {
      if (t.state !== 'deposito' && t.path.some((p) => p.edge === id && p.start + p.len > t.head - t.length - 5)) return `${t.name} vai passar por aqui. Recolha o trem antes`;
    }
    const back = this.refund(e);
    if (e.station !== null) {
      const st = this.stations.get(e.station)!;
      for (const l of this.lines.values()) if (l.stops.includes(st.id)) return `${st.name} faz parte da ${l.name}`;
      this.stations.delete(st.id);
    }
    this.rails.removeEdge(id);
    this.earn(back);
    this.changed();
    return null;
  }

  private changed(): void {
    this.netKey = '';
    this.events.emit('rails', null);
  }

  // --- Linhas e trens ------------------------------------------------------

  /** Trechos do caminho entre paradas consecutivas, ou o par que não tem ligação. */
  linePath(stops: number[]): { edges: DirEdge[]; length: number; missing: [number, number] | null } {
    const edges: DirEdge[] = [];
    let length = 0;
    for (let i = 0; i < stops.length - 1; i += 1) {
      const a = this.stations.get(stops[i]);
      const b = this.stations.get(stops[i + 1]);
      if (!a || !b) return { edges, length, missing: [stops[i], stops[i + 1]] };
      const r = this.rails.between(a.edge, b.edge);
      if (!r) return { edges, length, missing: [stops[i], stops[i + 1]] };
      edges.push(...r.path);
      length += r.length;
    }
    return { edges, length, missing: null };
  }

  addLine(stops: number[], name?: string): Line | string {
    if (stops.length < 2) return 'Uma linha precisa de pelo menos duas estações';
    const p = this.linePath(stops);
    if (p.missing) return `Sem trilhos entre ${this.stations.get(p.missing[0])?.name} e ${this.stations.get(p.missing[1])?.name}`;
    const id = this.id();
    const used = new Set([...this.lines.values()].map((l) => l.color));
    const a = this.stations.get(stops[0])!;
    const b = this.stations.get(stops[stops.length - 1])!;
    const line: Line = { id, name: name ?? `${a.name} – ${b.name}`, color: LINE_COLORS.find((c) => !used.has(c)) ?? LINE_COLORS[id % LINE_COLORS.length], stops: [...stops], carried: 0, income: 0 };
    this.lines.set(id, line);
    this.netKey = '';
    return line;
  }

  removeLine(id: number): void {
    for (const t of this.trains.values()) if (t.line === id) this.assign(t.id, null);
    this.lines.delete(id);
    this.netKey = '';
  }

  maxCars(model: TrainModel, line: Line | null): number {
    if (!line) return model.maxCars;
    const len = Math.min(...line.stops.map((s) => STATION_SIZES[this.stations.get(s)!.size].length));
    let n = model.maxCars;
    while (n > model.minCars && trainLength(model, n) > len - 14) n -= 1;
    return n;
  }

  buyTrain(modelId: string, cars: number, line: number | null): TrainUnit | string {
    const model = TRAIN_BY_ID.get(modelId)!;
    const cost = trainPrice(model, cars);
    if (!this.canPay(cost)) return `Faltam ${money(cost - this.money)}`;
    if (this.carried < model.unlock && !this.free) return `Disponível depois de ${model.unlock.toLocaleString('pt-BR')} passageiros`;
    const id = this.id();
    const n = [...this.trains.values()].filter((t) => t.model.id === modelId).length + 1;
    const t: TrainUnit = {
      id, name: `${model.name} ${n}`, model, cars, length: trainLength(model, cars), seats: trainSeats(model, cars), line: null, state: 'deposito', stop: 0, heading: 1,
      path: [], head: 0, v: 0, accel: 0, xover: null, dwell: 0, riders: [], manual: false, lever: 0, emergency: false, blocked: 0, waitingFor: '', over: 0, odometer: 0, income: 0,
      delivered: 0, legStart: this.time, legDist: 0, legTime: 0, legClean: true, limit: 0, nextLimit: 0, target: 0, toStop: 0, flash: 0, bought: cost,
    };
    this.trains.set(id, t);
    this.pay(cost, 'build');
    if (line !== null) this.assign(id, line);
    return t;
  }

  sellTrain(id: number): void {
    const t = this.trains.get(id);
    if (!t) return;
    this.toDepot(t);
    this.earn(t.bought * 0.5);
    this.trains.delete(id);
    this.netKey = '';
  }

  resize(id: number, cars: number): string | null {
    const t = this.trains.get(id)!;
    const line = t.line !== null ? this.lines.get(t.line)! : null;
    if (cars < t.model.minCars || cars > this.maxCars(t.model, line)) return 'Não cabe na plataforma';
    const cost = t.model.carCost * (cars - t.cars);
    if (cost > 0 && !this.canPay(cost)) return `Faltam ${money(cost - this.money)}`;
    if (cost > 0) this.pay(cost, 'build');
    else this.earn(-cost * 0.5);
    t.bought += cost > 0 ? cost : cost * 0.5;
    this.toDepot(t);
    t.cars = cars;
    t.length = trainLength(t.model, cars);
    t.seats = trainSeats(t.model, cars);
    return null;
  }

  assign(id: number, line: number | null): string | null {
    const t = this.trains.get(id)!;
    this.toDepot(t);
    const l = line !== null ? this.lines.get(line) : null;
    if (l && trainLength(t.model, t.cars) > Math.min(...l.stops.map((s) => STATION_SIZES[this.stations.get(s)!.size].length)) - 14) {
      const m = this.maxCars(t.model, l);
      if (trainLength(t.model, m) > Math.min(...l.stops.map((s) => STATION_SIZES[this.stations.get(s)!.size].length)) - 14) return 'As plataformas desta linha são curtas para este trem';
      this.resize(id, m);
    }
    t.line = line;
    t.stop = 0;
    t.heading = 1;
    if (l) {
      // Distribui os trens da linha pelas paradas.
      const others = [...this.trains.values()].filter((o) => o.line === line && o !== t).length;
      t.stop = others % l.stops.length;
    }
    this.netKey = '';
    return null;
  }

  /** Tira o trem da via; quem estava a bordo desce na origem do trecho. */
  toDepot(t: TrainUnit): void {
    const line = t.line !== null ? this.lines.get(t.line) : null;
    const st = line ? this.stations.get(line.stops[clamp(t.stop, 0, line.stops.length - 1)]) : null;
    if (st) for (const r of t.riders) this.addWaiting(st, { dest: r.dest, n: r.n, origin: r.origin, since: r.since, age: 0, contract: r.contract });
    t.riders = [];
    t.path = [];
    t.v = 0;
    t.xover = null;
    t.state = 'deposito';
    t.manual = false;
    t.emergency = false;
    t.blocked = 0;
    this.release(t);
  }

  private release(t: TrainUnit): void {
    for (const [k, v] of this.holds) if (v === t.id) this.holds.delete(k);
  }

  // --- Posição sobre a via -------------------------------------------------

  item(t: TrainUnit, p: number): PathItem | null {
    const path = t.path;
    for (let i = path.length - 1; i >= 0; i -= 1) if (p >= path[i].start) return path[i];
    return path[0] ?? null;
  }

  /** Sinal do afastamento: +1 na via do próprio sentido, -1 antes de cruzar depois de inverter. */
  laneSign(t: TrainUnit, p: number): number {
    if (!t.xover) return 1;
    return -1 + 2 * smootherstep((p - t.xover.from) / (t.xover.to - t.xover.from));
  }

  /** Ponto da composição a `back` metros da cabeça. */
  pose(t: TrainUnit, back: number, out: Vec3 & { mode: number } = { x: 0, y: 0, z: 0, mode: 0 }): Vec3 & { mode: number } {
    const p = t.head - back;
    const it = this.item(t, p);
    const e = it && this.rails.edges.get(it.edge);
    if (!it || !e) return out;
    const s = it.dir === 1 ? p - it.start : it.len - (p - it.start);
    const q = e.path.pointAt(clamp(s, 0, e.path.length));
    const d = e.path.tangentAt(clamp(s, 0, e.path.length));
    const left = leftOf(d);
    const off = -TRACK_OFF * it.dir * this.laneSign(t, p);
    out.x = q.x + left.x * off;
    out.y = q.y;
    out.z = q.z + left.z * off;
    const i = Math.min(e.modes.length - 1, Math.floor((s / e.path.length) * (e.modes.length - 1)));
    out.mode = e.modes[Math.max(0, i)];
    return out;
  }

  // --- Passo ---------------------------------------------------------------

  step(dt = STEP_S): void {
    const before = Math.floor(this.time / DAY);
    this.time += dt;
    this.tick += 1;
    if (this.tick % 15 === 0) {
      this.updatePassengers(dt * 15);
      this.raise();
    }
    this.updateLanes();
    for (const t of this.trains.values()) this.stepTrain(t, dt);
    if (Math.floor(this.time / DAY) !== before) this.closeDay();
  }

  private laneKey(edge: number, dir: number): number {
    return edge * 2 + (dir > 0 ? 1 : 0);
  }

  private updateLanes(): void {
    this.lanes.clear();
    for (const t of this.trains.values()) {
      if (t.state === 'deposito' || !t.path.length) continue;
      const tail = t.head - t.length;
      for (const it of t.path) {
        const a = Math.max(tail, it.start);
        const b = Math.min(t.head, it.start + it.len);
        if (b <= a) continue;
        // Antes de cruzar, o trem invertido ainda ocupa a via do outro sentido.
        const sign = t.xover && (a + b) / 2 < (t.xover.from + t.xover.to) / 2 ? -1 : 1;
        const lane = it.dir * sign;
        const s0 = a - it.start;
        const s1 = b - it.start;
        const [x, y] = sign === 1 ? [s0, s1] : [it.len - s1, it.len - s0];
        const k = this.laneKey(it.edge, lane);
        const l = this.lanes.get(k);
        const rec = { t, a: x, b: y };
        if (l) l.push(rec);
        else this.lanes.set(k, [rec]);
      }
    }
  }

  private laneFree(edge: number, dir: number, me: TrainUnit): boolean {
    const h = this.holds.get(`e${this.laneKey(edge, dir)}`);
    if (h !== undefined && h !== me.id) return false;
    return !(this.lanes.get(this.laneKey(edge, dir)) ?? []).some((r) => r.t !== me);
  }

  /** O sinal de entrada mostra se a via da estação está livre. */
  signalOpen(edge: number, dir: Side): boolean {
    return !(this.lanes.get(this.laneKey(edge, dir)) ?? []).length;
  }

  private enter(t: TrainUnit): void {
    const line = t.line !== null ? this.lines.get(t.line) : undefined;
    if (!line) return;
    const st = this.stations.get(line.stops[t.stop]);
    if (!st) return;
    for (const dir of [1, -1] as Side[]) {
      if (!this.laneFree(st.edge, dir, t)) continue;
      const len = this.rails.edges.get(st.edge)!.path.length;
      t.path = [{ edge: st.edge, dir, start: 0, len }];
      t.head = (len + t.length) / 2;
      t.v = 0;
      t.xover = null;
      this.holds.set(`e${this.laneKey(st.edge, dir)}`, t.id);
      this.openDoors(t, st);
      return;
    }
  }

  private openDoors(t: TrainUnit, st: Station): void {
    t.state = 'embarque';
    t.dwell = 0;
    t.v = 0;
    t.emergency = false;
    this.events.emit('arrive', { train: t.id, station: st.id });
  }

  currentStation(t: TrainUnit): Station | null {
    const line = t.line !== null ? this.lines.get(t.line) : undefined;
    return line ? this.stations.get(line.stops[t.stop]) ?? null : null;
  }

  private exchange(t: TrainUnit, st: Station, dt: number): boolean {
    const rate = Math.max(1, Math.round((3 + t.cars * 2.4) * dt * 10) / 10);
    t.flash += rate;
    let quota = Math.floor(t.flash);
    t.flash -= quota;
    if (quota <= 0) return true;
    for (const r of t.riders) {
      if (r.alight !== st.id || quota <= 0) continue;
      const n = Math.min(quota, r.n);
      r.n -= n;
      quota -= n;
      if (r.dest === st.city) this.deliver(t, st, r, n);
      else this.addWaiting(st, { dest: r.dest, n, origin: r.origin, since: r.since, age: 0, contract: r.contract });
    }
    t.riders = t.riders.filter((r) => r.n > 0);
    if (t.riders.some((r) => r.alight === st.id)) return true;
    let room = t.seats - this.aboard(t);
    const opts = this.routes.get(st.id);
    let any = false;
    const order = st.waiting.slice().sort((a, b) => (b.contract ? 1 : 0) - (a.contract ? 1 : 0) || b.age - a.age);
    for (const g of order) {
      if (room <= 0 || quota <= 0) break;
      const o = opts?.get(g.dest)?.find((q) => q.line === t.line && q.alight !== st.id && this.aheadOf(t, q.alight));
      if (!o) continue;
      const n = Math.min(room, quota, g.n);
      if (n <= 0) continue;
      g.n -= n;
      room -= n;
      quota -= n;
      any = true;
      st.boarded += n;
      if (st.city !== null) this.cities[st.city].today += n;
      const same = t.riders.find((r) => r.dest === g.dest && r.alight === o.alight && r.contract === g.contract && r.origin === g.origin);
      if (same) {
        same.since = (same.since * same.n + g.since * n) / (same.n + n);
        same.n += n;
      } else t.riders.push({ dest: g.dest, n, origin: g.origin, since: g.since, age: 0, contract: g.contract, alight: o.alight });
    }
    st.waiting = st.waiting.filter((g) => g.n > 0);
    return any;
  }

  /** A parada ainda está à frente no sentido atual (ou depois da volta, na ponta da linha)? */
  private aheadOf(t: TrainUnit, station: number): boolean {
    const l = this.lines.get(t.line!)!;
    const i = l.stops.indexOf(station);
    if (t.stop === 0 || t.stop === l.stops.length - 1) return true;
    return t.heading === 1 ? i > t.stop : i < t.stop;
  }

  aboard(t: TrainUnit): number {
    let n = 0;
    for (const r of t.riders) n += r.n;
    return n;
  }

  private deliver(t: TrainUnit, st: Station, r: RiderGroup, n: number): void {
    const a = this.world.cities[r.origin];
    const b = this.world.cities[r.dest];
    const km = Math.hypot(a.x - b.x, a.z - b.z) / 1000;
    const speed = (km * 1000) / Math.max(20, this.time - r.since);
    const fare = n * (48 + 74 * km) * (0.75 + 0.75 * clamp(speed / 26, 0, 1));
    this.earn(fare, 'fares');
    t.income += fare;
    t.delivered += n;
    st.arrived += n;
    this.carried += n;
    this.today.people += n;
    const line = this.lines.get(t.line!);
    if (line) {
      line.carried += n;
      line.income += fare;
    }
    for (const c of [r.origin, r.dest]) {
      this.cities[c].total += n;
      this.cities[c].sat = clamp(this.cities[c].sat + n * 0.00035, 0, 1);
    }
    this.cities[r.dest].today += n;
    if (r.contract !== undefined) {
      const c = this.contracts.find((q) => q.id === r.contract);
      if (c && c.state === 'ativo') {
        c.done += n;
        if (c.done >= c.people) this.finishContract(c, true);
      }
    }
    this.events.emit('delivered', { city: r.dest, n, fare, train: t.id });
  }

  private addWaiting(st: Station, g: Group): void {
    if (g.n <= 0) return;
    if (st.city === g.dest) return;
    const same = st.waiting.find((q) => q.dest === g.dest && q.contract === g.contract && q.origin === g.origin && Math.abs(q.age - g.age) < 40);
    if (same) {
      same.since = (same.since * same.n + g.since * g.n) / (same.n + g.n);
      same.n += g.n;
    } else st.waiting.push(g);
  }

  waitingAt(st: Station): number {
    let n = 0;
    for (const g of st.waiting) n += g.n;
    return n;
  }

  private startLeg(t: TrainUnit): void {
    const line = this.lines.get(t.line!);
    if (!line) {
      this.toDepot(t);
      return;
    }
    if (t.stop >= line.stops.length - 1) t.heading = -1;
    if (t.stop <= 0) t.heading = 1;
    const from = this.stations.get(line.stops[t.stop])!;
    const nextStop = t.stop + t.heading;
    const to = this.stations.get(line.stops[nextStop])!;
    const cur = t.path[t.path.length - 1];
    const ahead = this.rails.route({ edge: cur.edge, dir: cur.dir }, to.edge);
    const behind = this.rails.route({ edge: cur.edge, dir: -cur.dir as Side }, to.edge);
    if (!ahead && !behind) {
      if (t.state !== 'sem-caminho') this.events.emit('toast', { text: `${t.name}: não há trilhos até ${to.name}`, kind: 'erro' });
      t.state = 'sem-caminho';
      return;
    }
    const flip = !ahead || (behind !== null && behind.length < ahead.length - 1);
    const route = flip ? behind! : ahead!;
    if (flip) {
      const it = cur;
      // Inverter ocupa a garganta inteira: só sai com ela livre.
      const se = this.rails.edges.get(it.edge)!;
      const node = it.dir === 1 ? se.a : se.b;
      if (!this.throatFree(node, it.edge, t)) return;
      this.holds.set(`g${node}`, t.id);
      const tailIn = Math.max(0, t.head - t.length - it.start);
      // Só inverte com o trem inteiro na estação; o traçado garante isso.
      const head = it.len - tailIn;
      t.path = [{ edge: it.edge, dir: -it.dir as Side, start: 0, len: it.len }];
      t.head = head;
      const wasCrossed = t.xover !== null;
      // Já parado na via do sentido novo (entrou assim): não precisa cruzar.
      t.xover = wasCrossed && t.xover!.from > 1e8 ? null : { from: it.len + 10, to: it.len + 74 };
    } else {
      t.path = [{ ...cur }];
      if (t.xover && t.head - t.length > t.xover.to) t.xover = null;
    }
    let at = t.path[0].start + t.path[0].len;
    for (const d of route.path) {
      const len = this.rails.edges.get(d.edge)!.path.length;
      t.path.push({ edge: d.edge, dir: d.dir, start: at, len });
      at += len;
    }
    t.stop = nextStop;
    t.state = 'andando';
    t.legStart = this.time;
    t.legDist = route.length;
    t.legClean = true;
    t.blocked = 0;
    this.events.emit('depart', { train: t.id, station: from.id });
  }

  /** Ninguém cruzando nem prestes a cruzar a garganta da estação neste nó? */
  private throatFree(node: number, station: number, me: TrainUnit): boolean {
    const h = this.holds.get(`g${node}`);
    if (h !== undefined && h !== me.id) return false;
    for (const o of this.trains.values()) {
      if (o === me || o.state === 'deposito' || o.state === 'embarque') continue;
      for (const it of o.path) {
        const e = this.rails.edges.get(it.edge)!;
        if ((it.dir === 1 ? e.a : e.b) !== node) continue;
        if (it.start < o.head - o.length - 84 || it.start > o.head + 170) continue;
        if (it.edge === station && this.holds.get(`e${this.laneKey(it.edge, it.dir)}`) !== o.id) continue;
        return false;
      }
    }
    return true;
  }

  /** Velocidade que ainda permite parar (ou reduzir) antes do que vem à frente. */
  private authority(t: TrainUnit): { v: number; why: string } {
    const reach = (t.v * t.v) / (2 * BRAKE) + 160;
    let v = t.model.vmax;
    let why = '';
    const cap = (dist: number, to: number, label: string): void => {
      const q = Math.sqrt(Math.max(0, to * to + 2 * BRAKE * 0.9 * Math.max(0, dist)));
      if (q < v) {
        v = q;
        why = label;
      }
    };
    const last = t.path[t.path.length - 1];
    const stopAt = last.start + (last.len + t.length) / 2;
    t.toStop = stopAt - t.head;
    if (!t.manual) cap(t.toStop, 0, '');
    else cap(last.start + last.len - 3 - t.head, 0, '');
    t.nextLimit = LIMIT_MAX;
    let limit = LIMIT_MAX;
    let hitTrain = Infinity;
    for (let k = 0; k < t.path.length; k += 1) {
      const it = t.path[k];
      if (it.start + it.len < t.head - t.length || it.start > t.head + reach) continue;
      const e = this.rails.edges.get(it.edge)!;
      // Limites de curva sob o trem e à frente.
      const cum = e.path.cum;
      for (let i = 0; i < cum.length; i += 1) {
        const p = it.start + (it.dir === 1 ? cum[i] : it.len - cum[i]);
        if (p < t.head - t.length || p > t.head + reach) continue;
        const lim = e.limit[i];
        if (p <= t.head) limit = Math.min(limit, lim);
        else {
          if (p < t.head + 420) t.nextLimit = Math.min(t.nextLimit, lim);
          if (!t.manual) cap(p - t.head, lim, '');
        }
      }
      // Trem à frente na mesma via.
      for (const r of this.lanes.get(this.laneKey(it.edge, it.dir)) ?? []) {
        if (r.t === t) continue;
        const d = it.start + r.a - t.head;
        if (d > -2 && d < hitTrain) hitTrain = d;
      }
      if (it.start <= t.head) continue;
      // Vaga na estação: precisa da via livre e da garganta desimpedida.
      const d = it.start - t.head;
      if (e.station !== null) {
        const key = `e${this.laneKey(it.edge, it.dir)}`;
        if (this.holds.get(key) !== t.id) {
          if (this.laneFree(it.edge, it.dir, t)) this.holds.set(key, t.id);
          else if (d > 20) {
            cap(d - SIGNAL_DIST, 0, 'estação ocupada');
            if (d < SIGNAL_DIST) v = Math.min(v, 0);
          }
        }
      }
      // Entroncamento: um trem por vez entra no mesmo trecho.
      const node = it.dir === 1 ? e.a : e.b;
      const mySide = it.dir === 1 ? e.sa : e.sb;
      const g = this.holds.get(`g${node}`);
      if (g !== undefined && g !== t.id) cap(d - (e.station !== null ? SIGNAL_DIST : 6), 0, 'saída ocupada');
      if (this.rails.sideEdges(node, -mySide as Side).length > 1) {
        const key = `j${node}:${this.laneKey(it.edge, it.dir)}`;
        const h = this.holds.get(key);
        if (h !== undefined && h !== t.id) {
          cap(d - 40, 0, 'entroncamento ocupado');
        } else if (d < reach - 60) this.holds.set(key, t.id);
      }
    }
    t.limit = limit;
    if (!t.manual) v = Math.min(v, limit);
    if (hitTrain < Infinity && t.blocked < 100) cap(hitTrain - 28, 0, 'trem à frente');
    return { v, why };
  }

  private freeHolds(t: TrainUnit): void {
    const tail = t.head - t.length;
    for (const [k, id] of this.holds) {
      if (id !== t.id) continue;
      let need = k[0] === 'g' && t.xover !== null && tail < t.xover.to;
      for (const it of t.path) {
        if (k[0] === 'g') break;
        const end = it.start + it.len;
        if (k[0] === 'e') {
          const key = Number(k.slice(1));
          if (key === this.laneKey(it.edge, it.dir) && end > tail) need = true;
          // Saiu invertido: segura a via antiga até terminar de cruzar.
          if (t.xover && it.start === 0 && key === this.laneKey(it.edge, -it.dir) && tail < t.xover.to) need = true;
        } else if (k.endsWith(`:${this.laneKey(it.edge, it.dir)}`) && it.start + 12 > tail) need = true;
      }
      if (!need) this.holds.delete(k);
    }
  }

  private stepTrain(t: TrainUnit, dt: number): void {
    if (t.line === null) return;
    if (t.state === 'deposito') {
      if (this.tick % 20 === t.id % 20) this.enter(t);
      return;
    }
    if (t.state === 'sem-caminho') {
      if (this.tick % 90 === 0) this.startLeg(t);
      return;
    }
    if (t.state === 'acidente') {
      t.dwell += dt;
      if (t.dwell > 14) this.rerail(t);
      return;
    }
    if (t.state === 'embarque') {
      const st = this.currentStation(t);
      if (!st) return this.toDepot(t);
      t.dwell += dt;
      const busy = this.exchange(t, st, dt);
      const min = t.manual ? 8 : 12;
      if (t.dwell > min && (!busy || t.dwell > 32 || this.aboard(t) >= t.seats)) {
        if (t.riders.some((r) => r.alight === st.id) && t.dwell < 60) return;
        this.startLeg(t);
      }
      return;
    }
    if ((this.tick + t.id) % 3 === 0 || t.target < t.v) {
      const au = this.authority(t);
      t.target = au.v;
      t.waitingFor = au.why;
    }
    const prev = t.v;
    const it = this.item(t, t.head)!;
    const e = this.rails.edges.get(it.edge)!;
    const tan = e.path.tangentAt(it.dir === 1 ? t.head - it.start : it.len - (t.head - it.start));
    const slope = tan.y * it.dir;
    const load = Math.min(1.15, 6.5 / (3.2 + t.cars));
    const push = t.model.accel * load * (1 - Math.pow(t.v / t.model.vmax, 3)) - slope * 3.4;
    if (t.manual) {
      let a = 0;
      if (t.emergency) a = -1.5;
      else if (t.lever > 0) a = push * t.lever - 0.01;
      else a = t.lever * 0.95 - 0.018 - slope * 3.4;
      if (t.v > t.target + 0.3 && t.target < t.v) a = Math.min(a, -1.15);
      t.v = Math.max(0, t.v + a * dt);
      if (t.v === 0 && t.emergency) t.emergency = false;
      if (t.v > t.limit * 1.06) t.legClean = false;
      if (t.v > t.limit * 1.32) {
        t.over += dt;
        if (t.over > 1.1) return this.derail(t);
      } else t.over = Math.max(0, t.over - dt);
    } else if (t.v > t.target) t.v = Math.max(t.target, t.v - 1.05 * dt, 0);
    else t.v = Math.min(t.target, t.v + Math.max(0.06, push) * dt);
    t.accel = (t.v - prev) / dt;
    const ds = t.v * dt;
    t.head += ds;
    t.odometer += ds;
    this.bestSpeed = Math.max(this.bestSpeed, t.v);
    t.blocked = t.v < 0.2 && t.waitingFor ? t.blocked + dt : Math.max(0, t.blocked - dt * 2);
    const last = t.path[t.path.length - 1];
    t.toStop = last.start + (last.len + t.length) / 2 - t.head;
    if ((this.tick + t.id) % 10 === 0) {
      this.freeHolds(t);
      if (t.xover && t.head - t.length > t.xover.to + 1) t.xover = null;
    }
    if (t.manual) {
      const inside = t.head > last.start + Math.min(t.length, last.len) * 0.86;
      if (t.v < 0.12 && t.lever <= 0 && inside) {
        const st = this.currentStation(t)!;
        t.legTime = this.time - t.legStart;
        const l = this.lines.get(t.line)!;
        const fromId = l.stops[clamp(t.stop - t.heading, 0, l.stops.length - 1)];
        this.events.emit('manualStop', { train: t.id, error: Math.abs(t.toStop), time: t.legTime, dist: t.legDist, clean: t.legClean, from: fromId, to: st.id });
        this.openDoors(t, st);
      }
    } else if (t.toStop < 0.6 && t.v < 1.3) {
      t.head += t.toStop;
      t.legTime = this.time - t.legStart;
      this.openDoors(t, this.currentStation(t)!);
    }
  }

  private derail(t: TrainUnit): void {
    t.state = 'acidente';
    t.dwell = 0;
    t.v = 0;
    t.over = 0;
    this.derailments += 1;
    const cost = 18_000 + this.aboard(t) * 60;
    this.pay(cost, 'other');
    for (const r of t.riders) this.cities[r.origin].sat = clamp(this.cities[r.origin].sat - 0.06, 0, 1);
    this.events.emit('derail', { train: t.id });
    this.events.emit('toast', { text: `${t.name} descarrilou. Socorro e reparos: ${money(cost)}`, kind: 'erro' });
  }

  private rerail(t: TrainUnit): void {
    t.state = 'andando';
    t.lever = 0;
    t.emergency = false;
  }

  drive(id: number, on: boolean): void {
    for (const t of this.trains.values()) if (t.manual && t.id !== id) t.manual = false;
    const t = this.trains.get(id);
    if (!t) return;
    t.manual = on;
    t.lever = 0;
    t.emergency = false;
  }

  // --- Passageiros ---------------------------------------------------------

  /** Refaz os destinos alcançáveis e as baldeações. */
  private updateNetwork(): void {
    const active = [...this.lines.values()].filter((l) => [...this.trains.values()].some((t) => t.line === l.id));
    const key = `${this.rails.version}|${active.map((l) => `${l.id}:${l.stops.join(',')}`).join('|')}`;
    if (key === this.netKey) return;
    this.netKey = key;
    this.routes.clear();
    const hops: { from: number; to: number; line: number; cost: number }[] = [];
    for (const l of active) {
      const d: number[] = [0];
      for (let i = 1; i < l.stops.length; i += 1) {
        const r = this.linePath([l.stops[i - 1], l.stops[i]]);
        d.push(d[i - 1] + (r.missing ? 1e9 : r.length + 350));
      }
      for (let i = 0; i < l.stops.length; i += 1) for (let j = 0; j < l.stops.length; j += 1) {
        const cost = Math.abs(d[i] - d[j]);
        if (i !== j && cost < 1e8) hops.push({ from: l.stops[i], to: l.stops[j], line: l.id, cost: cost + 2600 });
      }
    }
    this.cities.forEach((c) => (c.connected = false));
    for (const city of this.world.cities) {
      const cost = new Map<number, number>();
      for (const s of this.stations.values()) if (s.city === city.id) cost.set(s.id, 0);
      if (!cost.size) continue;
      for (let pass = 0; pass < 8; pass += 1) {
        let moved = false;
        for (const h of hops) {
          const c = cost.get(h.to);
          if (c === undefined) continue;
          if (c + h.cost < (cost.get(h.from) ?? Infinity) - 1) {
            cost.set(h.from, c + h.cost);
            moved = true;
          }
        }
        if (!moved) break;
      }
      for (const [s, best] of cost) {
        const st = this.stations.get(s)!;
        if (st.city === city.id) continue;
        const opts = hops
          .filter((h) => h.from === s && cost.has(h.to) && h.cost + cost.get(h.to)! < best * 1.25 + 1)
          .sort((a, b) => a.cost + cost.get(a.to)! - b.cost - cost.get(b.to)!)
          .map((h) => ({ line: h.line, alight: h.to }));
        if (!opts.length) continue;
        let m = this.routes.get(s);
        if (!m) this.routes.set(s, (m = new Map()));
        m.set(city.id, opts);
        this.cities[city.id].connected = true;
        if (st.city !== null) this.cities[st.city].connected = true;
      }
    }
  }

  reachable(station: number): number[] {
    this.updateNetwork();
    return [...(this.routes.get(station)?.keys() ?? [])];
  }

  linked(a: number, b: number): boolean {
    this.updateNetwork();
    for (const s of this.stations.values()) if (s.city === a && this.routes.get(s.id)?.has(b)) return true;
    return false;
  }

  /** Passageiros por minuto que uma cidade gera com atendimento pleno. */
  demand(city: number): number {
    return 4.1 * Math.pow(this.cities[city].pop / 1000, 0.72) * (1 + this.effect(city).draw * 0.6);
  }

  private updatePassengers(dt: number): void {
    this.updateNetwork();
    this.spawnAcc += dt;
    for (const st of this.stations.values()) {
      let left = 0;
      for (const g of st.waiting) {
        g.age += dt;
        if (g.age > PATIENCE && g.contract === undefined) {
          const n = Math.max(1, Math.round(g.n * 0.12));
          g.n -= n;
          left += n;
        }
        if (!this.routes.get(st.id)?.has(g.dest) && g.contract === undefined) {
          g.n = 0;
        }
      }
      if (left) st.waiting = st.waiting.filter((g) => g.n > 0);
      if (left && st.city !== null) this.cities[st.city].sat = clamp(this.cities[st.city].sat - left * 0.0009, 0, 1);
    }
    if (this.spawnAcc < 1) return;
    const span = this.spawnAcc;
    this.spawnAcc = 0;
    for (const st of this.stations.values()) {
      if (st.city === null) continue;
      const opts = this.routes.get(st.id);
      if (!opts?.size) continue;
      const city = this.world.cities[st.city];
      const cs = this.cities[st.city];
      const mates = [...this.stations.values()].filter((o) => o.city === st.city && this.routes.get(o.id)?.size);
      const share = st.cover / Math.max(1, mates.reduce((s, o) => s + o.cover, 0));
      const weights: [number, number][] = [];
      let sum = 0;
      for (const d of opts.keys()) {
        const o = this.world.cities[d];
        const w = (Math.pow(this.cities[d].pop, 0.55) * (1 + this.effect(d).draw)) / (1 + Math.hypot(o.x - city.x, o.z - city.z) / 5200);
        weights.push([d, w]);
        sum += w;
      }
      const reach = Math.min(1, 0.55 + 0.15 * opts.size);
      let expect = (this.demand(st.city) / 60) * span * share * reach * (0.45 + 0.9 * cs.sat);
      let n = Math.floor(expect);
      expect -= n;
      if (this.rand() < expect) n += 1;
      const room = STATION_SIZES[st.size].capacity - this.waitingAt(st);
      if (n > room) {
        cs.sat = clamp(cs.sat - (n - Math.max(0, room)) * 0.0004, 0, 1);
        n = Math.max(0, room);
      }
      while (n > 0) {
        let r = this.rand() * sum;
        const d = weights.find(([, w]) => (r -= w) <= 0) ?? weights[0];
        const k = Math.min(n, 1 + Math.floor(this.rand() * 4));
        this.addWaiting(st, { dest: d[0], n: k, origin: st.city, since: this.time, age: 0 });
        n -= k;
      }
    }
    for (const c of this.contracts) if (c.state === 'ativo') {
      if (c.kind === 'ligacao' && this.linked(c.from, c.to)) this.finishContract(c, true);
      else if (c.kind === 'obra' && c.done >= c.people) this.finishContract(c, true);
      else if (this.time > c.deadline) this.finishContract(c, false);
    }
  }

  // --- Contratos -----------------------------------------------------------

  /** Sorteia uma oferta coerente com a rede atual. */
  offerContract(): Contract | null {
    this.updateNetwork();
    if (this.contracts.filter((c) => c.state === 'oferta' || c.state === 'ativo').length >= 5) return null;
    const names = this.world.cities;
    const on = names.filter((c) => this.cities[c.id].connected);
    // Pedido de prefeitura e contrato de viagem se alternam.
    if (on.length && !this.contracts.some((c) => c.kind === 'obra' && c.state === 'oferta') && this.rand() < 0.6) {
      const c = this.offerWork(on[Math.floor(this.rand() * on.length)]);
      if (c) return c;
    }
    if (on.length < 2) return null;
    const pick = <T>(l: T[]): T => l[Math.floor(this.rand() * l.length)];
    const id = this.id();
    const base = { id, done: 0, deadline: 0, state: 'oferta' as const, offeredAt: this.time };
    const off = names.filter((c) => !this.cities[c.id].connected);
    if (off.length && this.rand() < 0.35) {
      const to = pick(off);
      const from = on.reduce((a, b) => (Math.hypot(b.x - to.x, b.z - to.z) < Math.hypot(a.x - to.x, a.z - to.z) ? b : a));
      const km = Math.hypot(from.x - to.x, from.z - to.z) / 1000;
      const c: Contract = {
        ...base, kind: 'ligacao', from: from.id, to: to.id, people: 0, reward: Math.round(km * 85) * 1000, time: DAY * (5 + Math.ceil(km)),
        title: `Trilhos até ${to.name}`, text: `A prefeitura de ${to.name} paga um subsídio se houver trem ligando a cidade a ${from.name} dentro do prazo.`,
      };
      this.contracts.push(c);
      return c;
    }
    const from = pick(on);
    const dests = on.filter((c) => c !== from && this.linked(from.id, c.id));
    if (!dests.length) return null;
    const to = pick(dests);
    const kinds: [string, string, number, number][] = [
      ['Excursão da escola', 'alunos e professoras vão passear em', 60, 1],
      ['Time de futebol e torcida', 'torcedores querem assistir à final em', 140, 1.15],
      ['Romaria', 'romeiros seguem para a festa da padroeira em', 200, 1],
      ['Banda e coral', 'músicos têm apresentação marcada em', 45, 1.4],
      ['Feira do café', 'produtores levam as famílias para a feira em', 110, 1.1],
      ['Congresso', 'visitantes precisam chegar ao congresso em', 90, 1.5],
    ];
    const [title, text, n, k] = pick(kinds);
    const people = Math.round((n * (0.8 + this.rand() * 0.6) * (1 + this.carried / 25000)) / 5) * 5;
    const km = Math.hypot(from.x - to.x, from.z - to.z) / 1000;
    const c: Contract = {
      ...base, kind: 'grupo', from: from.id, to: to.id, people, reward: Math.round((people * (150 + km * 70) * k) / 500) * 500, time: DAY * (2 + Math.round(km / 2)),
      title, text: `${people} ${text} ${to.name}. Eles esperam na estação de ${from.name}.`,
    };
    this.contracts.push(c);
    return c;
  }

  acceptContract(id: number): string | null {
    const c = this.contracts.find((q) => q.id === id);
    if (!c || c.state !== 'oferta') return 'Oferta encerrada';
    c.state = 'ativo';
    c.deadline = this.time + c.time;
    if (c.kind === 'grupo') {
      const st = [...this.stations.values()].find((s) => s.city === c.from && this.routes.get(s.id)?.has(c.to));
      if (!st) {
        c.state = 'oferta';
        return 'Não há trem entre estas cidades agora';
      }
      this.addWaiting(st, { dest: c.to, n: c.people, origin: c.from, since: this.time, age: 0, contract: c.id });
    }
    this.events.emit('contract', { c });
    return null;
  }

  /** A prefeitura pede o que mais falta: casa quando lotou, praça ou escola quando anda insatisfeita. */
  private offerWork(city: City): Contract | null {
    const s = this.cities[city.id];
    const has = (k: WorkKind): number => this.works.filter((w) => w.c === city.id && w.k === k).length;
    const can = (k: WorkKind): boolean => s.pop >= WORK_BY_ID.get(k)!.pop;
    const full = s.pop > this.limit(city.id) * 0.9;
    const wish: [WorkKind, number][] = [
      ['casas', full ? 5 : 1.2], ['predios', can('predios') ? (full ? 4 : 1) : 0], ['torres', can('torres') ? (full ? 2 : 0.8) : 0], ['comercio', 1.2 / (1 + has('comercio') * 0.4)],
      ['praca', (s.sat < 0.6 ? 3 : 1.4) / (1 + has('praca') * 0.5)], ['escola', (s.sat < 0.6 ? 2 : 1) / (1 + has('escola'))], ['mercado', can('mercado') ? 1 / (1 + has('mercado')) : 0], ['fabrica', can('fabrica') ? 0.8 / (1 + has('fabrica')) : 0],
    ];
    let r = this.rand() * wish.reduce((a, q) => a + q[1], 0);
    const need = (wish.find((q) => (r -= q[1]) <= 0) ?? wish[0])[0];
    const d = WORK_BY_ID.get(need)!;
    const people = need === 'casas' ? 2 + (this.rand() < 0.4 ? 1 : 0) : need === 'comercio' || need === 'praca' ? 1 + (this.rand() < 0.35 ? 1 : 0) : 1;
    const text: Record<WorkKind, [string, string]> = {
      casas: ['Falta casa', 'As famílias estão morando de favor. A prefeitura pede quadras de casas'],
      predios: ['Subir para caber', 'O terreno acabou no centro. A prefeitura pede uma quadra de prédios'],
      torres: ['Cartão-postal', 'A cidade quer aparecer no horizonte. A prefeitura pede uma quadra de torres'],
      comercio: ['Rua do comércio', 'O povo viaja para comprar até botão. A prefeitura pede lojas'],
      praca: ['Um lugar para sentar', 'As crianças brincam na rua e os velhos não têm banco. A prefeitura pede praça'],
      escola: ['Sala de aula', 'As turmas estudam em três turnos. A prefeitura pede uma escola'],
      mercado: ['Mercado municipal', 'A feira não cabe mais no largo da igreja. A prefeitura pede um mercado'],
      fabrica: ['Emprego', 'Os moços vão embora atrás de trabalho. A prefeitura pede uma fábrica'],
    };
    const c: Contract = {
      id: this.id(), kind: 'obra', need, from: city.id, to: city.id, people, done: 0, deadline: 0, state: 'oferta', offeredAt: this.time, time: DAY * (3 + people),
      reward: Math.round((people * d.cost * LAND[levelOf(s.pop)] * 0.6 + 15_000) / 5000) * 5000, title: `${text[need][0]} em ${city.name}`,
      text: `${text[need][1]}${people > 1 ? `: ${people} quadras` : ''}. Paga parte da obra e a cidade agradece.`,
    };
    this.contracts.push(c);
    return c;
  }

  dropContract(id: number): void {
    const i = this.contracts.findIndex((q) => q.id === id && q.state === 'oferta');
    if (i >= 0) this.contracts.splice(i, 1);
  }

  private finishContract(c: Contract, ok: boolean): void {
    c.state = ok ? 'feito' : 'perdido';
    if (ok) {
      this.earn(c.reward);
      if (c.kind === 'obra') this.cities[c.from].sat = clamp(this.cities[c.from].sat + 0.12, 0, 1);
    } else {
      for (const s of this.stations.values()) s.waiting = s.waiting.filter((g) => g.contract !== c.id);
      if (c.kind !== 'ligacao') this.cities[c.from].sat = clamp(this.cities[c.from].sat - 0.05, 0, 1);
    }
    this.events.emit('contract', { c });
  }

  // --- Fechamento do dia ---------------------------------------------------

  upkeep(): { trains: number; stations: number; track: number; loan: number; total: number } {
    let trains = 0;
    for (const t of this.trains.values()) trains += (t.model.upkeep + t.model.carUpkeep * t.cars) * (t.line === null ? 0.25 : 1);
    let stations = 0;
    for (const s of this.stations.values()) stations += STATION_SIZES[s.size].upkeep;
    const track = this.rails.totalLength() * TRACK_UPKEEP;
    const loan = this.loan * 0.008;
    return { trains, stations, track, loan, total: trains + stations + track + loan };
  }

  private closeDay(): void {
    this.pay(this.upkeep().total, 'upkeep');
    const rent = this.rent();
    if (rent) {
      this.money += rent;
      this.today.rent = rent;
    }
    this.cities.forEach((c, i) => {
      const expect = this.demand(i) * (DAY / 60) * 2;
      const served = clamp(c.today / expect, 0, 1.2);
      const before = builtFraction(c.pop, this.world.cities[i].basePop);
      // Cidade cheia para de crescer: aí só com quadra nova.
      const limit = this.limit(i);
      const room = clamp((limit - c.pop) / (limit * 0.1), 0, 1);
      if (c.connected) c.pop = Math.round(c.pop * (1 + 0.015 * served * (0.4 + c.sat) * room));
      if (c.coming) this.settle(i, Math.max(Math.ceil(c.coming * 0.35), this.unit(i) * 0.2));
      c.yesterday = c.today;
      c.today = 0;
      const rest = clamp(0.6 + this.effect(i).calm, 0.35, 0.94);
      c.sat = clamp(c.sat + (rest - c.sat) * (rest > 0.6 ? 0.12 : 0.04), 0, 1);
      this.promote(i);
      if (builtFraction(c.pop, this.world.cities[i].basePop) - before > 0.002) this.events.emit('lots', { city: i });
    });
    const r = this.today;
    this.history.push(r);
    if (this.history.length > 60) this.history.shift();
    this.today = { day: this.day, fares: 0, upkeep: 0, build: 0, other: 0, people: 0 };
    this.events.emit('day', r);
    for (let i = this.contracts.length - 1; i >= 0; i -= 1) {
      const c = this.contracts[i];
      if (c.state === 'oferta' && this.time - c.offeredAt > DAY * 3) this.contracts.splice(i, 1);
      else if ((c.state === 'feito' || c.state === 'perdido') && this.time - c.deadline > DAY * 2) this.contracts.splice(i, 1);
    }
  }

  borrow(v: number): string | null {
    if (v > 0 && this.loan + v > this.loanLimit) return 'O banco não empresta mais por enquanto';
    if (v < 0 && this.money < -v) return 'Falta dinheiro em caixa para pagar';
    const d = v < 0 ? Math.max(v, -this.loan) : v;
    this.loan += d;
    this.money += d;
    return null;
  }

  // --- Gravação ------------------------------------------------------------

  toJSON(): any {
    return {
      company: this.company, time: Math.round(this.time * 10) / 10, money: Math.round(this.money), loan: this.loan, carried: this.carried, derailments: this.derailments, free: this.free,
      seq: this.seq, bestSpeed: this.bestSpeed, rails: this.rails.toJSON(), cities: this.cities, gone: this.gone.map((g) => [...g]), today: this.today, history: this.history,
      works: this.works, stations: [...this.stations.values()], lines: [...this.lines.values()], contracts: this.contracts,
      trains: [...this.trains.values()].map((t) => ({
        id: t.id, name: t.name, model: t.model.id, cars: t.cars, line: t.line, stop: t.stop, heading: t.heading, odometer: Math.round(t.odometer), income: Math.round(t.income),
        delivered: t.delivered, bought: t.bought, riders: t.riders,
      })),
    };
  }

  load(d: any): void {
    this.company = d.company;
    this.time = d.time;
    this.money = d.money;
    this.loan = d.loan;
    this.carried = d.carried;
    this.derailments = d.derailments ?? 0;
    this.free = !!d.free;
    this.bestSpeed = d.bestSpeed ?? 0;
    this.seq = d.seq;
    for (const w of d.works ?? []) {
      this.works.push(w);
      this.place(w, false);
    }
    this.rails.load(d.rails);
    d.cities.forEach((c: CityState, i: number) => Object.assign(this.cities[i], { level: levelOf(c.pop) }, c));
    d.gone.forEach((g: number[], i: number) => g.forEach((k) => this.gone[i].add(k)));
    this.today = d.today;
    this.history.push(...d.history);
    for (const s of d.stations) this.stations.set(s.id, s);
    for (const l of d.lines) this.lines.set(l.id, l);
    this.contracts.push(...d.contracts);
    for (const q of d.trains) {
      const model = TRAIN_BY_ID.get(q.model)!;
      this.trains.set(q.id, {
        id: q.id, name: q.name, model, cars: q.cars, length: trainLength(model, q.cars), seats: trainSeats(model, q.cars), line: q.line, state: 'deposito', stop: q.stop, heading: q.heading,
        path: [], head: 0, v: 0, accel: 0, xover: null, dwell: 0, riders: q.riders ?? [], manual: false, lever: 0, emergency: false, blocked: 0, waitingFor: '', over: 0,
        odometer: q.odometer, income: q.income, delivered: q.delivered, legStart: d.time, legDist: 0, legTime: 0, legClean: true, limit: 0, nextLimit: 0, target: 0, toStop: 0, flash: 0, bought: q.bought,
      });
    }
  }
}

const LIMIT_MAX = 90;
export { COUPLING, consist };
