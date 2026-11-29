#!/bin/bash
set -euo pipefail

# shellcheck source=../../src/shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../src/shared/settings.sh"

# Installs or upgrades a Homebrew package. Used by pkg:* dependency sources.
sc_system_install() {
    local pkg="$1"
    sc_require brew
    if brew list --versions "$pkg" >/dev/null 2>&1; then
        brew upgrade "$pkg"
    else
        brew install "$pkg"
    fi
}

sc_require brew

# shellcheck source=../shared/lib.sh
source "$SOFTWARE_CRAFT_ROOT/installers/shared/lib.sh"
# shellcheck source=../shared/run.sh
source "$SOFTWARE_CRAFT_ROOT/installers/shared/run.sh"