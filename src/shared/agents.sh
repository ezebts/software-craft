# Run agents inside a development's tmux windows. Requires settings, dev, results.

sc_role_model() {
    local role="$1" name value
    name="HARNESS_SOFTWARE_$(printf '%s' "$role" | tr '[:lower:]' '[:upper:]')"
    value="${!name:-}"
    [ -n "$value" ] || sc_die "set $name in $SETTINGS_FILE"
    printf '%s\n' "$value"
}

# Writes common.prompt, role skills (skills/*/SKILL.md), then agent.prompt to stdout.
sc_write_role_system_prompt() {
    local role="$1" dir skill
    dir="$AGENTS_DIR/$role"
    [ -f "$AGENTS_DIR/common.prompt" ] || sc_die "missing $AGENTS_DIR/common.prompt"
    [ -f "$dir/agent.prompt" ] || sc_die "unknown role '$role'"
    cat "$AGENTS_DIR/common.prompt"
    if [ -d "$dir/skills" ]; then
        for skill in "$dir"/skills/*/SKILL.md; do
            [ -f "$skill" ] || continue
            printf '\n'
            cat "$skill"
        done
    fi
    printf '\n'
    cat "$dir/agent.prompt"
}

sc_role_system_prompt() {
    local role="$1" out
    out="$DEV_DIR/prompts/$role.prompt"
    mkdir -p "$(dirname "$out")"
    sc_write_role_system_prompt "$role" >"$out"
    printf '%s\n' "$out"
}

sc_render_prompt() {
    local file="$1" request="$2" content
    [ -f "$file" ] || sc_die "prompt not found: $file"
    content="$(cat "$file")"
    content="${content//\{\{ref\}\}/${DEV_REF:-}}"
    content="${content//\{\{request\}\}/$request}"
    printf '%s\n' "$content"
}

# Prints a shell command that loads shared modules and calls one function.
# With --dev, also loads the current development from SC_DEV.
sc_shell_call() {
    local with_dev=0 fn call prelude
    if [ "${1:-}" = --dev ]; then
        with_dev=1
        shift
    fi
    fn="$1"
    shift
    call="$(printf '%q ' "$fn" "$@")"
    prelude="source $(printf '%q' "$SHARED_DIR/settings.sh") && \
source $(printf '%q' "$SHARED_DIR/dev.sh") && \
source $(printf '%q' "$SHARED_DIR/results.sh") && \
source $(printf '%q' "$SHARED_DIR/agents.sh")"
    if [ "$with_dev" -eq 1 ]; then
        prelude="$prelude && sc_load_dev"
    fi
    printf 'bash -c %q' "$prelude && $call"
}

sc_ensure_window() {
    local window="$1" cwd="${2:-$DEV_WORKTREE}"
    if ! tmux has-session -t "$DEV_SESSION" 2>/dev/null; then
        sc_die "tmux session '$DEV_SESSION' does not exist"
    fi
    if ! tmux list-windows -t "$DEV_SESSION" -F '#{window_name}' | grep -qx "$window"; then
        tmux new-window -d -t "$DEV_SESSION" -n "$window" -c "$cwd" -e "SC_DEV=$DEV_KEY"
    fi
}

sc_reset_session() {
    local stem="$1"
    rm -f "$DEV_DIR/sessions/$stem"
}

# Runs inside a role window: invoke the backend adapter and signal completion.
sc_agent_tmux_env() {
    local extra="" backend
    backend="${DEV_BACKEND:-$PROJECT_BACKEND}"
    extra="-e PATH=$PATH -e SC_DEV=$DEV_KEY -e DATA_DIR=$DATA_DIR -e BACKENDS_DIR=$BACKENDS_DIR"
    [ -n "$backend" ] && extra="$extra -e PROJECT_BACKEND=$backend"
    [ -n "${SC_FAKE_RESULTS:-}" ] && extra="$extra -e SC_FAKE_RESULTS=$SC_FAKE_RESULTS"
    printf '%s' "$extra"
}

sc_agent_timeout_seconds() {
    printf '%s\n' "${HARNESS_AGENT_TIMEOUT_SECONDS:-1800}"
}

# alive | dead | missing
sc_agent_pane_state() {
    local role="$1" target dead
    target="$DEV_SESSION:$role"
    if ! tmux list-windows -t "$DEV_SESSION" -F '#{window_name}' 2>/dev/null | grep -qx "$role"; then
        printf 'missing\n'
        return 0
    fi
    dead="$(tmux list-panes -t "$target" -F '#{pane_dead}' 2>/dev/null | head -n 1)"
    if [ "$dead" = 1 ]; then
        printf 'dead\n'
    else
        printf 'alive\n'
    fi
}

sc_agent_kill_role_pane() {
    local window="$1"
    if tmux list-windows -t "$DEV_SESSION" -F '#{window_name}' 2>/dev/null | grep -qx "$window"; then
        tmux kill-pane -t "$DEV_SESSION:$window" 2>/dev/null || true
    fi
}

sc_agent_log_mtime_age() {
    local log="$1" now mtime
    [ -f "$log" ] || {
        printf '0\n'
        return 0
    }
    now="$(date +%s)"
    mtime="$(stat -f '%m' "$log" 2>/dev/null || stat -c '%Y' "$log" 2>/dev/null || printf '0')"
    printf '%s\n' $((now - mtime))
}

sc_agent_timeout_summary() {
    local role="$1" step="$2" log="$3" limit pane size age tail
    pane="$(sc_agent_pane_state "$role")"
    if [ -f "$log" ]; then
        size="$(wc -c <"$log" | tr -d ' ')"
        age="$(sc_agent_log_mtime_age "$log")"
    else
        size=0
        age=-1
    fi
    tail="$(mktemp)"
    if [ -f "$log" ] && [ -s "$log" ]; then
        tail -n 30 "$log" >"$tail"
    else
        printf '(log empty or missing)\n' >"$tail"
    fi
    limit="$(sc_agent_timeout_seconds)"
    printf 'Agent %s step %s exceeded %ss waiting on channel for log %s.\nPane: %s. Log size: %s bytes; last modified %ss ago.\nLast log lines:\n%s\n' \
        "$role" "$step" "$limit" "$log" "$pane" "$size" "$age" "$(cat "$tail")"
    rm -f "$tail"
}

sc_agent_stop_wait() {
    local channel="$1" wpid="$2"
    tmux wait-for -u "$channel" 2>/dev/null || true
    kill "$wpid" 2>/dev/null || true
    wait "$wpid" 2>/dev/null || true
}

# Waits for tmux signal or a valid RESULT in log.
# Prints a RESULT block and returns 0 on success or agent timeout (failed).
# Returns 1 when the agent finished without a valid RESULT (caller may retry).
sc_agent_wait_step() {
    local role="$1" kind="$2" step="$3" log="$4" channel="$5"
    local limit deadline block wpid
    limit="$(sc_agent_timeout_seconds)"
    deadline=$(( $(date +%s) + limit ))
    tmux wait-for -u "$channel" 2>/dev/null || true
    tmux wait-for "$channel" &
    wpid=$!
    while [ "$(date +%s)" -lt "$deadline" ]; do
        if block="$(sc_result_from_log "$kind" "$log" 2>/dev/null)"; then
            sc_agent_stop_wait "$channel" "$wpid"
            printf '%s\n' "$block"
            return 0
        fi
        if ! kill -0 "$wpid" 2>/dev/null; then
            wait "$wpid" 2>/dev/null || true
            if block="$(sc_result_from_log "$kind" "$log" 2>/dev/null)"; then
                printf '%s\n' "$block"
                return 0
            fi
            return 1
        fi
        sleep 2
    done
    sc_agent_stop_wait "$channel" "$wpid"
    if block="$(sc_result_from_log "$kind" "$log" 2>/dev/null)"; then
        printf '%s\n' "$block"
        return 0
    fi
    sc_agent_kill_role_pane "$role"
    sc_failed_result "$(sc_agent_timeout_summary "$role" "$step" "$log")"
    return 0
}

sc_agent_run_task() {
    local role="$1" task="$2" log="$3" channel="$4" session_stem="${5:-$1}" system backend adapter
    backend="${DEV_BACKEND:-$PROJECT_BACKEND}"
    [ -n "$backend" ] || sc_die "no PROJECT_BACKEND for agent run"
    [ -f "$BACKENDS_DIR/$backend/adapter.sh" ] || sc_die "missing adapter for '$backend'"
    system="$(sc_role_system_prompt "$role")"
    mkdir -p "$(dirname "$log")" "$DEV_DIR/sessions"
    adapter="$BACKENDS_DIR/$backend/adapter.sh"
    local -a run_cmd
    run_cmd=("$adapter" run \
        --model "$(sc_role_model "$role")" \
        --system "$system" \
        --session "$DEV_DIR/sessions/$session_stem" \
        --task "$task")
    set +e
    if command -v stdbuf >/dev/null 2>&1; then
        stdbuf -oL -eL "${run_cmd[@]}" 2>&1 | tee "$log"
    else
        "${run_cmd[@]}" 2>&1 | tee "$log"
    fi
    set -e
    tmux wait-for -S "$channel"
}

sc_agent_spawn() {
    local window="$1" cwd="$2" role="$3" task="$4" log="$5" channel="$6" session_stem="$7"
    sc_ensure_window "$window" "$cwd"
    tmux wait-for -u "$channel" 2>/dev/null || true
    # shellcheck disable=SC2046
    tmux respawn-pane -k -t "$DEV_SESSION:$window" -c "$cwd" $(sc_agent_tmux_env) \
        "$(sc_shell_call --dev sc_agent_run_task "$role" "$task" "$log" "$channel" "$session_stem")"
}

sc_agent_chat() {
    local role="$1" message="${2:-}" system backend
    sc_require_backend
    backend="$PROJECT_BACKEND"
    [ -f "$BACKENDS_DIR/$backend/adapter.sh" ] || sc_die "missing adapter for '$backend'"
    system="$(mktemp)"
    sc_write_role_system_prompt "$role" >"$system"
    if [ "$role" = owner ]; then
        # shellcheck source=../../backends/shared/workflows.sh
        source "$BACKENDS_DIR/shared/workflows.sh"
        sc_validate_harness_workflow
        sc_owner_workflow_context >>"$system"
    fi
    if [ -n "$message" ]; then
        exec "$BACKENDS_DIR/$backend/adapter.sh" chat \
            --model "$(sc_role_model "$role")" \
            --system "$system" \
            --message "$message"
    else
        exec "$BACKENDS_DIR/$backend/adapter.sh" chat \
            --model "$(sc_role_model "$role")" \
            --system "$system"
    fi
}

sc_retry_result() {
    local role="$1" kind="$2" step="$3" window="$4" cwd="$5"
    local task log channel retry_task block status
    task="$DEV_DIR/steps/$step.task"
    log="$DEV_DIR/steps/$step.log"
    channel="$(sc_dev_channel "$step")"
    retry_task="$DEV_DIR/steps/$step.retry.task"
    cat >"$retry_task" <<EOF
Your previous reply did not end with a valid RESULT block for a $kind step.
Reply with only:

RESULT: ...
ON: ...   (only if RESULT is blocked)
SUMMARY:
...
EOF
    sc_agent_spawn "$window" "$cwd" "$role" "$retry_task" "$log" "$channel" "$step"
    block="$(sc_agent_wait_step "$window" "$kind" "$step" "$log" "$channel")" || block=""
    [ -n "$block" ] || return 1
    status="$(sc_result_status "$block")"
    if [ "$status" = failed ]; then
        printf '%s\n' "$block"
        return 0
    fi
    sc_validate_result "$kind" "$block"
}

sc_result_from_log() {
    local kind="$1" log="$2" text block
    [ -f "$log" ] || return 1
    text="$(cat "$log")"
    block="$(sc_result_from_text "$text")"
    [ -n "$block" ] || return 1
    sc_validate_result "$kind" "$block"
}

sc_agent_step_name() {
    local role="$1" slot="$2"
    if [ "$slot" = "$role" ]; then
        sc_next_step "$role"
    else
        printf '%s\n' "$slot"
    fi
}

# Runs one task for a role in its tmux window and prints the validated RESULT block.
# Optional: slot (window), workspace (cwd), task_file (pre-rendered task body).
sc_run_agent() {
    local role="$1" kind="$2" context="$3" prompt_file="$4" request="$5"
    local slot="${6:-$1}" workspace="${7:-$DEV_WORKTREE}" task_file="${8:-}"
    if [ "${DEV_BACKEND:-$PROJECT_BACKEND}" = fake ] && [ -n "${SC_FAKE_RESULTS:-}" ]; then
        # shellcheck source=../../backends/fake/sync.sh
        source "$BACKENDS_DIR/fake/sync.sh"
        sc_fake_run_agent "$@"
        return $?
    fi
    local step task log channel block status
    sc_require_pinned tmux
    sc_ensure_dev_dirs
    step="$(sc_agent_step_name "$role" "$slot")"
    task="$DEV_DIR/steps/$step.task"
    log="$DEV_DIR/steps/$step.log"
    channel="$(sc_dev_channel "$step")"
    if [ -n "$task_file" ] && [ -f "$task_file" ]; then
        cp "$task_file" "$task"
    else
        sc_render_prompt "$prompt_file" "$request" >"$task"
    fi
    if [ "$context" = fresh ]; then
        sc_reset_session "$step"
    fi
    sc_agent_spawn "$slot" "$workspace" "$role" "$task" "$log" "$channel" "$step"
    block="$(sc_agent_wait_step "$slot" "$kind" "$step" "$log" "$channel")" || block=""
    if [ -n "$block" ]; then
        status="$(sc_result_status "$block")"
        if [ "$status" = failed ]; then
            printf '%s\n' "$block"
            return 0
        fi
        if block="$(sc_validate_result "$kind" "$block")"; then
            printf '%s\n' "$block"
            return 0
        fi
    fi
    if block="$(sc_retry_result "$role" "$kind" "$step" "$slot" "$workspace")"; then
        printf '%s\n' "$block"
        return 0
    fi
    sc_failed_result "agent '$role' returned no valid RESULT block (see $log)"
}
