#!/bin/bash
# RESULT parsing and backends/fake/adapter.sh.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/assert.sh
source "$ROOT/tests/shared/assert.sh"
# shellcheck source=../../src/shared/settings.sh
source "$ROOT/src/shared/settings.sh"
# shellcheck source=../../src/shared/results.sh
source "$SHARED_DIR/results.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

UNIT_FAKE="$TMP/unit-fake.txt"
cat >"$UNIT_FAKE" <<'EOF'
RESULT: done
SUMMARY:
Designed change.
EOF

block="$(printf 'RESULT: blocked\nON: design\nSUMMARY:\nNeed clearer API.\n')"
assert_eq "$(sc_result_status "$block")" blocked "blocked status"
assert_eq "$(sc_result_on "$block")" design "blocked on"
sc_validate_result work "$block" >/dev/null
sc_validate_result review "$block" >/dev/null

bad="$(printf 'RESULT: approve\nSUMMARY:\nok\n')"
if sc_validate_result work "$bad" >/dev/null 2>&1; then
    fail "expected work to reject approve"
fi

out="$(SC_FAKE_RESULTS="$UNIT_FAKE" "$BACKENDS_DIR/fake/adapter.sh" run --model x --system /dev/null --task /dev/null)"
assert_contains "$out" 'RESULT: done' "fake adapter"

printf 'ok: test_results\n'