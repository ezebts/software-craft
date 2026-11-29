# Common install steps. Requires settings.sh, lib.sh, and sc_system_install for pkg:* deps.

PATH="$BIN_DIR:$PATH"
export PATH

sc_check_prerequisites
sc_ensure_dirs

if [ "${SC_INSTALL_SKIP_DEPS:-0}" != 1 ]; then
    sc_install_dependencies
    sc_check_grammar_pins
    sc_install_parsers
    sc_register_parsers_dir \
        "${XDG_CONFIG_HOME:-$HOME/.config}/tree-sitter/config.json" \
        "$PARSERS_DIR"
else
    mkdir -p "$PARSERS_DIR" "$DATA_DIR/npm"
fi

sc_link_commands
sc_add_local_bin_to_path