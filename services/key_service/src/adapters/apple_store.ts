// SPDX-License-Identifier: AGPL-3.0-or-later
// The AppStoreVerifier port: StoreKit 2's signed transactions and App Store Server Notifications V2 are JWS (ES256)
// whose x5c header carries the signing chain (leaf ← Apple's WWDR intermediate ← Apple Root CA - G3). Checked
// locally, as Apple's App Store Server Library does: the chain to the root from config (APPLE_ROOT_CA), Apple's
// marker extensions on the leaf and the intermediate, each certificate valid now, the JWS signature with the leaf's
// key, then the bundle id. No call to Apple and no App Store Server API key are needed. Never called with a real
// payload in tests: a test chain signs recorded payload shapes (test/support/store_signing.ts).
import type { AppStoreVerifier, AppleNotification, StoreTransaction, StoreVerdict } from '../ports.ts';
import { fromBase64 } from './bytes.ts';
import { isCa, parseCertificate, pemToDer, signedBy, validAt } from './x509.ts';
import type { Certificate } from './x509.ts';
import { dayOf } from '../domain/rules.ts';

export interface AppleStoreConfig {
  /** The app's bundle id, e.g. "app.kritzeltheater.kritzelTheater". */
  bundleId: string;
  /** Apple Root CA - G3 as PEM; empty means not configured (every payload is "unavailable"). */
  rootPem: string;
}

/** Apple's marker extensions: the App Store receipt signing leaf and the WWDR intermediate. */
const LEAF_OID = '1.2.840.113635.100.6.11.1';
const INTERMEDIATE_OID = '1.2.840.113635.100.6.2.1';

interface TransactionPayload {
  transactionId?: unknown;
  originalTransactionId?: unknown;
  bundleId?: unknown;
  productId?: unknown;
  type?: unknown;
  expiresDate?: unknown;
  revocationDate?: unknown;
  environment?: unknown;
}

interface NotificationPayload {
  notificationType?: unknown;
  subtype?: unknown;
  data?: { bundleId?: unknown; environment?: unknown; signedTransactionInfo?: unknown };
}

class Invalid extends Error {}

export class AppleStoreVerifier implements AppStoreVerifier {
  private readonly config: AppleStoreConfig;
  private readonly now: () => Date;

  constructor(config: AppleStoreConfig, now: () => Date = () => new Date()) {
    this.config = config;
    this.now = now;
  }

  async transaction(signedTransaction: string): Promise<StoreVerdict<StoreTransaction>> {
    return this.checked(async (root) => this.readTransaction(root, signedTransaction));
  }

  async notification(signedPayload: string): Promise<StoreVerdict<AppleNotification>> {
    return this.checked(async (root) => {
      const payload = (await this.verifiedPayload(root, signedPayload)) as NotificationPayload;
      if (typeof payload.notificationType !== 'string' || typeof payload.data !== 'object' || payload.data === null) throw new Invalid();
      if (payload.data.bundleId !== this.config.bundleId) throw new Invalid();
      const signedInfo = payload.data.signedTransactionInfo;
      const transaction = typeof signedInfo === 'string' ? await this.readTransaction(root, signedInfo) : null;
      return {
        type: payload.notificationType,
        subtype: typeof payload.subtype === 'string' ? payload.subtype : null,
        sandbox: payload.data.environment !== 'Production',
        transaction,
      };
    });
  }

  private async checked<T>(read: (root: Certificate) => Promise<T>): Promise<StoreVerdict<T>> {
    if (this.config.rootPem.trim() === '') return { ok: false, reason: 'unavailable' };
    let root: Certificate;
    try {
      root = parseCertificate(pemToDer(this.config.rootPem));
    } catch {
      return { ok: false, reason: 'unavailable' };
    }
    try {
      return { ok: true, value: await read(root) };
    } catch {
      return { ok: false, reason: 'invalid' };
    }
  }

  private async readTransaction(root: Certificate, jws: string): Promise<StoreTransaction> {
    const payload = (await this.verifiedPayload(root, jws)) as TransactionPayload;
    const { transactionId, originalTransactionId, bundleId, productId, type, expiresDate, revocationDate, environment } = payload;
    if (
      typeof transactionId !== 'string' ||
      typeof originalTransactionId !== 'string' ||
      typeof productId !== 'string' ||
      typeof expiresDate !== 'number' ||
      bundleId !== this.config.bundleId ||
      type !== 'Auto-Renewable Subscription'
    ) {
      throw new Invalid();
    }
    const revoked = typeof revocationDate === 'number';
    return {
      storeRef: originalTransactionId,
      periodId: transactionId,
      productId,
      sandbox: environment !== 'Production',
      periodEndDay: dayOf(new Date(expiresDate)),
      active: !revoked && expiresDate > this.now().getTime(),
      revoked,
    };
  }

  /** The JWS's payload after the chain and the signature were checked; throws otherwise. */
  private async verifiedPayload(root: Certificate, jws: string): Promise<unknown> {
    const parts = jws.split('.');
    if (parts.length !== 3) throw new Invalid();
    const [headerPart, payloadPart, signaturePart] = parts as [string, string, string];
    const header = JSON.parse(new TextDecoder().decode(fromBase64(headerPart))) as { alg?: unknown; x5c?: unknown };
    if (header.alg !== 'ES256' || !Array.isArray(header.x5c) || header.x5c.length < 2) throw new Invalid();
    const [leafB64, intermediateB64] = header.x5c as unknown[];
    if (typeof leafB64 !== 'string' || typeof intermediateB64 !== 'string') throw new Invalid();
    const leaf = parseCertificate(fromBase64(leafB64));
    const intermediate = parseCertificate(fromBase64(intermediateB64));
    const now = this.now();
    if (![leaf, intermediate, root].every((c) => validAt(c, now))) throw new Invalid();
    if (!leaf.extensions.has(LEAF_OID) || !intermediate.extensions.has(INTERMEDIATE_OID)) throw new Invalid();
    if (!isCa(intermediate) || !(await signedBy(intermediate, root)) || !(await signedBy(leaf, intermediate))) throw new Invalid();
    if (leaf.curve.name !== 'P-256') throw new Invalid();
    const key = await crypto.subtle.importKey('spki', leaf.spki, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['verify']);
    const signature = fromBase64(signaturePart);
    if (signature.length !== 64) throw new Invalid();
    const signed = new TextEncoder().encode(`${headerPart}.${payloadPart}`);
    if (!(await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, key, signature, signed))) throw new Invalid();
    return JSON.parse(new TextDecoder().decode(fromBase64(payloadPart)));
  }
}
