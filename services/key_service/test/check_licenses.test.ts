// SPDX-License-Identifier: AGPL-3.0-or-later
// The npm licence check's expression logic and its split between shipped and development packages.
import { describe, expect, it } from 'vitest';
import { allowed, audit } from '../scripts/check_licenses.mjs';

describe('check_licenses', () => {
  it('reads SPDX expressions against the allowlist', () => {
    expect(allowed('MIT')).toBe(true);
    expect(allowed('MIT OR Apache-2.0')).toBe(true);
    expect(allowed('(MIT OR GPL-3.0-only)')).toBe(true);
    expect(allowed('Apache-2.0 AND LGPL-3.0-or-later')).toBe(false);
    expect(allowed('LGPL-3.0-or-later')).toBe(false);
    expect(allowed('0BSD')).toBe(false);
    expect(allowed('GPL-2.0 WITH Classpath-exception-2.0')).toBe(false);
    expect(allowed('(MIT AND ISC) OR GPL-3.0-only')).toBe(true);
    expect(allowed('MIT AND')).toBe(false);
    expect(allowed(undefined)).toBe(false);
    expect(allowed('')).toBe(false);
  });

  it('fails only on shipped packages', () => {
    const lock = {
      packages: {
        '': { name: 'root' },
        'node_modules/hono': { version: '1.0.0', license: 'MIT' },
        'node_modules/bad': { version: '1.0.0', license: 'GPL-3.0-only' },
        'node_modules/none': { version: '1.0.0' },
        'node_modules/tool': { version: '1.0.0', license: 'LGPL-3.0-or-later', dev: true },
        'node_modules/a/node_modules/b': { version: '2.0.0', license: 'ISC' },
      },
    };
    expect(audit(lock)).toEqual({
      shipped: ['bad@1.0.0 (GPL-3.0-only)', 'none@1.0.0 (no licence field)'],
      development: ['tool@1.0.0 (LGPL-3.0-or-later)'],
      shippedCount: 4,
    });
  });
});
