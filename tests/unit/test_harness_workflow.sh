#!/bin/bash
# HARNESS_WORKFLOW default and validation.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/assert.sh
source "$ROOT/tests/shared/assert.sh"
# shellcheck source=../../src/shared/settings.sh
source "$ROOT/src/shared/settings.sh"
# shellcheck source=../../backends/shared/workflows.sh
source "$BACKENDS_DIR/shared/workflows.sh"

assert_eq "$(sc_effective_harness_workflow)" spec-driven-implementation "default workflow"

sc_validate_harness_workflow

if (
    HARNESS_WORKFLOW=not-a-real-workflow
    export HARNESS_WORKFLOW
    sc_validate_harness_workflow
) 2>/dev/null; then
    fail "expected validate to fail for unknown workflow"
fi

printf 'ok: test_harness_workflow\n'