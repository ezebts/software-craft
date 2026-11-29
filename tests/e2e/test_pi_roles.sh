#!/bin/bash
# Real pi e2e: assemble per-role system prompts (with Ponytail) and get a RESULT from each role.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
APP="${SOFTWARE_CRAFT_APP:-$HOME/.local/share/software-craft/app}"

if ! command -v pi >/dev/null 2>&1; then
    printf 'e2e/test_pi_roles: pi is not in PATH\n' >&2
    exit 1
fi
if ! pi auth check --provider deepseek >/dev/null 2>&1; then
    printf 'e2e/test_pi_roles: deepseek is not authenticated (pi auth login --provider deepseek)\n' >&2
    exit 1
fi

if [ -d "$APP/src/shared" ]; then
    CRAFT="$APP"
else
    CRAFT="$ROOT"
fi

# shellcheck source=/dev/null
source "$CRAFT/src/shared/settings.sh"
# shellcheck source=/dev/null
source "$SHARED_DIR/agents.sh"
# shellcheck source=/dev/null
source "$SHARED_DIR/results.sh"

MODEL="${E2E_PI_MODEL:-deepseek/deepseek-v4-pro}"
ADAPTER="$CRAFT/backends/pi/adapter.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/project"
cd "$TMP/project"
git init -q
git config user.email "e2e@example.com"
git config user.name "E2E"
printf 'hello\n' >README.md
git add README.md
git commit -q -m "init"

export PROJECT_ROOT="$TMP/project"
export PROJECT_BACKEND=pi
export DATA_DIR="$TMP/data"
mkdir -p "$DATA_DIR"

assert_result() {
    local role="$1" block="$2" status
    status="$(sc_result_status "$block")"
    case "$status" in
        done|approve|request_changes|blocked) ;;
        *)
            printf 'e2e/test_pi_roles: %s expected a valid RESULT status, got %s\n%s\n' "$role" "$status" "$block" >&2
            exit 1
            ;;
    esac
}

run_role() {
    local role="$1" task_body="$2" system task out
    system="$TMP/$role.system"
    task="$TMP/$role.task"
    sc_write_role_system_prompt "$role" >"$system"
    case "$role" in
        architect|coder)
            grep -q 'name: ponytail' "$system" || {
                printf 'e2e/test_pi_roles: %s system prompt missing ponytail\n' "$role" >&2
                exit 1
            }
            ;;
        qa)
            grep -q 'name: ponytail-review' "$system" || {
                printf 'e2e/test_pi_roles: qa system prompt missing ponytail-review\n' >&2
                exit 1
            }
            ;;
    esac
    printf '%s\n' "$task_body" >"$task"
    out="$("$ADAPTER" run --model "$MODEL" --system "$system" --task "$task" 2>"$TMP/$role.err" || true)"
    printf '%s\n' "$out" >"$TMP/$role.out"
    block="$(sc_result_from_text "$out")"
    if [ -z "$block" ]; then
        printf 'e2e/test_pi_roles: %s produced no RESULT block\nstdout:\n%s\nstderr:\n%s\n' \
            "$role" "$out" "$(cat "$TMP/$role.err")" >&2
        exit 1
    fi
    assert_result "$role" "$block"
    printf 'e2e/test_pi_roles: %s ok (%s)\n' "$role" "$(sc_result_status "$block")"
}

run_role architect 'Do not design anything. Reply only with:

RESULT: done
SUMMARY:
smoke architect with ponytail assembled

Nothing after the RESULT block.'

run_role coder 'Do not change files. Reply only with:

RESULT: done
SUMMARY:
smoke coder with ponytail assembled

Nothing after the RESULT block.'

run_role qa 'Do not run tools. Treat this as a clean review. Reply only with:

RESULT: approve
SUMMARY:
smoke qa with ponytail-review assembled

Nothing after the RESULT block.'

printf 'e2e/test_pi_roles: all roles ok (model %s, craft %s)\n' "$MODEL" "$CRAFT"