#!/bin/bash
set -euo pipefail

workflow() {
    local script="${1:-}" out err code status
    out="$(mktemp)"
    err="$(mktemp)"
    trap 'rm -f "$out" "$err"' RETURN

    if [ -z "$script" ] || [ ! -f "$script" ]; then
        printf 'status: error\nexit: 1\noutput:\n\nerror:\ninvalid workflow path\n'
        return 1
    fi
    shift

    set +e
    bash "$script" "$@" >"$out" 2>"$err"
    code=$?
    set -e

    if [ "$code" -eq 0 ]; then
        status=ok
    else
        status=error
    fi
    printf 'status: %s\nexit: %s\noutput:\n' "$status" "$code"
    cat "$out"
    printf '\nerror:\n'
    cat "$err"
    return "$code"
}

run() {
    local model="" system="" session="" task="" prompt
    while [ $# -gt 0 ]; do
        case "$1" in
            --model) model="${2:-}"; shift 2 ;;
            --system) system="${2:-}"; shift 2 ;;
            --session) session="${2:-}"; shift 2 ;;
            --task) task="${2:-}"; shift 2 ;;
            *) echo "adapter run: unknown arg $1" >&2; return 1 ;;
        esac
    done
    [ -n "$model" ] || { echo "adapter run: --model required" >&2; return 1; }
    [ -n "$system" ] || { echo "adapter run: --system required" >&2; return 1; }
    [ -n "$task" ] || { echo "adapter run: --task required" >&2; return 1; }
    command -v pi >/dev/null 2>&1 || { echo "adapter run: pi not in PATH" >&2; return 1; }
    prompt="$(cat "$task")"
    if [ -n "$session" ]; then
        mkdir -p "$(dirname "$session")"
        pi -p --model "$model" \
            --append-system-prompt "$(cat "$system")" \
            --session "$session" \
            "$prompt"
    else
        pi -p --model "$model" \
            --append-system-prompt "$(cat "$system")" \
            "$prompt"
    fi
}

chat() {
    local model="" system="" message=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --model) model="${2:-}"; shift 2 ;;
            --system) system="${2:-}"; shift 2 ;;
            --message) message="${2:-}"; shift 2 ;;
            *) echo "adapter chat: unknown arg $1" >&2; return 1 ;;
        esac
    done
    [ -n "$model" ] || { echo "adapter chat: --model required" >&2; return 1; }
    [ -n "$system" ] || { echo "adapter chat: --system required" >&2; return 1; }
    command -v pi >/dev/null 2>&1 || { echo "adapter chat: pi not in PATH" >&2; return 1; }
    if [ -n "$message" ]; then
        exec pi --model "$model" \
            --append-system-prompt "$(cat "$system")" \
            "$message"
    else
        exec pi --model "$model" \
            --append-system-prompt "$(cat "$system")"
    fi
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
