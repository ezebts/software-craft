# Generic workflow engine. Requires settings, results, and command execution.

WF_MAX_VISITS="${WF_MAX_VISITS:-4}"

sc_workflow_step_command() {
    local step="$1" name cmd
    while read -r name cmd; do
        [ -n "$name" ] || continue
        case "$name" in \#*) continue ;; esac
        if [ "$name" = "$step" ]; then
            printf '%s\n' "$cmd"
            return 0
        fi
    done <<EOF
$STEPS
EOF
    return 1
}

sc_workflow_next() {
    local step="$1" result="$2" on="$3" key name res nxt
    if [ "$result" = blocked ] && [ -n "$on" ]; then
        key="blocked:$on"
    else
        key="$result"
    fi
    while read -r name res nxt; do
        [ -n "$name" ] || continue
        case "$name" in \#*) continue ;; esac
        if [ "$name" = "$step" ] && [ "$res" = "$key" ]; then
            printf '%s\n' "$nxt"
            return 0
        fi
    done <<EOF
$TRANSITIONS
EOF
    return 1
}

sc_workflow_save_state() {
    local step="$1" visits="$2" caller_stack="$3" last_result="$4"
    mkdir -p "$DEV_DIR"
    printf 'step=%s\nvisits=%s\ncaller_stack=%s\n' "$step" "$visits" "$caller_stack" >"$DEV_DIR/state"
    printf '%s\n' "$last_result" >"$DEV_DIR/last_result"
}

sc_workflow_load_state() {
    local state="$DEV_DIR/state"
    [ -f "$state" ] || return 1
    WF_STEP="$(sed -n 's/^step=//p' "$state" | head -n 1)"
    WF_VISITS="$(sed -n 's/^visits=//p' "$state" | head -n 1)"
    WF_CALLER_STACK="$(sed -n 's/^caller_stack=//p' "$state" | head -n 1)"
    WF_LAST_RESULT=""
    [ -f "$DEV_DIR/last_result" ] && WF_LAST_RESULT="$(cat "$DEV_DIR/last_result")"
}

sc_workflow_visit_count() {
    local step="$1" visits="$2" entry count old_ifs
    count=0
    old_ifs=$IFS
    IFS=,
    # shellcheck disable=SC2086
    set -- $visits
    IFS=$old_ifs
    for entry in "$@"; do
        case "$entry" in
            "$step="*) count="${entry#*=}" ;;
        esac
    done
    printf '%s\n' "$count"
}

sc_workflow_bump_visits() {
    local step="$1" visits="$2" count new="" entry found=0 old_ifs
    count="$(sc_workflow_visit_count "$step" "$visits")"
    count=$((count + 1))
    old_ifs=$IFS
    IFS=,
    # shellcheck disable=SC2086
    set -- $visits
    IFS=$old_ifs
    for entry in "$@"; do
        [ -n "$entry" ] || continue
        case "$entry" in
            "$step="*)
                new="${new:+$new,}$step=$count"
                found=1
                ;;
            *)
                new="${new:+$new,}$entry"
                ;;
        esac
    done
    if [ "$found" -eq 0 ]; then
        new="${new:+$new,}$step=$count"
    fi
    printf '%s\n' "$new"
}

sc_workflow_invoke_command() {
    local command="$1" request="$2" script
    script="$COMMANDS_DIR/$command/command.sh"
    [ -f "$script" ] || sc_die "unknown command '$command'"
    SC_DEV="$DEV_KEY" \
        DATA_DIR="$DATA_DIR" \
        PROJECT_BACKEND="${PROJECT_BACKEND:-}" \
        SC_FAKE_RESULTS="${SC_FAKE_RESULTS:-}" \
        bash "$script" "$request"
}

sc_workflow_run_command() {
    sc_workflow_invoke_command "$1" "$2"
}

sc_workflow_build_loop_result() {
    local looped_step="$1" max_visits="$2" prior="$3" status on summary
    status="$(sc_result_status "$prior")"
    on="$(sc_result_on "$prior")"
    summary="$(sc_result_summary "$prior")"
    [ -n "$status" ] || status=blocked
    if [ -n "$on" ]; then
        printf 'RESULT: %s\nON: %s\nSUMMARY:\nLoop detected: step '\''%s'\'' reached %s visits.\n\n%s\n' \
            "$status" "$on" "$looped_step" "$max_visits" "$summary"
    else
        printf 'RESULT: %s\nSUMMARY:\nLoop detected: step '\''%s'\'' reached %s visits.\n\n%s\n' \
            "$status" "$looped_step" "$max_visits" "$summary"
    fi
}

sc_workflow_continue_request() {
    local step="$1" last_result="$2"
    if [ -z "$last_result" ]; then
        printf '%s\n' "${INITIAL_REQUEST:-Start step '$step' for change $DEV_REF.}"
        return 0
    fi
    printf 'Previous step result:
RESULT: %s
%s
SUMMARY:
%s

Continue with step '\''%s'\''.
' \
        "$(sc_result_status "$last_result")" \
        "$(sc_result_on "$last_result" | sed '/^$/d;s/^/ON: /')" \
        "$(sc_result_summary "$last_result")" \
        "$step"
}

sc_workflow_attention_request() {
    local step="$1" status="$2" on="$3" last_result="$4"
    printf 'Step '\''%s'\'' needs attention (%s%s):
%s

Reply RESULT: done to retry, or use sc-reply %s --cancel to stop.
' \
        "$step" "$status" "${on:+ on $on}" \
        "$(sc_result_summary "$last_result")" \
        "$DEV_KEY"
}

# Runs the state machine until @end or cancel.
# Expects STEPS and TRANSITIONS in the environment, DEV_* loaded, START_STEP set.
sc_workflow_run() {
    local step="${START_STEP:-}" visits="" caller_stack="" last_result="" step_cmd next status on request count esc next_cmd looped
    if [ "${1:-}" = --resume ]; then
        sc_workflow_load_state || sc_die "no state to resume for $DEV_KEY"
        step="$WF_STEP"
        visits="$WF_VISITS"
        caller_stack="$WF_CALLER_STACK"
        last_result="$WF_LAST_RESULT"
        if [ "$step" = @end ]; then
            printf 'development %s already finished (step=@end)\n' "$DEV_KEY" >&2
            return 0
        fi
    fi
    [ -n "$step" ] || sc_die "START_STEP is not set"

    while true; do
        count="$(sc_workflow_visit_count "$step" "$visits")"
        if [ "$count" -ge "$WF_MAX_VISITS" ]; then
            esc="${ESCALATE_STEP:-}"
            looped="$step"
            [ -n "$esc" ] || sc_die "step '$step' exceeded $WF_MAX_VISITS visits; set ESCALATE_STEP"
            sc_workflow_step_command "$esc" >/dev/null || sc_die "ESCALATE_STEP '$esc' is missing from STEPS"
            last_result="$(sc_workflow_build_loop_result "$looped" "$WF_MAX_VISITS" "$last_result")"
            step="$esc"
            visits=""
            sc_workflow_save_state "$step" "$visits" "$caller_stack" "$last_result"
            continue
        fi

        visits="$(sc_workflow_bump_visits "$step" "$visits")"
        step_cmd="$(sc_workflow_step_command "$step")" || sc_die "no command for step '$step'"
        export WF_CURRENT_STEP="$step"

        request="$(sc_workflow_continue_request "$step" "$last_result")"

        # set -e would abort here if the command exits non-zero, before we can
        # turn empty/broken output into RESULT: failed and pause the session.
        last_result="$(sc_workflow_run_command "$step_cmd" "$request")" || true
        if [ -z "$last_result" ]; then
            last_result="$(sc_failed_result "command '$step_cmd' (step '$step') returned empty output")"
        fi
        status="$(sc_result_status "$last_result")"
        on="$(sc_result_on "$last_result")"

        if [ "$status" = failed ] || { [ "$status" = blocked ] && [ "$on" = environment ]; }; then
            sc_workflow_save_state "$step" "$visits" "$caller_stack" "$last_result"
            request="$(sc_workflow_attention_request "$step" "$status" "$on" "$last_result")"
            last_result="$(sc_workflow_run_command ask "$request")"
            status="$(sc_result_status "$last_result")"
            if [ "$status" != done ]; then
                printf 'development %s paused at step %s; resume with: sc-spec-driven-implementation --resume %s\n' \
                    "$DEV_KEY" "$step" "$DEV_KEY" >&2
                return 1
            fi
            continue
        fi

        next="$(sc_workflow_next "$step" "$status" "$on")" || \
            sc_die "no transition from '$step' with RESULT '$status'${on:+ ON $on}"

        case "$next" in
            @end)
                if [ -d "$DEV_WORKTREE" ] && [ -d "$DEV_DIR" ]; then
                    sc_workflow_save_state @end "$visits" "$caller_stack" "$last_result"
                fi
                return 0
                ;;
            @caller)
                [ -n "$caller_stack" ] || sc_die "@caller with empty stack at '$step'"
                step="${caller_stack%%,*}"
                if [ "$caller_stack" = "$step" ]; then
                    caller_stack=""
                else
                    caller_stack="${caller_stack#*,}"
                fi
                sc_workflow_save_state "$step" "$visits" "$caller_stack" "$last_result"
                ;;
            *)
                next_cmd="$(sc_workflow_step_command "$next" 2>/dev/null || true)"
                if [ "$next_cmd" = ask ]; then
                    if [ -n "$caller_stack" ]; then
                        caller_stack="$step,$caller_stack"
                    else
                        caller_stack="$step"
                    fi
                fi
                step="$next"
                sc_workflow_save_state "$step" "$visits" "$caller_stack" "$last_result"
                ;;
        esac
    done
}

# After the workflow loop saves step=@end, end the dev tmux session (not from close).
sc_workflow_schedule_dev_session_kill() {
    if tmux has-session -t "$DEV_SESSION" 2>/dev/null; then
        ( sleep 1; tmux kill-session -t "$DEV_SESSION" 2>/dev/null || true ) &
    fi
}

# CLI entry for workflow scripts. Requires WORKFLOW_DIR, STEPS/TRANSITIONS, and START_STEP for --run.
# Optional hook: workflow_before_create <change_id> <brief_file>
sc_workflow_main() {
    local workflow_script="${WORKFLOW_DIR:?WORKFLOW_DIR is not set}/workflow.sh"
    if [ "${SC_WORKFLOW_SOURCE_ONLY:-0}" != 1 ]; then
        case "${1:-}" in
            --run)
                export SC_DEV="${2:-}"
                [ -n "$SC_DEV" ] || sc_die "usage: workflow --run <dev-key>"
                sc_load_dev
                cd "$DEV_WORKTREE"
                INITIAL_REQUEST="$(cat "$DEV_DIR/brief.txt")"
                export INITIAL_REQUEST
                sc_workflow_run
                sc_workflow_schedule_dev_session_kill
                ;;
            --resume)
                export SC_DEV="${2:-}"
                [ -n "$SC_DEV" ] || sc_die "usage: workflow --resume <dev-key>"
                sc_load_dev
                cd "$DEV_WORKTREE"
                INITIAL_REQUEST="$(cat "$DEV_DIR/brief.txt" 2>/dev/null || true)"
                export INITIAL_REQUEST
                sc_workflow_run --resume
                sc_workflow_schedule_dev_session_kill
                ;;
            *)
                [ $# -ge 2 ] || sc_die "usage: workflow <change-id> <brief-file>"
                if command -v workflow_before_create >/dev/null 2>&1; then
                    workflow_before_create "$1" "$2"
                fi
                sc_dev_create "$1" "$2" "$workflow_script"
                ;;
        esac
    fi
}