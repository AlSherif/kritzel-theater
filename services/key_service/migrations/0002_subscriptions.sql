-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Plan subscription: store subscriptions, keys deleted on a disconnect (keeping what was left of the allowance) and
-- the clean-up of unused keys. Still only hashes, days, amounts and counters: no IP address, user agent or body.

-- installs is rebuilt: an install can be key-less now (openrouter_key_hash null), has the allowance kind
-- 'subscription', keeps what was left when its key was deleted, and a usage mark for the clean-up.
PRAGMA defer_foreign_keys = true;

CREATE TABLE installs_next (
  install_hash TEXT PRIMARY KEY,           -- hash of the app's random install id
  platform TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  secret_hash TEXT NOT NULL,               -- hash of the install secret handed out once
  attest_key_id TEXT,                      -- App Attest key id after a verified attestation, else null
  openrouter_key_hash TEXT,                -- OpenRouter's id ("hash") of the current key; null after a disconnect or the clean-up
  allowance_kind TEXT NOT NULL CHECK (allowance_kind IN ('invite', 'starter', 'subscription')),
  created_day TEXT NOT NULL,               -- YYYY-MM-DD (UTC)
  rotated_month TEXT,                      -- YYYY-MM of the last rotation (UTC), else null
  rotations INTEGER NOT NULL DEFAULT 0,    -- rotations in rotated_month
  version INTEGER NOT NULL DEFAULT 0,      -- bumped by every change of key or allowance (optimistic concurrency)
  held_usd REAL CHECK (held_usd IS NULL OR held_usd >= 0), -- left of the allowance when the key was deleted
  held_until_day TEXT,                     -- last day held_usd counts (period or month end); null: until spent
  usage_mark REAL NOT NULL DEFAULT 0,      -- the key's total usage when last seen changing (USD)
  usage_mark_day TEXT NOT NULL             -- YYYY-MM-DD of usage_mark; a key unchanged for 60 days is deleted
);

INSERT INTO installs_next (install_hash, platform, secret_hash, attest_key_id, openrouter_key_hash, allowance_kind,
  created_day, rotated_month, rotations, version, usage_mark, usage_mark_day)
SELECT install_hash, platform, secret_hash, attest_key_id, openrouter_key_hash, allowance_kind,
  created_day, rotated_month, rotations, version, 0, created_day
FROM installs;

DROP TABLE installs;
ALTER TABLE installs_next RENAME TO installs;

CREATE INDEX installs_usage_mark ON installs (usage_mark_day) WHERE openrouter_key_hash IS NOT NULL;

-- One row per store subscription (an Apple original transaction, a Google purchase token), pointing at the install
-- that confirmed or restored it last.
CREATE TABLE subscriptions (
  store_ref_hash TEXT PRIMARY KEY,         -- hash of Apple's originalTransactionId or Google's purchase token
  install_hash TEXT NOT NULL REFERENCES installs (install_hash),
  store TEXT NOT NULL CHECK (store IN ('appStore', 'googlePlay')),
  product TEXT NOT NULL,
  sandbox INTEGER NOT NULL CHECK (sandbox IN (0, 1)),
  state TEXT NOT NULL CHECK (state IN ('active', 'ended')),
  period_end_day TEXT NOT NULL,            -- last day of the current period, YYYY-MM-DD (UTC)
  allowance_usd REAL NOT NULL              -- the current period's allowance
);

CREATE INDEX subscriptions_install ON subscriptions (install_hash);
