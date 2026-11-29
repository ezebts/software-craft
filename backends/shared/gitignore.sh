# Rewrites a managed block in <root>/.gitignore from paths on stdin.
# Markers: # >>> software-craft <name> ... # <<< software-craft <name>
sc_write_gitignore_block() {
    local root="$1" name="$2"
    local gitignore="$root/.gitignore"
    local start="# >>> software-craft ${name}"
    local end="# <<< software-craft ${name}"
    local tmp paths_tmp path
    tmp="$(mktemp)"
    paths_tmp="$(mktemp)"

    while IFS= read -r path || [ -n "$path" ]; do
        [ -n "$path" ] || continue
        path="${path#/}"
        printf '/%s\n' "$path"
    done >"$paths_tmp"

    if [ -f "$gitignore" ]; then
        awk -v start="$start" -v end="$end" '
            $0 == start { skip = 1; next }
            $0 == end { skip = 0; next }
            !skip { print }
        ' "$gitignore" >"$tmp"
    else
        : >"$tmp"
    fi

    # Drop leading and trailing blank lines so rewrites stay stable.
    if [ -s "$tmp" ]; then
        awk '
            { lines[NR] = $0 }
            END {
                start = 1
                while (start <= NR && lines[start] == "") start++
                end = NR
                while (end >= start && lines[end] == "") end--
                for (i = start; i <= end; i++) print lines[i]
            }
        ' "$tmp" >"$tmp.trim"
        mv "$tmp.trim" "$tmp"
    fi

    if [ -s "$paths_tmp" ]; then
        if [ -s "$tmp" ]; then
            printf '\n' >>"$tmp"
        fi
        printf '%s\n' "$start" >>"$tmp"
        cat "$paths_tmp" >>"$tmp"
        printf '%s\n' "$end" >>"$tmp"
    fi

    mv "$tmp" "$gitignore"
    rm -f "$paths_tmp"
}
