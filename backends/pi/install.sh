#!/bin/bash
set -euo pipefail

cd "${1:-.}"

# shellcheck source=../../src/shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../src/shared/settings.sh"
# shellcheck source=../shared/generated-files.sh
source "$BACKENDS_DIR/shared/generated-files.sh"
# shellcheck source=../shared/workflows.sh
source "$BACKENDS_DIR/shared/workflows.sh"

BACKEND="$BACKENDS_DIR/pi"
MANIFEST="$PROJECT_ROOT/.pi/software-craft/manifest"
TEMPLATE="$BACKEND/templates/workflow-prompt.md"
COMMAND_TEMPLATE="$BACKEND/templates/command-prompt.md"
ADAPTER="$BACKEND/adapter.sh"
SC_TEMPLATE="$BACKEND/templates/sc-prompt.md"

EXPOSED_COMMANDS="index-code index-layout"

install_skills() {
    local skill_dir name
    for skill_dir in "$SKILLS_DIR"/*/; do
        [ -d "$skill_dir" ] || continue
        name="$(basename "$skill_dir")"
        sc_install_dir "$skill_dir" ".pi/skills/$name"
    done
}

install_sc_prompt() {
    sed -e "s|{{script}}|$COMMANDS_DIR/open-session/command.sh|g" \
        "$SC_TEMPLATE" | sc_install_output ".pi/prompts/sc.md"
}

# Slash-command file name from # prompt: (defaults to workflow directory name).
prompt_name() {
    local file="$1" name
    name="$(sed -n 's/^# prompt: //p' "$file" | head -n 1)"
    if [ -n "$name" ]; then
        printf '%s\n' "$name"
        return 0
    fi
    sc_workflow_name "$file"
}

install_workflow_prompts() {
    local wf name desc
    while IFS= read -r wf; do
        [ -f "$wf" ] || continue
        name="$(prompt_name "$wf")"
        desc="$(sc_workflow_description "$wf")"
        sed \
            -e "s|{{description}}|${desc}|g" \
            -e "s|{{script}}|${wf}|g" \
            -e "s|{{adapter}}|${ADAPTER}|g" \
            "$TEMPLATE" | sc_install_output ".pi/prompts/${name}.md"
    done < <(sc_list_workflows)
}

install_command_prompts() {
    local cmd name desc script
    for cmd in $EXPOSED_COMMANDS; do
        script="$COMMANDS_DIR/$cmd/command.sh"
        [ -f "$script" ] || sc_die "missing command $cmd"
        name="$(prompt_name "$script")"
        desc="$(sc_script_description "$script")"
        sed \
            -e "s|{{description}}|${desc}|g" \
            -e "s|{{script}}|${script}|g" \
            "$COMMAND_TEMPLATE" | sc_install_output ".pi/prompts/${name}.md"
    done
}

sc_remove_generated
install_skills
install_sc_prompt
install_workflow_prompts
install_command_prompts
sc_save_generated
