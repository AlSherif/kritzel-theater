// SPDX-License-Identifier: AGPL-3.0-or-later
// Fails when a shipped npm dependency (a `dependencies` package or one it pulls in; the code wrangler bundles into the
// Worker) has a licence outside the allowlist, like scripts/check_licenses.sh does for the app's Dart packages. GPL,
// LGPL and AGPL are left out on purpose (MPL-2.0 is file-level copyleft and fine): they would block dual licensing
// (CLA, CLAUDE.md "Hard rules"). Development tools (wrangler, Vitest, TypeScript and what they pull in) are not
// shipped; they are listed for information. Reads package-lock.json. Run: node scripts/check_licenses.mjs

export const ALLOWED = ['MIT', 'BSD-2-Clause', 'BSD-3-Clause', 'Apache-2.0', 'MPL-2.0', 'Zlib', 'ISC'];

/** Whether an SPDX expression (with OR, AND and parentheses) is satisfied by the allowlist. */
export function allowed(expression, allow = ALLOWED) {
  if (typeof expression !== 'string' || expression.trim() === '') return false;
  const tokens = expression.replace(/[()]/g, ' $& ').trim().split(/\s+/);
  let position = 0;
  const peek = () => tokens[position];
  const next = () => tokens[position++];
  const primary = () => {
    const token = next();
    if (token === '(') {
      const value = or();
      if (next() !== ')') throw new Error(`unbalanced: ${expression}`);
      return value;
    }
    if (token === undefined || token === ')' || /^(AND|OR|WITH)$/i.test(token)) throw new Error(`bad expression: ${expression}`);
    if (/^WITH$/i.test(peek() ?? '')) return false; // licence exceptions need a human look
    return allow.includes(token.replace(/\+$/, ''));
  };
  const and = () => {
    let value = primary();
    while (/^AND$/i.test(peek() ?? '')) {
      next();
      value = primary() && value;
    }
    return value;
  };
  const or = () => {
    let value = and();
    while (/^OR$/i.test(peek() ?? '')) {
      next();
      value = and() || value;
    }
    return value;
  };
  try {
    const value = or();
    return position === tokens.length && value;
  } catch {
    return false;
  }
}

/** Shipped packages outside the allowlist, and development ones (for information), from a lockfile v2/v3. */
export function audit(lock) {
  const shipped = [];
  const development = [];
  let shippedCount = 0;
  for (const [path, entry] of Object.entries(lock.packages ?? {})) {
    if (path === '' || entry.link) continue;
    const name = path.replace(/^.*node_modules\//, '');
    const item = `${name}@${entry.version} (${entry.license ?? 'no licence field'})`;
    if (entry.dev) {
      if (!allowed(entry.license)) development.push(item);
    } else {
      shippedCount++;
      if (!allowed(entry.license)) shipped.push(item);
    }
  }
  return { shipped, development, shippedCount };
}

if (import.meta.main) {
  const { readFileSync } = await import('node:fs');
  const lock = JSON.parse(readFileSync(new URL('../package-lock.json', import.meta.url), 'utf8'));
  if (lock.lockfileVersion < 2) {
    console.error('package-lock.json must be lockfile version 2 or later');
    process.exit(1);
  }
  const { shipped, development, shippedCount } = audit(lock);
  if (development.length > 0) {
    console.log(`Development tools outside the allowlist (not shipped, for information): ${development.length}`);
    for (const item of development) console.log(`  dev ${item}`);
  }
  for (const item of shipped) console.log(`NOT ALLOWED ${item}`);
  console.log(`${shippedCount} shipped package(s) checked, ${shipped.length} outside the allowlist (${ALLOWED.join(', ')})`);
  process.exit(shipped.length > 0 ? 1 : 0);
}
