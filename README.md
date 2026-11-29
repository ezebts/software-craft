## SoftwareCraft

A simple software factory: agentic skills and tools for software crafters.

### Dependencies

Prerequisites on your machine: `git`, `curl`, `node`, `npm`, and `awk`.

Run `installers/install.sh` once per machine (macOS or Linux). It copies the product to `~/.local/share/software-craft/app`, installs pinned versions of tree-sitter, repomix, openspec, Tree-sitter grammars, and tmux when needed (Homebrew on macOS, apt/dnf/pacman on Linux), and links commands into `~/.local/bin` as `sc-<name>`. Pins live in [`src/shared/dependencies.sh`](src/shared/dependencies.sh).

The coding harness itself (for example `pi`) is chosen and installed by you. Software Craft does not install it.

### Fist Steps

1. Install machine deps: `git`, `curl`, `node`, `npm`, and `awk`; run `installers/install.sh` for tmux (minimum version pinned there).
2. Run `installers/install.sh` from this checkout (publishes to `~/.local/share/software-craft/app` and links `sc-*` into `~/.local/bin`). You can move or delete the checkout afterward; re-run the installer after `git pull` to refresh the published copy.
3. Install and sign in to your harness (for example `pi`) and ensure it is on your `PATH`.
4. In a git project with a remote (and `gh` authenticated if you want finalize to open a PR):
   - `software-craft init pi`
   - Edit `.pi/software-craft/settings` (models per role and optional `HARNESS_WORKFLOW`).
   - Commit `openspec/` scaffolding if prompted.
5. Start work: `software-craft sc` or `software-craft sc "describe the change"` (or `/sc` with optional text inside pi after init). Use `/sc-direct-implementation` from the owner session for small direct changes; use the configured `HARNESS_WORKFLOW` (default spec-driven, `/sc-driven-implementation` in pi) when design and OpenSpec are needed.

### Updating

1. `git pull` in the Software Craft checkout.
2. `installers/install.sh` (relinks commands and upgrades anything not pinned).
3. `software-craft init <backend>` in each project that uses a harness (regenerates managed files; never overwrites project settings).

### Project settings

`software-craft init <backend>` creates commented settings when missing, preferring the tool state dir (e.g. `.pi/software-craft/settings`). Only without a tool dir does it fall back to `.software-craft` at the project root and gitignore that path.

```bash
HARNESS_SOFTWARE_OWNER=anthropic/claude-sonnet-4-6:medium
HARNESS_SOFTWARE_ARCHITECT=anthropic/claude-sonnet-4-6:high
HARNESS_SOFTWARE_CODER=deepseek/deepseek-flash:low
HARNESS_SOFTWARE_QA=deepseek/deepseek-flash:xhigh
# HARNESS_WORKFLOW=spec-driven-implementation
```

Refresh the project index on demand with `sc-index-code` and `sc-index-layout` (or `/sc-project-index-code` and `/sc-project-index-layout` in pi after init). See the **sc-project-index** skill for when to run each.
