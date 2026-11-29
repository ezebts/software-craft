# Publish checkout into DATA_DIR/app (sourced from installers/install.sh).

sc_publish_tree() {
    local src="${1:?}" dest="${2:?}"
    mkdir -p "$(dirname "$dest")"
    rsync -a --delete \
        --exclude .git/ \
        --exclude tests/ \
        --exclude .cursor/ \
        --exclude .pi/ \
        "$src/" "$dest/"
}