#!/bin/bash
# QA request_changes returns to implement, then approve.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/scene.sh
source "$ROOT/tests/shared/scene.sh"

bootstrap
init_dev retry
export ESCALATE_STEP=escalate

steps <<'EOF'
plan    design
code    implement
qa      review
end     close
EOF

transitions <<'EOF'
plan    done                code
code    done                qa
qa      approve             end
qa      request_changes     code
end     done                @end
EOF

cue plan done "Planned."
cue code done "Built once."
cue qa request_changes "Fix tests."
cue code done "Built twice."
cue qa approve "QA ok."

play "retry path" plan
expect_closed

printf 'ok: test_workflow_request_changes\n'