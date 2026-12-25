// SPDX-License-Identifier: AGPL-3.0-or-later
// The committed contract is the one the routes generate (CLAUDE.md, "API contracts"; CI also runs `npm run spec` and
// diffs the file).
import { describe, expect, it } from 'vitest';
import committed from '../openapi.json';
import pkg from '../package.json';
import { openApiDocument } from '../src/app.ts';
import { VERSION } from '../src/version.ts';

describe('openapi.json', () => {
  it('matches the spec generated from the routes (run `npm run spec` after changing a route)', () => {
    expect(JSON.parse(JSON.stringify(openApiDocument()))).toEqual(committed);
  });

  it('carries the package version, and lists the routes', () => {
    expect(VERSION).toBe(pkg.version);
    expect(committed.info.version).toBe(pkg.version);
    expect(Object.keys(committed.paths).sort()).toEqual([
      '/v1/challenge',
      '/v1/health',
      '/v1/installs',
      '/v1/installs/{installId}/invite',
      '/v1/installs/{installId}/key',
      '/v1/notifications/apple',
      '/v1/notifications/google',
      '/v1/purchases',
    ]);
  });
});
