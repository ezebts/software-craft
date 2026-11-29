#!/bin/bash
# Unit tests for tasks.graph parsing and scheduling order.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/assert.sh
source "$ROOT/tests/shared/assert.sh"
# shellcheck source=../../src/shared/settings.sh
source "$ROOT/src/shared/settings.sh"
# shellcheck source=../../src/shared/tasks.sh
source "$SHARED_DIR/tasks.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

GRAPH="$TMP/tasks.graph"
cat >"$GRAPH" <<'EOF'
t2 | | src/b.py
t1 | | src/a.py
t3 | t1,t2 | src/c.py
EOF

sc_tasks_validate "$GRAPH" >/dev/null

NORM="$TMP/norm.tsv"
sc_tasks_normalize "$GRAPH" >"$NORM"
grep -q $'t3\t' "$NORM"
grep -qE 't3\t(t1,t2|t2,t1)' "$NORM"

DONE="$TMP/done"
: >"$DONE"
ready="$(sc_tasks_ready_sorted "$NORM" "$DONE")"
printf '%s\n' "$ready" | grep -qxF t1
printf '%s\n' "$ready" | grep -qxF t2
printf '%s\n' "$ready" | grep -qvF t3

printf 't1\n' >>"$DONE"
ready="$(sc_tasks_ready_sorted "$NORM" "$DONE")"
printf '%s\n' "$ready" | grep -qxF t2
printf '%s\n' "$ready" | grep -qvF t1

printf 't2\n' >>"$DONE"
ready="$(sc_tasks_ready_sorted "$NORM" "$DONE")"
printf '%s\n' "$ready" | grep -qxF t3

s1="$(sc_tasks_slack_for "$NORM" t1)"
s2="$(sc_tasks_slack_for "$NORM" t2)"
s3="$(sc_tasks_slack_for "$NORM" t3)"
[ "$s1" -ge "$s3" ]
[ "$s2" -ge "$s3" ]

OVERLAP="$TMP/overlap.graph"
cat >"$OVERLAP" <<'EOF'
a | | src/shared/x.sh
b | | src/shared/x.sh
EOF
sc_tasks_validate "$OVERLAP" >/dev/null
sc_tasks_normalize "$OVERLAP" | sc_awk -F '\t' '$1=="b" && $2=="a" { ok=1 } END { exit ok ? 0 : 1 }'

if sc_tasks_validate "$TMP/missing.graph" >/dev/null 2>&1; then
    fail "expected missing graph to fail"
fi

CLOSURE="$TMP/closure.ids"
sc_tasks_dependent_closure "$NORM" <<EOF >"$CLOSURE"
t1
EOF
grep -qxF t1 "$CLOSURE"
grep -qxF t3 "$CLOSURE"
grep -qvF t2 "$CLOSURE"

export DEV_DIR="$TMP/sc"
export DEV_WORKTREE="$TMP/wt"
export DEV_REF=graph-test
mkdir -p "$DEV_WORKTREE/openspec/changes/$DEV_REF"
cp "$GRAPH" "$DEV_WORKTREE/openspec/changes/$DEV_REF/tasks.graph"

SERIAL="$TMP/wt2"
mkdir -p "$SERIAL"
export DEV_WORKTREE="$SERIAL"
if [ -f "$(sc_tasks_graph_path "$DEV_WORKTREE" "$DEV_REF")" ]; then
    fail "expected no tasks.graph in empty worktree"
fi

printf 'ok: test_tasks_graph\n'