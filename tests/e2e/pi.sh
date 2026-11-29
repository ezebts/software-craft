#!/bin/bash
# Manual end-to-end checklist with the real pi backend (run from a test repo).
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"

if ! command -v pi >/dev/null 2>&1; then
    printf 'e2e/pi: pi is not in PATH. Install pi, then re-run from a git project with gh auth.\n' >&2
    exit 1
fi

cat <<EOF
e2e/pi checklist (manual)

1. In your test repo (with remote + gh auth):
   software-craft init pi
2. Configure .pi/software-craft/settings (models per role). Authenticate the harness (e.g. pi) on your own.
3. software-craft sc "small change: add one line to README"
4. As owner, answer workflow requests with sc-reply <dev> <request-id> <file> through design -> confirm_proposal -> implement -> verify.
5. On confirm_delivery, approve push/PR.
6. Let finalize archive OpenSpec, commit, push, and open the PR.

Success: sc-close completes and a PR URL appears in the architect finalize SUMMARY.

When done, run: git -C <test-repo> log -1 && gh pr list --head <branch>
EOF
