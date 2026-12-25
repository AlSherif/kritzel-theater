// SPDX-License-Identifier: AGPL-3.0-or-later
// The test env: the Worker's bindings plus the migrations the setup file applies.
declare namespace Cloudflare {
  interface Env extends import('../src/index.ts').Env {
    TEST_MIGRATIONS: import('cloudflare:test').D1Migration[];
  }
}
