# extension  query       grammar                             scope
LANGUAGES='
sh           bash        tree-sitter-bash                    source.bash
bash         bash        tree-sitter-bash                    source.bash
js           javascript  tree-sitter-javascript              source.js
mjs          javascript  tree-sitter-javascript              source.js
cjs          javascript  tree-sitter-javascript              source.js
jsx          javascript  tree-sitter-javascript              source.js
ts           typescript  tree-sitter-typescript/typescript   source.ts
tsx          tsx         tree-sitter-typescript/tsx          source.tsx
py           python      tree-sitter-python                  source.python
go           go          tree-sitter-go                      source.go
rs           rust        tree-sitter-rust                    source.rust
'

# Sets GRAMMAR, SCOPE, and QUERY for a project-relative file path.
sc_load_language() {
    local file="$1" base ext e q g s
    base="${file##*/}"
    ext="${base##*.}"
    ext="$(printf '%s' "$ext" | tr '[:upper:]' '[:lower:]')"
    while read -r e q g s; do
        [ -n "$e" ] || continue
        if [ "$e" = "$ext" ]; then
            QUERY="$q"
            GRAMMAR="$g"
            SCOPE="$s"
            return 0
        fi
    done <<EOF
$LANGUAGES
EOF
    return 1
}
