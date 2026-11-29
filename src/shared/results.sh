# Parses and validates agent RESULT blocks.
#
# RESULT: done | blocked | approve | request_changes
# ON: product | design | environment   (only with blocked)
# SUMMARY:
# <body>

sc_result_status() {
    local block="$1"
    printf '%s\n' "$block" | sed -n 's/^RESULT:[[:space:]]*//p' | head -n 1 | tr -d '\r'
}

sc_result_on() {
    local block="$1"
    printf '%s\n' "$block" | sed -n 's/^ON:[[:space:]]*//p' | head -n 1 | tr -d '\r'
}

sc_result_summary() {
    local block="$1"
    printf '%s\n' "$block" | awk '
        BEGIN { printing = 0 }
        /^SUMMARY:[[:space:]]*$/ { printing = 1; next }
        /^SUMMARY:[[:space:]]+/ {
            printing = 1
            sub(/^SUMMARY:[[:space:]]+/, "")
            print
            next
        }
        printing { print }
    '
}

# Extracts the last RESULT block from a log/text blob.
sc_result_from_text() {
    local text="$1"
    printf '%s\n' "$text" | awk '
        /^RESULT:[[:space:]]*/ {
            block = $0
            next
        }
        block != "" {
            block = block ORS $0
        }
        END {
            if (block != "") print block
        }
    '
}

sc_result_allowed() {
    local kind="$1" status="$2"
    case "$kind" in
        work)
            case "$status" in
                done|blocked) return 0 ;;
            esac
            ;;
        review)
            case "$status" in
                approve|request_changes|blocked) return 0 ;;
            esac
            ;;
    esac
    return 1
}

# Validates a RESULT block for a step kind. Prints the block on success.
sc_validate_result() {
    local kind="$1" block="$2" status on
    status="$(sc_result_status "$block")"
    [ -n "$status" ] || return 1
    sc_result_allowed "$kind" "$status" || return 1
    if [ "$status" = blocked ]; then
        on="$(sc_result_on "$block")"
        case "$on" in
            product|design|environment) ;;
            *) return 1 ;;
        esac
    fi
    printf '%s\n' "$block"
}

sc_failed_result() {
    local summary="$1"
    printf 'RESULT: failed\nSUMMARY:\n%s\n' "$summary"
}

sc_is_blocked() {
    local block="$1" want_on="${2:-}" status on
    status="$(sc_result_status "$block")"
    [ "$status" = blocked ] || return 1
    [ -z "$want_on" ] && return 0
    on="$(sc_result_on "$block")"
    [ "$on" = "$want_on" ]
}
