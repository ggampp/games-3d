import { createHash } from 'node:crypto';
import { readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { join, relative } from 'node:path';
import { defineConfig } from 'vite';

/** Lista os arquivos da versão final, com o resumo de cada um, dentro do sw.js. */
function guardaNoAparelho() {
  let out = 'dist';
  return {
    name: 'guarda-no-aparelho',
    apply: 'build' as const,
    configResolved(c: { build: { outDir: string } }) {
      out = c.build.outDir;
    },
    closeBundle() {
      const all: Record<string, string> = {};
      const walk = (d: string): void => {
        for (const n of readdirSync(d)) {
          const f = join(d, n);
          if (statSync(f).isDirectory()) walk(f);
          else if (n !== 'sw.js') all[relative(out, f).replaceAll('\\', '/')] = createHash('sha256').update(readFileSync(f)).digest('hex').slice(0, 12);
        }
      };
      walk(out);
      const core = Object.keys(all).filter((n) => n === 'index.html' || n.startsWith('assets/') || n.startsWith('arte/') || n.startsWith('icones/') || n.endsWith('.webmanifest'));
      const sw = readFileSync('scripts/app/sw.js', 'utf8').replace('/*ARQUIVOS*/ {}', JSON.stringify(all)).replace('/*NUCLEO*/ []', JSON.stringify(core));
      writeFileSync(join(out, 'sw.js'), sw);
    },
  };
}

export default defineConfig({
  base: './',
  plugins: [guardaNoAparelho()],
  server: { port: 5183, strictPort: false },
  build: { target: 'es2022', chunkSizeWarningLimit: 1500, rollupOptions: { input: { jogo: 'index.html', maquete: 'maquete.html' } } },
  test: { include: ['tests/**/*.test.ts'], environment: 'node' },
} as never);
