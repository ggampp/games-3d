import type { Estacao } from '../audio/radio.ts';
import type { Volumes } from '../audio/som.ts';
import type { Fita } from '../replay/fita.ts';
import { CACADAS, LICENCAS, POR_LICENCA, PREMIO_FINAL } from '../missions/dados.ts';
import type { Acao } from '../input/entrada.ts';

export interface Opcoes { som: Volumes; tremor: number; clarao: boolean; qualidade: 'auto' | 'alta' | 'baixa'; radio: boolean; /** Em que rádio o carro está sintonizado, mesmo desligada. */ estacao: Estacao; /** Câmera que corta para o rival na derrubada. */ cortes: boolean; /** Na tela do celular, o carro acelera sem dedo no pedal. */ sozinho: boolean; /** Virar inclinando o celular, e quanto ele responde, de 0 a 1. */ inclina: boolean; sensivel: number; teclas: Partial<Record<Acao, string>> }
export interface Progresso {
  versao: 1; /** Mapa dos recordes, placas, portões e saltos guardados. */ mapa: string; estrelas: Record<number, number>; recordes: Record<number, number>; carros: string[]; carro: string; cores: Record<string, number>;
  placas: number[]; portoes: number[]; saltos: number[]; ruas: Record<string, { tempo?: number; show?: number }>;
  derrubadas: number; maiorPrejuizo: number; opcoes: Opcoes; visto: string[];
}
const CHAVE = 'ate-o-limite', MAPA = 'niteroi', SUFIXO = ' (Niterói real)';
export const novo = (): Progresso => ({
  versao: 1, mapa: MAPA, estrelas: {}, recordes: {}, carros: ['fubica', 'marreta'], carro: 'fubica', cores: {}, placas: [], portoes: [], saltos: [], ruas: {}, derrubadas: 0, maiorPrejuizo: 0, visto: [],
  opcoes: { som: { geral: 0.8, motor: 0.6, efeitos: 0.9, voz: 1, musica: 0.45 }, tremor: 1, clarao: true, qualidade: 'auto', radio: true, estacao: 'rock', cortes: true, sozinho: true, inclina: false, sensivel: 0.5, teclas: {} },
});
/** Quem jogou na antiga baía mantém estrelas, carros e cores; o que era daquele mapa recomeça. */
export function converte(s: Partial<Progresso>): Partial<Progresso> {
  if (s.mapa === MAPA) return s;
  const recordes = Object.fromEntries(Object.entries(s.recordes ?? {}).filter(([n]) => Number(n) > 100)), ruas = Object.fromEntries(Object.entries(s.ruas ?? {}).filter(([r]) => r.endsWith(SUFIXO)).map(([r, q]) => [r.slice(0, -SUFIXO.length), q]));
  return { ...s, mapa: MAPA, recordes, ruas, placas: [], portoes: [], saltos: [] };
}
export function carrega(): Progresso {
  try { const b = novo(), s = JSON.parse(localStorage.getItem(CHAVE) ?? 'null'); if (s?.versao === 1) return { ...b, ...converte(s), opcoes: { ...b.opcoes, ...s.opcoes, som: { ...b.opcoes.som, ...s.opcoes?.som } } }; } catch { /* salvamento ilegível: começa do zero */ }
  return novo();
}
export const guarda = (p: Progresso) => { try { localStorage.setItem(CHAVE, JSON.stringify(p)); } catch { /* sem espaço ou modo privado */ } };

/** Todas as estrelas valem licença, inclusive as ganhas nas missões da antiga baía (números 1 a 40). */
export const ESTRELAS = 120;
export const totalEstrelas = (p: Progresso) => Math.min(ESTRELAS, Object.values(p.estrelas).reduce((a, b) => a + b, 0));
export const licenca = (e: number) => { let l = 0; LICENCAS.forEach((q, i) => { if (e >= q.estrelas) l = i; }); return l; };

/** Registra o resultado e devolve o que foi liberado. Regra pura, testada sem navegador. */
export function registra(p: Progresso, n: number, estrelas: number, valor: number, menor: boolean): { subiu: number | null; carros: string[]; recorde: boolean } {
  const antes = licenca(totalEstrelas(p)), r = p.recordes[n], recorde = estrelas > 0 && (r === undefined || (menor ? valor < r : valor > r));
  if (estrelas > (p.estrelas[n] ?? 0)) p.estrelas[n] = estrelas;
  if (recorde) p.recordes[n] = valor;
  const depois = licenca(totalEstrelas(p)), carros: string[] = [];
  for (let l = 0; l <= depois; l++) for (const c of POR_LICENCA[l] ?? []) if (!p.carros.includes(c)) { p.carros.push(c); carros.push(c); }
  if (totalEstrelas(p) >= ESTRELAS && !p.carros.includes(PREMIO_FINAL)) { p.carros.push(PREMIO_FINAL); carros.push(PREMIO_FINAL); }
  return { subiu: depois > antes ? depois : null, carros, recorde };
}
export const cacadaDisponivel = (p: Progresso) => { const l = licenca(totalEstrelas(p)); return CACADAS.find((c) => c.licenca <= l && !p.carros.includes(c.carro)) ?? null; };

// ------------------------------------------------------------ álbum de batidas
const banco = () => new Promise<IDBDatabase>((ok, erro) => { const r = indexedDB.open('ate-o-limite', 1); r.onupgradeneeded = () => r.result.createObjectStore('fitas', { keyPath: 'chave', autoIncrement: true }); r.onsuccess = () => ok(r.result); r.onerror = () => erro(r.error); });
const pede = async <T>(modo: IDBTransactionMode, f: (s: IDBObjectStore) => IDBRequest<T>) => { const b = await banco(); return new Promise<T>((ok, erro) => { const r = f(b.transaction('fitas', modo).objectStore('fitas')); r.onsuccess = () => ok(r.result); r.onerror = () => erro(r.error); }); };
export const album = {
  lista: async () => (await pede('readonly', (s) => s.getAll() as IDBRequest<Fita[]>)).sort((a, b) => b.info.quando - a.info.quando),
  /** Guarda e mantém as 10 últimas, além das favoritas (até 20). */
  async poe(f: Fita) { const k = await pede('readwrite', (s) => s.add(f)); const l = (await this.lista()).filter((q) => !q.favorita); for (const v of l.slice(10)) await this.tira(v.chave!); return Number(k); },
  tira: (k: number) => pede('readwrite', (s) => s.delete(k)),
  muda: (f: Fita) => pede('readwrite', (s) => s.put(f)),
};
