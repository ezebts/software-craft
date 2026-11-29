#!/bin/bash
set -euo pipefail

# shellcheck source=../../shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../shared/settings.sh"
# shellcheck source=../../shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../shared/results.sh
source "$SHARED_DIR/results.sh"
# shellcheck source=../../shared/agents.sh
source "$SHARED_DIR/agents.sh"
# shellcheck source=../../shared/tasks.sh
source "$SHARED_DIR/tasks.sh"

# Command
COMMAND_DIR="$(dirname "$(readlink -f "$0")")"
PROMPT_FILE="${HARNESS_PROMPT_REVIEW:-$COMMAND_DIR/command.prompt}"

review() {
    local request="$1" block status
    sc_load_dev
    block="$(sc_run_agent qa review fresh "$PROMPT_FILE" "$request")"
    status="$(sc_result_status "$block")"
    if [ "$status" = approve ]; then
        rm -f "$DEV_DIR/rework"
        printf '%s\n' "$block"
        return 0
    fi
    if [ "$status" = request_changes ]; then
        if [ -f "$(sc_tasks_graph_path "$DEV_WORKTREE" "$DEV_REF")" ] && [ ! -s "$DEV_DIR/rework" ]; then
            sc_failed_result "QA returned request_changes but $DEV_DIR/rework is missing or empty"
            return 0
        fi
        printf '%s\n' "$block"
        return 0
    fi
    printf '%s\n' "$block"
}

review "${1:-}"