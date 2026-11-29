#!/bin/bash
# description: Spec-driven design, implementation, review, and archive
# prompt: sc-driven-implementation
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
# shellcheck source=../../shared/tasks.sh
source "$SHARED_DIR/tasks.sh"

WORKFLOW_DIR="$_WORKFLOW_DIR"
: "${HARNESS_PROMPT_DESIGN:=$WORKFLOW_DIR/design.prompt}"
: "${HARNESS_PROMPT_IMPLEMENT:=$WORKFLOW_DIR/implement.prompt}"
: "${HARNESS_PROMPT_REVIEW:=$WORKFLOW_DIR/review.prompt}"
: "${HARNESS_PROMPT_FINALIZE:=$WORKFLOW_DIR/finalize.prompt}"
: "${HARNESS_PROMPT_TASK:=$WORKFLOW_DIR/task.prompt}"
export HARNESS_PROMPT_DESIGN HARNESS_PROMPT_IMPLEMENT HARNESS_PROMPT_REVIEW HARNESS_PROMPT_FINALIZE HARNESS_PROMPT_TASK

START_STEP=design
export START_STEP

ESCALATE_STEP=escalate

STEPS='
design              design
ask_owner           ask
confirm_proposal    confirm
implement           implement
review_design       design
verify              review
escalate            confirm
confirm_delivery    confirm
finalize            finalize
close               close
'

TRANSITIONS='
design              done              confirm_proposal
design              blocked:product   ask_owner
design              blocked:design    ask_owner
ask_owner           done              @caller
confirm_proposal    approve           implement
confirm_proposal    request_changes   design
confirm_proposal    blocked:design    design
implement           done              verify
implement           blocked:design    review_design
implement           blocked:product   ask_owner
review_design       done              implement
review_design       blocked:product   ask_owner
verify              approve           confirm_delivery
verify              request_changes   implement
verify              blocked:design    review_design
verify              blocked:product   escalate
escalate            approve           confirm_delivery
escalate            request_changes   implement
escalate            blocked:design    review_design
escalate            blocked:product   ask_owner
confirm_delivery    approve           finalize
confirm_delivery    request_changes   implement
confirm_delivery    blocked:design    review_design
finalize            done              close
finalize            blocked:product   ask_owner
finalize            blocked:design    ask_owner
close               done              @end
'

workflow_before_create() {
    local change_id="$1"
    [ -d "$PROJECT_ROOT/openspec" ] || sc_die "openspec/ is missing; run software-craft init first"
    if sc_openspec_change_exists "$change_id"; then
        sc_die "change id already exists: $change_id"
    fi
}

# Prints a request_changes RESULT when confirm_proposal must not proceed.
# Returns 1 when the proposal is ready to confirm.
proposal_request_changes() {
    local graph msg
    if ! sc_openspec_validate "$DEV_REF" --strict >/dev/null 2>&1; then
        printf 'RESULT: request_changes\nSUMMARY:\nopenspec validate --strict failed for %s. Return to design.\n' "$DEV_REF"
        return 0
    fi
    if sc_vcs_is_dirty "$DEV_WORKTREE"; then
        printf 'RESULT: request_changes\nSUMMARY:\nWorktree is dirty before confirmation. Commit planning artifacts in design.\n'
        return 0
    fi
    graph="$(sc_tasks_graph_path "$DEV_WORKTREE" "$DEV_REF")"
    if ! msg="$(sc_tasks_validate "$graph")"; then
        printf 'RESULT: request_changes\nSUMMARY:\n%s\n' "$msg"
        return 0
    fi
    return 1
}

sc_workflow_run_command() {
    local command="$1" request="$2"
    if [ "$command" = confirm ] && [ "${WF_CURRENT_STEP:-}" = confirm_proposal ]; then
        proposal_request_changes && return 0
    fi
    sc_workflow_invoke_command "$command" "$request"
}

if [ "${SC_WORKFLOW_SOURCE_ONLY:-0}" != 1 ]; then
    sc_workflow_main "$@"
fi