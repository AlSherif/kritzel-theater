// SPDX-License-Identifier: AGPL-3.0-or-later
// Makes beta invite codes (decision 4 of the easy AI access report: about 1 USD a family a month, 3 devices a code).
// Prints the codes once on stderr, to hand out, and on stdout the SQL that stores only their hashes, made with the
// same pepper as the deployed service (INSTALL_PEPPER, from the owner's password manager; never written to a file).
// Run by the owner (docs/services/key-service.md, "Invite codes"):
//   INSTALL_PEPPER=… node scripts/make_invites.ts --count 10 --expires 2027-06-30 > invites.sql
//   npx wrangler d1 execute kritzel-key-service --remote --file invites.sql
// Options: --count N (default 1), --usd 1.00, --max-uses 3, --expires YYYY-MM-DD (required), --one-off (no monthly
// reset).
import { parseArgs } from 'node:util';
import { PepperedSecrets } from '../src/adapters/secrets.ts';
import { normalizeInviteCode } from '../src/domain/rules.ts';

/** Crockford's base32 without I, L, O and U: easy to read aloud and type. */
const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

export interface InviteOptions {
  count: number;
  allowanceUsd: number;
  maxUses: number;
  expiresDay: string;
  monthly: boolean;
}

/** A code of 10 characters (50 random bits), shown as XXXX-XXXX-XX. */
export function newCode(random: (n: number) => Uint8Array = (n) => crypto.getRandomValues(new Uint8Array(n))): string {
  const bytes = random(10);
  const chars = Array.from(bytes, (b) => ALPHABET[b & 31]).join('');
  return `${chars.slice(0, 4)}-${chars.slice(4, 8)}-${chars.slice(8)}`;
}

export function validate(options: InviteOptions): void {
  if (!Number.isInteger(options.count) || options.count < 1 || options.count > 1000) throw new Error('--count must be 1 to 1000');
  if (!(options.allowanceUsd > 0 && options.allowanceUsd <= 20)) throw new Error('--usd must be above 0 and at most 20');
  if (!Number.isInteger(options.maxUses) || options.maxUses < 1 || options.maxUses > 20) throw new Error('--max-uses must be 1 to 20');
  if (!/^\d{4}-\d{2}-\d{2}$/.test(options.expiresDay) || Number.isNaN(Date.parse(`${options.expiresDay}T00:00:00Z`))) {
    throw new Error('--expires must be a day, YYYY-MM-DD');
  }
}

/** The codes and the SQL that stores their hashes (one INSERT per code). */
export async function makeInvites(
  options: InviteOptions,
  pepper: string,
  random?: (n: number) => Uint8Array,
): Promise<{ codes: string[]; sql: string }> {
  validate(options);
  const secrets = new PepperedSecrets(pepper);
  const codes = new Set<string>();
  while (codes.size < options.count) codes.add(newCode(random));
  const rows: string[] = [];
  for (const code of codes) {
    const hash = await secrets.hash('invite', normalizeInviteCode(code));
    rows.push(
      `INSERT INTO invites (code_hash, allowance_usd, monthly, max_uses, uses, expires_day) VALUES ('${hash}', ${options.allowanceUsd}, ${options.monthly ? 1 : 0}, ${options.maxUses}, 0, '${options.expiresDay}');`,
    );
  }
  return { codes: [...codes], sql: `${rows.join('\n')}\n` };
}

async function main(): Promise<void> {
  const { values } = parseArgs({
    options: {
      count: { type: 'string', default: '1' },
      usd: { type: 'string', default: '1.00' },
      'max-uses': { type: 'string', default: '3' },
      expires: { type: 'string' },
      'one-off': { type: 'boolean', default: false },
    },
  });
  const pepper = process.env.INSTALL_PEPPER ?? '';
  if (pepper === '') throw new Error('set INSTALL_PEPPER to the deployed service\'s pepper');
  const { codes, sql } = await makeInvites(
    {
      count: Number(values.count),
      allowanceUsd: Number(values.usd),
      maxUses: Number(values['max-uses']),
      expiresDay: values.expires ?? '',
      monthly: !values['one-off'],
    },
    pepper,
  );
  process.stderr.write(`Invite codes (shown once, not stored anywhere):\n${codes.join('\n')}\n`);
  process.stdout.write(sql);
}

if (import.meta.main) {
  main().catch((error: unknown) => {
    process.stderr.write(`${error instanceof Error ? error.message : String(error)}\n`);
    process.exit(1);
  });
}
