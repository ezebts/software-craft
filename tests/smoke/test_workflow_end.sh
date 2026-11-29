#!/bin/bash
# design -> confirm -> close until @end.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/scene.sh
source "$ROOT/tests/shared/scene.sh"

bootstrap
init_dev happy
export ESCALATE_STEP=escalate

steps <<'EOF'
start           design
gate            confirm
end             close
EOF

transitions <<'EOF'
start           done            gate
gate            approve         end
end             done            @end
EOF

cue start done "Happy path designed."
owner approve "ok"

play "happy path" start
expect_closed

printf 'ok: test_workflow_end\n'