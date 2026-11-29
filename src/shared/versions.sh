sc_dependency_field() {
    local cmd="$1" field="$2" name ver src
    while read -r name ver src; do
        [ -n "$name" ] || continue
        if [ "$name" = "$cmd" ]; then
            case "$field" in
                version) printf '%s\n' "$ver" ;;
                source) printf '%s\n' "$src" ;;
            esac
            return 0
        fi
    done <<EOF
$DEPENDENCIES
EOF
    return 1
}

sc_pinned_version() {
    sc_dependency_field "$1" version
}

sc_dependency_source() {
    sc_dependency_field "$1" source
}

sc_resolved_command() {
    local cmd="$1"
    if [ -n "${BIN_DIR:-}" ] && [ -x "$BIN_DIR/$cmd" ]; then
        printf '%s\n' "$BIN_DIR/$cmd"
    else
        command -v "$cmd" 2>/dev/null
    fi
}

# First version-like token from --version / -V output (supports 3.5a, 0.27.2).
sc_installed_version() {
    local cmd="$1" raw path
    path="$(sc_resolved_command "$cmd")" || return 1
    case "$cmd" in
        tmux) raw="$("$path" -V 2>/dev/null)" || return 1 ;;
        *) raw="$("$path" --version 2>/dev/null)" || return 1 ;;
    esac
    printf '%s' "$raw" | grep -oE '[0-9]+\.[0-9]+[[:alnum:].]*' | head -1
}

# Prints major minor patch as three integers (letters in patch become 0).
sc_version_ints() {
    local ver="$1" major minor patch rest
    major="${ver%%.*}"
    rest="${ver#*.}"
    if [ "$rest" = "$ver" ]; then
        printf '%s 0 0\n' "$major"
        return 0
    fi
    minor="${rest%%.*}"
    if [ "$minor" = "$rest" ]; then
        minor="$(printf '%s' "$minor" | grep -oE '^[0-9]+')"
        printf '%s %s 0\n' "$major" "${minor:-0}"
        return 0
    fi
    patch="${rest#*.}"
    patch="$(printf '%s' "$patch" | grep -oE '^[0-9]+')"
    printf '%s %s %s\n' "$major" "$minor" "${patch:-0}"
}

# True when $1 >= $2 (numeric major.minor.patch).
sc_version_ge() {
    local left="$1" right="$2" a_maj a_min a_pat b_maj b_min b_pat
    # shellcheck disable=SC2086
    set -- $(sc_version_ints "$left")
    a_maj=$1 a_min=$2 a_pat=$3
    # shellcheck disable=SC2086
    set -- $(sc_version_ints "$right")
    b_maj=$1 b_min=$2 b_pat=$3
    [ "$a_maj" -gt "$b_maj" ] && return 0
    [ "$a_maj" -lt "$b_maj" ] && return 1
    [ "$a_min" -gt "$b_min" ] && return 0
    [ "$a_min" -lt "$b_min" ] && return 1
    [ "$a_pat" -ge "$b_pat" ]
}

sc_is_pinned() {
    local cmd="$1" pin installed min
    pin="$(sc_pinned_version "$cmd")" || return 1
    installed="$(sc_installed_version "$cmd")" || return 1
    case "$pin" in
        '>='*)
            min="${pin#>=}"
            sc_version_ge "$installed" "$min"
            ;;
        *)
            [ "$installed" = "$pin" ]
            ;;
    esac
}

sc_require_pinned() {
    local cmd="$1" pin installed
    pin="$(sc_pinned_version "$cmd")" || sc_die "no pin for $cmd in dependencies.sh"
    if sc_is_pinned "$cmd"; then
        return 0
    fi
    installed="$(sc_installed_version "$cmd" 2>/dev/null || true)"
    if [ -n "$installed" ]; then
        sc_die "$cmd $pin required (found $installed); run installers/install.sh"
    fi
    sc_die "$cmd $pin required; run installers/install.sh"
}

sc_grammar_ref() {
    local repo="$1" name ref
    while read -r name ref; do
        [ -n "$name" ] || continue
        [ "$name" = "$repo" ] && printf '%s\n' "$ref" && return 0
    done <<EOF
$GRAMMARS
EOF
    return 1
}

sc_unique_grammar_repos() {
    local e q g s repo
    {
        while read -r e q g s; do
            [ -n "$g" ] || continue
            repo="${g%%/*}"
            printf '%s\n' "$repo"
        done <<EOF
$LANGUAGES
EOF
    } | sort -u
}
