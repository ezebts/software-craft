# Development (change) paths and metadata. Requires settings.sh.
# Callers set SC_DEV or pass a key to sc_load_dev.

sc_dev_key() {
    local project_id="$1" change_id="$2"
    printf '%s-%s\n' "$project_id" "$change_id"
}

sc_dev_state_dir() {
    printf '%s/.sc\n' "$1"
}

sc_worktree_path() {
    local project_id="$1" change_id="$2"
    printf '%s/worktrees/%s/%s\n' "$DATA_DIR" "$project_id" "$change_id"
}

sc_find_dev_worktree() {
    local key="$1" dir meta found
    [ -d "$DATA_DIR/worktrees" ] || return 1
    for dir in "$DATA_DIR/worktrees"/*/*; do
        [ -d "$dir" ] || continue
        meta="$dir/.sc/meta"
        [ -f "$meta" ] || continue
        found="$(sed -n 's/^key=//p' "$meta" | head -n 1)"
        [ "$found" = "$key" ] || continue
        printf '%s\n' "$dir"
        return 0
    done
    return 1
}

# Loads meta for SC_DEV (or $1) into DEV_* globals.
sc_load_dev() {
    local key="${1:-${SC_DEV:-}}" meta line
    [ -n "$key" ] || sc_die "SC_DEV is not set"
    DEV_KEY="$key"
    DEV_WORKTREE="$(sc_find_dev_worktree "$key")" || sc_die "unknown development '$DEV_KEY'"
    DEV_DIR="$(sc_dev_state_dir "$DEV_WORKTREE")"
    meta="$DEV_DIR/meta"
    [ -f "$meta" ] || sc_die "unknown development '$DEV_KEY'"
    DEV_PROJECT_ROOT=""
    DEV_REF=""
    DEV_SESSION=""
    DEV_OWNER=""
    DEV_BACKEND=""
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
            project_root=*) DEV_PROJECT_ROOT="${line#project_root=}" ;;
            ref=*) DEV_REF="${line#ref=}" ;;
            session=*) DEV_SESSION="${line#session=}" ;;
            owner=*) DEV_OWNER="${line#owner=}" ;;
            backend=*) DEV_BACKEND="${line#backend=}" ;;
        esac
    done <"$meta"
    [ -n "$DEV_PROJECT_ROOT" ] || sc_die "dev meta missing project_root"
    [ -n "$DEV_REF" ] || sc_die "dev meta missing ref"
    [ -n "$DEV_SESSION" ] || sc_die "dev meta missing session"
    [ -n "$DEV_OWNER" ] || sc_die "dev meta missing owner"
}

sc_write_dev_meta() {
    local dir="$1"
    mkdir -p "$dir"
    cat >"$dir/meta" <<EOF
key=$DEV_KEY
project_root=$DEV_PROJECT_ROOT
worktree=$DEV_WORKTREE
ref=$DEV_REF
session=$DEV_SESSION
owner=$DEV_OWNER
backend=${DEV_BACKEND:-}
EOF
}

sc_ensure_dev_dirs() {
    mkdir -p "$DEV_DIR/sessions" "$DEV_DIR/steps" "$DEV_DIR/replies" "$DEV_DIR/prompts" "$DEV_DIR/inbox"
}

# Next step file stem: NNN-role
sc_next_step() {
    local role="$1" n
    n="$(find "$DEV_DIR/steps" -maxdepth 1 -type f -name '*.log' 2>/dev/null | wc -l | tr -d ' ')"
    n=$((n + 1))
    printf '%03d-%s\n' "$n" "$role"
}

sc_dev_channel() {
    local step="$1"
    printf 'sc-%s-%s\n' "$DEV_KEY" "$step"
}

sc_list_developments() {
    local d meta key
    [ -d "$DATA_DIR/worktrees" ] || return 0
    for d in "$DATA_DIR/worktrees"/*/*; do
        [ -d "$d" ] || continue
        meta="$d/.sc/meta"
        [ -f "$meta" ] || continue
        key="$(sed -n 's/^key=//p' "$meta" | head -n 1)"
        [ -n "$key" ] || continue
        printf '%s\n' "$key"
    done
}

sc_validate_change_id() {
    local id="$1"
    printf '%s' "$id" | grep -Eq '^[a-z0-9]+([a-z0-9-]*[a-z0-9])?$' || \
        sc_die "change id must be kebab-case: '$id'"
}

sc_dev_link_tool_dir() {
    sc_require_backend
    sc_vcs_link_tool_dir "$PROJECT_ROOT" "$DEV_WORKTREE" "$PROJECT_BACKEND"
}

sc_dev_create_worktree() {
    sc_vcs_workspace_create "$PROJECT_ROOT" "$DEV_WORKTREE"
}

# Creates worktree, meta, brief, and a tmux session that runs workflow_script --run DEV_KEY.
# Prints DEV_KEY. Requires DEV_* globals to be filled by caller context (PROJECT_ROOT, etc.).
sc_dev_create() {
    local change_id="$1" brief_file="$2" workflow_script="$3" project_id
    [ "${SC_ROLE:-}" = owner ] || sc_die "development must be started by the owner"
    [ -n "$TOOL_STATE_DIR" ] || sc_die "project is not initialized (missing tool state dir)"
    sc_validate_change_id "$change_id"

    project_id="$(sc_project_id "$PROJECT_ROOT")"
    DEV_KEY="$(sc_dev_key "$project_id" "$change_id")"
    DEV_WORKTREE="$(sc_worktree_path "$project_id" "$change_id")"
    if sc_find_dev_worktree "$DEV_KEY" >/dev/null 2>&1 || [ -d "$DEV_WORKTREE" ]; then
        sc_die "development already exists: $DEV_KEY"
    fi

    DEV_PROJECT_ROOT="$PROJECT_ROOT"
    DEV_REF="$change_id"
    DEV_SESSION="sc-${project_id}-${change_id}"
    DEV_OWNER="${SC_OWNER:-$(sc_owner_id_for "$PROJECT_ROOT")}"
    DEV_BACKEND="$PROJECT_BACKEND"

    sc_dev_create_worktree
    sc_dev_link_tool_dir
    sc_vcs_ignore_path "$DEV_WORKTREE" "/.sc"
    DEV_DIR="$(sc_dev_state_dir "$DEV_WORKTREE")"
    sc_write_dev_meta "$DEV_DIR"
    sc_ensure_dev_dirs
    cp "$brief_file" "$DEV_DIR/brief.txt"

    sc_require_pinned tmux
    tmux new-session -d -s "$DEV_SESSION" -n workflow -c "$DEV_WORKTREE" \
        -e "PATH=$PATH" \
        -e "SC_DEV=$DEV_KEY" \
        -e "SC_OWNER=$DEV_OWNER" \
        -e "DATA_DIR=$DATA_DIR" \
        -e "PROJECT_BACKEND=$PROJECT_BACKEND" \
        "$(printf '%q' "$workflow_script") --run $DEV_KEY"
    printf '%s\n' "$DEV_KEY"
}