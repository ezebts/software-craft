# Test assertions. Source from tests/unit and tests/smoke (not run directly).

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

assert_eq() {
    local got="$1" want="$2" msg="$3"
    [ "$got" = "$want" ] || fail "$msg: expected '$want', got '$got'"
}

assert_contains() {
    local text="$1" needle="$2" msg="$3"
    printf '%s' "$text" | grep -qF "$needle" || fail "$msg: missing '$needle'"
}

assert_lacks() {
    local text="$1" needle="$2" msg="$3"
    if printf '%s' "$text" | grep -qF "$needle"; then
        fail "$msg: unexpected '$needle'"
    fi
}