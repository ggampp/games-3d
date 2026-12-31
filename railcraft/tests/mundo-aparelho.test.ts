import { describe, expect, it } from 'vitest';
import { deDedo, ondeRoda } from '../src/mundo/aparelho';
import { MISSIONS } from '../src/mundo/missoes';

describe('aparelho', () => {
  it('reconhece navegador, programa de Windows e aplicativo de Android', () => {
    const chrome = 'Mozilla/5.0 (Linux; Android 16; Pixel 7) AppleWebKit/537.36 Chrome/145.0 Mobile Safari/537.36';
    expect(ondeRoda(chrome)).toBe('web');
    expect(ondeRoda(`${chrome} LinhaDaSerra/0.2.0 android`)).toBe('android');
    expect(ondeRoda('Mozilla/5.0 (Windows NT 10.0) Electron/45.8.3 LinhaDaSerra/0.2.0 windows')).toBe('windows');
  });

  it('nenhuma dica de missão fala de mouse ou tecla para quem joga com o dedo', () => {
    const dicas = MISSIONS.flatMap((m) => [m.hint, ...(m.hints ?? [])]).filter(Boolean).map((t) => deDedo(t!));
    expect(dicas.length).toBeGreaterThan(8);
    for (const t of dicas) expect(t).not.toMatch(/cliqu|clica|\bW\b|\bS\b|\bR troca|mouse|tecla/i);
  });
});
