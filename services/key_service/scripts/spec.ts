// SPDX-License-Identifier: AGPL-3.0-or-later
// Writes openapi.json from the routes in src/app.ts (CLAUDE.md, "API contracts"). CI runs it and fails when the
// committed file differs. Run: npm run spec
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { openApiDocument } from '../src/app.ts';

const target = join(import.meta.dirname, '..', 'openapi.json');
writeFileSync(target, `${JSON.stringify(openApiDocument(), null, 2)}\n`);
console.log(`wrote ${target}`);
