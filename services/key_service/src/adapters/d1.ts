// SPDX-License-Identifier: AGPL-3.0-or-later
// The Store port on Cloudflare D1 (migrations/0001_init.sql). Only hashes, days and counters are written.
import type { Install, Invite } from '../domain/rules.ts';
import type { NewInstall, Store } from '../ports.ts';

interface InstallRow {
  install_hash: string;
  platform: 'ios' | 'android';
  secret_hash: string;
  attest_key_id: string | null;
  openrouter_key_hash: string;
  allowance_kind: 'invite' | 'starter';
  created_day: string;
  rotated_month: string | null;
  rotations: number;
  version: number;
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
             created_day, rotated_month, rotations, version) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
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
  ): Promise<boolean> {
    const result = await this.db
      .prepare(
        `UPDATE installs SET openrouter_key_hash = ?, rotated_month = ?, rotations = ?, version = version + 1
           WHERE install_hash = ? AND version = ?`,
      )
      .bind(keyHash, rotation.rotatedMonth, rotation.rotations, installHash, version)
      .run();
    return result.meta.changes === 1;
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
