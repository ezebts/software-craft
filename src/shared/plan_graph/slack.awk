BEGIN { FS = "\t" }
{
    id = $1; n++
    ids[n] = id
    nd = 0
    if ($2 != "") {
        split($2, dl, ",")
        for (i in dl) {
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", dl[i])
            if (dl[i] == "") continue
            nd++
            deps_list[id, nd] = dl[i]
        }
    }
    deps_count[id] = nd
    for (i = 1; i <= nd; i++) {
        rev_count[deps_list[id, i]]++
        rev_list[deps_list[id, i], rev_count[deps_list[id, i]]] = id
    }
}
END {
    for (i = 1; i <= n; i++) {
        slack[ids[i]] = longest(ids[i], slack)
    }
    if (want != "" && (want in slack)) {
        print slack[want]
        exit 0
    }
    exit 0
}
function longest(id,     memo, k, c, best, child) {
    if (id in memo) return memo[id]
    if (rev_count[id] == 0) {
        memo[id] = 1
        return 1
    }
    best = 0
    for (k = 1; k <= rev_count[id]; k++) {
        child = rev_list[id, k]
        c = longest(child, memo)
        if (c > best) best = c
    }
    memo[id] = best + 1
    return memo[id]
}