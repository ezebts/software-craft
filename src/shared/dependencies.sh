# Prerequisites: checked, never installed
PREREQUISITES="git curl node npm awk"

# command      version   source
DEPENDENCIES='
tree-sitter    0.27.2    npm:tree-sitter-cli
repomix        1.19.0    npm:repomix
openspec       2.2.0     openspec-script
tmux           >=3.2     pkg:tmux
'

OPENSPEC_INSTALL_URL="https://openspec.dev/cli/install.sh"

# repository               ref
GRAMMARS='
tree-sitter-bash           v0.25.1
tree-sitter-javascript     v0.25.0
tree-sitter-typescript     v0.23.2
tree-sitter-python         v0.25.0
tree-sitter-go             v0.25.0
tree-sitter-rust           v0.24.2
'
