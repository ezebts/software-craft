# Synchronous agent run for the fake backend when SC_FAKE_RESULTS is set.
# Sourced from sc_run_agent; requires agents.sh, results.sh, and dev context already loaded.

sc_fake_run_agent() {
    local role="$1" kind="$2" _ctx="$3" prompt_file="$4" request="$5"
    local _slot="${6:-$1}" _workspace="${7:-$DEV_WORKTREE}" task_file="${8:-}" task block tmp=0
    sc_ensure_dev_dirs
    if [ -n "$task_file" ] && [ -f "$task_file" ]; then
        task="$task_file"
    else
        task="$(mktemp)"
        tmp=1
        sc_render_prompt "$prompt_file" "$request" >"$task"
    fi
    block="$("$BACKENDS_DIR/fake/adapter.sh" run \
        --model "$(sc_role_model "$role")" \
        --system /dev/null \
        --task "$task")"
    [ "$tmp" -eq 1 ] && rm -f "$task"
    sc_validate_result "$kind" "$(sc_result_from_text "$block")"
}