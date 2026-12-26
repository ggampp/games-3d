// Salvamento local. Mantém o último salvamento válido e a versão anterior;
// uma falha de gravação (falta de espaço) nunca apaga o que já estava salvo.

import type { Project } from '../project/project';
import { validateProjectData } from '../project/validate';

/** Armazenamento chave → valor; IndexedDB no navegador, memória nos testes. */
export interface KV {
  get(key: string): Promise<unknown>;
  set(key: string, value: unknown): Promise<void>;
  delete(key: string): Promise<void>;
  keys(): Promise<string[]>;
}

export class MemoryKV implements KV {
  readonly data = new Map<string, string>();
  /** Simula falta de espaço. */
  full = false;
  async get(key: string): Promise<unknown> {
    const v = this.data.get(key);
    return v === undefined ? undefined : JSON.parse(v);
  }
  async set(key: string, value: unknown): Promise<void> {
    if (this.full) throw new DOMException('Sem espaço', 'QuotaExceededError');
    this.data.set(key, JSON.stringify(value));
  }
  async delete(key: string): Promise<void> {
    this.data.delete(key);
  }
  async keys(): Promise<string[]> {
    return [...this.data.keys()];
  }
}

export class IndexedKV implements KV {
  private db: Promise<IDBDatabase>;
  constructor(name = 'linha-da-serra') {
    this.db = new Promise((resolve, reject) => {
      const req = indexedDB.open(name, 1);
      req.onupgradeneeded = () => req.result.createObjectStore('kv');
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(req.error);
    });
  }
  private async run<T>(mode: IDBTransactionMode, fn: (s: IDBObjectStore) => IDBRequest<T>): Promise<T> {
    const db = await this.db;
    return new Promise<T>((resolve, reject) => {
      const tx = db.transaction('kv', mode);
      const req = fn(tx.objectStore('kv'));
      let result: T;
      req.onsuccess = () => {
        result = req.result;
      };
      tx.oncomplete = () => resolve(result);
      tx.onerror = () => reject(tx.error ?? req.error);
      tx.onabort = () => reject(tx.error ?? req.error);
    });
  }
  get(key: string): Promise<unknown> {
    return this.run('readonly', (s) => s.get(key));
  }
  async set(key: string, value: unknown): Promise<void> {
    await this.run('readwrite', (s) => s.put(value, key));
  }
  async delete(key: string): Promise<void> {
    await this.run('readwrite', (s) => s.delete(key));
  }
  async keys(): Promise<string[]> {
    return (await this.run('readonly', (s) => s.getAllKeys())).map(String);
  }
}

export interface BackupInfo {
  key: string;
  name: string;
  label: string;
  savedAt: number;
  preview?: string;
}

const CURRENT = 'maquete:atual';
const PREVIOUS = 'maquete:anterior';
const BACKUP = 'copia:';
const SESSION = 'sessao:atual';
const MAX_BACKUPS = 6;

export class ProjectStore {
  private pending: Promise<void> = Promise.resolve();
  constructor(private kv: KV) {}

  /** Último salvamento válido; se estiver corrompido, cai para a versão anterior. */
  async load(): Promise<{ project: Project; source: 'atual' | 'anterior' } | null> {
    for (const [key, source] of [[CURRENT, 'atual'], [PREVIOUS, 'anterior']] as const) {
      try {
        const res = validateProjectData(await this.kv.get(key));
        if (res.ok) return { project: res.project, source };
      } catch {
        // tenta a próxima chave
      }
    }
    return null;
  }

  /** Grava o projeto. Se falhar, o salvamento anterior continua intacto e o erro sobe. */
  async save(project: Project): Promise<void> {
    const snapshot = structuredClone({ ...project, updatedAt: Date.now() });
    const job = this.pending.then(() => this.write(snapshot));
    this.pending = job.catch(() => {});
    return job;
  }

  private async write(snapshot: Project): Promise<void> {
    const result = validateProjectData(snapshot);
    if (!result.ok) throw new Error(result.error);
    let current: unknown;
    try {
      current = await this.kv.get(CURRENT);
    } catch {
      current = undefined;
    }
    if (current !== undefined && validateProjectData(current).ok) await this.kv.set(PREVIOUS, current);
    await this.kv.set(CURRENT, snapshot);
  }

  /** Guarda uma cópia nomeada (antes de restaurar, importar ou criar outra maquete). */
  async backup(project: Project, label: string): Promise<string> {
    const savedAt = Date.now();
    const key = `${BACKUP}${savedAt}`;
    await this.kv.set(key, { label, savedAt, project });
    const keys = (await this.kv.keys()).filter((k) => k.startsWith(BACKUP)).sort();
    for (const old of keys.slice(0, Math.max(0, keys.length - MAX_BACKUPS))) await this.kv.delete(old);
    return key;
  }

  async backups(): Promise<BackupInfo[]> {
    const out: BackupInfo[] = [];
    for (const key of (await this.kv.keys()).filter((k) => k.startsWith(BACKUP))) {
      const v = (await this.kv.get(key)) as { label?: string; savedAt?: number; project?: { name?: string } } | undefined;
      if (!v?.project) continue;
      const parsed = validateProjectData(v.project);
      let preview: string | undefined;
      if (parsed.ok) {
        const { bench, rail } = parsed.project;
        preview = rail.lines.map(line => 'M' + line.points.map(p =>
          [Math.round(50 + p.x * 96 / bench.width), Math.round(35 + p.z * 66 / bench.depth)].join(',')
        ).join(' ') + 'Z').join(' ');
      }
      out.push({ key, preview, name: String(v.project.name ?? 'Maquete'), label: String(v.label ?? ''), savedAt: Number(v.savedAt ?? 0) });
    }
    return out.sort((a, b) => b.savedAt - a.savedAt);
  }

  async loadBackup(key: string): Promise<Project | null> {
    const v = (await this.kv.get(key)) as { project?: unknown } | undefined;
    const res = validateProjectData(v?.project);
    return res.ok ? res.project : null;
  }

  async saveSession(session: unknown): Promise<void> {
    await this.kv.set(SESSION, session);
  }
  async loadSession(): Promise<unknown> {
    try {
      return await this.kv.get(SESSION);
    } catch {
      return undefined;
    }
  }
}
