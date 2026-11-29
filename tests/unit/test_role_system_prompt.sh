#!/bin/bash
# Assembled role system prompts include per-role skills in order (skills before agent.prompt).
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/assert.sh
source "$ROOT/tests/shared/assert.sh"
# shellcheck source=../../src/shared/settings.sh
source "$ROOT/src/shared/settings.sh"
# shellcheck source=../../src/shared/agents.sh
source "$SHARED_DIR/agents.sh"

architect="$(sc_write_role_system_prompt architect)"
coder="$(sc_write_role_system_prompt coder)"
qa="$(sc_write_role_system_prompt qa)"
owner="$(sc_write_role_system_prompt owner)"

assert_contains "$architect" 'name: ponytail' 'architect system prompt'
assert_contains "$architect" 'Use Ponytail at **lite**' 'architect trailer'
assert_contains "$coder" 'name: ponytail' 'coder system prompt'
assert_contains "$coder" 'Use Ponytail at **full**' 'coder trailer'
assert_contains "$qa" 'name: ponytail-review' 'qa system prompt'
assert_contains "$qa" 'Follow ponytail-review' 'qa trailer'
assert_lacks "$owner" 'name: ponytail' 'owner system prompt'
assert_lacks "$owner" 'ponytail-review' 'owner system prompt'

architect_pos_skill="$(printf '%s' "$architect" | grep -n '^# Ponytail$' | head -n 1 | cut -d: -f1)"
architect_pos_trailer="$(printf '%s' "$architect" | grep -n 'Use Ponytail at \*\*lite\*\*' | head -n 1 | cut -d: -f1)"
if [ -z "$architect_pos_skill" ] || [ -z "$architect_pos_trailer" ] || [ "$architect_pos_trailer" -le "$architect_pos_skill" ]; then
    fail "architect: agent.prompt should follow ponytail skill"
fi

coder_pos_skill="$(printf '%s' "$coder" | grep -n '^# Ponytail$' | head -n 1 | cut -d: -f1)"
coder_pos_trailer="$(printf '%s' "$coder" | grep -n 'Use Ponytail at \*\*full\*\*' | head -n 1 | cut -d: -f1)"
if [ -z "$coder_pos_skill" ] || [ -z "$coder_pos_trailer" ] || [ "$coder_pos_trailer" -le "$coder_pos_skill" ]; then
    fail "coder: agent.prompt should follow ponytail skill"
fi

printf 'ok: test_role_system_prompt\n'