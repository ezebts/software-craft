#!/bin/bash
# description: Direct small change: implement, verify, deliver (no OpenSpec design)
# prompt: sc-direct-implementation
set -euo pipefail

_WORKFLOW_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=../../shared/settings.sh
source "$_WORKFLOW_DIR/../../shared/settings.sh"
# shellcheck source=../../shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../shared/results.sh
source "$SHARED_DIR/results.sh"
# shellcheck source=../../shared/agents.sh
source "$SHARED_DIR/agents.sh"
# shellcheck source=../../shared/workflow.sh
source "$SHARED_DIR/workflow.sh"

WORKFLOW_DIR="$_WORKFLOW_DIR"
: "${HARNESS_PROMPT_IMPLEMENT:=$WORKFLOW_DIR/implement.prompt}"
: "${HARNESS_PROMPT_REVIEW:=$WORKFLOW_DIR/review.prompt}"
: "${HARNESS_PROMPT_FINALIZE:=$WORKFLOW_DIR/finalize.prompt}"
export HARNESS_PROMPT_IMPLEMENT HARNESS_PROMPT_REVIEW HARNESS_PROMPT_FINALIZE

START_STEP=implement
export START_STEP

ESCALATE_STEP=confirm_delivery

STEPS='
implement           implement
ask_owner           ask
verify              review
confirm_delivery    confirm
finalize            finalize
close               close
'

TRANSITIONS='
implement           done              verify
implement           blocked:product   ask_owner
implement           blocked:design    ask_owner
ask_owner           done              @caller
verify              approve           confirm_delivery
verify              request_changes   implement
verify              blocked:product   ask_owner
verify              blocked:design    ask_owner
confirm_delivery    approve           finalize
confirm_delivery    request_changes   implement
confirm_delivery    blocked:design    ask_owner
finalize            done              close
finalize            blocked:product   ask_owner
finalize            blocked:design    ask_owner
close               done              @end
'

if [ "${SC_WORKFLOW_SOURCE_ONLY:-0}" != 1 ]; then
    sc_workflow_main "$@"
fi