#!/bin/bash
# Agent step wait: timeout diagnostics and reading RESULT from a growing log.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/assert.sh
source "$ROOT/tests/shared/assert.sh"
# shellcheck source=../shared/scene.sh
source "$ROOT/tests/shared/scene.sh"

bootstrap
init_dev agent-timeout

export HARNESS_AGENT_TIMEOUT_SECONDS=2
export HARNESS_SOFTWARE_ARCHITECT=fake/a
unset SC_FAKE_RESULTS

mkdir -p "$TMP/backends/fake"
cp "$ROOT/tests/shared/hanging-adapter.sh" "$TMP/backends/fake/adapter.sh"
chmod +x "$TMP/backends/fake/adapter.sh"
printf '60\n' >"$TMP/backends/fake/hang.seconds"
rm -f "$TMP/backends/fake/hang.result"
export BACKENDS_DIR="$TMP/backends"

prompt="$ROOT/src/agents/architect/agent.prompt"
block="$(sc_run_agent architect work fresh "$prompt" "smoke timeout")"
assert_eq "$(sc_result_status "$block")" failed "timeout status"
assert_contains "$block" 'steps/' "timeout SUMMARY mentions step log path"

printf 'RESULT: done\nSUMMARY:\nfrom hung fake\n' >"$TMP/backends/fake/hang.result"

block="$(sc_run_agent architect work fresh "$prompt" "smoke log accept")"
assert_eq "$(sc_result_status "$block")" done "log accept"

printf 'ok: test_agent_timeout\n'