// SPDX-License-Identifier: AGPL-3.0-or-later
// Applies migrations/ to the test D1 database once per test file and empties every table before each test, so each
// test starts from a fresh database.
import { applyD1Migrations } from 'cloudflare:test';
import { env } from 'cloudflare:workers';
import { beforeEach } from 'vitest';

await applyD1Migrations(env.DB, env.TEST_MIGRATIONS);

beforeEach(async () => {
  await env.DB.batch(
    ['invite_uses', 'subscriptions', 'installs', 'invites', 'ledger', 'new_keys', 'challenges'].map((table) => env.DB.prepare(`DELETE FROM ${table}`)),
  );
});
