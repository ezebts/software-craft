# Workflow scene DSL for smoke tests. Expects ROOT to be set to the software-craft checkout.
# shellcheck source=assert.sh
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/assert.sh"
# shellcheck source=repo.sh
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/repo.sh"

# shellcheck source=../../src/shared/settings.sh
source "$ROOT/src/shared/settings.sh"
# shellcheck source=../../src/shared/dev.sh
source "$SHARED_DIR/dev.sh"
# shellcheck source=../../src/shared/results.sh
source "$SHARED_DIR/results.sh"
# shellcheck source=../../src/shared/agents.sh
source "$SHARED_DIR/agents.sh"

# shellcheck source=../../src/shared/workflow.sh
source "$SHARED_DIR/workflow.sh"

OWNER_QUEUE=""

bootstrap() {
    TMP="$(mktemp -d)"
    if [ "${SMOKE_KEEP_TMP:-0}" != 1 ]; then
        trap 'rm -rf "$TMP"' EXIT
    else
        printf 'scene TMP=%s\n' "$TMP" >&2
    fi

    export DATA_DIR="$TMP/data"
    export SC_FAKE_RESULTS="$TMP/integration-fake.txt"
    : >"$SC_FAKE_RESULTS"
    export OWNER_QUEUE="$TMP/owner-queue.txt"
    : >"$OWNER_QUEUE"
    export TMUX_TMPDIR="$TMP/tmux"
    mkdir -p "$DATA_DIR" "$TMUX_TMPDIR"
    make_project "$TMP/project"

    export SC_ROLE=owner
    export SC_OWNER=smoke-owner

    RESP_PID=""
    OWNER_STOP=""
}

steps() {
    STEPS="$(cat)"
    export STEPS
}

transitions() {
    TRANSITIONS="$(cat)"
    export TRANSITIONS
}

append_block() {
    local file="$1"
    shift
    if [ -s "$file" ]; then
        printf '\n---\n' >>"$file"
    fi
    printf '%s\n' "$@" >>"$file"
}

# cue <step> <status> <summary> [on]
cue() {
    local step="$1" status="$2" summary="$3" on="${4:-}"
    if [ -n "$on" ]; then
        append_block "$SC_FAKE_RESULTS" "STEP $step" "RESULT: $status" "ON: $on" "SUMMARY:" "$summary"
    else
        append_block "$SC_FAKE_RESULTS" "STEP $step" "RESULT: $status" "SUMMARY:" "$summary"
    fi
}

# owner <status> <summary> [on]
owner() {
    local status="$1" summary="$2" on="${3:-}"
    if [ -n "$on" ]; then
        append_block "$OWNER_QUEUE" "RESULT: $status" "ON: $on" "SUMMARY:" "$summary"
    else
        append_block "$OWNER_QUEUE" "RESULT: $status" "SUMMARY:" "$summary"
    fi
}

stop_owner() {
    [ -n "${OWNER_STOP:-}" ] && touch "$OWNER_STOP"
    [ -n "${RESP_PID:-}" ] && wait "$RESP_PID" 2>/dev/null || true
    RESP_PID=""
    OWNER_STOP=""
}

start_owner() {
    OWNER_STOP="$TMP/owner-stop-$$.txt"
    rm -f "$OWNER_STOP"
    bash "$ROOT/tests/shared/owner-responder.sh" \
        "$DEV_DIR/inbox" \
        "$OWNER_QUEUE" \
        "$DEV_KEY" \
        "$ROOT" \
        "$OWNER_STOP" &
    RESP_PID=$!
}

init_dev() {
    local change="$1" project_id
    sc_validate_change_id "$change"
    project_id="$(sc_project_id "$PROJECT_ROOT")"
    DEV_KEY="$(sc_dev_key "$project_id" "$change")"
    DEV_WORKTREE="$(sc_worktree_path "$project_id" "$change")"
    DEV_SESSION="sc-smoke-$change"
    DEV_PROJECT_ROOT="$PROJECT_ROOT"
    DEV_REF="$change"
    DEV_OWNER="$SC_OWNER"
    DEV_BACKEND=fake
    DEV_DIR="$(sc_dev_state_dir "$DEV_WORKTREE")"
    export DEV_KEY DEV_DIR DEV_WORKTREE DEV_REF DEV_SESSION DEV_OWNER DEV_BACKEND DEV_PROJECT_ROOT
    export SC_DEV="$DEV_KEY"
    mkdir -p "$(dirname "$DEV_WORKTREE")"
    rm -rf "$DEV_WORKTREE"
    rsync -a --exclude .git "$PROJECT_ROOT/" "$DEV_WORKTREE/"
    sc_write_dev_meta "$DEV_DIR"
    sc_ensure_dev_dirs
    printf 'Brief for %s\n' "$change" >"$DEV_DIR/brief.txt"
    tmux kill-session -t "$DEV_SESSION" 2>/dev/null || true
    tmux new-session -d -s "$DEV_SESSION" -n workflow -c "$DEV_WORKTREE" \
        -e "SC_DEV=$DEV_KEY" -e "DATA_DIR=$DATA_DIR" -e "PROJECT_BACKEND=$PROJECT_BACKEND" \
        -e "SC_FAKE_RESULTS=$SC_FAKE_RESULTS"
}

run_engine() {
    export INITIAL_REQUEST="$1"
    cd "$DEV_WORKTREE"
    if [ "${2:-}" = --resume ]; then
        sc_workflow_run --resume
    else
        export START_STEP="${2:-start}"
        sc_workflow_run
    fi
    cd "$ROOT"
}

expect_cues_spent() {
    if grep -qE '^(STEP |RESULT:)' "$SC_FAKE_RESULTS" 2>/dev/null; then
        fail "unexpected cues left in SC_FAKE_RESULTS:
$(cat "$SC_FAKE_RESULTS")"
    fi
}

expect_owner_spent() {
    if grep -qE '^RESULT:' "$OWNER_QUEUE" 2>/dev/null; then
        fail "unexpected owner replies left:
$(cat "$OWNER_QUEUE")"
    fi
}

expect_closed() {
    [ ! -d "$DEV_WORKTREE" ] || fail "expected worktree removed: $DEV_WORKTREE"
}

# play <request> <start-step|--resume>
play() {
    local started_owner=0
    if [ -s "$OWNER_QUEUE" ]; then
        start_owner
        started_owner=1
    fi
    run_engine "$@"
    if [ "$started_owner" -eq 1 ]; then
        stop_owner
        expect_owner_spent
    fi
    expect_cues_spent
}