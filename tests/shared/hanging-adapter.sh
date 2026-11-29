#!/bin/bash
# Test-only fake adapter: print optional RESULT, then sleep so the waiter can exercise timeout / log polling.
# Config next to this script:
#   hang.seconds  - sleep duration (default 60)
#   hang.result   - if present, printed before sleep; otherwise a no-RESULT marker
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"

run() {
    local secs=60
    while [ $# -gt 0 ]; do
        case "$1" in
            --model|--system|--session|--task)
                shift
                [ $# -gt 0 ] && shift
                ;;
            *) shift ;;
        esac
    done
    if [ -f "$DIR/hang.seconds" ]; then
        secs="$(cat "$DIR/hang.seconds")"
    fi
    if [ -f "$DIR/hang.result" ]; then
        cat "$DIR/hang.result"
    else
        printf 'fake hang without RESULT\n'
    fi
    sleep "$secs"
}

cmd="${1:-}"
shift || true
case "$cmd" in
    run) run "$@" ;;
    *)
        echo "usage: hanging-adapter.sh run ..." >&2
        exit 1
        ;;
esac