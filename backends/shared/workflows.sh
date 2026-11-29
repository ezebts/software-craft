sc_list_workflows() {
    local d f
    for d in "$WORKFLOWS_DIR"/*/; do
        [ -d "$d" ] || continue
        f="${d}workflow.sh"
        [ -f "$f" ] || continue
        printf '%s\n' "$f"
    done
}

sc_workflow_name() {
    local file="$1"
    printf '%s\n' "$(basename "$(dirname "$file")")"
}

sc_workflow_description() {
    local file="$1" desc
    desc="$(sed -n 's/^# description: //p' "$file" | head -n 1)"
    [ -n "$desc" ] || sc_die "missing '# description: ...' in $file"
    printf '%s\n' "$desc"
}

sc_effective_harness_workflow() {
    printf '%s\n' "${HARNESS_WORKFLOW:-$DEFAULT_HARNESS_WORKFLOW}"
}

sc_harness_workflow_script() {
    local name="${1:-$(sc_effective_harness_workflow)}"
    printf '%s\n' "$WORKFLOWS_DIR/$name/workflow.sh"
}

sc_validate_harness_workflow() {
    local script
    script="$(sc_harness_workflow_script)"
    [ -f "$script" ] || sc_die "unknown HARNESS_WORKFLOW '$(sc_effective_harness_workflow)' (missing $script)"
}

sc_list_workflow_names() {
    local wf
    while IFS= read -r wf; do
        [ -n "$wf" ] || continue
        sc_workflow_name "$wf"
    done < <(sc_list_workflows)
}

sc_owner_workflow_context() {
    local name wf wf_script wf_desc
    name="$(sc_effective_harness_workflow)"
    cat <<EOF

## Workflows

Start one from the repository root when the request is clear.
The configured default is marked below.

EOF
    while IFS= read -r wf; do
        [ -n "$wf" ] || continue
        wf_script="$(sc_harness_workflow_script "$wf")"
        [ -f "$wf_script" ] || continue
        wf_desc="$(sc_workflow_description "$wf_script")"
        if [ "$wf" = "$name" ]; then
            printf -- '- %s (configured): %s\n  sc-%s <change-id> <brief-file>\n' \
                "$wf" "$wf_desc" "$wf"
        else
            printf -- '- %s: %s\n  sc-%s <change-id> <brief-file>\n' \
                "$wf" "$wf_desc" "$wf"
        fi
    done < <(sc_list_workflow_names)
}

sc_script_description() {
    local file="$1" desc
    desc="$(sed -n 's/^# description: //p' "$file" | head -n 1)"
    [ -n "$desc" ] || sc_die "missing '# description: ...' in $file"
    printf '%s\n' "$desc"
}
