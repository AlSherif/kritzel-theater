// SPDX-License-Identifier: AGPL-3.0-or-later
// Types of scripts/check_licenses.mjs for the tests.
export declare const ALLOWED: string[];
export declare function allowed(expression: unknown, allow?: string[]): boolean;
export declare function audit(lock: { packages?: Record<string, { name?: string; version?: string; license?: string; dev?: boolean; link?: boolean }> }): {
  shipped: string[];
  development: string[];
  shippedCount: number;
};
