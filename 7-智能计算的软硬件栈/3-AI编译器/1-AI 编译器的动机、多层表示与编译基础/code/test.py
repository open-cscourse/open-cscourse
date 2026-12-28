"""验证 7.3.1 AI 编译器的动机、多层表示与编译基础配套代码与正文一致性。"""
import glob
import mmap
import os
import re
import struct
import sys
import tempfile

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import mlc_basics as mb

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. M x N 两两适配与 M + N 共享中间表示漏斗的工程量对比（4 类前端 x 120 算子 x 6 类芯片）
cost = mb.adaptation_engineering_cost(num_frontends=4, ops_per_frontend=120, num_backends=6, core_ir_ops=32)
report(
    "mn_vs_shared_ir_cost",
    cost["pairwise_kernels"] == 2880 and cost["shared_ir_mappings"] == 672 and cost["saving_ratio"] > 4.0,
    f"pairwise={cost['pairwise_kernels']} shared={cost['shared_ir_mappings']} ratio={cost['saving_ratio']}x",
)

# 2. MLIR 风格多方言渐进式部分下降与同模块方言并存验证
stages = mb.progressive_dialect_lower(["tosa.matmul", "tosa.add", "tosa.relu"])
coexist_ok = (
    stages[1] == ["linalg.matmul", "linalg.generic_bias_relu"]
    and stages[2] == ["func.call_extern_gemm", "scf.for_bias_relu"]
    and stages[3] == ["func.call_extern_gemm", "llvm.loop_bias_relu"]
)
report("mlir_progressive_lowering", coexist_ok, f"stages={stages[1:]}")

# 3. 跨层 IRModule 从纯计算图逐步替换为外部库调用加张量循环函数，数值精确一致且减少片外写回
M, N, K = 4, 5, 6
X = [((i * 3 + p * 2) % 7 - 3) * 0.5 for i in range(M) for p in range(K)]
W = [((p * 5 + j * 4) % 9 - 4) * 0.25 for p in range(K) for j in range(N)]
B = [-0.5, 0.25, -1.0, 0.75, 0.0]

mod = mb.CrossLayerIRModule([("graph_op", "matmul"), ("graph_op", "bias_add"), ("graph_op", "relu")])
out_graph, writes_graph = mod.execute(X, W, B, M, N, K)
mod.lower_matmul_and_fuse_epilogue()
out_hybrid, writes_hybrid = mod.execute(X, W, B, M, N, K)
max_diff = max(abs(u - v) for u, v in zip(out_graph, out_hybrid))
report(
    "cross_layer_irmodule_evolution",
    max_diff == 0.0 and writes_graph == 3 and writes_hybrid == 2,
    f"writes={writes_graph}->{writes_hybrid} max_diff={max_diff}",
)

# 4. 平坦偏移表文件配合虚拟内存 mmap 零拷贝切片直读，与树式 TLV 全量反序列化结果严格一致
weights = {
    "embed.weight": [float(i) * 0.125 for i in range(64)],
    "attn.qkv": [float(i - 16) * 0.25 for i in range(32)],
    "mlp.up_proj": [1.5, -2.25, 3.75, 0.5, -0.125, 4.0],
}
flat_bytes = mb.pack_flat_tensor_archive(weights)
tlv_bytes = mb.pack_tlv_stream(weights)
parsed_tlv, scanned_n = mb.parse_tlv_stream_all(tlv_bytes)

with tempfile.TemporaryFile() as tf:
    tf.write(flat_bytes)
    tf.flush()
    with mmap.mmap(tf.fileno(), 0, access=mmap.ACCESS_READ) as mm:
        raw_slice, elem_cnt = mb.zero_copy_slice_tensor(mm, "mlp.up_proj")
        vals_mmap = [v[0] for v in struct.iter_unpack("<f", raw_slice)]
        is_zero_copy_view = isinstance(raw_slice, memoryview) and elem_cnt == 6
        raw_slice.release()

err_flat = max(abs(u - v) for u, v in zip(vals_mmap, weights["mlp.up_proj"]))
err_tlv = max(abs(u - v) for u, v in zip(parsed_tlv["mlp.up_proj"], weights["mlp.up_proj"]))
report(
    "flat_mmap_zero_copy_vs_tlv",
    is_zero_copy_view and err_flat == 0.0 and err_tlv == 0.0 and scanned_n == 3,
    f"zero_copy={is_zero_copy_view} count={elem_cnt} tlv_scanned={scanned_n}",
)

# 5. 非整除与全负边界下的跨层融合 ReLU 截断语义验证
neg_bias = [-100.0] * N
out_neg, _ = mod.execute(X, W, neg_bias, M, N, K)
report("fused_tir_boundary_zeros", all(v == 0.0 for v in out_neg), f"len={len(out_neg)}")

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
