// SPDX-License-Identifier: AGPL-3.0-or-later
// The service's only log line (privacy, ADR-0027): the route template (never the path with an install id), the status
// and a duration. No IP address, header, body, key, secret or code is ever passed here; a source test keeps every
// other `console` call out of src/. With observability off, the line is seen only in a live `wrangler tail`.

export function logRequest(route: string, status: number, durationMs: number): void {
  console.log(JSON.stringify({ route, status, ms: Math.round(durationMs) }));
}
