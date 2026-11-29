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

reply() {
    local key="${1:-}" arg="${2:-}" file_arg="${3:-}" block kind channel dest request_id
    [ -n "$key" ] || sc_die "usage: sc-reply <dev> <request-id> <file> | sc-reply <dev> --cancel"
    export SC_DEV="$key"
    sc_load_dev

    if [ "$arg" = --cancel ]; then
        if tmux has-session -t "$DEV_SESSION" 2>/dev/null; then
            tmux kill-session -t "$DEV_SESSION"
        fi
        printf 'cancelled %s (worktree and branch kept)\n' "$DEV_KEY"
        channel="$(sc_owner_channel)"
        tmux wait-for -S "$channel" 2>/dev/null || true
        return 0
    fi

    request_id="$arg"
    case "$request_id" in
        */* | *[!A-Za-z0-9_-]*) sc_die "invalid request id '$request_id'" ;;
    esac
    [ -n "$file_arg" ] && [ -f "$file_arg" ] || sc_die "usage: sc-reply <dev> <request-id> <file> | sc-reply <dev> --cancel"
    dest="$(sc_owner_reply_path "$request_id")"
    [ ! -f "$dest" ] || sc_die "reply already exists for request $request_id"
    block="$(cat "$file_arg")"
    # Infer kind from the reply body; default to review.
    kind=review
    if printf '%s\n' "$block" | grep -Eq '^RESULT:[[:space:]]*(done|blocked)'; then
        if ! printf '%s\n' "$block" | grep -Eq '^RESULT:[[:space:]]*(approve|request_changes)'; then
            kind=work
        fi
    fi
    sc_validate_result "$kind" "$block" || sc_die "invalid RESULT block for kind $kind"
    mkdir -p "$DEV_DIR/replies"
    printf '%s\n' "$block" >"$dest"
    channel="$(sc_owner_channel)"
    tmux wait-for -S "$channel"
    printf 'replied to %s (%s)\n' "$DEV_KEY" "$dest"
}

reply "${1:-}" "${2:-}" "${3:-}"