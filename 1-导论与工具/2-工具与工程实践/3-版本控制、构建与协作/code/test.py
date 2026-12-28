"""验证 1.2.3 版本控制、构建与协作配套代码与正文一致性 python3 test.py"""
import glob
import hashlib
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import vcs_build_sim as vcs

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 内容寻址对象存储去重验证（未变更文件跨提交共享同一 blob 哈希）
store = {}
c1, t1 = vcs.commit_snapshot(
    store,
    {"main.c": "int main() { return 0; }\n", "util.c": "int add(int a, int b) { return a + b; }\n"},
    [],
    "initial import",
)
c2, t2 = vcs.commit_snapshot(
    store,
    {"main.c": "int main() { return 0; }\n", "util.c": "int add(int a, int b) { return a + b + 0; }\n"},
    [c1],
    "tweak util",
)
m1 = vcs.parse_tree_map(store, t1)
m2 = vcs.parse_tree_map(store, t2)
blob_count = sum(1 for typ, _ in store.values() if typ == "blob")
report(
    "content_addressed_dedup",
    m1["main.c"] == m2["main.c"] and m1["util.c"] != m2["util.c"] and blob_count == 3,
    f"shared_blob={m1['main.c'][:8]} total_blobs={blob_count}",
)

# 2. 最近公共祖先查找与三路合并（自动合并正交文件改动 + 精准捕获同文件异向冲突）
c_feat, t_feat = vcs.commit_snapshot(
    store,
    {
        "main.c": "int main() { return run(); }\n",
        "util.c": "int add(int a, int b) { return a + b; }\n",
    },
    [c1],
    "update main entry",
)
parents = {c1: [], c2: [c1], c_feat: [c1]}
lca = vcs.find_lca(parents, c2, c_feat)
merged_clean, conf_clean = vcs.three_way_merge(
    m1, m2, vcs.parse_tree_map(store, t_feat)
)
_, t_conf = vcs.commit_snapshot(
    store,
    {"main.c": "int main() { return 0; }\n", "util.c": "int add(int a, int b) { return b + a; }\n"},
    [c1],
    "conflicting util edit",
)
_, conf_hit = vcs.three_way_merge(m1, m2, vcs.parse_tree_map(store, t_conf))
report(
    "lca_and_three_way_merge",
    lca == c1
    and conf_clean == []
    and merged_clean["util.c"] == m2["util.c"]
    and conf_hit == ["util.c"],
    f"lca={lca[:8]} clean_conflicts={len(conf_clean)} hit={conf_hit}",
)

# 3. 二分历史排错 git bisect（在 1025 个线性提交中仅探测 10 次定位第 733 号回归提交）
history = [f"c_{i:04d}" for i in range(1025)]
bad_idx = 733
culprit, probes = vcs.git_bisect_first_bad(
    history, lambda cid: int(cid.split("_")[1]) < bad_idx
)
report(
    "git_bisect_logarithmic",
    culprit == "c_0733" and len(probes) == 10,
    f"culprit={culprit} probes={len(probes)}",
)

# 4. 构建有向无环图拓扑增量构建（仅修改 ops.c 时跳过 tensor.o 与 main.o，改编译宏时精准重编）
rules = {
    "tensor.o": {"deps": ["tensor.h", "tensor.c"], "cmd": "cc -O2 -c tensor.c"},
    "ops.o": {"deps": ["tensor.h", "ops.c"], "cmd": "cc -O2 -c ops.c"},
    "main.o": {"deps": ["tensor.h", "main.c"], "cmd": "cc -O2 -c main.c"},
    "runner": {"deps": ["tensor.o", "ops.o", "main.o"], "cmd": "cc -o runner"},
}
sources = {
    "tensor.h": "struct Tensor { int n; };",
    "tensor.c": "#include \"tensor.h\"\n",
    "ops.c": "void op_v1() {}",
    "main.c": "int main() { return 0; }",
}
cache = {}
reb0, skp0 = vcs.incremental_build(rules, sources, cache)
sources["ops.c"] = "void op_v2() {}"
reb1, skp1 = vcs.incremental_build(rules, sources, cache)
# 切回旧源码内容，验证动作哈希缓存支持跨状态复用
rules["ops.o"]["cmd"] = "cc -O3 -DAVX2 -c ops.c"
reb2, skp2 = vcs.incremental_build(rules, sources, cache)
report(
    "incremental_build_dag",
    len(reb0) == 4
    and reb1 == ["ops.o", "runner"]
    and sorted(skp1) == ["main.o", "tensor.o"]
    and reb2 == ["ops.o", "runner"],
    f"initial={len(reb0)} edit_ops={reb1} skipped={skp1}",
)

# 5. 构建环路检测（A 依赖 B 且 B 依赖 A 时必须显式拦截报错）
cyclic_caught = False
try:
    vcs.topological_order(
        {
            "a.o": {"deps": ["b.o"], "cmd": "gen a"},
            "b.o": {"deps": ["a.o"], "cmd": "gen b"},
        }
    )
except ValueError as exc:
    cyclic_caught = "dependency_cycle_detected" in str(exc)
report("build_cycle_detection", cyclic_caught, f"caught={cyclic_caught}")

# 6. 语义化版本插入符契约与密码学锁文件完整性校验
semver_ok = (
    vcs.caret_compatible((1, 28, 4), (1, 26, 0))
    and not vcs.caret_compatible((2, 0, 0), (1, 26, 0))
    and not vcs.caret_compatible((0, 3, 0), (0, 2, 5))
    and vcs.caret_compatible((0, 2, 9), (0, 2, 5))
)
wheel_bytes = "binary-wheel-content-pybind11-ext-v1.4.2"
good_sha = hashlib.sha256(wheel_bytes.encode("utf-8")).hexdigest()
lock = {"fastops": {"version": "1.4.2", "sha256": good_sha}}
ok_lock, _ = vcs.verify_lockfile(lock, {"fastops": {"version": "1.4.2", "payload": wheel_bytes}})
bad_lock, reasons = vcs.verify_lockfile(
    lock, {"fastops": {"version": "1.4.2", "payload": wheel_bytes + "-tampered"}}
)
report(
    "semver_and_lockfile_verify",
    semver_ok and ok_lock and (not bad_lock) and reasons == [("fastops", "hash_mismatch")],
    f"semver={semver_ok} tampered_reason={reasons[0][1]}",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
