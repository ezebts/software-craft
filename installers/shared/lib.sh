LINKED_LIST="$DATA_DIR/linked"

sc_ensure_dirs() {
    mkdir -p "$DATA_DIR" "$PARSERS_DIR" "$BIN_DIR"
}

sc_check_prerequisites() {
    local cmd
    for cmd in $PREREQUISITES; do
        sc_require "$cmd"
    done
}

sc_warn_other_copies() {
    local cmd="$1" pin line path ver old_state
    pin="$(sc_pinned_version "$cmd")"
    old_state="$(set +o | grep pipefail || true)"
    set +e
    while IFS= read -r line; do
        path="${line#*is }"
        [ -x "$path" ] || continue
        ver="$("$path" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
        [ -n "$ver" ] || continue
        [ "$ver" = "$pin" ] && continue
        echo "install: $path has $cmd $ver; may shadow $pin in PATH" >&2
    done < <(type -ap "$cmd" 2>/dev/null || true)
    eval "$old_state"
}

sc_install_dependency() {
    local cmd="$1" pin source pkg npm_pkg
    pin="$(sc_pinned_version "$cmd")"
    if sc_is_pinned "$cmd"; then
        printf '%s %s: already installed\n' "$cmd" "$pin"
        sc_warn_other_copies "$cmd"
        return 0
    fi
    source="$(sc_dependency_source "$cmd")"
    case "$source" in
        npm:*)
            npm_pkg="${source#npm:}"
            mkdir -p "$DATA_DIR/npm"
            npm install -g "${npm_pkg}@${pin}" --prefix "$DATA_DIR/npm" --allow-scripts="${npm_pkg}"
            if [ -x "$DATA_DIR/npm/bin/$cmd" ]; then
                ln -sfn "$DATA_DIR/npm/bin/$cmd" "$BIN_DIR/$cmd"
            fi
            ;;
        openspec-script)
            sc_require curl
            curl -fsSL "$OPENSPEC_INSTALL_URL" | \
                OPENSPEC_VERSION="v${pin}" OPENSPEC_INSTALL_DIR="$BIN_DIR" sh
            ;;
        pkg:*)
            sc_system_install "${source#pkg:}"
            ;;
        *)
            sc_die "unknown dependency source for $cmd: $source"
            ;;
    esac
    PATH="$BIN_DIR:$PATH"
    sc_is_pinned "$cmd" || {
        local found
        found="$(sc_resolved_command "$cmd" 2>/dev/null || printf missing)"
        sc_die "failed to install $cmd $pin (found $found)"
    }
    sc_warn_other_copies "$cmd"
    printf '%s %s: installed\n' "$cmd" "$pin"
}

sc_install_dependencies() {
    local cmd
    while read -r cmd _ _; do
        [ -n "$cmd" ] || continue
        sc_install_dependency "$cmd"
    done <<EOF
$DEPENDENCIES
EOF
}

sc_check_grammar_pins() {
    local repo
    while IFS= read -r repo; do
        [ -n "$repo" ] || continue
        sc_grammar_ref "$repo" >/dev/null || sc_die "missing GRAMMARS pin for $repo"
    done < <(sc_unique_grammar_repos)
}

sc_install_parsers() {
    local repo ref dest at_ref
    while read -r repo ref; do
        [ -n "$repo" ] || continue
        dest="$PARSERS_DIR/$repo"
        if [ -d "$dest/.git" ]; then
            at_ref="$(git -C "$dest" describe --tags --exact-match 2>/dev/null || true)"
            if [ "$at_ref" = "$ref" ]; then
                printf '%s %s: already installed\n' "$repo" "$ref"
                continue
            fi
        fi
        rm -rf "$dest"
        git clone --depth 1 --branch "$ref" "https://github.com/tree-sitter/${repo}" "$dest"
        printf '%s %s: installed\n' "$repo" "$ref"
    done <<EOF
$GRAMMARS
EOF
}

sc_register_parsers_dir() {
    local cfg="$1" parsers="$2" dir
    dir="$(dirname "$cfg")"
    mkdir -p "$dir"
    node -e '
const fs = require("fs");
const cfg = process.argv[1];
const parsers = process.argv[2];
let doc = {};
if (fs.existsSync(cfg)) {
    doc = JSON.parse(fs.readFileSync(cfg, "utf8"));
}
if (!Array.isArray(doc["parser-directories"])) doc["parser-directories"] = [];
if (!doc["parser-directories"].includes(parsers)) doc["parser-directories"].push(parsers);
doc["parser-directories"].sort();
fs.writeFileSync(cfg, JSON.stringify(doc, null, 2) + "\n");
' "$cfg" "$parsers"
}

sc_unlink_previous() {
    local name path
    [ -f "$LINKED_LIST" ] || return 0
    while IFS= read -r name || [ -n "$name" ]; do
        [ -n "$name" ] || continue
        path="$BIN_DIR/$name"
        [ -L "$path" ] && rm -f "$path"
    done <"$LINKED_LIST"
}

sc_link_one() {
    local name="$1" src="$2"
    if [ -e "$BIN_DIR/$name" ] && [ ! -L "$BIN_DIR/$name" ]; then
        sc_die "refusing to replace non-symlink $BIN_DIR/$name"
    fi
    ln -sfn "$src" "$BIN_DIR/$name"
}

sc_link_commands() {
    local name f cli d
    cli="$SOFTWARE_CRAFT_ROOT/cli/software-craft"
    sc_unlink_previous
    : >"$LINKED_LIST.tmp"
    for d in "$COMMANDS_DIR"/*/ "$WORKFLOWS_DIR"/*/; do
        [ -d "$d" ] || continue
        f="${d}command.sh"
        [ -f "$f" ] || f="${d}workflow.sh"
        [ -f "$f" ] || continue
        name="sc-$(basename "$d")"
        sc_link_one "$name" "$f"
        printf '%s\n' "$name" >>"$LINKED_LIST.tmp"
    done
    if [ -f "$cli" ]; then
        sc_link_one "software-craft" "$cli"
        printf '%s\n' "software-craft" >>"$LINKED_LIST.tmp"
    fi
    mv "$LINKED_LIST.tmp" "$LINKED_LIST"
}

sc_add_local_bin_to_path() {
    local line rc
    line='export PATH="$HOME/.local/bin:$PATH"'
    if [[ "${SHELL:-}" == */zsh ]]; then
        rc="$HOME/.zshrc"
    elif [[ "${SHELL:-}" == */bash ]]; then
        rc="$HOME/.bashrc"
        [ -f "$rc" ] || rc="$HOME/.bash_profile"
    else
        return 0
    fi
    [ -f "$rc" ] || touch "$rc"
    grep -Fq '.local/bin' "$rc" && return 0
    printf '\n%s\n' "$line" >>"$rc"
}