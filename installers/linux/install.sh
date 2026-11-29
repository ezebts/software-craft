#!/bin/bash
set -euo pipefail

# shellcheck source=../../src/shared/settings.sh
source "$(dirname "$(readlink -f "$0")")/../../src/shared/settings.sh"

# Installs a system package. Used by pkg:* dependency sources.
sc_system_install() {
    local pkg="$1"
    command -v sudo >/dev/null 2>&1 || sc_die "sudo not in PATH"
    if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update -qq
        DEBIAN_FRONTEND=noninteractive sudo apt-get install -y "$pkg"
        return 0
    fi
    if command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y "$pkg"
        return 0
    fi
    if command -v pacman >/dev/null 2>&1; then
        sudo pacman -S --noconfirm "$pkg"
        return 0
    fi
    sc_die "no supported package manager for pkg:$pkg (need apt, dnf, or pacman)"
}

# shellcheck source=../shared/lib.sh
source "$SOFTWARE_CRAFT_ROOT/installers/shared/lib.sh"
# shellcheck source=../shared/run.sh
source "$SOFTWARE_CRAFT_ROOT/installers/shared/run.sh"