#!/bin/bash
# ask_owner returns via @caller to the previous step.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/scene.sh
source "$ROOT/tests/shared/scene.sh"

bootstrap
init_dev askc
export ESCALATE_STEP=escalate

steps <<'EOF'
main        design
ask_owner   ask
end         close
EOF

transitions <<'EOF'
main        done                end
main        blocked:product     ask_owner
ask_owner   done                @caller
end         done                @end
EOF

cue main blocked "Need API choice." product
owner done "Use REST."
cue main done "Design after owner answer."

play "ask caller" main
expect_closed

printf 'ok: test_workflow_caller\n'