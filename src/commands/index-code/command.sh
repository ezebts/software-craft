#!/bin/bash
# description: Rebuild harness AST definition index (ast/)
# prompt: sc-project-index-code
set -euo pipefail

# shellcheck source=../../shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../shared/settings.sh"

AST_DIR="$INDEX_DIR/ast"

reset_ast_dir() {
    mkdir -p "$(dirname "$AST_DIR")"
    rm -rf "$AST_DIR"
    mkdir -p "$AST_DIR"
}

index_file() {
    local rel="$1" abs="$2" out grammar_path query_file
    sc_load_language "$rel" || return 0
    grammar_path="$PARSERS_DIR/$GRAMMAR"
    [ -d "$grammar_path" ] || return 0
    query_file="$QUERIES_DIR/${QUERY}.scm"
    [ -f "$query_file" ] || return 0
    out="$AST_DIR/$rel"
    mkdir -p "$(dirname "$out")"
    {
        printf '# %s\n' "$rel"
        tree-sitter query --scope "$SCOPE" -p "$grammar_path" -q "$query_file" "$abs" || true
    } >"$out"
}

sc_require_pinned tree-sitter
reset_ast_dir
cd "$PROJECT_ROOT"
while IFS= read -r -d '' rel; do
    [ -n "$rel" ] || continue
    [ -f "$rel" ] || continue
    index_file "$rel" "$PROJECT_ROOT/$rel"
done < <(sc_project_files)
