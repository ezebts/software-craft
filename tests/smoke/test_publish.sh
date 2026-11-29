#!/bin/bash
# Install publish: app copy under DATA_DIR and symlinks from ~/.local/bin (no deps/network).
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
# shellcheck source=../shared/assert.sh
source "$ROOT/tests/shared/assert.sh"

TMP="$(mktemp -d)"
trap 'rm -f "$ROOT/install-publish-sentinel"; rm -rf "$TMP"' EXIT

export HOME="$TMP/home"
export DATA_DIR="$TMP/data"
mkdir -p "$HOME/.local/bin"

# shellcheck source=../../installers/shared/publish.sh
source "$ROOT/installers/shared/publish.sh"
sc_publish_tree "$ROOT" "$DATA_DIR/app"

touch "$ROOT/install-publish-sentinel"
SC_INSTALL_SKIP_DEPS=1 bash "$DATA_DIR/app/installers/install.sh" --published

if [ -f "$DATA_DIR/app/install-publish-sentinel" ]; then
    fail "published install should not re-sync from checkout"
fi

want="$(readlink -f "$DATA_DIR/app/cli/software-craft")"
target="$(readlink -f "$HOME/.local/bin/software-craft" 2>/dev/null || true)"
[ -n "$target" ] || fail "missing ~/.local/bin/software-craft"
assert_eq "$target" "$want" "software-craft symlink"

printf 'ok: test_publish\n'