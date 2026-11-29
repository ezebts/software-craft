BEGIN { n = 0 }
/^[[:space:]]*#/ { next }
/^[[:space:]]*$/ { next }
{
    nparts = split($0, parts, "|")
    id = parts[1]; gsub(/^[[:space:]]+|[[:space:]]+$/, "", id)
    deps = (nparts > 1 ? parts[2] : ""); gsub(/^[[:space:]]+|[[:space:]]+$/, "", deps)
    paths = (nparts > 2 ? parts[3] : ""); gsub(/^[[:space:]]+|[[:space:]]+$/, "", paths)
    n++; ids[n] = id; depstr[id] = deps; path[id] = paths; seen[id] = 1
}
END {
    for (i = 1; i <= n; i++) {
        id = ids[i]
        split(depstr[id], dlist, ",")
        for (j in dlist) {
            d = dlist[j]; gsub(/^[[:space:]]+|[[:space:]]+$/, "", d)
            if (d == "") continue
            add_edge(d, id)
        }
    }
    for (i = 1; i <= n; i++) {
        for (j = i + 1; j <= n; j++) {
            a = ids[i]; b = ids[j]
            if (reachable(a, b) || reachable(b, a)) continue
            if (!paths_overlap(path[a], path[b])) continue
            if (a < b) add_edge(a, b)
            else add_edge(b, a)
        }
    }
    for (i = 1; i <= n; i++) {
        id = ids[i]
        out = id "\t"
        first = 1
        for (k = 1; k <= deps_count[id]; k++) {
            if (!first) out = out ","
            out = out deps_list[id, k]
            first = 0
        }
        out = out "\t" path[id]
        print out
    }
}
function add_edge(from, to,    k) {
    for (k = 1; k <= deps_count[to]; k++) {
        if (deps_list[to, k] == from) return
    }
    deps_count[to]++
    deps_list[to, deps_count[to]] = from
}
function reachable(from, to,    k, d) {
    if (from == to) return 1
    for (k = 1; k <= deps_count[to]; k++) {
        d = deps_list[to, k]
        if (reachable(from, d)) return 1
    }
    return 0
}
function paths_overlap(pa, pb,    la, lb, i, j) {
    if (pa == "" || pb == "") return 0
    split(pa, la, ",")
    split(pb, lb, ",")
    for (i in la) {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", la[i])
        if (la[i] == "") continue
        for (j in lb) {
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", lb[j])
            if (lb[j] == "") continue
            if (la[i] == lb[j]) return 1
        }
    }
    return 0
}