// Jogos salvos: vários por aparelho, em IndexedDB, com cartão para a lista e cópia em arquivo.

import { IndexedKV, KV } from '../storage/store';
import type { MissionState } from './missoes';
import type { Sim } from './sim';

export const FORMAT = 'linha-da-serra-mundo';
/** 2: cidades com obras da companhia. A versão 1 abre igual. */
export const VERSION = 2;

export interface SaveCard {
  id: string;
  company: string;
  seed: number;
  mode: 'historia' | 'livre';
  savedAt: number;
  createdAt: number;
  playSeconds: number;
  day: number;
  money: number;
  carried: number;
  cities: number;
  chapter: string;
  thumb?: string;
}
export interface SaveFile {
  format: typeof FORMAT;
  version: number;
  card: SaveCard;
  sim: any;
  missions: MissionState;
  view?: { x: number; z: number; dist: number; yaw: number; pitch: number };
}

const CARD = 'mundo:cartao:';
const DATA = 'mundo:dados:';
const PREV = 'mundo:anterior:';

export function check(v: unknown): SaveFile | string {
  const f = v as SaveFile;
  if (!f || typeof f !== 'object' || f.format !== FORMAT) return 'Este arquivo não é um jogo salvo da Linha da Serra';
  if (f.version > VERSION) return 'Este jogo foi salvo numa versão mais nova';
  const s = f.sim;
  if (!f.card || typeof f.card.seed !== 'number' || !s || !Array.isArray(s.stations) || !Array.isArray(s.trains) || !Array.isArray(s.lines) || !s.rails || !Array.isArray(s.rails.e) || !Array.isArray(s.rails.n) || s.cities?.length !== 8) return 'O arquivo está incompleto';
  const nodes = new Set(s.rails.n.map((q: number[]) => q[0]));
  for (const e of s.rails.e) if (!nodes.has(e.a) || !nodes.has(e.b) || !Array.isArray(e.p) || e.p.length < 6 || e.p.some((q: unknown) => typeof q !== 'number' || !Number.isFinite(q)) || typeof e.m !== 'string' || e.m.length !== e.p.length / 3) return 'Os trilhos do arquivo estão danificados';
  if (!Number.isFinite(s.money) || !Number.isFinite(s.time)) return 'O caixa do arquivo está danificado';
  return f;
}

export class Saves {
  constructor(private kv: KV = new IndexedKV()) {}

  async list(): Promise<SaveCard[]> {
    const keys = (await this.kv.keys()).filter((k) => k.startsWith(CARD));
    const cards = (await Promise.all(keys.map((k) => this.kv.get(k)))) as SaveCard[];
    return cards.filter(Boolean).sort((a, b) => b.savedAt - a.savedAt);
  }

  async write(card: SaveCard, sim: Sim, missions: MissionState, view?: SaveFile['view']): Promise<void> {
    const file: SaveFile = { format: FORMAT, version: VERSION, card: { ...card, thumb: undefined }, sim: structuredClone(sim.toJSON()), missions: structuredClone(missions), view };
    const old = await this.kv.get(DATA + card.id);
    if (old) await this.kv.set(PREV + card.id, old);
    await this.kv.set(DATA + card.id, file);
    await this.kv.set(CARD + card.id, card);
  }

  /** Lê o jogo; se o último salvamento estiver ruim, tenta o anterior. */
  async read(id: string): Promise<SaveFile | string> {
    let why = 'Jogo não encontrado';
    for (const k of [DATA, PREV]) {
      const v = await this.kv.get(k + id);
      if (!v) continue;
      const r = check(v);
      if (typeof r !== 'string') return r;
      why = r;
    }
    return why;
  }

  async remove(id: string): Promise<void> {
    for (const k of [CARD, DATA, PREV]) await this.kv.delete(k + id);
  }

  async import(text: string): Promise<SaveCard | string> {
    let v: unknown;
    try {
      v = JSON.parse(text);
    } catch {
      return 'Não foi possível ler o arquivo';
    }
    const f = check(v);
    if (typeof f === 'string') return f;
    const card: SaveCard = { ...f.card, id: newSaveId(), savedAt: Date.now() };
    await this.kv.set(DATA + card.id, { ...f, card });
    await this.kv.set(CARD + card.id, card);
    return card;
  }
}

export const newSaveId = (): string => `${Date.now().toString(36)}${Math.floor(Math.random() * 1e6).toString(36)}`;
