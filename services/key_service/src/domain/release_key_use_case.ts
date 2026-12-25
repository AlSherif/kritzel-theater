// SPDX-License-Identifier: AGPL-3.0-or-later
// Deleting an install's key while keeping what was left of its allowance (owner, 2026-12-25: "ideally we delete the
// key on disconnect and unsubscribe but on disconnect we maybe need to hold the credit amount in storage if the user is
// subscribed"): the app's "Disconnect Kritzel AI" (DELETE /v1/installs/{installId}/key) and the clean-up of keys unused
// for two months (the Worker's cron trigger). The install, its secret, its invite codes and its subscription stay, so a
// reconnect with the install secret gets a key limited to what was held (register_install_use_case.ts).
import { Unavailable } from '../ports.ts';
import type { Clock, KeyProvisioner, Secrets, Store } from '../ports.ts';
import { unusedSince } from './allowance.ts';
import { currentAllowance } from './install_allowance.ts';
import { dayOf, daysBefore, heldOnDelete } from './rules.ts';
import type { Install, Limits } from './rules.ts';

export interface ReleasePorts {
  store: Store;
  provisioner: KeyProvisioner;
  secrets: Secrets;
  clock: Clock;
  limits: Limits;
}

export type DeleteKeyResult = { ok: true } | { ok: false; error: 'unauthorized' | 'install_busy' };

/** DELETE /v1/installs/{installId}/key with the install secret. A key-less install answers ok (nothing to delete). */
export async function deleteKey(
  ports: ReleasePorts,
  request: { installId: string; presentedSecret: string | null },
): Promise<DeleteKeyResult> {
  const { store, secrets } = ports;
  const install = await store.findInstall(await secrets.hash('install', request.installId));
  if (
    install === null ||
    request.presentedSecret === null ||
    !secrets.same(await secrets.hash('secret', request.presentedSecret), install.secretHash)
  ) {
    return { ok: false, error: 'unauthorized' };
  }
  if (install.openRouterKeyHash === null) return { ok: true };
  const released = await releaseKey(ports, install);
  return released ? { ok: true } : { ok: false, error: 'install_busy' };
}

/**
 * Reads what is left on the install's key, records it as held (until the period's or month's end; a one-off amount
 * until spent) and deletes the key. If deleting fails, the install points at its key again and the call fails.
 * False when a rotation, redemption or purchase event of the install came in between.
 */
export async function releaseKey(ports: ReleasePorts, install: Install): Promise<boolean> {
  const { store, provisioner, clock, limits } = ports;
  const key = install.openRouterKeyHash;
  if (key === null) return true;
  const now = clock.now();
  const day = dayOf(now);
  const current = await provisioner.limitOf(key);
  // A key OpenRouter no longer has: nothing is left to hold.
  const held =
    current === null
      ? { heldUsd: null, heldUntilDay: null }
      : heldOnDelete(await currentAllowance(store, install, limits, day), current.remainingUsd, now);
  if (!(await store.saveKeyDeleted(install.installHash, install.version, held))) return false;
  try {
    await provisioner.delete(key);
  } catch (error) {
    // The key still works: point the install at it again, so it is neither lost nor left without an owner.
    try {
      await store.saveKeyRestored(
        install.installHash,
        install.version + 1,
        key,
        install.usageMarkDay,
        null,
        install.heldUsd === null ? install.heldUntilDay : null,
      );
    } catch {
      // Best effort; the original error is what the caller sees.
    }
    throw error instanceof Unavailable ? error : new Unavailable('OpenRouter', { cause: error });
  }
  return true;
}

export interface CleanUpConfig {
  /** A key whose usage stayed the same this many days is deleted (default 60: two months). */
  unusedDays: number;
  /** At most this many keys are looked at per run (each costs one or two OpenRouter calls). */
  batch: number;
}

export interface CleanUpReport {
  checked: number;
  deleted: number;
  used: number;
  failed: number;
}

/**
 * The clean-up of unused keys (owner, 2026-12-25), run by the Worker's cron trigger. "Unused" is decided from
 * OpenRouter's usage number alone: each install keeps the key's usage and the day it last changed (the usage mark).
 * Only installs whose mark is `unusedDays` old are looked at: if the usage moved since, the mark moves to today; if not,
 * the key is deleted the way a disconnect deletes it (what is left is held). No request is logged or counted.
 */
export async function cleanUpUnusedKeys(ports: ReleasePorts, config: CleanUpConfig): Promise<CleanUpReport> {
  const { store, provisioner, clock } = ports;
  const today = dayOf(clock.now());
  const cutoff = daysBefore(today, config.unusedDays);
  const report: CleanUpReport = { checked: 0, deleted: 0, used: 0, failed: 0 };
  for (const install of await store.staleMarks(cutoff, config.batch)) {
    report.checked++;
    try {
      const current = install.openRouterKeyHash === null ? null : await provisioner.limitOf(install.openRouterKeyHash);
      if (current !== null && !unusedSince(install.usageMark, current.usageUsd, install.usageMarkDay, cutoff)) {
        await store.saveMark(install.installHash, current.usageUsd, today);
        report.used++;
      } else if (await releaseKey(ports, install)) {
        report.deleted++;
      } else {
        report.failed++;
      }
    } catch {
      // OpenRouter or D1 unreachable: the next run tries again.
      report.failed++;
    }
  }
  return report;
}

/**
 * The daily job's first step: a key reconnected with a held, monthly allowance gets its full monthly limit back once
 * the month it was held for is over (OpenRouter's monthly reset clears the usage but keeps the smaller limit). At most
 * `batch` installs a run; a failure is left for the next run.
 */
export async function refillHeldKeys(ports: ReleasePorts, batch: number): Promise<{ refilled: number; failed: number }> {
  const { store, provisioner, clock, limits } = ports;
  const today = dayOf(clock.now());
  const report = { refilled: 0, failed: 0 };
  for (const install of await store.pendingRefills(today, batch)) {
    try {
      const allowance = await currentAllowance(store, install, limits, today);
      // A subscription started meanwhile sets its own limit at each period start.
      if (allowance.resets === 'monthly' && install.openRouterKeyHash !== null) {
        await provisioner.setLimit(install.openRouterKeyHash, { limitUsd: allowance.limitUsd, reset: 'monthly' });
      }
      if (await store.saveRefilled(install.installHash, install.version)) report.refilled++;
      else report.failed++;
    } catch {
      report.failed++;
    }
  }
  return report;
}
