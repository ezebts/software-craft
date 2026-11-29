#!/bin/bash
# Static checks for workflow STEPS / TRANSITIONS tables.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../../src/shared/core.sh
source "$ROOT/src/shared/core.sh"

failures=0

die_check() {
    printf 'test_workflow_graph: %s\n' "$1" >&2
    failures=$((failures + 1))
}

step_exists() {
    local want="$1" name cmd
    while read -r name cmd; do
        [ -n "$name" ] || continue
        case "$name" in \#*) continue ;; esac
        [ "$name" = "$want" ] && return 0
    done <<EOF
$STEPS
EOF
    return 1
}

command_exists() {
    [ -f "$ROOT/src/commands/$1/command.sh" ]
}

check_workflow() {
    local wf="$1" wf_name
    wf_name="$(basename "$(dirname "$wf")")"
    unset STEPS TRANSITIONS ESCALATE_STEP START_STEP || true
    export SC_WORKFLOW_SOURCE_ONLY=1
    # shellcheck disable=SC1090
    source "$wf"

    [ -n "${STEPS:-}" ] || return 0

    while read -r name cmd; do
        [ -n "$name" ] || continue
        case "$name" in \#*) continue ;; esac
        command_exists "$cmd" || die_check "$wf_name: step '$name' unknown command '$cmd'"
    done <<EOF
$STEPS
EOF

    local from_step to_key to_step
    while read -r from_step to_key to_step; do
        [ -n "$from_step" ] || continue
        case "$from_step" in \#*) continue ;; esac
        case "$to_step" in
            @end|@caller) ;;
            *)
                step_exists "$to_step" || die_check "$wf_name: transition $from_step $to_key -> unknown step '$to_step'"
                ;;
        esac
    done <<EOF
$TRANSITIONS
EOF

    while read -r name _; do
        [ -n "$name" ] || continue
        case "$name" in \#*) continue ;; esac
        if ! awk -v step="$name" '
            $1 == step && $1 !~ /^#/ { found = 1 }
            END { exit found ? 0 : 1 }
        ' <<EOF2
$TRANSITIONS
EOF2
        then
            die_check "$wf_name: step '$name' has no outgoing transitions"
        fi
    done <<EOF
$STEPS
EOF

    if [ -n "${ESCALATE_STEP:-}" ]; then
        step_exists "$ESCALATE_STEP" || die_check "$wf_name: ESCALATE_STEP '$ESCALATE_STEP' not in STEPS"
    fi
}

for wf in "$ROOT"/src/workflows/*/workflow.sh; do
    [ -f "$wf" ] || continue
    wf_name="$(basename "$(dirname "$wf")")"
    [ -x "$wf" ] || die_check "$wf_name: workflow.sh is not executable"
    grep -qE '^STEPS=' "$wf" || continue
    check_workflow "$wf"
done

if [ "$failures" -ne 0 ]; then
    printf 'test_workflow_graph: %s workflow(s) failed\n' "$failures" >&2
    exit 1
fi

printf 'ok: test_workflow_graph\n'