import { describe, expect, it } from 'vitest';
import { grausCheios, inclinacao } from '../src/input/entrada.ts';
import { aparelho, descobre, perfil } from '../src/core/aparelho.ts';

const W = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36';
describe('aparelho', () => {
  it('reconhece computador, celular e TV', () => {
    expect(descobre(W, false, 0)).toBe('pc'); expect(descobre(W, false, 10)).toBe('pc'); // notebook com tela de toque segue no teclado
    expect(descobre('Mozilla/5.0 (Linux; Android 15; Pixel 9) Chrome/143.0.0.0 Mobile Safari/537.36', true, 5)).toBe('celular');
    expect(descobre('Mozilla/5.0 (iPhone; CPU iPhone OS 19_0 like Mac OS X) Version/19.0 Mobile/15E148 Safari/604.1', true, 5)).toBe('celular');
    expect(descobre('Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) Version/19.0 Safari/605.1.15', true, 5)).toBe('celular'); // iPad se apresenta como Mac
    expect(descobre('Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) Version/19.0 Safari/605.1.15', false, 0)).toBe('pc');
    for (const u of ['Linux; Android 11; AFTKA) Silk/130', 'Linux; Android 12; Google TV Streamer) Chrome/130', 'Linux; Android 14; BRAVIA 4K VH2) Chrome/130', 'SMART-TV; Linux; Tizen 8.0', 'Web0S; Linux/SmartTV']) expect(descobre(`Mozilla/5.0 (${u}`, false, 0)).toBe('tv');
  });
  it('dentro do aplicativo, vale o que ele diz', () => { expect(descobre('Android 12; X) Chrome/91 AteOLimite/1.0 tv', true, 5)).toBe('tv'); expect(descobre('Android 12; X) Chrome/130 AteOLimite/1.0 celular', false, 0)).toBe('celular'); });
  it('sem página, é computador, com tudo ligado', () => { expect(aparelho).toBe('pc'); expect([perfil.longe, perfil.carros, perfil.qps, perfil.minimo]).toEqual([1, 1, 60, 0.55]); });
});

describe('virar inclinando o celular', () => {
  /** Sensor de um celular deitado, com o topo para a esquerda, girado `r` graus para a direita como um volante e com a tela `v` graus de pé (90: na vertical; 0: olhando para o céu). */
  const segura = (r: number, v: number): [number, number] => {
    const R = Math.PI / 180, s = Math.sin(r * R) * Math.sin(v * R), c = Math.cos(r * R) * Math.sin(v * R), up = [c, s, Math.cos(v * R)]; // o alto do mundo nos eixos do aparelho
    const beta = Math.asin(up[1]) / R, gamma = Math.atan2(-up[0], up[2]) / R; return [beta, gamma];
  };
  it('nivelado não vira, de pé ou meio deitado', () => { for (const v of [90, 60, 30]) expect(inclinacao(...segura(0, v), 90)).toBeCloseTo(0, 6); });
  it('girar para a direita vira à direita, e para a esquerda, à esquerda', () => { expect(inclinacao(...segura(25, 90), 90)).toBeCloseTo(25, 5); expect(inclinacao(...segura(-25, 90), 90)).toBeCloseTo(-25, 5); expect(inclinacao(...segura(25, 45), 90)).toBeGreaterThan(15); });
  it('vale com o celular deitado para o outro lado', () => { const [b, g] = segura(25, 90); expect(inclinacao(-b, -g, 270)).toBeCloseTo(25, 5); });
  it('mais sensível pede menos graus', () => { expect([grausCheios(0), grausCheios(0.5), grausCheios(1)]).toEqual([45, 30, 15]); });
});
