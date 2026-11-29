#!/bin/bash
# Parallel implement scheduler: always emits a RESULT; non-zero coder does not kill the step.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/assert.sh
source "$ROOT/tests/shared/assert.sh"
# shellcheck source=../shared/repo.sh
source "$ROOT/tests/shared/repo.sh"
# shellcheck source=../../src/shared/settings.sh
source "$ROOT/src/shared/settings.sh"
# shellcheck source=../../src/shared/results.sh
source "$SHARED_DIR/results.sh"
# shellcheck source=../../src/shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../src/shared/agents.sh
source "$SHARED_DIR/agents.sh"
# shellcheck source=../../src/shared/tasks.sh
source "$SHARED_DIR/tasks.sh"
# shellcheck source=../../src/shared/implement_schedule.sh
source "$SHARED_DIR/implement_schedule.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

export DATA_DIR="$TMP/data"
make_project "$TMP/project"

setup_dev() {
    local ref="$1"
    project_id="$(sc_project_id "$PROJECT_ROOT")"
    DEV_WORKTREE="$(sc_worktree_path "$project_id" "$ref")"
    export DEV_KEY="$(sc_dev_key "$project_id" "$ref")" \
        DEV_PROJECT_ROOT="$PROJECT_ROOT" DEV_REF="$ref" \
        DEV_SESSION=sc-parallel-smoke DEV_OWNER=o DEV_BACKEND=fake \
        DEV_WORKTREE="$DEV_WORKTREE"
    export DEV_DIR="$(sc_dev_state_dir "$DEV_WORKTREE")"
    if [ -d "$DEV_WORKTREE" ]; then
        sc_vcs_workspace_remove "$PROJECT_ROOT" "$DEV_WORKTREE" 2>/dev/null || rm -rf "$DEV_WORKTREE"
    fi
    sc_dev_create_worktree
    export DEV_DIR="$(sc_dev_state_dir "$DEV_WORKTREE")"
    mkdir -p "$DEV_DIR"
    sc_dev_link_tool_dir
    mkdir -p "$DEV_WORKTREE/openspec/changes/$DEV_REF"
    cat >"$DEV_WORKTREE/openspec/changes/$DEV_REF/tasks.graph" <<'EOF'
t1 | | src/a.txt
t2 | | src/b.txt
EOF
}

export HARNESS_CODER_LIMIT=1
FAKE_RESULTS="$TMP/fake-results.txt"
export SC_FAKE_RESULTS="$FAKE_RESULTS"

setup_dev parallel-done
cat >"$FAKE_RESULTS" <<'EOF'
RESULT: done
SUMMARY:
task t1 ok
---
RESULT: done
SUMMARY:
task t2 ok
EOF

out="$(sc_implement_parallel "parallel smoke")"
block="$(sc_result_from_text "$out")"
assert_eq "$(sc_result_status "$block")" done "parallel success"

unset SC_FAKE_EXIT_TASK_ID
setup_dev parallel-fail
printf 'RESULT: done\nSUMMARY:\nt1 ok\n' >"$FAKE_RESULTS"
export SC_FAKE_EXIT_TASK_ID=t2

rc=0
set +e
out="$(sc_implement_parallel "parallel smoke fail")"
rc=$?
set -e
[ "$rc" -eq 0 ] || fail "sc_implement_parallel must exit 0 (RESULT carries failure), got exit $rc"
block="$(sc_result_from_text "$out")"
assert_eq "$(sc_result_status "$block")" failed "parallel coder exit"

printf 'ok: test_implement_schedule\n'