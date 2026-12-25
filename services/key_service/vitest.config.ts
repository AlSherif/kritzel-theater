// SPDX-License-Identifier: AGPL-3.0-or-later
// Tests run inside the Workers runtime (Miniflare, local D1) with the Workers Vitest plugin; nothing leaves the machine.
import { join } from 'node:path';
import { cloudflareTest, readD1Migrations } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

export default defineConfig(async () => {
  const migrations = await readD1Migrations(join(import.meta.dirname, 'migrations'));
  return {
    plugins: [
      cloudflareTest({
        wrangler: { configPath: './wrangler.toml' },
        miniflare: {
          // No secrets: the Worker itself must fail closed (test/worker.test.ts); route tests wire their own ports.
          bindings: { TEST_MIGRATIONS: migrations },
        },
      }),
    ],
    test: { setupFiles: ['./test/support/apply_migrations.ts'] },
  };
});
