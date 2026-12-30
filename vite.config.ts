// npm run build        -> dist/: the folder build, for shipping (itch.io, a website)
// npm run build:single -> dist-single/index.html: one file with everything
//                         inlined, which every check opens from disk
// npm run build:playground -> dist-single/playground/playground.html: the physics
//                         demo, one file, apart because the physics engine is 4 MB
// Vitest reads the test block; Playwright has its own config.
import { defineConfig } from 'vitest/config';
import { viteSingleFile } from 'vite-plugin-singlefile';

export default defineConfig(({ mode }) => ({
  // Relative paths, so the build works from any folder, itch.io included.
  base: './',
  // Assets are imported in the code (new URL('../assets/x.png', import.meta.url)),
  // so Vite hashes them and the single file inlines them. A public folder would
  // not be inlined, so there is none.
  publicDir: false,
  plugins: ['single', 'playground'].includes(mode) ? [viteSingleFile()] : [],
  // This project's own pages only: other pages in the project (one-shots in prototypes/)
  // are not scanned for packages.
  optimizeDeps: { entries: ['index.html', 'playground.html'] },
  build: {
    outDir: { single: 'dist-single', playground: 'dist-single/playground' }[mode] ?? 'dist',
    rolldownOptions: mode === 'playground' ? { input: 'playground.html' } : {},
    emptyOutDir: true,
  },
  test: {
    include: ['tests/unit/**/*.test.ts'],
  },
}));
