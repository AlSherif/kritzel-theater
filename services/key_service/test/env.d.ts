// SPDX-License-Identifier: AGPL-3.0-or-later
// The test env: the Worker's bindings plus the migrations the setup file applies, and the Worker's exports.
declare namespace Cloudflare {
  type KeyServiceEnv = import('../src/index.ts').Env;
  interface Env extends KeyServiceEnv {
    TEST_MIGRATIONS: import('cloudflare:test').D1Migration[];
  }
  interface GlobalProps {
    mainModule: typeof import('../src/index.ts');
  }
}
