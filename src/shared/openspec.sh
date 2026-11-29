sc_run_openspec_init() {
    OPENSPEC_NO_UPDATE_CHECK=1 openspec init --no-animation "$@" "$PROJECT_ROOT" </dev/null
}

# One tool id per line, parsed from openspec init --help.
sc_openspec_supported_tools() {
    local blob
    blob="$(openspec init --help 2>&1 | tr '\n' ' ')"
    printf '%s' "$blob" | sed -n 's/.*list of: \(.*\)/\1/p' |
        sed 's/ Also accepted.*//;s/\.$//' |
        tr ',' '\n' | sed 's/^ *//;s/ *$//;/^$/d'
}

sc_openspec_supports() {
    local tool="$1" id
    sc_require_pinned openspec
    while IFS= read -r id; do
        [ "$id" = "$tool" ] && return 0
    done < <(sc_openspec_supported_tools)
    return 1
}

sc_openspec_change_exists() {
    local id="$1"
    [ -d "$PROJECT_ROOT/openspec/changes/$id" ] && return 0
    [ -d "$PROJECT_ROOT/openspec/changes/archive" ] && \
        find "$PROJECT_ROOT/openspec/changes/archive" -type d -name "$id" 2>/dev/null | grep -q . && return 0
    return 1
}

sc_openspec_validate() {
    local id="$1"
    shift
    sc_require_pinned openspec
    if [ "${1:-}" = --strict ]; then
        openspec validate "$id" --strict
    else
        openspec validate "$id"
    fi
}

sc_init_openspec() {
    local tool="$1" had_config=0
    sc_require_pinned openspec
    [ -f "$OPENSPEC_CONFIG" ] && had_config=1
    if sc_openspec_supports "$tool"; then
        sc_run_openspec_init --scope global --tools "$tool"
    else
        echo "openspec does not support '$tool'; initializing without tools" >&2
        sc_run_openspec_init --tools none
    fi
    [ "$had_config" -eq 1 ] || rm -f "$OPENSPEC_CONFIG"
}