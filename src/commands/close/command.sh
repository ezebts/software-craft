#!/bin/bash
set -euo pipefail

# shellcheck source=../../shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../shared/settings.sh"
# shellcheck source=../../shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../shared/results.sh
source "$SHARED_DIR/results.sh"

close() {
    local request="${1:-}" status ahead behind
    sc_load_dev
    cd "$DEV_WORKTREE"
    if sc_vcs_in_git_repo "$DEV_WORKTREE"; then
        status="$(sc_vcs_porcelain "$DEV_WORKTREE")"
        if [ -n "$status" ]; then
            printf 'RESULT: blocked\nON: environment\nSUMMARY:\nWorktree is dirty; commit or clean before close:\n%s\n' "$status"
            return 0
        fi
        sc_vcs_fetch_upstream "$DEV_WORKTREE"
        read -r ahead behind <<EOF
$(sc_vcs_upstream_ahead_behind "$DEV_WORKTREE")
EOF
        if [ "${ahead:-0}" != 0 ] || [ "${behind:-0}" != 0 ]; then
            printf 'RESULT: blocked\nON: environment\nSUMMARY:\nBranch is not synced with remote (ahead=%s behind=%s).\n' "$ahead" "$behind"
            return 0
        fi
        cd "$DEV_PROJECT_ROOT"
        sc_vcs_workspace_remove "$DEV_PROJECT_ROOT" "$DEV_WORKTREE"
    else
        cd "$DEV_PROJECT_ROOT"
        sc_vcs_workspace_remove "" "$DEV_WORKTREE"
    fi
    printf 'RESULT: done\nSUMMARY:\nClosed development %s. Branch retained when it was a git worktree.\n' "$DEV_KEY"
}

close "${1:-}"