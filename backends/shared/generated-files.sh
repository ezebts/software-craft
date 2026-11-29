# Caller sets PROJECT_ROOT and MANIFEST before using these functions.

sc_remove_generated() {
    local path
    mkdir -p "$(dirname "$MANIFEST")"
    if [ -f "$MANIFEST" ]; then
        while IFS= read -r path || [ -n "$path" ]; do
            [ -n "$path" ] || continue
            rm -rf "$PROJECT_ROOT/$path"
        done <"$MANIFEST"
    fi
    : >"$MANIFEST.tmp"
}

sc_note_replaced() {
    local rel="$1"
    [ -e "$PROJECT_ROOT/$rel" ] || return 0
    [ -f "$MANIFEST" ] || {
        echo "$(basename "$0"): replacing $rel" >&2
        return 0
    }
    grep -qxF "$rel" "$MANIFEST" && return 0
    echo "$(basename "$0"): replacing $rel" >&2
}

sc_record_generated() {
    printf '%s\n' "$1" >>"$MANIFEST.tmp"
}

sc_install_dir() {
    local src="$1" rel="$2"
    sc_note_replaced "$rel"
    rm -rf "$PROJECT_ROOT/$rel"
    mkdir -p "$PROJECT_ROOT/$rel"
    cp -R "$src/." "$PROJECT_ROOT/$rel/"
    sc_record_generated "$rel"
}

sc_install_file() {
    local src="$1" rel="$2"
    sc_note_replaced "$rel"
    mkdir -p "$(dirname "$PROJECT_ROOT/$rel")"
    cp "$src" "$PROJECT_ROOT/$rel"
    sc_record_generated "$rel"
}

sc_install_output() {
    local rel="$1"
    sc_note_replaced "$rel"
    mkdir -p "$(dirname "$PROJECT_ROOT/$rel")"
    cat >"$PROJECT_ROOT/$rel"
    sc_record_generated "$rel"
}

sc_save_generated() {
    mv "$MANIFEST.tmp" "$MANIFEST"
}
