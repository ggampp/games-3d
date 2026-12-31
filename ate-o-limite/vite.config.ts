import { defineConfig } from 'vitest/config';

export default defineConfig({
  base: './',
  worker: { format: 'es' },
  optimizeDeps: { exclude: ['@dimforge/rapier3d-compat'] },
  // As missões do robô ocupam todos os núcleos: teste curto também pode esperar a vez.
  test: { setupFiles: ['./src/crash/modelosDireto.ts'], testTimeout: 40000, hookTimeout: 40000 },
  // Fotos, dados brutos e modelos não são código: vigiá-los gastava um núcleo inteiro.
  // As salas do passeio junto: SEM_LOGIN=1 node site/servidor/sala.mjs
  server: { proxy: { '/sala': { target: 'ws://127.0.0.1:8020', ws: true } }, watch: { ignored: ['**/artifacts/**', '**/originais/**', '**/dist/**', '**/rio-80-90/**', '**/fusca/**', '**/modelos/**', '**/site/**', '**/scripts/**', '**/tests/**'] } },
  // O navegador interno de muita TV parou em 2021.
  build: { target: 'chrome87', chunkSizeWarningLimit: 4000 },
});
