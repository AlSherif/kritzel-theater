// SPDX-License-Identifier: AGPL-3.0-or-later
// The Store port on Cloudflare D1 (migrations/). Only hashes, days, amounts and counters are written.
import type { AllowanceKind, Install, Invite } from '../domain/rules.ts';
import type { NewInstall, PeriodEntry, Store, Subscription } from '../ports.ts';

interface InstallRow {
  install_hash: string;
  platform: 'ios' | 'android';
  secret_hash: string;
  attest_key_id: string | null;
  openrouter_key_hash: string | null;
  allowance_kind: AllowanceKind;
  created_day: string;
  rotated_month: string | null;
  rotations: number;
  version: number;
  held_usd: number | null;
  held_until_day: string | null;
  usage_mark: number;
  usage_mark_day: string;
}

interface SubscriptionRow {
  store_ref_hash: string;
  install_hash: string;
  store: 'appStore' | 'googlePlay';
  product: string;
  sandbox: number;
  state: 'active' | 'ended';
  period_end_day: string;
  allowance_usd: number;
}

function toSubscription(row: SubscriptionRow): Subscription {
  return {
    storeRefHash: row.store_ref_hash,
    installHash: row.install_hash,
    store: row.store,
    product: row.product,
    sandbox: row.sandbox === 1,
    state: row.state,
    periodEndDay: row.period_end_day,
    allowanceUsd: row.allowance_usd,
  };
}

interface InviteRow {
  code_hash: string;
  allowance_usd: number;
  monthly: number;
  max_uses: number;
  uses: number;
  expires_day: string;
}

function toInstall(row: InstallRow): Install {
  return {
    installHash: row.install_hash,
    platform: row.platform,
    secretHash: row.secret_hash,
    attestKeyId: row.attest_key_id,
    openRouterKeyHash: row.openrouter_key_hash,
    allowanceKind: row.allowance_kind,
    createdDay: row.created_day,
    rotatedMonth: row.rotated_month,
    rotations: row.rotations,
    version: row.version,
    heldUsd: row.held_usd,
    heldUntilDay: row.held_until_day,
    usageMark: row.usage_mark,
    usageMarkDay: row.usage_mark_day,
  };
}

function toInvite(row: InviteRow): Invite {
  return {
    codeHash: row.code_hash,
    allowanceUsd: row.allowance_usd,
    monthly: row.monthly === 1,
    maxUses: row.max_uses,
    uses: row.uses,
    expiresDay: row.expires_day,
  };
}

export class D1Store implements Store {
  private readonly db: D1Database;

  constructor(db: D1Database) {
    this.db = db;
  }

  async findInstall(installHash: string): Promise<Install | null> {
    const row = await this.db.prepare('SELECT * FROM installs WHERE install_hash = ?').bind(installHash).first<InstallRow>();
    return row === null ? null : toInstall(row);
  }

  async findInvite(codeHash: string): Promise<Invite | null> {
    const row = await this.db.prepare('SELECT * FROM invites WHERE code_hash = ?').bind(codeHash).first<InviteRow>();
    return row === null ? null : toInvite(row);
  }

  async invitesOf(installHash: string): Promise<Invite[]> {
    const { results } = await this.db
      .prepare(
        'SELECT invites.* FROM invites JOIN invite_uses ON invite_uses.code_hash = invites.code_hash WHERE invite_uses.install_hash = ?',
      )
      .bind(installHash)
      .all<InviteRow>();
    return results.map(toInvite);
  }

  async hasRedeemed(codeHash: string, installHash: string): Promise<boolean> {
    const row = await this.db
      .prepare('SELECT 1 AS found FROM invite_uses WHERE code_hash = ? AND install_hash = ?')
      .bind(codeHash, installHash)
      .first();
    return row !== null;
  }

  async reserveNewKey(day: string, max: number): Promise<boolean> {
    if (max <= 0) return false;
    // One statement, so two requests can't both take the last slot.
    const result = await this.db
      .prepare(
        'INSERT INTO new_keys (day, count) VALUES (?1, 1) ON CONFLICT (day) DO UPDATE SET count = count + 1 WHERE count < ?2',
      )
      .bind(day, max)
      .run();
    return result.meta.changes === 1;
  }

  async releaseNewKey(day: string): Promise<void> {
    await this.db.prepare('UPDATE new_keys SET count = count - 1 WHERE day = ? AND count > 0').bind(day).run();
  }

  async reserveInviteUse(codeHash: string, today: string): Promise<boolean> {
    const result = await this.db
      .prepare('UPDATE invites SET uses = uses + 1 WHERE code_hash = ? AND uses < max_uses AND expires_day >= ?')
      .bind(codeHash, today)
      .run();
    return result.meta.changes === 1;
  }

  async releaseInviteUse(codeHash: string): Promise<void> {
    await this.db.prepare('UPDATE invites SET uses = uses - 1 WHERE code_hash = ? AND uses > 0').bind(codeHash).run();
  }

  async saveNewInstall({ install, inviteCodeHash }: NewInstall): Promise<void> {
    const statements = [
      this.db
        .prepare(
          `INSERT INTO installs (install_hash, platform, secret_hash, attest_key_id, openrouter_key_hash, allowance_kind,
             created_day, rotated_month, rotations, version, held_usd, held_until_day, usage_mark, usage_mark_day)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        )
        .bind(
          install.installHash,
          install.platform,
          install.secretHash,
          install.attestKeyId,
          install.openRouterKeyHash,
          install.allowanceKind,
          install.createdDay,
          install.rotatedMonth,
          install.rotations,
          install.version,
          install.heldUsd,
          install.heldUntilDay,
          install.usageMark,
          install.usageMarkDay,
        ),
    ];
    if (inviteCodeHash !== null) {
      statements.push(
        this.db.prepare('INSERT INTO invite_uses (code_hash, install_hash) VALUES (?, ?)').bind(inviteCodeHash, install.installHash),
      );
    }
    await this.db.batch(statements);
  }

  async saveRotation(
    installHash: string,
    version: number,
    keyHash: string,
    rotation: { rotatedMonth: string; rotations: number },
    day: string,
  ): Promise<boolean> {
    const result = await this.db
      .prepare(
        `UPDATE installs SET openrouter_key_hash = ?, rotated_month = ?, rotations = ?, usage_mark = 0, usage_mark_day = ?,
           version = version + 1
           WHERE install_hash = ? AND version = ?`,
      )
      .bind(keyHash, rotation.rotatedMonth, rotation.rotations, day, installHash, version)
      .run();
    return result.meta.changes === 1;
  }

  async saveKeyRestored(
    installHash: string,
    version: number,
    keyHash: string,
    day: string,
    rotation: { rotatedMonth: string; rotations: number } | null,
    refillDay: string | null,
  ): Promise<boolean> {
    // held_usd NULL with a held_until_day on an install with a key is its refill day (refillDayOf).
    const result = await this.db
      .prepare(
        `UPDATE installs SET openrouter_key_hash = ?1, held_usd = NULL, held_until_day = ?2, usage_mark = 0,
           usage_mark_day = ?3, rotated_month = CASE WHEN ?4 = 1 THEN ?5 ELSE rotated_month END,
           rotations = CASE WHEN ?4 = 1 THEN ?6 ELSE rotations END, version = version + 1
           WHERE install_hash = ?7 AND version = ?8`,
      )
      .bind(
        keyHash,
        refillDay,
        day,
        rotation === null ? 0 : 1,
        rotation?.rotatedMonth ?? null,
        rotation?.rotations ?? 0,
        installHash,
        version,
      )
      .run();
    return result.meta.changes === 1;
  }

  async pendingRefills(today: string, limit: number): Promise<Install[]> {
    const { results } = await this.db
      .prepare(
        `SELECT * FROM installs WHERE openrouter_key_hash IS NOT NULL AND held_usd IS NULL AND held_until_day < ?
           ORDER BY held_until_day LIMIT ?`,
      )
      .bind(today, limit)
      .all<InstallRow>();
    return results.map(toInstall);
  }

  async saveRefilled(installHash: string, version: number): Promise<boolean> {
    const result = await this.db
      .prepare('UPDATE installs SET held_until_day = NULL, version = version + 1 WHERE install_hash = ? AND version = ?')
      .bind(installHash, version)
      .run();
    return result.meta.changes === 1;
  }

  async saveKeyDeleted(
    installHash: string,
    version: number,
    held: { heldUsd: number | null; heldUntilDay: string | null },
  ): Promise<boolean> {
    const result = await this.db
      .prepare(
        `UPDATE installs SET openrouter_key_hash = NULL, held_usd = ?, held_until_day = ?, version = version + 1
           WHERE install_hash = ? AND version = ?`,
      )
      .bind(held.heldUsd, held.heldUntilDay, installHash, version)
      .run();
    return result.meta.changes === 1;
  }

  async staleMarks(cutoffDay: string, limit: number): Promise<Install[]> {
    const { results } = await this.db
      .prepare(
        `SELECT * FROM installs WHERE openrouter_key_hash IS NOT NULL AND usage_mark_day <= ?
           ORDER BY usage_mark_day LIMIT ?`,
      )
      .bind(cutoffDay, limit)
      .all<InstallRow>();
    return results.map(toInstall);
  }

  async saveMark(installHash: string, usageUsd: number, day: string): Promise<void> {
    await this.db
      .prepare('UPDATE installs SET usage_mark = ?, usage_mark_day = ? WHERE install_hash = ?')
      .bind(usageUsd, day, installHash)
      .run();
  }

  async findSubscription(storeRefHash: string): Promise<Subscription | null> {
    const row = await this.db
      .prepare('SELECT * FROM subscriptions WHERE store_ref_hash = ?')
      .bind(storeRefHash)
      .first<SubscriptionRow>();
    return row === null ? null : toSubscription(row);
  }

  async activeSubscriptionOf(installHash: string, today: string): Promise<Subscription | null> {
    const row = await this.db
      .prepare(
        `SELECT * FROM subscriptions WHERE install_hash = ? AND state = 'active' AND period_end_day >= ?
           ORDER BY period_end_day DESC LIMIT 1`,
      )
      .bind(installHash, today)
      .first<SubscriptionRow>();
    return row === null ? null : toSubscription(row);
  }

  async hasLedger(idHash: string): Promise<boolean> {
    return (await this.db.prepare('SELECT 1 AS found FROM ledger WHERE transaction_id = ?').bind(idHash).first()) !== null;
  }

  async savePeriod({ installHash, version, ledger, subscription, allowanceKind, held, releaseHeldOf }: PeriodEntry): Promise<boolean> {
    // One transaction. The ledger row is written only while the install is at `version`; the subscription and the
    // install change only if that row is the one just written (the install's version is still the old one).
    const fresh = 'EXISTS (SELECT 1 FROM installs WHERE install_hash = ?1 AND version = ?2)';
    const [row] = await this.db.batch([
      this.db
        .prepare(
          `INSERT OR IGNORE INTO ledger (transaction_id, install_hash, product, kind, period_end_day, amount_usd, at_day)
             SELECT ?3, ?1, ?4, ?5, ?6, ?7, ?8 WHERE ${fresh}`,
        )
        .bind(installHash, version, ledger.idHash, ledger.product, ledger.kind, ledger.periodEndDay, ledger.amountUsd, ledger.day),
      this.db
        .prepare(
          `INSERT INTO subscriptions (store_ref_hash, install_hash, store, product, sandbox, state, period_end_day, allowance_usd)
             SELECT ?3, ?1, ?4, ?5, ?6, ?7, ?8, ?9
               WHERE ${fresh} AND EXISTS (SELECT 1 FROM ledger WHERE transaction_id = ?10 AND install_hash = ?1)
             ON CONFLICT (store_ref_hash) DO UPDATE SET install_hash = excluded.install_hash, product = excluded.product,
               sandbox = excluded.sandbox, state = excluded.state, period_end_day = excluded.period_end_day,
               allowance_usd = excluded.allowance_usd`,
        )
        .bind(
          installHash,
          version,
          subscription.storeRefHash,
          subscription.store,
          subscription.product,
          subscription.sandbox ? 1 : 0,
          subscription.state,
          subscription.periodEndDay,
          subscription.allowanceUsd,
          ledger.idHash,
        ),
      this.db
        .prepare(
          `UPDATE installs SET allowance_kind = ?3,
               held_usd = CASE WHEN ?4 = 1 THEN ?5 ELSE held_usd END,
               held_until_day = CASE WHEN ?4 = 1 THEN ?6 ELSE held_until_day END,
               version = version + 1
             WHERE install_hash = ?1 AND version = ?2 AND EXISTS (SELECT 1 FROM ledger WHERE transaction_id = ?7 AND install_hash = ?1)`,
        )
        .bind(installHash, version, allowanceKind, held === undefined ? 0 : 1, held?.heldUsd ?? null, held?.heldUntilDay ?? null, ledger.idHash),
      // The install the period moved away from forgets what it held, in the same transaction (once the ledger row is
      // this entry's: the statement before already bumped this install's version, so only the ledger is checked).
      this.db
        .prepare(
          `UPDATE installs SET held_usd = NULL, held_until_day = NULL, version = version + 1
             WHERE install_hash = ?1 AND held_usd IS NOT NULL
               AND EXISTS (SELECT 1 FROM ledger WHERE transaction_id = ?2 AND install_hash = ?3)`,
        )
        .bind(releaseHeldOf ?? '', ledger.idHash, installHash),
    ]);
    return row!.meta.changes === 1;
  }

  async saveRedemption(installHash: string, version: number, codeHash: string): Promise<boolean> {
    // One transaction. Recording a code always bumps the version, so a code already recorded or a rotation in between
    // leaves the version changed and both statements do nothing.
    const [use] = await this.db.batch([
      this.db
        .prepare(
          `INSERT OR IGNORE INTO invite_uses (code_hash, install_hash)
             SELECT ?1, ?2 WHERE EXISTS (SELECT 1 FROM installs WHERE install_hash = ?2 AND version = ?3)`,
        )
        .bind(codeHash, installHash, version),
      this.db
        .prepare(
          `UPDATE installs SET allowance_kind = 'invite', version = version + 1
             WHERE install_hash = ?1 AND version = ?2
               AND EXISTS (SELECT 1 FROM invite_uses WHERE code_hash = ?3 AND install_hash = ?1)`,
        )
        .bind(installHash, version, codeHash),
    ]);
    return use!.meta.changes === 1;
  }

  async saveChallenge(challenge: string, expiresAt: number, now: number): Promise<void> {
    await this.db.batch([
      // Expired challenges go whenever a new one is made, so the table stays small.
      this.db.prepare('DELETE FROM challenges WHERE expires_at <= ?').bind(now),
      this.db.prepare('INSERT INTO challenges (challenge, expires_at) VALUES (?, ?)').bind(challenge, expiresAt),
    ]);
  }

  async consumeChallenge(challenge: string, now: number): Promise<boolean> {
    const row = await this.db
      .prepare('DELETE FROM challenges WHERE challenge = ? RETURNING expires_at')
      .bind(challenge)
      .first<{ expires_at: number }>();
    return row !== null && row.expires_at > now;
  }
}
