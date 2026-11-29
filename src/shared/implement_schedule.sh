# Parallel coder scheduler for spec-driven implement. Requires tasks, dev, agents, vcs, results.

sc_render_task_prompt() {
    local file="$1" request="$2" task_id="$3" task_paths="$4" content
    [ -f "$file" ] || sc_die "prompt not found: $file"
    content="$(cat "$file")"
    content="${content//\{\{ref\}\}/${DEV_REF:-}}"
    content="${content//\{\{request\}\}/$request}"
    content="${content//\{\{task_id\}\}/$task_id}"
    content="${content//\{\{task_paths\}\}/$task_paths}"
    printf '%s\n' "$content"
}

sc_task_workspace_create() {
    local task_id="$1" base path branch head
    base="$(sc_task_worktrees_base "$(sc_project_id "$DEV_PROJECT_ROOT")" "$DEV_REF")"
    path="$(sc_task_worktree_path "$base" "$task_id")"
    branch="$(sc_task_branch "$DEV_REF" "$task_id")"
    mkdir -p "$(dirname "$path")"
    if [ -d "$path" ]; then
        git -C "$DEV_PROJECT_ROOT" worktree remove --force "$path" 2>/dev/null || rm -rf "$path"
    fi
    head="$(git -C "$DEV_WORKTREE" rev-parse HEAD)"
    git -C "$DEV_PROJECT_ROOT" worktree add -B "$branch" "$path" "$head" >/dev/null
    sc_vcs_link_tool_dir "$DEV_PROJECT_ROOT" "$path" "$PROJECT_BACKEND"
    printf '%s\n' "$path"
}

sc_task_workspace_remove() {
    local task_id="$1" base path
    base="$(sc_task_worktrees_base "$(sc_project_id "$DEV_PROJECT_ROOT")" "$DEV_REF")"
    path="$(sc_task_worktree_path "$base" "$task_id")"
    git -C "$DEV_PROJECT_ROOT" worktree remove --force "$path" 2>/dev/null || rm -rf "$path"
}

sc_task_merge_branch() {
    local task_id="$1" branch
    branch="$(sc_task_branch "$DEV_REF" "$task_id")"
    cd "$DEV_WORKTREE"
    if ! git merge --no-edit "$branch" >/dev/null 2>&1; then
        git merge --abort 2>/dev/null || true
        return 1
    fi
    return 0
}

sc_implement_apply_rework() {
    local graph norm tmp
    [ -f "$DEV_DIR/rework" ] || return 0
    graph="$(sc_tasks_graph_path "$DEV_WORKTREE" "$DEV_REF")"
    norm="$(mktemp)"
    sc_tasks_normalize "$graph" >"$norm"
    tmp="$(mktemp)"
    sc_tasks_dependent_closure "$norm" <"$DEV_DIR/rework" >"$tmp.closure"
    {
        cat "$DEV_DIR/rework"
        cat "$tmp.closure"
    } | sort -u >"$tmp"
    rm -f "$tmp.closure"
    sc_tasks_remove_done_ids "$tmp"
    rm -f "$DEV_DIR/rework" "$norm" "$tmp"
}

# Drop the wave dir, restore errexit, print a RESULT, return 0.
sc_implement_finish() {
    local tmpdir="$1" result="$2"
    [ -z "$tmpdir" ] || rm -rf "$tmpdir" || true
    set -e
    printf '%s\n' "$result"
    return 0
}

# Launch coders for ready tasks up to limit. Writes wave.ids and *.result under tmpdir.
# Returns 1 after printing a RESULT when a worktree cannot be created.
sc_implement_launch_wave() {
    local ready_list="$1" norm="$2" limit="$3" task_prompt="$4" request="$5" tmpdir="$6"
    local wave_count=0 task_id paths wt slot req block
    while IFS= read -r task_id; do
        [ -n "$task_id" ] || continue
        [ "$wave_count" -ge "$limit" ] && break
        paths="$(sc_tasks_paths_for "$norm" "$task_id")"
        wt="$(sc_task_workspace_create "$task_id")"
        if [ -z "$wt" ] || [ ! -d "$wt" ]; then
            sc_implement_finish "$tmpdir" \
                "$(sc_failed_result "parallel implement: could not create worktree for task $task_id")"
            return 1
        fi
        slot="coder-${task_id}"
        req="$(mktemp)"
        sc_render_task_prompt "$task_prompt" "$request" "$task_id" "$paths" >"$req"
        printf '%s\n' "$task_id" >>"$tmpdir/wave.ids"
        (
            set +e
            block="$(sc_run_agent coder work keep "$task_prompt" "$request" "$slot" "$wt" "$req")"
            if [ -n "$block" ]; then
                printf '%s' "$block" >"$tmpdir/${task_id}.result"
            else
                printf 'RESULT: failed\nSUMMARY:\nTask %s coder produced no RESULT block.\n' "$task_id" \
                    >"$tmpdir/${task_id}.result"
            fi
        ) &
        wave_count=$((wave_count + 1))
    done <<EOF
$ready_list
EOF
    wait || true
    return 0
}

# Merge done task branches from a wave. Returns 1 after printing a RESULT on stop.
sc_implement_integrate_wave() {
    local norm="$1" tmpdir="$2"
    local task_id block status
    while IFS= read -r task_id; do
        [ -n "$task_id" ] || continue
        if [ ! -f "$tmpdir/${task_id}.result" ]; then
            sc_implement_finish "$tmpdir" \
                "$(sc_failed_result "parallel implement: missing result file for task $task_id")"
            return 1
        fi
        block="$(cat "$tmpdir/${task_id}.result")"
        status="$(sc_result_status "$block")"
        if [ "$status" = blocked ]; then
            sc_implement_finish "$tmpdir" "$block"
            return 1
        fi
        if [ "$status" != done ]; then
            sc_implement_finish "$tmpdir" "$block"
            return 1
        fi
        if ! sc_task_merge_branch "$task_id"; then
            sc_task_workspace_remove "$task_id"
            sc_implement_finish "$tmpdir" "$(printf \
                'RESULT: blocked\nON: design\nSUMMARY:\nMerge conflict integrating task %s (branch %s).\n' \
                "$task_id" "$(sc_task_branch "$DEV_REF" "$task_id")")"
            return 1
        fi
        sc_task_workspace_remove "$task_id"
        sc_tasks_mark_done "$task_id"
    done <"$tmpdir/wave.ids"
    return 0
}

# Prints a work RESULT block for the workflow step.
sc_implement_parallel() {
    local request="$1"
    local graph norm limit task_prompt done_file
    local pending ready_list tmpdir
    # Parent scripts use set -e; a single failed helper must not abort without a RESULT.
    set +e
    graph="$(sc_tasks_graph_path "$DEV_WORKTREE" "$DEV_REF")"
    if [ ! -f "$graph" ]; then
        set -e
        return 1
    fi
    sc_implement_apply_rework
    norm="$(mktemp)"
    # shellcheck disable=SC2064
    trap 'rm -f "$norm"' RETURN
    sc_tasks_normalize "$graph" >"$norm"
    done_file="$(sc_tasks_done_file)"
    touch "$done_file"
    limit="$(sc_harness_coder_limit)"
    task_prompt="${HARNESS_PROMPT_TASK:-$SOFTWARE_CRAFT_ROOT/src/workflows/spec-driven-implementation/task.prompt}"

    while true; do
        pending="$(sc_tasks_pending_count "$norm" "$done_file")"
        [ "$pending" -eq 0 ] && break
        ready_list="$(sc_tasks_ready_sorted "$norm" "$done_file")"
        if [ -z "$ready_list" ]; then
            sc_implement_finish "" "$(printf \
                'RESULT: blocked\nON: design\nSUMMARY:\nNo runnable tasks remain but %s task(s) are not integrated. Check tasks.graph dependencies.\n' \
                "$pending")"
            return 0
        fi
        tmpdir="$(mktemp -d)"
        sc_implement_launch_wave "$ready_list" "$norm" "$limit" "$task_prompt" "$request" "$tmpdir" || return 0
        sc_implement_integrate_wave "$norm" "$tmpdir" || return 0
        rm -rf "$tmpdir" || true
    done
    sc_implement_finish "" "RESULT: done
SUMMARY:
All tasks in tasks.graph are integrated."
}
