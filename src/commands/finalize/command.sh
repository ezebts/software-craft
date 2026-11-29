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

# Command
COMMAND_DIR="$(dirname "$(readlink -f "$0")")"
PROMPT_FILE="${HARNESS_PROMPT_FINALIZE:-$COMMAND_DIR/command.prompt}"

finalize() {
    local request="$1"
    sc_load_dev
    sc_run_agent architect work keep "$PROMPT_FILE" "$request"
}

finalize "${1:-}"
