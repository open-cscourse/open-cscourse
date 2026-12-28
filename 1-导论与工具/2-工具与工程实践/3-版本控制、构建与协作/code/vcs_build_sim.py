"""1.2.3 版本控制、构建与协作教学示意模型（纯 Python 标准库实现）。"""
from collections import deque
import hashlib


def hash_git_object(store, obj_type, body):
    """按 Git 对象头部规范计算 SHA-1 内容寻址哈希并存入不可变对象库。"""
    raw = f"{obj_type} {len(body)}\0".encode("utf-8") + body.encode("utf-8")
    oid = hashlib.sha1(raw).hexdigest()
    store[oid] = (obj_type, body)
    return oid


def commit_snapshot(store, files_map, parents, msg):
    """将文件快照写入 blob 与 tree 对象，生成指向父节点的不可变 commit 对象。"""
    entries = []
    for path in sorted(files_map):
        blob_id = hash_git_object(store, "blob", files_map[path])
        entries.append(f"blob {blob_id} {path}")
    tree_id = hash_git_object(store, "tree", "\n".join(entries))
    parent_lines = "".join(f"parent {p}\n" for p in parents)
    commit_body = f"tree {tree_id}\n{parent_lines}\n{msg}"
    return hash_git_object(store, "commit", commit_body), tree_id


def parse_tree_map(store, tree_id):
    """将 tree 对象文本还原为文件路径到 blob 哈希的字典映射。"""
    _, body = store[tree_id]
    if not body:
        return {}
    result = {}
    for line in body.split("\n"):
        _, blob_id, path = line.split(" ", 2)
        result[path] = blob_id
    return result


def find_lca(parent_graph, rev_a, rev_b):
    """在提交有向无环图中按广度优先搜索定位两个分支顶点的最近公共祖先。"""
    dist_a = {}
    q = deque([(rev_a, 0)])
    while q:
        cur, d = q.popleft()
        if cur in dist_a:
            continue
        dist_a[cur] = d
        for p in parent_graph.get(cur, []):
            q.append((p, d + 1))
    best_node, best_score = None, None
    q = deque([(rev_b, 0)])
    seen_b = set()
    while q:
        cur, d = q.popleft()
        if cur in seen_b:
            continue
        seen_b.add(cur)
        if cur in dist_a:
            score = dist_a[cur] + d
            if best_score is None or score < best_score:
                best_node, best_score = cur, score
        for p in parent_graph.get(cur, []):
            q.append((p, d + 1))
    return best_node


def three_way_merge(base_tree, ours_tree, theirs_tree):
    """对比最近公共祖先与两侧快照，自动合并单侧改动并标记双侧异向冲突。"""
    merged, conflicts = {}, []
    paths = sorted(set(base_tree) | set(ours_tree) | set(theirs_tree))
    for p in paths:
        b, o, t = base_tree.get(p), ours_tree.get(p), theirs_tree.get(p)
        if o == t:
            if o is not None:
                merged[p] = o
        elif o == b:
            if t is not None:
                merged[p] = t
        elif t == b:
            if o is not None:
                merged[p] = o
        else:
            conflicts.append(p)
    return merged, conflicts


def git_bisect_first_bad(commits, is_good_fn):
    """在已知首提交正常且末提交故障的线性历史中二分定位首个引入缺陷的提交。"""
    lo, hi = 0, len(commits) - 1
    probed = []
    while lo + 1 < hi:
        mid = (lo + hi) // 2
        probed.append(commits[mid])
        if is_good_fn(commits[mid]):
            lo = mid
        else:
            hi = mid
    return commits[hi], probed


def topological_order(rules):
    """采用入度队列算法对构建目标有向无环图做拓扑排序，发现环路时抛出异常。"""
    targets = set(rules)
    indeg = {t: 0 for t in targets}
    downstreams = {t: [] for t in targets}
    for t in sorted(targets):
        for dep in rules[t]["deps"]:
            if dep in targets:
                indeg[t] += 1
                downstreams[dep].append(t)
    ready = deque(sorted(t for t, deg in indeg.items() if deg == 0))
    order = []
    while ready:
        cur = ready.popleft()
        order.append(cur)
        for nxt in sorted(downstreams[cur]):
            indeg[nxt] -= 1
            if indeg[nxt] == 0:
                ready.append(nxt)
    if len(order) != len(targets):
        raise ValueError("dependency_cycle_detected")
    return order


def incremental_build(rules, source_files, action_cache):
    """按拓扑序遍历构建有向无环图，比对命令参数与输入内容摘要执行最小增量构建。"""
    digests = {k: hashlib.sha256(v.encode()).hexdigest() for k, v in source_files.items()}
    rebuilt, skipped = [], []
    for target in topological_order(rules):
        spec = rules[target]
        dep_sig = "|".join(f"{d}={digests[d]}" for d in spec["deps"])
        act_digest = hashlib.sha256(f"{spec['cmd']}||{dep_sig}".encode()).hexdigest()
        if action_cache.get(target) == act_digest:
            skipped.append(target)
        else:
            action_cache[target] = act_digest
            rebuilt.append(target)
        digests[target] = act_digest
    return rebuilt, skipped


def caret_compatible(version, req_min):
    """校验候选版本号 (major, minor, patch) 是否满足语义化版本插入符契约 ^req_min。"""
    if version < req_min:
        return False
    if req_min[0] > 0:
        return version[0] == req_min[0]
    if req_min[1] > 0:
        return version[0] == 0 and version[1] == req_min[1]
    return version == req_min


def verify_lockfile(lock_entries, artifact_blobs):
    """逐项核对下载发行包的精确版本号与 SHA-256 摘要是否同入库锁文件完全吻合。"""
    mismatches = []
    for pkg, expected in sorted(lock_entries.items()):
        actual = artifact_blobs.get(pkg)
        if actual is None or actual["version"] != expected["version"]:
            mismatches.append((pkg, "version_mismatch"))
            continue
        digest = hashlib.sha256(actual["payload"].encode("utf-8")).hexdigest()
        if digest != expected["sha256"]:
            mismatches.append((pkg, "hash_mismatch"))
    return len(mismatches) == 0, mismatches
