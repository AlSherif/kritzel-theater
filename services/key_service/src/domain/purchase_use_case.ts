// SPDX-License-Identifier: AGPL-3.0-or-later
// The Kritzel AI subscription on the service's side (plan subscription): a verified purchase confirmed by the app
// (POST /v1/purchases) and the stores' notifications (Apple V2, Google's real-time developer notifications) start a
// period, end one or move one. Every event is written to the ledger once, keyed by a hash of its store id, so a repeat
// changes nothing. At a period start the key's limit becomes usage + the period's allowance; at the end, usage
// (allowance.ts). OpenRouter is changed first, then D1: a lost write is repeated by the store's or the app's retry, and
// the limit math gives the same result again.
import type {
  AppStoreVerifier,
  Clock,
  GooglePlayVerifier,
  KeyProvisioner,
  LedgerEntry,
  Secrets,
  Store,
  StoreTransaction,
  Subscription,
} from '../ports.ts';
import { Unavailable } from '../ports.ts';
import {
  acceptsEnvironment,
  endedLimitUsd,
  movedRemainingUsd,
  periodAllowanceUsd,
  periodStartLimitUsd,
  subscriptionAllowance,
} from './allowance.ts';
import type { EndKind, PeriodKind, PurchaseConfig } from './allowance.ts';
import { currentAllowance } from './install_allowance.ts';
import { bestInviteAllowance, dayOf } from './rules.ts';
import type { Allowance, Install, Limits } from './rules.ts';

export interface PurchasePorts {
  store: Store;
  provisioner: KeyProvisioner;
  secrets: Secrets;
  clock: Clock;
  limits: Limits;
  purchases: PurchaseConfig;
  appStore: AppStoreVerifier;
  googlePlay: GooglePlayVerifier;
}

export type PurchaseRequest = {
  installId: string;
  presentedSecret: string | null;
} & ({ store: 'appStore'; signedTransaction: string } | { store: 'googlePlay'; purchaseToken: string });

export type PurchaseError =
  | 'unauthorized'
  | 'purchase_invalid'
  | 'purchase_not_accepted'
  | 'purchase_inactive'
  | 'install_busy';

export type PurchaseResult = { ok: true; allowance: Allowance } | { ok: false; error: PurchaseError };

type Store_ = 'appStore' | 'googlePlay';

/** Confirms a store purchase or a restore for an install (the app finishes the purchase only after this). */
export async function confirmPurchase(ports: PurchasePorts, request: PurchaseRequest): Promise<PurchaseResult> {
  const { store, secrets, purchases } = ports;
  const install = await store.findInstall(await secrets.hash('install', request.installId));
  if (
    install === null ||
    request.presentedSecret === null ||
    !secrets.same(await secrets.hash('secret', request.presentedSecret), install.secretHash)
  ) {
    return { ok: false, error: 'unauthorized' };
  }
  const verdict =
    request.store === 'appStore'
      ? await ports.appStore.transaction(request.signedTransaction)
      : await ports.googlePlay.subscription(request.purchaseToken);
  if (!verdict.ok) {
    if (verdict.reason === 'unavailable') throw new Unavailable(request.store);
    return { ok: false, error: 'purchase_invalid' };
  }
  const transaction = verdict.value;
  if (transaction.productId !== purchases.productId || !acceptsEnvironment(purchases.mode, transaction.sandbox)) {
    return { ok: false, error: 'purchase_not_accepted' };
  }
  if (!transaction.active) return { ok: false, error: 'purchase_inactive' };
  const outcome = await startPeriod(ports, install, request.store, transaction, 'purchase');
  if (outcome === 'busy') return { ok: false, error: 'install_busy' };
  return { ok: true, allowance: outcome };
}

/**
 * A verified period start for `install`: a new period raises its key's limit to usage + allowance (a key-less install
 * holds the allowance instead); a period already in the ledger for this install changes nothing; one confirmed by
 * another install (a restore on a new device) moves what is left of it here.
 */
async function startPeriod(
  ports: PurchasePorts,
  install: Install,
  storeName: Store_,
  transaction: StoreTransaction,
  kind: PeriodKind,
): Promise<Allowance | 'busy'> {
  const { store, secrets, purchases, clock, limits } = ports;
  const day = dayOf(clock.now());
  const storeRefHash = await secrets.hash('store', `${storeName}:${transaction.storeRef}`);
  const periodHash = await secrets.hash('store', `${storeName}:period:${transaction.periodId}`);
  const existing = await store.findSubscription(storeRefHash);
  if (await store.hasLedger(periodHash)) {
    if (existing === null || existing.installHash === install.installHash) {
      return currentAllowance(store, install, limits, day);
    }
    return movePeriod(ports, install, existing, transaction);
  }
  // A new period confirmed on another install than the last one: the last one keeps only what it used.
  if (existing !== null && existing.installHash !== install.installHash) await capKey(ports, existing.installHash);
  const allowanceUsd = periodAllowanceUsd(purchases, transaction.sandbox);
  const subscription: Subscription = {
    storeRefHash,
    installHash: install.installHash,
    store: storeName,
    product: transaction.productId,
    sandbox: transaction.sandbox,
    state: 'active',
    periodEndDay: transaction.periodEndDay,
    allowanceUsd,
  };
  const ledger: LedgerEntry = {
    idHash: periodHash,
    kind,
    product: transaction.productId,
    periodEndDay: transaction.periodEndDay,
    amountUsd: allowanceUsd,
    day,
  };
  let held: { heldUsd: number | null; heldUntilDay: string | null } | undefined;
  const current = install.openRouterKeyHash === null ? null : await ports.provisioner.limitOf(install.openRouterKeyHash);
  if (current === null) {
    // No key (disconnected, cleaned up, or gone): the allowance waits for the reconnect.
    held = { heldUsd: allowanceUsd, heldUntilDay: transaction.periodEndDay };
  } else {
    await ports.provisioner.setLimit(install.openRouterKeyHash!, {
      limitUsd: periodStartLimitUsd(current.usageUsd, allowanceUsd),
      reset: 'period',
    });
  }
  const saved = await store.savePeriod({
    installHash: install.installHash,
    version: install.version,
    ledger,
    subscription,
    allowanceKind: 'subscription',
    ...(held === undefined ? {} : { held }),
  });
  if (!saved) {
    // The same period recorded at the same moment (the app and the store's notification): that one stands.
    if (await store.hasLedger(periodHash)) return currentAllowance(store, (await store.findInstall(install.installHash)) ?? install, limits, day);
    return 'busy';
  }
  return subscriptionAllowance(allowanceUsd, transaction.periodEndDay);
}

/**
 * A restore on another install: the old install's key keeps only what it used, the new one gets what was left of the
 * period on top of its own usage. Recorded once per period and install. The old key is read first and capped only
 * after the move is saved, so a retry after a lost write reads the same rest again; the old install's held amount is
 * forgotten in the same transaction. If capping the old key fails after the save, it keeps at most that one period's
 * rest (no reset), the price of never losing the family's allowance.
 */
async function movePeriod(
  ports: PurchasePorts,
  install: Install,
  existing: Subscription,
  transaction: StoreTransaction,
): Promise<Allowance | 'busy'> {
  const { store, secrets, provisioner, clock } = ports;
  const day = dayOf(clock.now());
  const moveHash = await secrets.hash('store', `${existing.store}:transfer:${transaction.periodId}:${install.installHash}`);
  let remaining = existing.allowanceUsd;
  const old = await store.findInstall(existing.installHash);
  let oldKey: { hash: string; usageUsd: number } | null = null;
  if (old !== null && old.openRouterKeyHash !== null) {
    const limit = await provisioner.limitOf(old.openRouterKeyHash);
    if (limit !== null) {
      remaining = movedRemainingUsd(limit.limitUsd, limit.usageUsd);
      oldKey = { hash: old.openRouterKeyHash, usageUsd: limit.usageUsd };
    }
  } else if (old !== null && old.heldUsd !== null) {
    remaining = old.heldUsd;
  }
  let held: { heldUsd: number | null; heldUntilDay: string | null } | undefined;
  const current = install.openRouterKeyHash === null ? null : await provisioner.limitOf(install.openRouterKeyHash);
  if (current === null) {
    held = { heldUsd: remaining, heldUntilDay: existing.periodEndDay };
  } else {
    await provisioner.setLimit(install.openRouterKeyHash!, {
      limitUsd: periodStartLimitUsd(current.usageUsd, remaining),
      reset: 'period',
    });
  }
  const saved = await store.savePeriod({
    installHash: install.installHash,
    version: install.version,
    ledger: { idHash: moveHash, kind: 'transfer', product: existing.product, periodEndDay: existing.periodEndDay, amountUsd: remaining, day },
    subscription: { ...existing, installHash: install.installHash, state: 'active', periodEndDay: transaction.periodEndDay },
    allowanceKind: 'subscription',
    ...(held === undefined ? {} : { held }),
    releaseHeldOf: existing.installHash,
  });
  if (!saved && !(await store.hasLedger(moveHash))) return 'busy';
  if (oldKey !== null) {
    const capped = oldKey;
    await bestEffort(() => provisioner.setLimit(capped.hash, { limitUsd: endedLimitUsd(capped.usageUsd), reset: 'period' }));
  }
  return subscriptionAllowance(existing.allowanceUsd, transaction.periodEndDay);
}

/** Limits an install's key to what it used (its subscription moved away). */
async function capKey(ports: PurchasePorts, installHash: string): Promise<void> {
  const install = await ports.store.findInstall(installHash);
  if (install === null || install.openRouterKeyHash === null) return;
  const current = await ports.provisioner.limitOf(install.openRouterKeyHash);
  if (current !== null) await ports.provisioner.setLimit(install.openRouterKeyHash, { limitUsd: endedLimitUsd(current.usageUsd), reset: 'period' });
}

/**
 * A refund, revoke or expiry: the key falls back to the install's monthly invite if it has one (its limit with the
 * monthly reset), otherwise it is limited to its usage (a one-off or starter allowance was replaced by the
 * subscription); recorded once per event. A refund or revoke of an earlier period than the running one
 * (`eventPeriodEndDay` before the subscription's, or `earlier`) is only recorded: the period paid for now runs on.
 */
async function endPeriod(
  ports: PurchasePorts,
  subscription: Subscription,
  kind: EndKind,
  eventId: string,
  eventPeriodEndDay: string | null,
  earlier = false,
): Promise<'ok' | 'busy'> {
  const { store, secrets, provisioner, clock } = ports;
  const idHash = await secrets.hash('store', `${subscription.store}:${kind}:${eventId}`);
  if (await store.hasLedger(idHash)) return 'ok';
  const install = await store.findInstall(subscription.installHash);
  if (install === null) return 'ok';
  const ledger: LedgerEntry = {
    idHash,
    kind,
    product: subscription.product,
    periodEndDay: eventPeriodEndDay ?? subscription.periodEndDay,
    amountUsd: 0,
    day: dayOf(clock.now()),
  };
  const past =
    earlier || (kind !== 'expire' && eventPeriodEndDay !== null && eventPeriodEndDay < subscription.periodEndDay);
  if (past) {
    const saved = await store.savePeriod({ installHash: install.installHash, version: install.version, ledger, subscription, allowanceKind: install.allowanceKind });
    return saved || (await store.hasLedger(idHash)) ? 'ok' : 'busy';
  }
  const invite = bestInviteAllowance(await store.invitesOf(install.installHash));
  const fallback = invite !== null && invite.resets === 'monthly' ? invite : null;
  let held: { heldUsd: number | null; heldUntilDay: string | null } | undefined;
  const current = install.openRouterKeyHash === null ? null : await provisioner.limitOf(install.openRouterKeyHash);
  if (current === null) {
    // A key-less install gets the invite's full monthly limit on its reconnect (restoredLimitUsd), or nothing.
    held = { heldUsd: null, heldUntilDay: null };
  } else if (fallback !== null) {
    await provisioner.setLimit(install.openRouterKeyHash!, { limitUsd: fallback.limitUsd, reset: 'monthly' });
  } else {
    await provisioner.setLimit(install.openRouterKeyHash!, { limitUsd: endedLimitUsd(current.usageUsd), reset: 'period' });
  }
  const saved = await store.savePeriod({
    installHash: install.installHash,
    version: install.version,
    ledger,
    subscription: { ...subscription, state: 'ended' },
    allowanceKind: fallback !== null ? 'invite' : 'subscription',
    ...(held === undefined ? {} : { held }),
  });
  return saved || (await store.hasLedger(idHash)) ? 'ok' : 'busy';
}

async function bestEffort(work: () => Promise<unknown>): Promise<void> {
  try {
    await work();
  } catch {
    // Left as it is; see the caller.
  }
}

export type NotificationResult = 'ok' | 'ignored' | 'invalid' | 'busy';

/**
 * An App Store Server Notification V2 (POST /v1/notifications/apple). SUBSCRIBED and DID_RENEW start a period, REFUND
 * and REVOKE end it, EXPIRED and GRACE_PERIOD_EXPIRED let it lapse; other types and subscriptions this service never
 * saw confirmed are acknowledged and ignored (the app's confirmation binds a subscription to an install).
 */
export async function applyAppleNotification(ports: PurchasePorts, signedPayload: string): Promise<NotificationResult> {
  const verdict = await ports.appStore.notification(signedPayload);
  if (!verdict.ok) {
    if (verdict.reason === 'unavailable') throw new Unavailable('appStore');
    return 'invalid';
  }
  const { type, transaction, sandbox } = verdict.value;
  if (transaction === null || transaction.productId !== ports.purchases.productId) return 'ignored';
  if (!acceptsEnvironment(ports.purchases.mode, sandbox)) return 'ignored';
  const subscription = await ports.store.findSubscription(await ports.secrets.hash('store', `appStore:${transaction.storeRef}`));
  if (subscription === null) return 'ignored';
  return applyEvent(ports, subscription, 'appStore', transaction, appleEvent(type, transaction));
}

function appleEvent(type: string, transaction: StoreTransaction): Event {
  switch (type) {
    case 'SUBSCRIBED':
      return transaction.active ? { kind: 'start', as: 'purchase' } : { kind: 'none' };
    case 'DID_RENEW':
      return transaction.active ? { kind: 'start', as: 'renewal' } : { kind: 'none' };
    case 'REFUND':
      return { kind: 'end', as: 'refund' };
    case 'REVOKE':
      return { kind: 'end', as: 'revoke' };
    case 'EXPIRED':
    case 'GRACE_PERIOD_EXPIRED':
      return { kind: 'end', as: 'expire' };
    default:
      return { kind: 'none' };
  }
}

type Event = { kind: 'start'; as: PeriodKind } | { kind: 'end'; as: EndKind } | { kind: 'none' };

async function applyEvent(
  ports: PurchasePorts,
  subscription: Subscription,
  storeName: Store_,
  transaction: StoreTransaction,
  event: Event,
): Promise<NotificationResult> {
  if (event.kind === 'none') return 'ignored';
  if (event.kind === 'end') return endPeriod(ports, subscription, event.as, transaction.periodId, transaction.periodEndDay);
  const install = await ports.store.findInstall(subscription.installHash);
  if (install === null) return 'ignored';
  return (await startPeriod(ports, install, storeName, transaction, event.as)) === 'busy' ? 'busy' : 'ok';
}

/** A Google Play real-time developer notification, after its Pub/Sub push was authenticated. */
export interface GoogleNotification {
  packageName?: string;
  subscriptionNotification?: { notificationType?: number; purchaseToken?: string; subscriptionId?: string };
  voidedPurchaseNotification?: { purchaseToken?: string; orderId?: string; productType?: number };
  testNotification?: unknown;
}

/**
 * Google's notifications carry only a type and the purchase token; the state is read from the Play Developer API
 * (Google's advice). RENEWED, RECOVERED, RESTARTED and PURCHASED start a period that isn't in the ledger yet;
 * REVOKED ends it; EXPIRED and ON_HOLD let it lapse; a voided purchase is a refund. Others are acknowledged.
 */
export async function applyGoogleNotification(
  ports: PurchasePorts,
  notification: GoogleNotification,
  packageName: string,
): Promise<NotificationResult> {
  if (notification.packageName !== packageName) return 'ignored';
  const voided = notification.voidedPurchaseNotification;
  const token = notification.subscriptionNotification?.purchaseToken ?? voided?.purchaseToken;
  if (token === undefined || token === '') return 'ignored';
  const subscription = await ports.store.findSubscription(await ports.secrets.hash('store', `googlePlay:${token}`));
  if (subscription === null) return 'ignored';
  const verdict = await ports.googlePlay.subscription(token);
  if (!verdict.ok) {
    if (verdict.reason === 'unavailable') throw new Unavailable('googlePlay');
    return 'ignored';
  }
  const transaction = verdict.value;
  if (voided !== undefined) {
    // A refunded order of a subscription that still runs (an earlier renewal, refunded without a revoke) leaves the
    // running period alone; one that ended it ends it here too.
    return endPeriod(ports, subscription, 'refund', voided.orderId ?? token, null, transaction.active);
  }
  if (!acceptsEnvironment(ports.purchases.mode, transaction.sandbox)) return 'ignored';
  const type = notification.subscriptionNotification?.notificationType;
  const event: Event =
    type === 12
      ? { kind: 'end', as: 'revoke' }
      : type === 13 || type === 5
        ? { kind: 'end', as: 'expire' }
        : (type === 1 || type === 2 || type === 4 || type === 7) && transaction.active
          ? { kind: 'start', as: 'renewal' }
          : { kind: 'none' };
  return applyEvent(ports, subscription, 'googlePlay', transaction, event);
}
