BEGIN { n = 0 }
/^[[:space:]]*#/ { next }
/^[[:space:]]*$/ { next }
{
    line = $0
    nparts = split(line, parts, "|")
    id = parts[1]
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", id)
    if (id == "") {
        print "tasks.graph: empty task id" > "/dev/stderr"
        exit 1
    }
    if (id in seen) {
        print "tasks.graph: duplicate id '" id "'" > "/dev/stderr"
        exit 1
    }
    seen[id] = 1
  n++
    ids[n] = id
    deps = (nparts > 1 ? parts[2] : "")
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", deps)
    paths = (nparts > 2 ? parts[3] : "")
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", paths)
    dep[id] = deps
    path[id] = paths
}
END {
    if (n == 0) {
        print "tasks.graph: no tasks" > "/dev/stderr"
        exit 1
    }
    for (i = 1; i <= n; i++) {
        id = ids[i]
        split(dep[id], dlist, ",")
        for (j in dlist) {
            d = dlist[j]
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", d)
            if (d == "") continue
            if (!(d in seen)) {
                print "tasks.graph: task '" id "' depends on unknown '" d "'" > "/dev/stderr"
                exit 1
            }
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
    if (has_cycle()) {
        print "tasks.graph: cycle detected" > "/dev/stderr"
        exit 1
    }
    exit 0
}
function add_edge(from, to,    k) {
    for (k = 1; k <= deps_count[to]; k++) {
        if (deps_list[to, k] == from) return
    }
    deps_count[to]++
    deps_list[to, deps_count[to]] = from
}
function reachable(from, to,    i, d) {
    if (from == to) return 1
    for (i = 1; i <= deps_count[to]; i++) {
        d = deps_list[to, i]
        if (reachable(from, d)) return 1
    }
    return 0
}
function paths_overlap(pa, pb,    la, lb, i, j, aa, bb) {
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
function has_cycle(    i) {
    for (i = 1; i <= n; i++) {
        delete color
        if (cycle_from(ids[i])) return 1
    }
    return 0
}
function cycle_from(id,    k, d) {
    if (color[id] == 2) return 0
    if (color[id] == 1) return 1
    color[id] = 1
    for (k = 1; k <= deps_count[id]; k++) {
        d = deps_list[id, k]
        if (cycle_from(d)) return 1
    }
    color[id] = 2
    return 0
}