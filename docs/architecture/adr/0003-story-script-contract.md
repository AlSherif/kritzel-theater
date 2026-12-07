---
type: Decision
title: "ADR-0003: Schema-first, versioned story script owned by story_script"
description: The story script is a versioned JSON format whose hand-written JSON Schema is the source of truth, owned and validated by the pure story_script module.
tags: [adr, contract, story-script]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T17:45:00Z }
---

# ADR-0003: Schema-first, versioned story script owned by `story_script`
Status: proposed (2026-12-07)

## Context
The script is written by an LLM, edited by families, played by the theater, saved by `stories` and shared between
devices as `.story` files (FIRST_DRAFT.md, decision 3). An LLM needs a JSON Schema for structured output; the theater
must never crash on bad input; old stories and shared files must keep working after format changes.

## Options
1. **Schema-first:** a hand-written JSON Schema per version is the source of truth; the Dart model and parser are
   tested against it with fixtures.
2. **Code-first:** generate the schema from Dart classes (e.g. json_serializable + a schema generator); fewer files,
   but generator support for JSON Schema in Dart is thin and the LLM-facing schema becomes a side effect.
3. **No schema:** parse loosely in Dart; no structured LLM output, no contract for `.story` files.

## Decision
Option 1. The `story_script` module (pure Dart, no Flutter) owns:
- `story_script.v<N>.schema.json` (sent to the LLM as the response schema, and the contract of `.story` files),
- the Dart model, parse/serialize, validation (schema plus rules the schema can't express, such as the caps from Q8 and
  references to cast members that exist), and migrations from every older version to the current one,
- good, bad and old-version fixtures in `test/`.
Every format change bumps the version, updates schema, model and fixtures together, and adds a migration. The theater
and `stories` only ever handle a validated, current-version script.

## Consequences
- One place decides what a valid story is; LLM output, edits and imports all go through it (quality goal 2).
- Schema and Dart model are kept in step by tests, not by a generator: a little duplication, checked on every run.
- `.story` bundles stay importable across app versions as long as migrations exist.
