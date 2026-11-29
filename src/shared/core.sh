sc_die() {
    echo "$(basename "$0"): $*" >&2
    exit 1
}

sc_require() {
    local cmd="$1"
    command -v "$cmd" >/dev/null 2>&1 || sc_die "$cmd not in PATH"
}
