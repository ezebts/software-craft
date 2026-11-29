#!/bin/bash
# Visit limit escalates with the original SUMMARY in the owner request.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/scene.sh
source "$ROOT/tests/shared/scene.sh"

bootstrap
init_dev loop
export WF_MAX_VISITS=2
export ESCALATE_STEP=esc

steps <<'EOF'
loop    design
esc     confirm
end     close
EOF

transitions <<'EOF'
loop    done            loop
esc     approve         end
end     done            @end
EOF

cue loop done "Loop body unique marker xyzzy."
cue loop done "Loop body unique marker xyzzy."
owner approve "escalate ok"

start_owner
run_engine "loop" loop &
wf_pid=$!
esc_seen=0
waited=0
while [ "$waited" -lt 50 ]; do
    for req in "$DEV_DIR/inbox"/*.request; do
        [ -f "$req" ] || continue
        if grep -q 'xyzzy' "$req" && grep -q 'Loop detected' "$req"; then
            esc_seen=1
            break 2
        fi
    done
    sleep 0.1
    waited=$((waited + 1))
done
wait "$wf_pid"
[ "$esc_seen" -eq 1 ] || fail "escalation request missing loop context"
stop_owner
expect_cues_spent
expect_owner_spent
expect_closed

printf 'ok: test_workflow_escalation\n'