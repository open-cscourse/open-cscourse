"""验证 7.3.2 图级中间表示、图捕获与图改写配套代码与正文一致性。"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import graph_ir as gir

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 静态特化重编译风暴对比分桶特化与符号形状守卫复用
seq_stream = [17, 35, 64, 129, 190, 255, 310, 500]
c_static, c_bucket, c_dynamic = {}, {}, {}
for s in seq_stream:
    gir.guard_dispatch(c_static, s, dynamic=False)
    gir.guard_dispatch(c_bucket, s, bucket=128)
    gir.guard_dispatch(c_dynamic, s, dynamic=True)
# 符号形状对 s0 == 1 单独保留广播特化守卫，s0 >= 2 全部复用同一编译产物
r_one = gir.guard_dispatch(c_dynamic, 1, dynamic=True)
report(
    "symbolic_shape_guards",
    len(c_static) == 8 and len(c_bucket) == 4 and len(c_dynamic) == 2 and not r_one["hit"],
    f"static={len(c_static)} bucket128={len(c_bucket)} dynamic_with_s1={len(c_dynamic)}",
)

# 2. 常量折叠与连续转置代数恒等对消
raw_alg = [
    gir.make_node("x", "input", [], shape=(2, 3)),
    gir.make_node("c1", "const", [], {"value": [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]]}, shape=(2, 3)),
    gir.make_node("c2", "const", [], {"value": [[2.0, 2.0, 2.0], [3.0, 3.0, 3.0]]}, shape=(2, 3)),
    gir.make_node("c_mul", "mul", ["c1", "c2"], shape=(2, 3)),
    gir.make_node("t1", "transpose", ["x"], shape=(3, 2)),
    gir.make_node("t2", "transpose", ["t1"], shape=(2, 3)),
    gir.make_node("out", "add", ["t2", "c_mul"], shape=(2, 3)),
]
folded_nodes, _ = gir.constant_fold_and_algebra(raw_alg)
clean_alg, out_alg = gir.eliminate_cse_and_dce(folded_nodes, "out")
x_val = [[0.5, -1.0, 2.0], [1.5, 0.0, -0.5]]
v_before = gir.eval_graph(raw_alg, {"x": x_val}, "out")
v_after = gir.eval_graph(clean_alg, {"x": x_val}, out_alg)
ops_after = [nd["op"] for nd in clean_alg]
report(
    "const_fold_and_double_transpose",
    v_before == v_after and "transpose" not in ops_after and "mul" not in ops_after and len(clean_alg) == 3,
    f"nodes={len(raw_alg)}->{len(clean_alg)} ops={ops_after}",
)

# 3. 公共子表达式消除（CSE）与反向活跃死代码消除（DCE）
raw_cse = [
    gir.make_node("x", "input", [], shape=(2, 2)),
    gir.make_node("b", "input", [], shape=(2, 2)),
    gir.make_node("h1", "add", ["x", "b"], shape=(2, 2)),
    gir.make_node("h2", "add", ["x", "b"], shape=(2, 2)),
    gir.make_node("dead_mul", "mul", ["h1", "b"], shape=(2, 2)),
    gir.make_node("dead_chain", "transpose", ["dead_mul"], shape=(2, 2)),
    gir.make_node("y", "mul", ["h1", "h2"], shape=(2, 2)),
]
opt_cse, out_cse = gir.eliminate_cse_and_dce(raw_cse, "y")
env_cse = {"x": [[1.0, 2.0], [3.0, 4.0]], "b": [[0.5, -0.5], [1.0, 2.0]]}
val_orig = gir.eval_graph(raw_cse, env_cse, "y")
val_opt = gir.eval_graph(opt_cse, env_cse, out_cse)
names_opt = [nd["name"] for nd in opt_cse]
report(
    "cse_and_backward_dce",
    val_orig == val_opt and names_opt == ["x", "b", "h1", "y"],
    f"kept={names_opt}",
)

# 4. 并行双分支矩阵乘子图合并（X @ W1 与 X @ W2 合并为单次 X @ [W1, W2] 并预折叠权重拼接）
w1_val = [[1.0, -0.5], [0.25, 2.0], [-1.0, 0.5]]
w2_val = [[0.5, 1.5], [-0.5, 0.25], [2.0, -1.0]]
raw_mm = [
    gir.make_node("x", "input", [], shape=("s0", 3)),
    gir.make_node("w1", "const", [], {"value": w1_val}, shape=(3, 2)),
    gir.make_node("w2", "const", [], {"value": w2_val}, shape=(3, 2)),
    gir.make_node("p1", "matmul", ["x", "w1"], shape=("s0", 2)),
    gir.make_node("p2", "matmul", ["x", "w2"], shape=("s0", 2)),
    gir.make_node("sum_p", "add", ["p1", "p2"], shape=("s0", 2)),
]
merged_mm = gir.rewrite_parallel_matmul(raw_mm)
folded_mm, _ = gir.constant_fold_and_algebra(merged_mm)
final_mm, out_mm = gir.eliminate_cse_and_dce(folded_mm, "sum_p")
x_dyn = [[1.0, 2.0, -1.0], [0.5, -1.5, 2.0], [-2.0, 0.0, 1.0], [1.5, 0.5, 0.5]]
ref_mm = gir.eval_graph(raw_mm, {"x": x_dyn}, "sum_p")
got_mm = gir.eval_graph(final_mm, {"x": x_dyn}, out_mm)
err_mm = max(abs(u - v) for ra, rb in zip(ref_mm, got_mm) for u, v in zip(ra, rb))
mm_ops_before = sum(1 for nd in raw_mm if nd["op"] == "matmul")
mm_ops_after = sum(1 for nd in final_mm if nd["op"] == "matmul")
concat_runtime = sum(1 for nd in final_mm if nd["op"] == "concat_cols")
report(
    "parallel_matmul_merge",
    err_mm < 1e-12 and mm_ops_before == 2 and mm_ops_after == 1 and concat_runtime == 0,
    f"matmuls={mm_ops_before}->{mm_ops_after} runtime_concat={concat_runtime} err={err_mm:.2e}",
)

# 5. 低秩矩阵乘链结合律重排（(A @ U) @ V 对比 A @ (U @ V)）计算量对比
chain_left = [
    gir.make_node("a", "input", [], shape=(64, 4)),
    gir.make_node("u", "input", [], shape=(4, 64)),
    gir.make_node("v", "input", [], shape=(64, 4)),
    gir.make_node("au", "matmul", ["a", "u"], shape=(64, 64)),
    gir.make_node("out", "matmul", ["au", "v"], shape=(64, 4)),
]
chain_right = [
    gir.make_node("a", "input", [], shape=(64, 4)),
    gir.make_node("u", "input", [], shape=(4, 64)),
    gir.make_node("v", "input", [], shape=(64, 4)),
    gir.make_node("uv", "matmul", ["u", "v"], shape=(4, 4)),
    gir.make_node("out", "matmul", ["a", "uv"], shape=(64, 4)),
]
cost_l = gir.estimate_graph_cost(chain_left)
cost_r = gir.estimate_graph_cost(chain_right)
report(
    "matmul_associativity_cost",
    cost_l["total_macs"] == 32768 and cost_r["total_macs"] == 2048,
    f"macs={cost_l['total_macs']}->{cost_r['total_macs']} ({cost_l['total_macs'] // cost_r['total_macs']}x reduction)",
)

# 6. TASO 风格随机指纹等价性快速验证（放行合法结合律与分配律，秒级拒绝非法交换律）
shapes_assoc = [{"a": (5, 2), "u": (2, 6), "v": (6, 3)}, {"a": (7, 3), "u": (3, 5), "v": (5, 4)}]
fn_left = lambda s: gir._mat_mul(gir._mat_mul(s["a"], s["u"]), s["v"])
fn_right = lambda s: gir._mat_mul(s["a"], gir._mat_mul(s["u"], s["v"]))
fn_wrong = lambda s: gir._mat_mul(s["v"], gir._mat_mul(s["u"], s["a"]))
ok_assoc = gir.verify_rewrite_by_fingerprint(fn_left, fn_right, shapes_assoc)
ok_wrong = gir.verify_rewrite_by_fingerprint(fn_left, fn_wrong, [{"a": (4, 4), "u": (4, 4), "v": (4, 4)}])
report(
    "taso_fingerprint_filter",
    ok_assoc and (not ok_wrong),
    f"assoc_valid={ok_assoc} non_commutative_rejected={not ok_wrong}",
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
