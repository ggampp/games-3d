// Histórico de desfazer/refazer. Cada gesto confirmado vira uma única entrada.

export interface HistoryEntry {
  label: string;
  undo(): void;
  redo(): void;
}

export class History {
  private past: HistoryEntry[] = [];
  private future: HistoryEntry[] = [];
  onChange: () => void = () => {};

  constructor(readonly limit = 50) {}

  push(entry: HistoryEntry): void {
    this.past.push(entry);
    if (this.past.length > this.limit) this.past.shift();
    this.future = [];
    this.onChange();
  }

  get canUndo(): boolean {
    return this.past.length > 0;
  }
  get canRedo(): boolean {
    return this.future.length > 0;
  }
  get undoLabel(): string | null {
    return this.past[this.past.length - 1]?.label ?? null;
  }
  get redoLabel(): string | null {
    return this.future[this.future.length - 1]?.label ?? null;
  }
  get size(): number {
    return this.past.length;
  }

  undo(): string | null {
    const e = this.past.pop();
    if (!e) return null;
    e.undo();
    this.future.push(e);
    this.onChange();
    return e.label;
  }

  redo(): string | null {
    const e = this.future.pop();
    if (!e) return null;
    e.redo();
    this.past.push(e);
    this.onChange();
    return e.label;
  }

  clear(): void {
    this.past = [];
    this.future = [];
    this.onChange();
  }
}
