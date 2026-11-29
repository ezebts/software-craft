# Minimal git project for tests. Expects ROOT and TMP (or calls make_project with TMP set).

make_project() {
    local project_root="${1:-$TMP/project}"
    mkdir -p "$project_root/openspec/changes"
    cd "$project_root"
    if [ ! -d .git ]; then
        git init -q
        git config user.email "smoke@example.com"
        git config user.name "Smoke"
        printf 'hello\n' >README.md
        git add README.md
        git commit -q -m "init"
    fi
    mkdir -p .fake/software-craft
    printf 'HARNESS_SOFTWARE_ARCHITECT=fake/a\nHARNESS_SOFTWARE_CODER=fake/c\nHARNESS_SOFTWARE_QA=fake/q\n' \
        >.fake/software-craft/settings
    export PROJECT_ROOT="$project_root"
    export PROJECT_BACKEND=fake
}