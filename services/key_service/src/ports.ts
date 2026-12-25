// SPDX-License-Identifier: AGPL-3.0-or-later
// The key service's ports (ADR-0027): every outside system behind an interface, with a real adapter in src/adapters/
// and a fake in test/fakes.ts. The use cases in src/domain/ depend only on these.
import type { Install, Invite, Reset } from './domain/rules.ts';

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
  /** The key's limit and what is left of it (USD), or null when the key no longer exists. */
  limitOf(hash: string): Promise<{ limitUsd: number; remainingUsd: number; reset: Reset } | null>;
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
  hash(purpose: 'install' | 'secret' | 'invite', value: string): Promise<string>;
  /** A fresh random value, base64url (32 bytes). */
  random(): string;
  /** Constant-time comparison of two hashes. */
  same(a: string, b: string): boolean;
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
  ): Promise<boolean>;
  /**
   * Records a redeemed code and the install's allowance kind in one transaction, only if the install is still at
   * `version` and hasn't recorded this code yet; false otherwise.
   */
  saveRedemption(installHash: string, version: number, codeHash: string): Promise<boolean>;

  /** Keeps a challenge until `expiresAt` and deletes the ones expired at `now` (seconds). */
  saveChallenge(challenge: string, expiresAt: number, now: number): Promise<void>;
  /** Deletes the challenge and says whether it existed and was still valid at `now` (seconds). */
  consumeChallenge(challenge: string, now: number): Promise<boolean>;
}
