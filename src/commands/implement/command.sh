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
# shellcheck source=../../shared/implement_schedule.sh
source "$SHARED_DIR/implement_schedule.sh"

# Command
COMMAND_DIR="$(dirname "$(readlink -f "$0")")"
PROMPT_FILE="${HARNESS_PROMPT_IMPLEMENT:-$COMMAND_DIR/command.prompt}"

implement() {
    local request="$1" graph
    sc_load_dev
    graph="$(sc_tasks_graph_path "$DEV_WORKTREE" "$DEV_REF")"
    if [ -f "$graph" ]; then
        sc_implement_parallel "$request" || sc_failed_result "parallel implement aborted without RESULT"
        return 0
    fi
    sc_run_agent coder work keep "$PROMPT_FILE" "$request"
}

implement "${1:-}"