#!/bin/bash
set -euo pipefail

# Scripted backend for smoke tests.
# SC_FAKE_RESULTS is a file of RESULT blocks separated by a line that is only ---.

workflow() {
    local script="${1:-}"
    shift || true
    bash "$script" "$@"
}

next_scripted_result() {
    local file="${SC_FAKE_RESULTS:-}" first rest
    [ -n "$file" ] && [ -f "$file" ] || {
        printf 'RESULT: failed\nSUMMARY:\nSC_FAKE_RESULTS is not set or missing\n'
        return 0
    }
    first="$(awk 'BEGIN{p=1} /^---$/{exit} {print}' "$file")"
    rest="$(awk 'BEGIN{s=0} /^---$/{if (s) print; s=1; next} s{print}' "$file")"
    printf '%s\n' "$rest" >"$file"
    if [ -n "$first" ]; then
        case "$first" in
            STEP\ *)
                local step="${first#STEP }"
                step="${step%%$'\n'*}"
                if [ "$step" != "${WF_CURRENT_STEP:-}" ]; then
                    printf 'fake adapter: step %s, cue is for %s\n' "${WF_CURRENT_STEP:-?}" "$step" >&2
                    exit 1
                fi
                first="${first#*$'\n'}"
                ;;
        esac
        printf '%s\n' "$first"
    else
        printf 'RESULT: failed\nSUMMARY:\nno more scripted results in SC_FAKE_RESULTS\n'
    fi
}

run() {
    local task=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --model|--system|--session)
                shift
                [ $# -gt 0 ] && shift
                ;;
            --task)
                task="${2:-}"
                shift
                [ $# -gt 0 ] && shift
                ;;
            *) shift ;;
        esac
    done
    if [ -n "$task" ] && [ -f "$task" ] && [ -s "$task" ]; then
        if [ -n "${SC_FAKE_EXIT_TASK_ID:-}" ] && grep -qF "$SC_FAKE_EXIT_TASK_ID" "$task"; then
            exit 1
        fi
        printf '# fake task\n'
        cat "$task"
        printf '\n'
    fi
    next_scripted_result
}

chat() {
    echo "fake adapter chat: not interactive" >&2
    return 1
}

cmd="${1:-}"
shift || true
case "$cmd" in
    workflow) workflow "$@" ;;
    run) run "$@" ;;
    chat) chat "$@" ;;
    *)
        echo "usage: adapter.sh workflow|run|chat ..." >&2
        exit 1
        ;;
esac
