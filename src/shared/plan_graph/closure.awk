BEGIN {
    FS = "\t"
    nseed = split(ENVIRON["SC_TASK_SEEDS"], slines, "\n")
    for (i = 1; i <= nseed; i++) {
        line = slines[i]
        gsub(/\r$/, "", line)
        if (line != "") seed[line] = 1
    }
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
    for (i = 1; i <= nd; i++) {
        rev_count[deps_list[id, i]]++
        rev_list[deps_list[id, i], rev_count[deps_list[id, i]]] = id
    }
}
END {
    for (s in seed) dfs_fwd(s, out)
    for (o in out) print o
}
function dfs_fwd(id, out,    k, c) {
    if (id in out) return
    out[id] = 1
    for (k = 1; k <= rev_count[id]; k++) {
        c = rev_list[id, k]
        dfs_fwd(c, out)
    }
}