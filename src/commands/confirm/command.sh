#!/bin/bash
set -euo pipefail

# shellcheck source=../../shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../shared/settings.sh"
# shellcheck source=../../shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../shared/results.sh
source "$SHARED_DIR/results.sh"
# shellcheck source=../../shared/owner.sh
source "$SHARED_DIR/owner.sh"

confirm() {
    local request="$1" block
    sc_load_dev
    block="$(sc_owner_confirm "$request")"
    sc_validate_result review "$block" || sc_die "owner reply is not a valid review RESULT"
    printf '%s\n' "$block"
}

confirm "${1:-}"
