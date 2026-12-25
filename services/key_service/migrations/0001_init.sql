-- SPDX-License-Identifier: AGPL-3.0-or-later
-- The key service's whole state (ADR-0027, docs/services/key-service.md). Every id is an HMAC-SHA-256 hash with the
-- host's pepper (INSTALL_PEPPER); dates are days or months only. No IP address, user agent or request body anywhere.

-- One row per registered install.
CREATE TABLE installs (
  install_hash TEXT PRIMARY KEY,           -- hash of the app's random install id
  platform TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  secret_hash TEXT NOT NULL,               -- hash of the install secret handed out once
  attest_key_id TEXT,                      -- App Attest key id after a verified attestation, else null
  openrouter_key_hash TEXT NOT NULL,       -- OpenRouter's id ("hash") of the install's current key
  allowance_kind TEXT NOT NULL CHECK (allowance_kind IN ('invite', 'starter')),
  created_day TEXT NOT NULL,               -- YYYY-MM-DD (UTC)
  rotated_month TEXT,                      -- YYYY-MM of the last rotation (UTC), else null
  rotations INTEGER NOT NULL DEFAULT 0,    -- rotations in rotated_month
  version INTEGER NOT NULL DEFAULT 0       -- bumped by every rotation and redemption (optimistic concurrency)
);

-- Invite codes (beta), made by scripts/make_invites.ts; only their hashes are stored.
CREATE TABLE invites (
  code_hash TEXT PRIMARY KEY,
  allowance_usd REAL NOT NULL CHECK (allowance_usd > 0),
  monthly INTEGER NOT NULL DEFAULT 1 CHECK (monthly IN (0, 1)),
  max_uses INTEGER NOT NULL DEFAULT 3 CHECK (max_uses > 0),
  uses INTEGER NOT NULL DEFAULT 0 CHECK (uses >= 0),
  expires_day TEXT NOT NULL                -- last day the code can be redeemed, YYYY-MM-DD (UTC)
);

-- Which install redeemed which code (one family's devices share a code up to max_uses).
CREATE TABLE invite_uses (
  code_hash TEXT NOT NULL REFERENCES invites (code_hash),
  install_hash TEXT NOT NULL REFERENCES installs (install_hash),
  PRIMARY KEY (code_hash, install_hash)
);

-- Verified store purchases, renewals and refunds; written by plan 7, idempotent by transaction id.
CREATE TABLE ledger (
  transaction_id TEXT PRIMARY KEY,
  install_hash TEXT NOT NULL,
  product TEXT NOT NULL,
  kind TEXT NOT NULL,
  period_end_day TEXT,
  amount_usd REAL NOT NULL,
  at_day TEXT NOT NULL
);

-- New OpenRouter keys a day (rotations included), for the daily cap.
CREATE TABLE new_keys (
  day TEXT PRIMARY KEY,                    -- YYYY-MM-DD (UTC)
  count INTEGER NOT NULL DEFAULT 0
);

-- App Attest and Play Integrity one-time challenges, deleted when used or expired (5 minutes).
CREATE TABLE challenges (
  challenge TEXT PRIMARY KEY,
  expires_at INTEGER NOT NULL              -- seconds since the epoch
);
