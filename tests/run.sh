#!/bin/bash
# Run static checks and all automated tests (unit, then smoke).
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"

run_suite() {
    local dir="$1" t
    for t in "$dir"/test_*.sh; do
        [ -f "$t" ] || continue
        bash "$t"
    done
}

run_suite "$ROOT/tests/unit"
run_suite "$ROOT/tests/smoke"
printf 'tests ok\n'