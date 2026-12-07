---
type: Decision
title: "ADR-0004: One drift database and file folder per module"
description: Each module that keeps data owns its own drift database file and folder for binary files; other modules refer to that data by id through the owner's public API.
tags: [adr, data, persistence]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T17:45:00Z }
---

# ADR-0004: One drift database and file folder per module
Status: accepted (approved by the owner, 2026-12-07)

## Context
FIRST_DRAFT.md chose drift (SQLite) for library, stories and scripts, plus files for sprites. Each piece of data needs
exactly one owner (ADR-0002). A single drift database class must list every table, which pulls all modules' tables into
one shared place and invites cross-module joins.

## Options
1. **One drift database per module** (`drawings.sqlite`, `stories.sqlite`, ...), each with its own schema version and migrations.
2. **One shared database** in `lib/core` or the app shell, with every module's tables and DAOs: one file, joins and
   transactions across modules possible, but ownership blurs and `core` would import module code.
3. Plain JSON files: no migrations, poor queries for the figure library.

## Decision
Option 1. `drawings` owns `drawings.sqlite` and `<app documents>/drawings/` (cropped drawings, sprite PNGs, masks);
`stories` owns `stories.sqlite` (script JSON, title, dates). `ai_access` keeps its key in secure storage and its settings
(consent, models) in its own small store. `lib/core` only provides the helper that locates the app's storage folders.
Other modules refer to owned data by id (`FigureRef`) and ask the owner through its barrel file.

## Consequences
- Each module migrates its own schema; tests open an in-memory database per module.
- No transactions across modules: e.g. deleting a figure doesn't touch stories. A story whose figure is gone shows a
  placeholder figure; the theater must tolerate a missing sprite.
- "Delete all data" (settings) asks each module through its public API.
- Revisit if a feature truly needs atomic changes across two owners; that usually means a boundary is wrong.
