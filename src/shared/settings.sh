SHARED_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=core.sh
source "$SHARED_DIR/core.sh"
# shellcheck source=project.sh
source "$SHARED_DIR/project.sh"
# shellcheck source=vcs.sh
source "$SHARED_DIR/vcs.sh"
# shellcheck source=languages.sh
source "$SHARED_DIR/languages.sh"
# shellcheck source=dependencies.sh
source "$SHARED_DIR/dependencies.sh"
# shellcheck source=versions.sh
source "$SHARED_DIR/versions.sh"
# shellcheck source=openspec.sh
source "$SHARED_DIR/openspec.sh"

# Software Craft layout
SOFTWARE_CRAFT_ROOT="$(cd "$SHARED_DIR/../.." && pwd)"
COMMANDS_DIR="$SOFTWARE_CRAFT_ROOT/src/commands"
WORKFLOWS_DIR="$SOFTWARE_CRAFT_ROOT/src/workflows"
SKILLS_DIR="$SOFTWARE_CRAFT_ROOT/src/skills"
AGENTS_DIR="$SOFTWARE_CRAFT_ROOT/src/agents"
QUERIES_DIR="$SHARED_DIR/queries"
BACKENDS_DIR="${BACKENDS_DIR:-$SOFTWARE_CRAFT_ROOT/backends}"

# Machine install locations
DATA_DIR="${DATA_DIR:-$HOME/.local/share/software-craft}"
BIN_DIR="$HOME/.local/bin"
PARSERS_DIR="${SOFTWARE_CRAFT_PARSERS:-$DATA_DIR/parsers}"

# Project settings
SETTINGS="HARNESS_SOFTWARE_OWNER HARNESS_SOFTWARE_ARCHITECT HARNESS_SOFTWARE_CODER HARNESS_SOFTWARE_QA HARNESS_WORKFLOW HARNESS_AGENT_TIMEOUT_SECONDS HARNESS_CODER_LIMIT HARNESS_PROMPT_DESIGN HARNESS_PROMPT_IMPLEMENT HARNESS_PROMPT_REVIEW HARNESS_PROMPT_FINALIZE HARNESS_PROMPT_TASK"
SETTINGS_TEMPLATE="$SHARED_DIR/settings.template"
OPENSPEC_CONFIG="$PROJECT_ROOT/openspec/config.yaml"
DEFAULT_OWNER_MODEL="anthropic/claude-sonnet-4-6:medium"
DEFAULT_HARNESS_WORKFLOW="spec-driven-implementation"
_discovered_backend=""
for d in "$BACKENDS_DIR"/*/; do
    [ -d "$d" ] || continue
    name="$(basename "$d")"
    [ "$name" = shared ] && continue
    if [ -d "$PROJECT_ROOT/.$name/software-craft" ]; then
        _discovered_backend="$name"
        break
    fi
done
unset d name
# Preserve an explicit PROJECT_BACKEND from the environment (e.g. tmux -e).
if [ -z "${PROJECT_BACKEND:-}" ]; then
    PROJECT_BACKEND="$_discovered_backend"
fi
unset _discovered_backend

# Backend state dir when init deployed one (e.g. .pi/software-craft).
sc_tool_state_dir() {
    local name d
    for d in "$BACKENDS_DIR"/*/; do
        [ -d "$d" ] || continue
        name="$(basename "$d")"
        [ "$name" = shared ] && continue
        if [ -d "$PROJECT_ROOT/.$name/software-craft" ]; then
            printf '%s\n' "$PROJECT_ROOT/.$name/software-craft"
            return 0
        fi
    done
    return 1
}

# SETTINGS_FILE, INDEX_DIR (non-git), PROJECT_BACKEND from tool state dir discovery.
sc_resolve_project_paths() {
    local tool_dir
    tool_dir="$(sc_tool_state_dir || true)"
    TOOL_STATE_DIR="$tool_dir"
    if [ -n "$TOOL_STATE_DIR" ]; then
        SETTINGS_FILE="$TOOL_STATE_DIR/settings"
        if [ -z "${PROJECT_BACKEND:-}" ]; then
            PROJECT_BACKEND="$(basename "$(dirname "$TOOL_STATE_DIR")")"
            PROJECT_BACKEND="${PROJECT_BACKEND#.}"
        fi
        sc_resolve_index_dir
    else
        SETTINGS_FILE="$PROJECT_ROOT/.software-craft"
        if [ -z "${PROJECT_BACKEND:-}" ]; then
            PROJECT_BACKEND=""
        fi
        sc_resolve_index_dir
    fi
}

sc_resolve_index_dir() {
    if [ "$IS_GIT_PROJECT" -eq 1 ]; then
        INDEX_DIR="$(git -C "$PROJECT_ROOT" rev-parse --absolute-git-dir)/harness-index"
        return 0
    fi
    if [ -n "${TOOL_STATE_DIR:-}" ]; then
        INDEX_DIR="$TOOL_STATE_DIR/harness-index"
    else
        INDEX_DIR="$PROJECT_ROOT/.harness-index"
    fi
}

sc_require_backend() {
    [ -n "${PROJECT_BACKEND:-}" ] || \
        sc_die "PROJECT_BACKEND is not set; run software-craft init <backend> first"
}

sc_resolve_project_paths

sc_load_project_settings() {
    local file="$SETTINGS_FILE"
    if [ ! -f "$file" ] && [ -f "$PROJECT_ROOT/.software-craft" ]; then
        file="$PROJECT_ROOT/.software-craft"
    fi
    if [ -f "$file" ]; then
        # shellcheck source=/dev/null
        source "$file"
    fi
    HARNESS_SOFTWARE_OWNER="${HARNESS_SOFTWARE_OWNER:-$DEFAULT_OWNER_MODEL}"
    HARNESS_SOFTWARE_ARCHITECT="${HARNESS_SOFTWARE_ARCHITECT:-}"
    HARNESS_SOFTWARE_CODER="${HARNESS_SOFTWARE_CODER:-}"
    HARNESS_SOFTWARE_QA="${HARNESS_SOFTWARE_QA:-}"
    HARNESS_WORKFLOW="${HARNESS_WORKFLOW:-$DEFAULT_HARNESS_WORKFLOW}"
    HARNESS_PROMPT_DESIGN="${HARNESS_PROMPT_DESIGN:-}"
    HARNESS_PROMPT_IMPLEMENT="${HARNESS_PROMPT_IMPLEMENT:-}"
    HARNESS_PROMPT_REVIEW="${HARNESS_PROMPT_REVIEW:-}"
    HARNESS_PROMPT_FINALIZE="${HARNESS_PROMPT_FINALIZE:-}"
    HARNESS_AGENT_TIMEOUT_SECONDS="${HARNESS_AGENT_TIMEOUT_SECONDS:-1800}"
    HARNESS_CODER_LIMIT="${HARNESS_CODER_LIMIT:-4}"
    if [ -z "$HARNESS_SOFTWARE_QA" ]; then
        HARNESS_SOFTWARE_QA="$HARNESS_SOFTWARE_CODER"
    fi
}

sc_require_setting() {
    local name="$1" value
    value="${!name:-}"
    [ -n "$value" ] || sc_die "set $name in $SETTINGS_FILE"
}

sc_load_project_settings
