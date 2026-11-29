# Workflow <-> owner request/reply channel. Requires settings, dev, results.

OWNER_NUDGE_QUIET_SECONDS="${OWNER_NUDGE_QUIET_SECONDS:-3}"

sc_owner_nudge_dir() {
    local owner_id="$1"
    printf '%s/owners/%s/nudge\n' "$DATA_DIR" "$owner_id"
}

sc_owner_session() {
    local owner_id="$1"
    printf 'sc-owner-%s\n' "$owner_id"
}

sc_owner_channel() {
    printf 'sc-dev-%s-owner\n' "$DEV_KEY"
}

sc_owner_request_id_from_path() {
    local path="$1" base
    base="$(basename "$path")"
    case "$base" in *.request) printf '%s\n' "${base%.request}" ;; *) printf '%s\n' "$base" ;; esac
}

sc_owner_reply_path() {
    local request_id="$1"
    printf '%s\n' "$DEV_DIR/replies/${request_id}.reply"
}

sc_owner_nudge_drain_loop() {
    local owner_id="$1" session dir target oldest now activity limit
    session="$(sc_owner_session "$owner_id")"
    dir="$(sc_owner_nudge_dir "$owner_id")"
    limit="$OWNER_NUDGE_QUIET_SECONDS"
    while true; do
        oldest="$(ls -1t "$dir"/*.nudge 2>/dev/null | tail -n 1 || true)"
        [ -n "$oldest" ] || break
        if ! tmux has-session -t "$session" 2>/dev/null; then
            rm -f "$dir"/*.nudge 2>/dev/null || true
            break
        fi
        target="$session"
        while true; do
            now="$(date +%s)"
            activity="$(tmux display-message -p -t "$target" '#{pane_activity}' 2>/dev/null || printf '0')"
            [ "$((now - activity))" -ge "$limit" ] && break
            sleep 0.25
        done
        tmux send-keys -t "$target" -l "$(cat "$oldest")"
        tmux send-keys -t "$target" Enter
        rm -f "$oldest"
    done
}

sc_owner_nudge_ensure_drainer() {
    local owner_id="$1" dir pidfile pid
    dir="$(sc_owner_nudge_dir "$owner_id")"
    mkdir -p "$dir"
    pidfile="$dir/drainer.pid"
    if [ -f "$pidfile" ]; then
        pid="$(cat "$pidfile" 2>/dev/null || true)"
        if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
            return 0
        fi
    fi
    (
        printf '%s\n' "$$" >"$pidfile"
        sc_owner_nudge_drain_loop "$owner_id"
        rm -f "$pidfile"
    ) &
}

# Queue text for the owner session; delivered after the pane is quiet.
sc_owner_nudge_enqueue() {
    local owner_id="$1" message="$2" session dir ts file
    session="$(sc_owner_session "$owner_id")"
    tmux has-session -t "$session" 2>/dev/null || return 0
    dir="$(sc_owner_nudge_dir "$owner_id")"
    mkdir -p "$dir"
    ts="$(date -u +%Y%m%dT%H%M%SZ)"
    file="$dir/${ts}_$$.nudge"
    printf '%s' "$message" >"$file"
    sc_owner_nudge_ensure_drainer "$owner_id"
}

# Writes a request file and notifies the owner when idle. Prints the request id.
sc_owner_request() {
    local kind="$1" prompt="$2" step="${3:-}" owner_id ts request_id path channel
    owner_id="${DEV_OWNER:-${SC_OWNER:-}}"
    [ -n "$owner_id" ] || sc_die "DEV_OWNER is not set"
    mkdir -p "$DEV_DIR/inbox"
    ts="$(date -u +%Y%m%dT%H%M%SZ)"
    request_id="${ts}_${DEV_KEY}"
    path="$DEV_DIR/inbox/${request_id}.request"
    {
        printf 'dev: %s\n' "$DEV_KEY"
        printf 'project: %s\n' "$DEV_PROJECT_ROOT"
        printf 'change: %s\n' "$DEV_REF"
        printf 'step: %s\n' "$step"
        printf 'kind: %s\n' "$kind"
        printf 'request_id: %s\n' "$request_id"
        printf '\n%s\n' "$prompt"
    } >"$path"
    channel="$(sc_owner_channel)"
    tmux wait-for -u "$channel" 2>/dev/null || true
    sc_owner_nudge_enqueue "$owner_id" "[$DEV_REF] new request: $path (use sc-reply $DEV_KEY $request_id <file>)"
    printf '%s\n' "$request_id"
}

sc_owner_read_reply() {
    local reply_path="$1"
    [ -f "$reply_path" ] || return 1
    cat "$reply_path"
}

# -u drops a signal posted before we waited; the second wait blocks until sc-reply.
sc_owner_wait_reply() {
    local request_id="$1" channel reply_path
    [ -n "$request_id" ] || sc_die "sc_owner_wait_reply: request id required"
    reply_path="$(sc_owner_reply_path "$request_id")"
    channel="$(sc_owner_channel)"
    while true; do
        sc_owner_read_reply "$reply_path" && return 0
        tmux wait-for -u "$channel" 2>/dev/null || true
        sc_owner_read_reply "$reply_path" && return 0
        tmux wait-for "$channel"
        sc_owner_read_reply "$reply_path" && return 0
    done
}

# Ask the owner a work question; returns RESULT block.
sc_owner_ask() {
    local request="$1" step="${2:-ask}" request_id
    request_id="$(sc_owner_request work "$request" "$step")"
    sc_owner_wait_reply "$request_id"
}

# Ask the owner for a review decision; returns RESULT block.
sc_owner_confirm() {
    local request="$1" step="${2:-confirm}" request_id
    request_id="$(sc_owner_request review "$request" "$step")"
    sc_owner_wait_reply "$request_id"
}