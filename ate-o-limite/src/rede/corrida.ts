import { MISSOES, type Missao } from '../missions/dados.ts';
import { tempoTxt } from '../missions/motor.ts';
import type { Placar } from './sala.ts';

/** Percursos que servem para a turma: as corridas e as voltas, que já têm largada, pontos e chegada. */
export const PERCURSOS: Missao[] = MISSOES.filter((m) => (m.tipo === 'corrida' || m.tipo === 'volta') && m.pontos.length > 0);
/** A missão refeita para a sala: sem rivais do computador, sem tempo e com pouco trânsito, que é diferente na tela de cada um. */
export const daTurma = (m: Missao, turma: NonNullable<Missao['turma']>): Missao => ({ ...m, tipo: 'corrida', rivais: undefined, tempo: undefined, carro: undefined, so: undefined, dens: 0.35, licenca: 0, meta: [3, 2, 1], turma });

export interface Colocado { id: number; lugar: number; txt: string; estado: 'chegou' | 'correndo' | 'fora' }
/** Quem chegou, na ordem do tempo; depois quem ainda corre, por quanto falta; por fim quem saiu. */
export function classifica(l: Placar, falta: (id: number) => number): Colocado[] {
  const nota = ([id, t]: [number, number]) => (t > 0 ? t : t === 0 ? 1e9 + falta(id) : 1e12 + id), r = [...l].sort((a, b) => nota(a) - nota(b)); let lugar = 0, antes = -1;
  return r.map(([id, t], i) => { if (t <= 0 || t !== antes) lugar = i + 1; antes = t; return { id, lugar, txt: t > 0 ? tempoTxt(t / 1000) : t === 0 ? 'correndo' : 'não chegou', estado: t > 0 ? 'chegou' : t === 0 ? 'correndo' : 'fora' }; });
}
