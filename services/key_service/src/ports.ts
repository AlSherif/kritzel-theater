// SPDX-License-Identifier: AGPL-3.0-or-later
// The key service's ports (ADR-0027): every outside system behind an interface, with a real adapter in src/adapters/
// and a fake in test/fakes.ts. The use cases in src/domain/ depend only on these.
import type { AllowanceKind, Install, Invite, Reset } from './domain/rules.ts';

export interface Clock {
  now(): Date;
}

/** Thrown by an adapter when its outside system can't be reached or answers with an error; maps to 503. */
export class Unavailable extends Error {
  constructor(what: string, options?: { cause?: unknown }) {
    super(`${what} unavailable`, options);
    this.name = 'Unavailable';
  }
}

/** OpenRouter's management API: one key per install, with a limit and the project's guardrail. */
export interface KeyProvisioner {
  /** Creates a key and assigns the guardrail; on any failure nothing stays behind. Returns the key once. */
  create(request: { name: string; limitUsd: number; reset: Reset }): Promise<{ key: string; hash: string }>;
  /** The key's limit, what is left of it and its total usage (USD), or null when the key no longer exists. */
  limitOf(hash: string): Promise<{ limitUsd: number; remainingUsd: number; usageUsd: number; reset: Reset } | null>;
  setLimit(hash: string, limit: { limitUsd: number; reset: Reset }): Promise<void>;
  /** Deletes the key; a key that is already gone counts as deleted. */
  delete(hash: string): Promise<void>;
}

export type Verdict = { ok: true } | { ok: false; reason: 'invalid' | 'unavailable' };

/** Apple App Attest: verifies an attestation object locally against Apple's root (no call to Apple). */
export interface AppAttestVerifier {
  verify(attestation: { keyId: string; attestationObject: string; challenge: string }): Promise<Verdict>;
}

/** Google Play Integrity: decodes a token through Google's API and checks its verdicts. */
export interface PlayIntegrityVerifier {
  /** On success, the nonce the app put into the request (one of the service's challenges). */
  verify(token: string): Promise<({ ok: true; nonce: string }) | { ok: false; reason: 'invalid' | 'unavailable' }>;
}

/** Keyed hashes and random values (the pepper lives in the adapter). */
export interface Secrets {
  /** HMAC-SHA-256 of `value` with the pepper, separated by `purpose` so equal values hash apart per table. */
  hash(purpose: 'install' | 'secret' | 'invite' | 'store', value: string): Promise<string>;
  /** A fresh random value, base64url (32 bytes). */
  random(): string;
  /** Constant-time comparison of two hashes. */
  same(a: string, b: string): boolean;
}

/** A store subscription as a verifier reads it (a signed Apple transaction, Google's subscription state). */
export interface StoreTransaction {
  /** The same through every renewal: Apple's originalTransactionId, Google's purchase token. Only hashed in D1. */
  storeRef: string;
  /** This period's id: Apple's transactionId, Google's latest order id (the ledger's key). */
  periodId: string;
  productId: string;
  /** TestFlight, Xcode, Play test tracks and licence testers. */
  sandbox: boolean;
  /** The last day of the current period, YYYY-MM-DD (UTC). */
  periodEndDay: string;
  /** Within its period, neither refunded nor revoked. */
  active: boolean;
  /** Refunded or revoked (Apple's revocationDate). */
  revoked: boolean;
}

export type StoreVerdict<T> = { ok: true; value: T } | { ok: false; reason: 'invalid' | 'unavailable' };

/** An App Store Server Notification V2, verified. */
export interface AppleNotification {
  type: string;
  subtype: string | null;
  sandbox: boolean;
  /** The notification's signed transaction, verified the same way; null when it carries none. */
  transaction: StoreTransaction | null;
}

/** Apple's signed transactions and notifications (JWS with an x5c chain to Apple's root; checked locally). */
export interface AppStoreVerifier {
  transaction(signedTransaction: string): Promise<StoreVerdict<StoreTransaction>>;
  notification(signedPayload: string): Promise<StoreVerdict<AppleNotification>>;
}

/** Google Play's subscription state (Play Developer API purchases.subscriptionsv2.get). */
export interface GooglePlayVerifier {
  subscription(purchaseToken: string): Promise<StoreVerdict<StoreTransaction>>;
}

/** The OIDC token of a Pub/Sub push (Google Play's real-time developer notifications). */
export interface PushAuthenticator {
  verify(authorization: string | null): Promise<Verdict>;
}

export interface Subscription {
  storeRefHash: string;
  installHash: string;
  store: 'appStore' | 'googlePlay';
  product: string;
  sandbox: boolean;
  state: 'active' | 'ended';
  periodEndDay: string;
  allowanceUsd: number;
}

export interface LedgerEntry {
  /** Hash of the event's id (idempotency): e.g. `period:<transaction id>`, `refund:<transaction id>`. */
  idHash: string;
  kind: 'purchase' | 'renewal' | 'refund' | 'revoke' | 'expire' | 'transfer';
  product: string;
  periodEndDay: string | null;
  amountUsd: number;
  day: string;
}

/** One verified purchase event: its ledger row, the subscription's new state and the install's, in one transaction. */
export interface PeriodEntry {
  installHash: string;
  version: number;
  ledger: LedgerEntry;
  subscription: Subscription;
  allowanceKind: AllowanceKind;
  /** The held allowance of a key-less install; undefined keeps it as it is. */
  held?: { heldUsd: number | null; heldUntilDay: string | null };
  /** Another install whose held allowance this entry moves away (a restore on a new device): forgotten there. */
  releaseHeldOf?: string;
}

export interface NewInstall {
  install: Install;
  /** The invite code redeemed with the registration, if any (its use was reserved before). */
  inviteCodeHash: string | null;
}

/** D1. Reservations are atomic so concurrent requests can't pass a cap; a failed registration releases them. */
export interface Store {
  findInstall(installHash: string): Promise<Install | null>;
  findInvite(codeHash: string): Promise<Invite | null>;
  /** The codes an install redeemed. */
  invitesOf(installHash: string): Promise<Invite[]>;
  hasRedeemed(codeHash: string, installHash: string): Promise<boolean>;

  /** Counts one new key on `day` unless `max` keys were made that day; false when the cap is reached. */
  reserveNewKey(day: string, max: number): Promise<boolean>;
  releaseNewKey(day: string): Promise<void>;
  /** Counts one use of a code that is neither used up nor expired on `today`; false otherwise. */
  reserveInviteUse(codeHash: string, today: string): Promise<boolean>;
  releaseInviteUse(codeHash: string): Promise<void>;

  /** Writes a new install (and its invite use) in one transaction. */
  saveNewInstall(entry: NewInstall): Promise<void>;
  /**
   * Points an install at its new key and counts the rotation, only if the install is still at `version`; false when
   * another rotation or redemption came first.
   */
  saveRotation(
    installHash: string,
    version: number,
    keyHash: string,
    rotation: { rotatedMonth: string; rotations: number },
    day: string,
  ): Promise<boolean>;
  /**
   * Gives a key-less install a key again (a reconnect), clearing what was held and starting the usage mark on `day`,
   * only if the install is still at `version`.
   */
  saveKeyRestored(
    installHash: string,
    version: number,
    keyHash: string,
    day: string,
    rotation: { rotatedMonth: string; rotations: number } | null,
    refillDay: string | null,
  ): Promise<boolean>;
  /** Installs with a key whose refill day (see `refillDayOf`) is before `today`, at most `limit`. */
  pendingRefills(today: string, limit: number): Promise<Install[]>;
  /** Forgets the install's refill day if it is still at `version`. */
  saveRefilled(installHash: string, version: number): Promise<boolean>;
  /** Forgets the install's key and keeps what was left of the allowance, only if the install is still at `version`. */
  saveKeyDeleted(installHash: string, version: number, held: { heldUsd: number | null; heldUntilDay: string | null }): Promise<boolean>;
  /**
   * Records a redeemed code and the install's allowance kind in one transaction, only if the install is still at
   * `version` and hasn't recorded this code yet; false otherwise.
   */
  saveRedemption(installHash: string, version: number, codeHash: string): Promise<boolean>;

  /** Installs with a key whose usage mark is from `cutoffDay` or earlier, oldest first, at most `limit`. */
  staleMarks(cutoffDay: string, limit: number): Promise<Install[]>;
  /** Moves the usage mark (the key was used since). */
  saveMark(installHash: string, usageUsd: number, day: string): Promise<void>;

  findSubscription(storeRefHash: string): Promise<Subscription | null>;
  /** The install's subscription that is active on `today`, if any. */
  activeSubscriptionOf(installHash: string, today: string): Promise<Subscription | null>;
  hasLedger(idHash: string): Promise<boolean>;
  /**
   * Writes the ledger row, the subscription and the install's allowance in one transaction, only if the install is
   * still at `version` and the ledger row is new; false otherwise (nothing written).
   */
  savePeriod(entry: PeriodEntry): Promise<boolean>;

  /** Keeps a challenge until `expiresAt` and deletes the ones expired at `now` (seconds). */
  saveChallenge(challenge: string, expiresAt: number, now: number): Promise<void>;
  /** Deletes the challenge and says whether it existed and was still valid at `now` (seconds). */
  consumeChallenge(challenge: string, now: number): Promise<boolean>;
}
