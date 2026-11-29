#!/bin/bash
# review blocked:design -> design fix -> approve.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/scene.sh
source "$ROOT/tests/shared/scene.sh"

bootstrap
init_dev blockd
export ESCALATE_STEP=escalate

steps <<'EOF'
plan    design
check   review
fix     design
end     close
EOF

transitions <<'EOF'
plan    done            check
check   approve         end
check   blocked:design  fix
fix     done            end
end     done            @end
EOF

cue plan done "Planned."
cue check blocked "Plan mismatch." design
cue fix done "Revised plan."

play "blocked design" plan
expect_closed

printf 'ok: test_workflow_blocked\n'