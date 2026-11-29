#!/bin/bash
# description: Rebuild harness layout index (layout/ zones via Repomix)
# prompt: sc-project-index-layout
set -euo pipefail

# shellcheck source=../../shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../shared/settings.sh"

LAYOUT_SPLIT="${HARNESS_LAYOUT_SPLIT_SIZE:-500kb}"
LAYOUT_DIR=
TOP_ZONES_FILE=
ROOT_FILES_FILE=
REPOMIX_IGNORE='**/harness-index/**,.git/**'

sc_require_pinned repomix

layout_clean() {
    rm -f "$INDEX_DIR/layout.md"
    rm -rf "$LAYOUT_DIR"
    mkdir -p "$LAYOUT_DIR"
}

layout_repomix_common() {
    repomix --compress --quiet --style markdown \
        --ignore "$REPOMIX_IGNORE" \
        "$@"
}

layout_finalize_zone_output() {
    local zone="$1"
    local first="$LAYOUT_DIR/${zone}.1.md"
    local second="$LAYOUT_DIR/${zone}.2.md"
    [ -f "$first" ] || return 0
    [ -f "$second" ] && return 0
    mv "$first" "$LAYOUT_DIR/${zone}.md"
}

layout_zone_pack() {
    local zone="$1" include="$2"
    layout_repomix_common \
        --include "$include" \
        --split-output "$LAYOUT_SPLIT" \
        -o "$LAYOUT_DIR/${zone}.md"
    layout_finalize_zone_output "$zone"
}

layout_classify_paths() {
    local rel top
    : >"$TOP_ZONES_FILE"
    : >"$ROOT_FILES_FILE"
    while IFS= read -r -d '' rel; do
        [ -n "$rel" ] || continue
        [ -f "$PROJECT_ROOT/$rel" ] || continue
        case "$rel" in
            */*)
                top="${rel%%/*}"
                printf '%s\n' "$top" >>"$TOP_ZONES_FILE"
                ;;
            *)
                printf '%s\n' "$rel" >>"$ROOT_FILES_FILE"
                ;;
        esac
    done < <(sc_project_files)
    sort -u "$TOP_ZONES_FILE" -o "$TOP_ZONES_FILE"
}

layout_build_root_include() {
    local f includes=()
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        includes+=("$f")
    done <"$ROOT_FILES_FILE"
    [ "${#includes[@]}" -gt 0 ] || return 1
    local IFS=,
    printf '%s\n' "${includes[*]}"
}

layout_index() {
    local include top
    LAYOUT_DIR="$INDEX_DIR/layout"
    mkdir -p "$INDEX_DIR"
    TOP_ZONES_FILE="$(mktemp)"
    ROOT_FILES_FILE="$(mktemp)"
    trap 'rm -f "$TOP_ZONES_FILE" "$ROOT_FILES_FILE"' RETURN

    cd "$PROJECT_ROOT"
    layout_clean
    layout_classify_paths

    layout_repomix_common --no-files -o "$LAYOUT_DIR/tree.md"

    while IFS= read -r top; do
        [ -n "$top" ] || continue
        layout_zone_pack "$top" "${top}/**"
    done <"$TOP_ZONES_FILE"

    include="$(layout_build_root_include || true)"
    if [ -n "$include" ]; then
        layout_zone_pack root "$include"
    fi
}

layout_index
