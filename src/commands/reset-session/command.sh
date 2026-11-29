#!/bin/bash
set -euo pipefail

# shellcheck source=../../shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../shared/settings.sh"
# shellcheck source=../../shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../shared/agents.sh
source "$SHARED_DIR/agents.sh"

reset_session() {
    local key="${1:-}" role="${2:-}"
    [ -n "$key" ] && [ -n "$role" ] || sc_die "usage: sc-reset-session <dev> <role>"
    export SC_DEV="$key"
    sc_load_dev
    sc_reset_session "$role"
    printf 'reset session for %s / %s\n' "$DEV_KEY" "$role"
}

reset_session "${1:-}" "${2:-}"
