#!/bin/bash
# --resume continues from the saved next step without repeating draft.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/scene.sh
source "$ROOT/tests/shared/scene.sh"

bootstrap
init_dev resume
export ESCALATE_STEP=escalate

steps <<'EOF'
draft   design
build   implement
finish  design
EOF

transitions <<'EOF'
draft   done            build
build   done            finish
finish  done            @end
EOF

cue build done "Implemented after resume."
cue finish done "Finish after resume."

printf 'RESULT: approve\nSUMMARY:\nproceed\n' >"$DEV_DIR/last_result"
sc_workflow_save_state build "" "" "$(cat "$DEV_DIR/last_result")"

play "resume test" --resume

assert_contains "$(cat "$DEV_DIR/state")" 'step=@end' 'resume state'
assert_contains "$(cat "$DEV_DIR/state")" 'build=1' 'resume visits'
assert_lacks "$(cat "$DEV_DIR/state")" 'draft=' 'resume skipped draft'

printf 'ok: test_workflow_resume\n'