#!/bin/bash
# Background owner: answers inbox requests using a --- separated reply queue.
set -euo pipefail

inbox="${1:-}"
queue="${2:-}"
dev_key="${3:-}"
root="${4:-}"
stop_file="${5:-}"

[ -n "$inbox" ] && [ -n "$queue" ] && [ -n "$dev_key" ] && [ -n "$root" ] || exit 1

# shellcheck source=../../src/shared/settings.sh
source "$root/src/shared/settings.sh"

pop_queue() {
    local file="$1" first rest
    [ -f "$file" ] || return 1
    first="$(awk 'BEGIN{p=1} /^---$/{exit} {print}' "$file")"
    rest="$(awk 'BEGIN{s=0} /^---$/{if (s) print; s=1; next} s{print}' "$file")"
    printf '%s\n' "$rest" >"$file"
    [ -n "$first" ] || return 1
    printf '%s\n' "$first"
}

reply_bin="$root/src/commands/reply/command.sh"

while [ ! -f "$stop_file" ]; do
    found=0
    for req in "$inbox"/*.request; do
        [ -f "$req" ] || continue
        found=1
        request_id="$(basename "$req" .request)"
        block="$(pop_queue "$queue")" || {
            printf 'owner-responder: queue exhausted at %s\n' "$req" >&2
            exit 1
        }
        tmp="$(mktemp)"
        printf '%s\n' "$block" >"$tmp"
        bash "$reply_bin" "$dev_key" "$request_id" "$tmp" >/dev/null
        rm -f "$tmp" "$req"
    done
    [ "$found" -eq 0 ] && sleep 0.05
done