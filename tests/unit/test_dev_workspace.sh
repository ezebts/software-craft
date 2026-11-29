#!/bin/bash
# dev.sh and openspec.sh helper coverage.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/assert.sh
source "$ROOT/tests/shared/assert.sh"
# shellcheck source=../shared/repo.sh
source "$ROOT/tests/shared/repo.sh"
# shellcheck source=../../src/shared/settings.sh
source "$ROOT/src/shared/settings.sh"
# shellcheck source=../../src/shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../src/shared/openspec.sh
source "$SHARED_DIR/openspec.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

sc_validate_change_id add-dark-mode
if (
    sc_validate_change_id Bad_Id >/dev/null 2>&1
); then
    fail "expected Bad_Id to fail validation"
fi

make_project "$TMP/project"

project_id="$(sc_project_id "$PROJECT_ROOT")"
ref=test-wt
DEV_WORKTREE="$(sc_worktree_path "$project_id" "$ref")"
DEV_KEY="$(sc_dev_key "$project_id" "$ref")"
export DEV_KEY DEV_PROJECT_ROOT="$PROJECT_ROOT" \
    DEV_REF="$ref" DEV_SESSION=sc-test DEV_OWNER=o DEV_BACKEND=fake

sc_dev_create_worktree
[ -d "$DEV_WORKTREE" ]
sc_dev_link_tool_dir
sc_vcs_ignore_path "$DEV_WORKTREE" "/.sc"
DEV_DIR="$(sc_dev_state_dir "$DEV_WORKTREE")"
export DEV_DIR
mkdir -p "$DEV_DIR"
printf 'marker\n' >"$DEV_DIR/state"
[ -L "$DEV_WORKTREE/.fake" ] || [ -d "$DEV_WORKTREE/.fake" ]
grep -qxF '/.fake' "$(git -C "$DEV_WORKTREE" rev-parse --git-path info/exclude)" || fail "expected /.fake in worktree info/exclude"
grep -qxF '/.sc' "$(git -C "$DEV_WORKTREE" rev-parse --git-path info/exclude)" || fail "expected /.sc in worktree info/exclude"
! sc_vcs_is_dirty "$DEV_WORKTREE" || fail "expected clean worktree after tool dir link"

sc_vcs_workspace_remove "$PROJECT_ROOT" "$DEV_WORKTREE"
[ ! -d "$DEV_WORKTREE" ]
ref2=test-wt-2
DEV_WORKTREE="$(sc_worktree_path "$project_id" "$ref2")"
sc_vcs_workspace_create "$PROJECT_ROOT" "$DEV_WORKTREE"
[ -d "$DEV_WORKTREE" ]
! sc_vcs_is_dirty "$DEV_WORKTREE" || fail "expected clean detached worktree before edit"
printf 'dirty\n' >>"$DEV_WORKTREE/README.md"
sc_vcs_is_dirty "$DEV_WORKTREE" || fail "expected dirty after edit"
git -C "$DEV_WORKTREE" checkout -- README.md
! sc_vcs_is_dirty "$DEV_WORKTREE" || fail "expected clean after checkout"
sc_vcs_workspace_remove "$PROJECT_ROOT" "$DEV_WORKTREE"

(
    export PROJECT_ROOT="$TMP/nogit-project"
    mkdir -p "$PROJECT_ROOT"
    cd "$PROJECT_ROOT"
    printf 'only\n' >"$PROJECT_ROOT/file.txt"
    export IS_GIT_PROJECT=0
    out="$(sc_vcs_files | tr '\0' '\n' | sort | tr '\n' ' ')"
    case "$out" in
        *file.txt*) ;;
        *) fail "expected file.txt in sc_vcs_files output: $out" ;;
    esac
)

mkdir -p "$PROJECT_ROOT/openspec/changes/active-id"
sc_openspec_change_exists active-id
mkdir -p "$PROJECT_ROOT/openspec/changes/archive/2026/archived-id"
sc_openspec_change_exists archived-id
if sc_openspec_change_exists missing-id; then
    fail "expected missing-id to not exist"
fi

printf 'ok: test_dev_workspace\n'