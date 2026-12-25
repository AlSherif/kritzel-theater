#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Generates the app's client of the Kritzel AI key service (plan kritzel-ai-provider, CLAUDE.md "API contracts")
# from the committed spec services/key_service/openapi.json with openapi-generator's `dart` generator (plain
# package:http, no dio or built_value), into lib/features/ai_access/kritzel_ai/data/key_service_api/. Only the
# generator's lib/ is kept (no docs, tests or pubspec); each file gets the SPDX header and is formatted. The tool is
# Apache-2.0, run through npx (Node) at pinned versions and needs Java. CI runs this and fails on a diff.
# Usage: scripts/generate_key_service_client.sh
set -euo pipefail

CLI_VERSION="2.45.0"        # @openapitools/openapi-generator-cli (the npm wrapper)
GENERATOR_VERSION="7.29.0"  # openapi-generator itself (the jar the wrapper downloads)

root="$(cd "$(dirname "$0")/.." && pwd)"
spec="${root}/services/key_service/openapi.json"
out="${root}/lib/features/ai_access/kritzel_ai/data/key_service_api"
work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT

cat >"${work}/openapitools.json" <<JSON
{ "spaces": 2, "generator-cli": { "version": "${GENERATOR_VERSION}" } }
JSON

(
  cd "${work}"
  npx --yes "@openapitools/openapi-generator-cli@${CLI_VERSION}" generate \
    --generator-name dart \
    --input-spec "${spec}" \
    --output "${work}/out" \
    --additional-properties=pubName=key_service_api,pubLibrary=key_service_api \
    --global-property=apiDocs=false,modelDocs=false,apiTests=false,modelTests=false \
    >"${work}/generator.log" 2>&1 || { cat "${work}/generator.log" >&2; exit 1; }
)

rm -rf "${out}"
mkdir -p "${out}"
cp -R "${work}/out/lib/." "${out}/"
while IFS= read -r -d '' file; do
  { echo '// SPDX-License-Identifier: AGPL-3.0-or-later'; cat "${file}"; } >"${file}.tmp"
  mv "${file}.tmp" "${file}"
done < <(find "${out}" -name '*.dart' -print0)
dart format "${out}" >/dev/null
echo "generated $(find "${out}" -name '*.dart' | wc -l | tr -d ' ') files in ${out#"${root}"/}"
