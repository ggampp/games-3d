// Validação de arquivos importados e de salvamentos. Nada é instanciado antes de
// conferir tamanho, versão, números finitos, limites de entidades e referências.

import type { Vec3 } from '../core/math';
import type { RailLayout, TrackLine, Turnout } from '../rail/layout';
import { validateLayout } from '../rail/validate';
import { CARS, LIVERIES, LOCOS, MAX_CARS } from '../sim/catalog';
import { OBJECT_BY_ID, OBJECT_LIMIT, SceneObject } from '../world/objects';
import { FORMAT, FORMAT_VERSION, Project, StopData, TrainDef } from './project';

export const MAX_FILE_BYTES = 3_000_000;

export type ParseResult = { ok: true; project: Project; warnings: string[] } | { ok: false; error: string };

class Invalid extends Error {}
const fail = (msg: string): never => {
  throw new Invalid(msg);
};

const isObj = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);
const num = (v: unknown, what: string, lo: number, hi: number): number => {
  if (typeof v !== 'number' || !Number.isFinite(v)) return fail(`${what}: número inválido.`);
  if (v < lo || v > hi) return fail(`${what}: valor fora do limite (${lo} a ${hi}).`);
  return v;
};
const str = (v: unknown, what: string, max = 80): string => {
  if (typeof v !== 'string' || v.length === 0 || v.length > max) return fail(`${what}: texto inválido.`);
  return v;
};
const arr = (v: unknown, what: string, min: number, max: number): unknown[] => {
  if (!Array.isArray(v)) return fail(`${what}: lista ausente.`);
  if (v.length < min || v.length > max) return fail(`${what}: ${v.length} itens (permitido de ${min} a ${max}).`);
  return v;
};
const point = (v: unknown, what: string): Vec3 => {
  if (!isObj(v)) return fail(`${what}: ponto inválido.`);
  return { x: num(v.x, what, -200, 200), y: num(v.y, what, -20, 45), z: num(v.z, what, -150, 150) };
};

/** Migrações de versões anteriores, sempre aplicadas numa cópia. */
const MIGRATIONS: Record<number, (data: Record<string, unknown>) => Record<string, unknown>> = {};

function migrate(data: Record<string, unknown>): Record<string, unknown> {
  let current = JSON.parse(JSON.stringify(data)) as Record<string, unknown>;
  let version = current.version as number;
  while (version < FORMAT_VERSION) {
    const step = MIGRATIONS[version];
    if (!step) fail(`Não há migração da versão ${version} do formato.`);
    current = step(current);
    version += 1;
    current.version = version;
  }
  return current;
}

export function validateProjectData(input: unknown): ParseResult {
  try {
    if (!isObj(input)) fail('O arquivo não contém uma maquete.');
    let data = input as Record<string, unknown>;
    if (data.format !== FORMAT) fail('Este arquivo não é uma maquete de Linha da Serra.');
    if (typeof data.version !== 'number' || !Number.isInteger(data.version) || data.version < 1) fail('Versão de formato ausente.');
    if ((data.version as number) > FORMAT_VERSION) {
      fail(
        `Esta maquete foi salva numa versão mais nova do jogo (formato ${data.version as number}; este jogo lê até ${FORMAT_VERSION}). Atualize o jogo para abri-la.`,
      );
    }
    data = migrate(data);

    const railIn = isObj(data.rail) ? data.rail : fail('Traçado ausente.');
    const lines: TrackLine[] = arr(railIn.lines, 'Circuitos', 1, 8).map((l, i) => {
      if (!isObj(l)) return fail('Circuito inválido.');
      return {
        id: str(l.id, `Circuito ${i + 1}`, 60),
        name: str(l.name, `Circuito ${i + 1}`),
        points: arr(l.points, `Pontos do circuito ${i + 1}`, 4, 64).map((p) => point(p, `Circuito ${i + 1}`)),
      };
    });
    const lineIds = new Set(lines.map((l) => l.id));
    if (lineIds.size !== lines.length) fail('Circuitos com identificador repetido.');
    const turnouts: Turnout[] = arr(railIn.turnouts ?? [], 'Desvios', 0, 16).map((t, i) => {
      if (!isObj(t)) return fail('Desvio inválido.');
      const what = `Desvio ${i + 1}`;
      const kind = t.kind === 'ramal' || t.kind === 'passagem' ? t.kind : fail(`${what}: tipo desconhecido.`);
      const lineId = str(t.lineId, what, 60);
      if (!lineIds.has(lineId)) fail(`${what}: circuito inexistente.`);
      const out: Turnout = {
        id: str(t.id, what, 60),
        name: str(t.name, what),
        lineId,
        kind,
        at: num(t.at, what, 0, 1),
        side: t.side === 1 || t.side === -1 ? t.side : fail(`${what}: lado inválido.`),
        length: num(t.length, what, 10, 400),
      };
      if (t.points !== undefined) out.points = arr(t.points, what, 1, 12).map((p) => point(p, what));
      return out;
    });
    const trackIds = new Set([...lineIds, ...turnouts.map((t) => t.id)]);
    if (trackIds.size !== lineIds.size + turnouts.length) fail('Desvios com identificador repetido.');
    const rail: RailLayout = { lines, turnouts };

    const anchor = (v: unknown, what: string): { track: string; at: number } => {
      if (!isObj(v)) return fail(`${what}: posição inválida.`);
      const track = str(v.track, what, 60);
      if (!trackIds.has(track)) fail(`${what}: aponta para uma via inexistente.`);
      return { track, at: num(v.at, what, 0, 1) };
    };

    const stops: StopData[] = arr(data.stops ?? [], 'Paradas', 0, 40).map((s, i) => {
      if (!isObj(s)) return fail('Parada inválida.');
      const what = `Parada ${i + 1}`;
      const out: StopData = {
        id: str(s.id, what, 60),
        name: str(s.name, what),
        kind: s.kind === 'estacao' || s.kind === 'parada' ? s.kind : fail(`${what}: tipo desconhecido.`),
        anchor: anchor(s.anchor, what),
        wait: num(s.wait, what, 0, 120),
      };
      if (s.side === 1 || s.side === -1) out.side = s.side;
      return out;
    });

    const objects: SceneObject[] = arr(data.objects ?? [], 'Objetos', 0, OBJECT_LIMIT).map((o, i) => {
      if (!isObj(o)) return fail('Objeto inválido.');
      const what = `Objeto ${i + 1}`;
      const type = str(o.type, what, 40);
      if (!OBJECT_BY_ID.has(type)) fail(`${what}: peça desconhecida (${type}).`);
      return {
        id: str(o.id, what, 60),
        type,
        x: num(o.x, what, -200, 200),
        z: num(o.z, what, -150, 150),
        rot: num(o.rot, what, -1000, 1000),
        scale: num(o.scale, what, 0.3, 4),
      };
    });

    const trains: TrainDef[] = arr(data.trains ?? [], 'Trens', 0, 4).map((t, i) => {
      if (!isObj(t)) return fail('Trem inválido.');
      const what = `Trem ${i + 1}`;
      const c = isObj(t.consist) ? t.consist : fail(`${what}: composição ausente.`);
      const loco = str(c.loco, what, 40);
      if (!LOCOS[loco]) fail(`${what}: locomotiva desconhecida.`);
      const cars = arr(c.cars, `${what}: carros`, 0, MAX_CARS).map((id) => {
        const car = str(id, what, 40);
        if (!CARS[car]) fail(`${what}: carro desconhecido.`);
        return car;
      });
      const livery = str(c.livery, what, 40);
      if (!LIVERIES.some((l) => l.id === livery)) fail(`${what}: pintura desconhecida.`);
      const lineId = str(t.lineId, what, 60);
      if (!lineIds.has(lineId)) fail(`${what}: circuito inexistente.`);
      return { id: str(t.id, what, 60), name: str(t.name, what), consist: { loco, cars, livery }, lineId, anchor: anchor(t.anchor, what) };
    });
    if (new Set(trains.map((t) => t.lineId)).size !== trains.length) fail('Há mais de um trem no mesmo circuito.');

    const terrainIn = isObj(data.terrain) ? data.terrain : fail('Relevo ausente.');
    const cols = num(terrainIn.cols, 'Relevo', 201, 201);
    const rows = num(terrainIn.rows, 'Relevo', 151, 151);
    const cell = num(terrainIn.cell, 'Relevo', 2, 2);
    const heights = typeof terrainIn.heights === 'string' ? terrainIn.heights : fail('Relevo sem alturas.');
    const expected = Math.ceil((cols * rows * 2) / 3) * 4;
    if (heights.length !== expected || !/^[A-Za-z0-9+/]*={0,2}$/.test(heights)) fail('Relevo corrompido.');

    const forest = isObj(data.forest) ? data.forest : {};
    const env = isObj(data.env) ? data.env : {};
    const project: Project = {
      format: FORMAT,
      version: FORMAT_VERSION,
      id: str(data.id, 'Identificador', 60),
      name: str(data.name, 'Nome'),
      region: 'serra-do-cafe',
      seed: num(data.seed, 'Semente', 0, 2 ** 31),
      rail,
      stops,
      objects,
      trains,
      forest: { density: forest.density === undefined ? 0.7 : num(forest.density, 'Densidade da mata', 0, 1) },
      env: { time: env.time === 'entardecer' ? 'entardecer' : 'dia' },
      terrain: { cols, rows, cell, heights },
      updatedAt: typeof data.updatedAt === 'number' && Number.isFinite(data.updatedAt) ? data.updatedAt : Date.now(),
    };

    const issues = validateLayout(rail);
    const fatal = issues.find((i) => i.code === 'pontos');
    if (fatal) fail(fatal.message);
    return { ok: true, project, warnings: issues.map((i) => i.message) };
  } catch (e) {
    if (e instanceof Invalid) return { ok: false, error: e.message };
    return { ok: false, error: 'O arquivo está incompleto ou corrompido.' };
  }
}

export function parseProject(text: string): ParseResult {
  if (text.length > MAX_FILE_BYTES) return { ok: false, error: 'Arquivo grande demais para uma maquete (limite de 3 MB).' };
  let data: unknown;
  try {
    data = JSON.parse(text);
  } catch {
    return { ok: false, error: 'O arquivo não é um JSON válido — pode estar incompleto.' };
  }
  return validateProjectData(data);
}

export function exportProject(project: Project): string {
  return JSON.stringify(project);
}
