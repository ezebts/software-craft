BEGIN {
    FS = "\t"
    while ((getline < donefile) > 0) {
        gsub(/\r$/, "", $0)
        if ($0 != "") done[$0] = 1
    }
    close(donefile)
}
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
    paths[id] = $3
    for (i = 1; i <= nd; i++) {
        rev_count[deps_list[id, i]]++
        rev_list[deps_list[id, i], rev_count[deps_list[id, i]]] = id
    }
}
END {
    for (i = 1; i <= n; i++) {
        slack[ids[i]] = longest(ids[i], slack)
    }
    rcount = 0
    for (i = 1; i <= n; i++) {
        id = ids[i]
        if (id in done) continue
        ready = 1
        for (k = 1; k <= deps_count[id]; k++) {
            d = deps_list[id, k]
            if (!(d in done)) { ready = 0; break }
        }
        if (!ready) continue
        rcount++
        ready_id[rcount] = id
        ready_slack[rcount] = slack[id]
    }
    for (i = 1; i <= rcount; i++) {
        for (j = i + 1; j <= rcount; j++) {
            swap = 0
            if (ready_slack[j] < ready_slack[i]) swap = 1
            else if (ready_slack[j] == ready_slack[i] && ready_id[j] < ready_id[i]) swap = 1
            if (swap) {
                t = ready_id[i]; ready_id[i] = ready_id[j]; ready_id[j] = t
                t = ready_slack[i]; ready_slack[i] = ready_slack[j]; ready_slack[j] = t
            }
        }
    }
    for (i = 1; i <= rcount; i++) print ready_id[i]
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