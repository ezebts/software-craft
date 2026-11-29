if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    IS_GIT_PROJECT=1
    PROJECT_ROOT="$(git rev-parse --show-toplevel)"
    INDEX_DIR="$(git rev-parse --absolute-git-dir)/harness-index"
else
    IS_GIT_PROJECT=0
    PROJECT_ROOT="$(pwd)"
    # Resolved in settings.sh once the tool state dir is known.
    INDEX_DIR=""
fi
