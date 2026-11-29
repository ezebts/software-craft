#!/bin/bash
set -euo pipefail

# shellcheck source=../../shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../shared/settings.sh"
# shellcheck source=../../shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../shared/owner.sh
source "$SHARED_DIR/owner.sh"

list_developments() {
    local key step project ref pending req request_id
    printf '%-40s %-20s %-16s %s\n' DEV PROJECT STEP PENDING
    while IFS= read -r key; do
        [ -n "$key" ] || continue
        SC_DEV="$key" sc_load_dev
        step="-"
        [ -f "$DEV_DIR/state" ] && step="$(sed -n 's/^step=//p' "$DEV_DIR/state" | head -n 1)"
        project="$(basename "$DEV_PROJECT_ROOT")"
        ref="$DEV_REF"
        pending=0
        if [ -d "$DEV_DIR/inbox" ]; then
            for req in "$DEV_DIR/inbox"/*_"$key".request; do
                [ -f "$req" ] || continue
                request_id="$(sc_owner_request_id_from_path "$req")"
                [ -f "$(sc_owner_reply_path "$request_id")" ] && continue
                pending=$((pending + 1))
            done
        fi
        [ "$pending" -eq 0 ] && pending="-"
        printf '%-40s %-20s %-16s %s\n' "$key" "$project/$ref" "$step" "$pending"
    done < <(sc_list_developments)
}

list_developments
