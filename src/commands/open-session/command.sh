#!/bin/bash
set -euo pipefail

# shellcheck source=../../shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../shared/settings.sh"
# shellcheck source=../../shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../shared/agents.sh
source "$SHARED_DIR/agents.sh"
# shellcheck source=../../shared/owner.sh
source "$SHARED_DIR/owner.sh"

# Command
BACKEND_OVERRIDE=""

usage() {
    cat <<EOF
sc-open-session [--backend <name>] [message]
EOF
}

already_owner() {
    printf 'ALREADY_OWNER\n'
}

open_session() {
    local message="" session owner_id
    while [ $# -gt 0 ]; do
        case "$1" in
            --backend)
                BACKEND_OVERRIDE="${2:-}"
                shift 2
                ;;
            -h|--help)
                usage
                return 0
                ;;
            *)
                message="${1:-}"
                shift
                break
                ;;
        esac
    done
    if [ "${SC_ROLE:-}" = owner ]; then
        already_owner
        return 0
    fi

    sc_require_pinned tmux
    owner_id="$(sc_owner_id_for "$PROJECT_ROOT")"
    session="$(sc_owner_session "$owner_id")"
    if [ -n "$BACKEND_OVERRIDE" ]; then
        PROJECT_BACKEND="$BACKEND_OVERRIDE"
    fi
    sc_require_backend

    if tmux has-session -t "$session" 2>/dev/null; then
        if [ -n "$message" ]; then
            sc_owner_nudge_enqueue "$owner_id" "$message"
        fi
    else
        tmux new-session -d -s "$session" -c "$PROJECT_ROOT" \
            -e "SC_ROLE=owner" \
            -e "SC_OWNER=$owner_id" \
            -e "PROJECT_BACKEND=$PROJECT_BACKEND" \
            "$(sc_shell_call sc_agent_chat owner "$message")"
    fi

    if [ -n "${TMUX:-}" ]; then
        tmux switch-client -t "$session"
        # Kill the pane that invoked /sc after the switch settles.
        if [ -n "${TMUX_PANE:-}" ]; then
            ( sleep 1; tmux kill-pane -t "$TMUX_PANE" 2>/dev/null || true ) &
        fi
        printf 'OWNER_SESSION=%s\n' "$session"
    else
        printf 'OWNER_SESSION=%s\n' "$session"
        printf 'attach with: tmux attach -t %s\n' "$session"
        if [ "${SC_OWNER_ATTACH:-}" = 1 ]; then
            exec tmux attach -t "$session"
        fi
    fi
}

open_session "$@"
