# Task graph for parallel coders. Requires settings.sh (core).
# Awk programs: $SHARED_DIR/plan_graph/

PLAN_GRAPH_DIR="$SHARED_DIR/plan_graph"

sc_awk() {
    sc_require awk
    awk "$@"
}

sc_tasks_graph_path() {
    local root="$1" change_id="$2"
    printf '%s/openspec/changes/%s/tasks.graph\n' "$root" "$change_id"
}

sc_task_worktrees_base() {
    local project_id="$1" change_id="$2"
    printf '%s/worktrees/%s/%s.tasks\n' "$DATA_DIR" "$project_id" "$change_id"
}

sc_task_worktree_path() {
    local base="$1" task_id="$2"
    printf '%s/%s\n' "$base" "$task_id"
}

sc_task_branch() {
    local change_id="$1" task_id="$2"
    printf 'sc/%s/%s\n' "$change_id" "$task_id"
}

# Prints error message to stdout and returns 1 on failure.
sc_tasks_validate() {
    local file="$1" err
    [ -f "$file" ] || {
        printf 'tasks.graph is missing\n'
        return 1
    }
    err="$(mktemp)"
    if sc_awk -f "$PLAN_GRAPH_DIR/validate.awk" "$file" 2>"$err"; then
        rm -f "$err"
        return 0
    fi
    head -n 1 "$err"
    rm -f "$err"
    return 1
}

# Writes normalized graph (id deps paths) to stdout; adds path-overlap edges.
sc_tasks_normalize() {
    local file="$1"
    sc_awk -f "$PLAN_GRAPH_DIR/normalize.awk" "$file"
}

# Prints task ids sorted by slack ascending, then id (one per line) for ready tasks only.
sc_tasks_ready_sorted() {
    local graph_file="$1" done_file="$2"
    sc_awk -v donefile="$done_file" -f "$PLAN_GRAPH_DIR/ready.awk" "$graph_file"
}

sc_tasks_all_ids() {
    local graph_file="$1"
    sc_awk '{ print $1 }' "$graph_file"
}

# Transitive dependents of seed ids (one id per line on stdin). Prints ids to re-run.
sc_tasks_dependent_closure() {
    local graph_file="$1" seeds
    seeds="$(cat)"
    SC_TASK_SEEDS="$seeds" sc_awk -f "$PLAN_GRAPH_DIR/closure.awk" "$graph_file"
}

sc_tasks_done_file() {
    printf '%s/tasks.done\n' "$DEV_DIR"
}

sc_tasks_load_done() {
    local f
    f="$(sc_tasks_done_file)"
    [ -f "$f" ] || return 0
    cat "$f"
}

sc_tasks_mark_done() {
    local task_id="$1" f
    f="$(sc_tasks_done_file)"
    grep -qxF "$task_id" "$f" 2>/dev/null && return 0
    printf '%s\n' "$task_id" >>"$f"
}

sc_tasks_remove_done() {
    local task_id="$1" f tmp
    f="$(sc_tasks_done_file)"
    [ -f "$f" ] || return 0
    tmp="$(mktemp)"
    grep -vxF "$task_id" "$f" >"$tmp" 2>/dev/null || : >"$tmp"
    mv "$tmp" "$f"
}

sc_tasks_remove_done_ids() {
    local ids_file="$1" id
    while IFS= read -r id || [ -n "$id" ]; do
        [ -n "$id" ] || continue
        sc_tasks_remove_done "$id"
    done <"$ids_file"
}

sc_tasks_slack_for() {
    local graph_file="$1" task_id="$2"
    sc_awk -v want="$task_id" -f "$PLAN_GRAPH_DIR/slack.awk" "$graph_file"
}

sc_tasks_paths_for() {
    local graph_file="$1" task_id="$2"
    sc_awk -F '\t' -v id="$task_id" '$1 == id { print $3; exit }' "$graph_file"
}

sc_tasks_pending_count() {
    local graph_file="$1" done_file="$2" id pending
    pending=0
    while IFS= read -r id || [ -n "$id" ]; do
        [ -n "$id" ] || continue
        grep -qxF "$id" "$done_file" 2>/dev/null && continue
        pending=$((pending + 1))
    done < <(sc_tasks_all_ids "$graph_file")
    printf '%s\n' "$pending"
}

sc_harness_coder_limit() {
    local n="${HARNESS_CODER_LIMIT:-4}"
    case "$n" in
        ''|*[!0-9]*) printf '4\n' ;;
        *) printf '%s\n' "$n" ;;
    esac
}