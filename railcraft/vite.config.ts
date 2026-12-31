import { defineConfig } from 'vite';

export default defineConfig({
  base: './',
  server: { port: 5183, strictPort: false },
  build: { target: 'es2022', chunkSizeWarningLimit: 1500, rollupOptions: { input: { jogo: 'index.html', maquete: 'maquete.html' } } },
  test: { include: ['tests/**/*.test.ts'], environment: 'node' },
} as never);
