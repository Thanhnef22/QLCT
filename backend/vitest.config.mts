import swc from 'unplugin-swc';
import { defineConfig } from 'vitest/config';

// SWC sinh metadata cho decorator, thứ NestJS cần để tiêm phụ thuộc.
const plugins = [swc.vite({ module: { type: 'es6' } })];

export default defineConfig({
  test: {
    projects: [
      {
        plugins,
        test: { name: 'unit', globals: true, include: ['src/**/*.spec.ts'] },
      },
      {
        plugins,
        test: {
          name: 'e2e',
          globals: true,
          include: ['test/**/*.e2e-spec.ts'],
          globalSetup: ['test/global-setup.ts'],
          setupFiles: ['test/setup-env.ts'],
          fileParallelism: false,
          testTimeout: 15_000,
        },
      },
    ],
  },
});
