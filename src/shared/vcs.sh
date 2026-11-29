# Version control helpers. Requires project.sh globals (IS_GIT_PROJECT, PROJECT_ROOT).

sc_project_id() {
    local root="${1:-$PROJECT_ROOT}" name hash
    name="$(basename "$root")"
    hash="$(printf '%s' "$root" | shasum -a 256 | cut -c1-8)"
    printf '%s-%s\n' "$name" "$hash"
}

sc_owner_id_for() {
    sc_project_id "$1"
}

sc_vcs_in_git_repo() {
    local dir="${1:-$PROJECT_ROOT}"
    git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1
}

sc_vcs_files() {
    if [ "$IS_GIT_PROJECT" -eq 1 ]; then
        git -C "$PROJECT_ROOT" ls-files -z
    else
        find "$PROJECT_ROOT" -type f ! -path '*/harness-index/*' ! -path '*/.sc/*' -print0
    fi
}

sc_project_files() {
    sc_vcs_files
}

sc_vcs_porcelain() {
    local dir="${1:-.}"
    sc_vcs_in_git_repo "$dir" || return 0
    git -C "$dir" status --porcelain 2>/dev/null || true
}

sc_vcs_is_dirty() {
    local dir="${1:-.}"
    [ -n "$(sc_vcs_porcelain "$dir")" ]
}

sc_vcs_fetch_upstream() {
    local dir="${1:-.}" remote
    sc_vcs_in_git_repo "$dir" || return 0
    git -C "$dir" rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1 || return 0
    remote="$(git -C "$dir" rev-parse --abbrev-ref --symbolic-full-name '@{u}' | sed 's|/.*||')"
    git -C "$dir" fetch -q "$remote" 2>/dev/null || true
}

# Prints "ahead behind" for upstream tracking branch, or "0 0" when none.
sc_vcs_upstream_ahead_behind() {
    local dir="${1:-.}" ahead behind
    sc_vcs_in_git_repo "$dir" || {
        printf '0 0\n'
        return 0
    }
    if ! git -C "$dir" rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then
        printf '0 0\n'
        return 0
    fi
    ahead="$(git -C "$dir" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)"
    behind="$(git -C "$dir" rev-list --count 'HEAD..@{u}' 2>/dev/null || echo 0)"
    printf '%s %s\n' "${ahead:-0}" "${behind:-0}"
}

sc_vcs_workspace_create() {
    local repo_root="$1" workspace_path="$2"
    if [ "$IS_GIT_PROJECT" -eq 1 ]; then
        mkdir -p "$(dirname "$workspace_path")"
        git -C "$repo_root" worktree add --detach "$workspace_path" >&2
    else
        mkdir -p "$(dirname "$workspace_path")"
        rm -rf "$workspace_path"
        rsync -a --exclude .git "$repo_root/" "$workspace_path/" 2>/dev/null || \
            cp -R "$repo_root" "$workspace_path"
    fi
}

sc_vcs_workspace_remove() {
    local repo_root="$1" workspace_path="$2"
    if [ "$IS_GIT_PROJECT" -eq 1 ] && sc_vcs_in_git_repo "$workspace_path"; then
        git -C "$repo_root" worktree remove --force "$workspace_path" 2>/dev/null || \
            rm -rf "$workspace_path"
    else
        rm -rf "$workspace_path"
    fi
}

# Append a root-relative path (e.g. /.pi) to the worktree's git info/exclude when applicable.
sc_vcs_ignore_path() {
    local workspace_path="$1" rel="${2:-}"
    local exclude
    [ -n "$rel" ] || return 0
    [ "$IS_GIT_PROJECT" -eq 1 ] || return 0
    sc_vcs_in_git_repo "$workspace_path" || return 0
    git -C "$workspace_path" rev-parse --git-dir >/dev/null 2>&1 || return 0
    exclude="$(git -C "$workspace_path" rev-parse --git-path info/exclude)"
    mkdir -p "$(dirname "$exclude")"
    grep -qxF "$rel" "$exclude" 2>/dev/null || printf '%s\n' "$rel" >>"$exclude"
}

sc_vcs_link_tool_dir() {
    local repo_root="$1" workspace_path="$2" backend_name="$3"
    [ -n "$backend_name" ] || sc_die "backend name is required for tool dir link"
    mkdir -p "$workspace_path"
    ln -sfn "$repo_root/.$backend_name" "$workspace_path/.$backend_name"
    sc_vcs_ignore_path "$workspace_path" "/.${backend_name}"
}