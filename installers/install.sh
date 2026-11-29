#!/bin/bash
set -euo pipefail

INSTALLERS_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$INSTALLERS_DIR/.." && pwd)"
DATA_DIR="${DATA_DIR:-$HOME/.local/share/software-craft}"
APP_DIR="$DATA_DIR/app"

published=0
for arg in "$@"; do
    [ "$arg" = --published ] && published=1
done

# shellcheck source=shared/publish.sh
source "$INSTALLERS_DIR/shared/publish.sh"

if [ "$published" -eq 0 ]; then
    root_real="$(readlink -f "$ROOT" 2>/dev/null || printf '%s\n' "$ROOT")"
    app_real="$(readlink -f "$APP_DIR" 2>/dev/null || printf '%s\n' "$APP_DIR")"
    if [ "$root_real" != "$app_real" ]; then
        sc_publish_tree "$ROOT" "$APP_DIR"
        exec "$APP_DIR/installers/install.sh" --published
    fi
fi

case "$(uname -s)" in
    Darwin)
        exec "$INSTALLERS_DIR/macos/install.sh"
        ;;
    Linux)
        exec "$INSTALLERS_DIR/linux/install.sh"
        ;;
    *)
        echo "install: no installer for $(uname -s)" >&2
        exit 1
        ;;
esac