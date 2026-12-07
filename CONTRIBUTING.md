# Contributing to Kritzel-Theater

Thank you for helping! This page explains how to contribute and how the Contributor License Agreement (CLA) works.
Everyone taking part follows our [Code of Conduct](CODE_OF_CONDUCT.md).

## Contributor License Agreement

Before we can merge your first pull request, you sign our CLA once. It applies to all your later contributions too.

- **Individuals:** sign the [Individual CLA](cla/individual.md). When you open your first pull request, a bot asks you
  to sign. Reply in the pull request with exactly this comment:

  > I have read the CLA Document and I hereby sign the CLA

  The bot records your GitHub username, the time and the pull request in this repository (branch `cla-signatures`).
  Comment `recheck` if the check doesn't update.
- **Companies:** if you contribute on behalf of your employer or another legal entity, the entity signs the
  [Entity CLA](cla/entity.md). Send the signed agreement (PDF) to hello@kritzeltheater.app and tell us the GitHub
  accounts that contribute for it; we add them to the CLA allowlist.

You keep the copyright in your contribution. The CLA gives us a broad, non-exclusive licence to use it, governed by
German law.

**Why a CLA?** We hold all rights so we can publish builds in app stores whose terms conflict with the AGPL, and
possibly offer commercial licences in the future. We intend to keep developing Kritzel-Theater as open source under
AGPL-3.0-or-later. This is a statement of intent, not a commitment; your rights and ours are defined solely by the CLA.

## Before you start

- For anything bigger than a small fix, open an issue first so we can agree on the approach.
- Read the [architecture](docs/architecture/architecture.md). The code is split into modules under `lib/features/`;
  each module is used only through its public file `lib/features/<module>/<module>.dart`.
- Kids' privacy is a hard rule: drawings stay on the device, and only `lib/features/ai_access/` may talk to the network.

## Pull requests

- **Commits** follow [Conventional Commits](https://www.conventionalcommits.org/) in English:
  `type(scope): description`, for example `feat(theater): add bounce animation`.
  Types: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `ci`, `build`.
  Scopes: `ai_access`, `drawings`, `stories`, `story_script`, `theater`, `app`, `core`, `docs`, `ci`, `deps`.
- **Every source file** starts with `// SPDX-License-Identifier: AGPL-3.0-or-later`.
- **New dependencies** must have a permissive licence (MIT, BSD, Apache-2.0, Zlib, ISC) or MPL-2.0 (checked by
  `scripts/check_licenses.sh`) and must not need Google Play Services or Firebase.
- **User-facing text** goes into `lib/core/l10n/app_en.arb` and `app_de.arb`, never directly into widgets.
- **UI changes** work on phones and tablets, portrait and landscape.
- **Checks** pass locally before you push (see the README): format, analyze, tests, boundary check, SPDX check.

## Questions

Open an issue, or write to hello@kritzeltheater.app.
