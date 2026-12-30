import { Cidade } from '../city/cidade.ts';
import { gasto, type Planta } from '../city/ruas.ts';
import modelos from './edificios.json';
import { Fabrica } from './fabrica.ts';

/** Fábrica de quarteirões num processo à parte: a tela não para enquanto a cidade à frente é montada. */
let f: Fabrica | null = null;
onmessage = (e: MessageEvent<{ mapa?: Planta; k?: string }>) => {
  if (e.data.mapa) { f = new Fabrica(new Cidade(e.data.mapa).soDesenho(), modelos); gasto(e.data.mapa); return; }
  const k = e.data.k!, p = f!.pecas(k), vai: ArrayBuffer[] = [];
  for (const d of [p.solo, p.pred, p.luz]) if (d) for (const v of Object.values(d)) if (v) vai.push((v as Float32Array).buffer as ArrayBuffer);
  (postMessage as (m: unknown, t: Transferable[]) => void)({ k, p }, vai);
};
