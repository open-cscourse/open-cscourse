"""微张量反向自动微分与激活检查点引擎综合验证套件。"""

from __future__ import annotations

import os
import random
import re
import sys
import textwrap

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import micrograd_ckpt as mc


def test_1_tensor_ops_and_broadcast_backward() -> None:
    """测试基础张量算子与多轴广播梯度规约，并与中心有限差分对比。"""
    rng = random.Random(101)
    a = mc.Tensor.randn((3, 1, 4), rng, scale=0.7, requires_grad=True)
    b = mc.Tensor.randn((1, 5, 4), rng, scale=0.7, requires_grad=True)
    c = mc.Tensor.randn((4,), rng, scale=0.5, requires_grad=True)

    def forward_scalar() -> float:
        with mc.no_grad():
            y = ((a + b) * (a - c)).relu().mean()
            return y.data[0]

    out = ((a + b) * (a - c)).relu().mean()
    out.backward()

    assert a.grad is not None and b.grad is not None and c.grad is not None
    err_a = mc.max_abs_diff(a.grad, mc.numerical_gradient(forward_scalar, a))
    err_b = mc.max_abs_diff(b.grad, mc.numerical_gradient(forward_scalar, b))
    err_c = mc.max_abs_diff(c.grad, mc.numerical_gradient(forward_scalar, c))
    max_err = max(err_a, err_b, err_c)
    assert max_err < 1e-7, f"广播算子梯度误差过大: {max_err:.3e}"
    print(f"PASS test_1_tensor_ops_and_broadcast_backward (max_err={max_err:.2e})")


def test_2_matmul_layernorm_softmax_ce_gradcheck() -> None:
    """测试 MatMul、LayerNorm、ReLU 与 Softmax+CrossEntropy 联合有限差分梯度检验。"""
    model = mc.DeepResidualMLP(num_layers=2, d_model=6, d_hidden=10, num_classes=4, seed=202)
    rng = random.Random(203)
    x = mc.Tensor.randn((3, 6), rng, scale=0.8, requires_grad=True)
    targets = [0, 2, 3]

    def forward_scalar() -> float:
        with mc.no_grad():
            h = x
            for blk in model.blocks:
                h = blk(h)
            logits = (h @ model.w_head) + model.b_head
            return mc.softmax_cross_entropy(logits, targets).data[0]

    x.zero_grad()
    _, metrics = mc.run_standard_step(model, x, targets)
    assert metrics.live_elements_after == 0, f"反向后仍有未释放激活: {metrics.live_elements_after}"

    checked = [x] + model.parameters()
    max_err = 0.0
    for tensor in checked:
        assert tensor.grad is not None
        num_g = mc.numerical_gradient(forward_scalar, tensor, eps=1e-6)
        err = mc.max_abs_diff(tensor.grad, num_g)
        if err > max_err:
            max_err = err
    assert max_err < 1e-6, f"有限差分梯度检验失败: max_err={max_err:.3e}"
    print(
        f"PASS test_2_matmul_layernorm_softmax_ce_gradcheck "
        f"(tensors={len(checked)}, max_err={max_err:.2e})"
    )


def test_3_diamond_dag_shared_node_no_double_visit() -> None:
    """测试菱形与多路复用 DAG 的梯度累加正确性，并断言每个节点仅反传一次。"""
    rng = random.Random(303)
    x = mc.Tensor.randn((2, 4), rng, scale=0.9, requires_grad=True)
    w = mc.Tensor.randn((4, 4), rng, scale=0.5, requires_grad=True)
    bias = mc.Tensor.randn((4,), rng, scale=0.4, requires_grad=True)

    def build_dag() -> mc.Tensor:
        shared = (x @ w) + bias
        left = shared.relu()
        right = shared * x
        merged = (left + right) * shared
        return merged.sum()

    def forward_scalar() -> float:
        with mc.no_grad():
            return build_dag().data[0]

    loss = build_dag()
    topo = loss.backward()

    # 拓扑序列不得出现重复节点，且每个节点的 _backward 恰好执行 1 次
    node_ids = [id(n) for n in topo]
    assert len(node_ids) == len(set(node_ids)), "拓扑排序出现重复节点"
    for node in topo:
        assert node._backward_calls == 1, (
            f"节点 {node._op} 被反向访问 {node._backward_calls} 次，期望恰好 1 次"
        )

    assert x.grad is not None and w.grad is not None and bias.grad is not None
    err_x = mc.max_abs_diff(x.grad, mc.numerical_gradient(forward_scalar, x))
    err_w = mc.max_abs_diff(w.grad, mc.numerical_gradient(forward_scalar, w))
    err_b = mc.max_abs_diff(bias.grad, mc.numerical_gradient(forward_scalar, bias))
    max_err = max(err_x, err_w, err_b)
    assert max_err < 1e-7, f"菱形 DAG 梯度累加误差过大: {max_err:.3e}"
    print(
        f"PASS test_3_diamond_dag_shared_node_no_double_visit "
        f"(nodes={len(topo)}, max_calls=1, max_err={max_err:.2e})"
    )


def test_4_deep_residual_mlp_checkpoint_grad_identity() -> None:
    """在 16 层残差 MLP 上断言三种策略的损失与全部 98 个参数张量梯度精确一致（< 1e-11）。"""
    model = mc.DeepResidualMLP(num_layers=16, d_model=16, d_hidden=32, num_classes=8, seed=2027)
    rng = random.Random(2028)
    x = mc.Tensor.randn((8, 16), rng, scale=0.8, requires_grad=True)
    targets = [rng.randrange(8) for _ in range(8)]

    x.zero_grad()
    loss_std, m_std = mc.run_standard_step(model, x, targets)
    grads_std = [p.grad[:] for p in model.parameters() if p.grad is not None]
    x_grad_std = x.grad[:] if x.grad is not None else []
    assert len(grads_std) == len(model.parameters()) == 98

    x.zero_grad()
    loss_sqrt, m_sqrt = mc.run_sqrt_checkpoint_step(model, x, targets)
    grads_sqrt = [p.grad[:] for p in model.parameters() if p.grad is not None]
    x_grad_sqrt = x.grad[:] if x.grad is not None else []

    x.zero_grad()
    loss_full, m_full = mc.run_full_recompute_step(model, x, targets)
    grads_full = [p.grad[:] for p in model.parameters() if p.grad is not None]
    x_grad_full = x.grad[:] if x.grad is not None else []

    assert abs(loss_std - loss_sqrt) < 1e-12
    assert abs(loss_std - loss_full) < 1e-12
    assert m_std.live_elements_after == 0
    assert m_sqrt.live_elements_after == 0
    assert m_full.live_elements_after == 0

    max_diff_sqrt = mc.max_abs_diff(x_grad_std, x_grad_sqrt)
    max_diff_full = mc.max_abs_diff(x_grad_std, x_grad_full)
    for g0, g1, g2 in zip(grads_std, grads_sqrt, grads_full):
        max_diff_sqrt = max(max_diff_sqrt, mc.max_abs_diff(g0, g1))
        max_diff_full = max(max_diff_full, mc.max_abs_diff(g0, g2))

    assert max_diff_sqrt < 1e-11, f"sqrt 检查点梯度偏差过大: {max_diff_sqrt:.3e}"
    assert max_diff_full < 1e-11, f"全层重算梯度偏差过大: {max_diff_full:.3e}"
    print(
        f"PASS test_4_deep_residual_mlp_checkpoint_grad_identity "
        f"(L=16, params=98, diff_sqrt={max_diff_sqrt:.2e}, diff_full={max_diff_full:.2e})"
    )


def test_5_memory_flops_tradeoff_and_scaling() -> None:
    """量化 L=16 峰值激活显存降幅与 FLOPs 权衡，并验证 L={4,9,16,25} 渐近规律。"""
    res16 = mc.benchmark_strategies(num_layers=16, batch_size=8, d_model=16, d_hidden=32, num_classes=8, seed=2027)
    m_std = res16["standard"]
    m_sqrt = res16["sqrt_segment"]
    m_full = res16["full_recompute"]

    mem_save_sqrt = 1.0 - m_sqrt.peak_elements / m_std.peak_elements
    mem_save_full = 1.0 - m_full.peak_elements / m_std.peak_elements
    flops_ratio_sqrt = m_sqrt.total_flops / m_std.total_flops
    flops_ratio_full = m_full.total_flops / m_std.total_flops

    assert mem_save_sqrt >= 0.60, f"sqrt 检查点显存降幅不足 60%: {mem_save_sqrt:.1%}"
    assert mem_save_full >= 0.85, f"全层重算显存降幅不足 85%: {mem_save_full:.1%}"
    assert 1.25 <= flops_ratio_sqrt <= 1.40, f"sqrt 计算开销偏离预期 ~1.33x: {flops_ratio_sqrt:.3f}x"
    assert flops_ratio_full > 3.0, f"全层重算计算开销未体现 O(L^2) 增长: {flops_ratio_full:.3f}x"

    # 验证深度缩放规律：standard 线性 O(L)，sqrt_segment 亚线性 O(sqrt(L))，full_recompute 常数 O(1)
    scaling = {}
    for L in (4, 9, 16, 25):
        scaling[L] = mc.benchmark_strategies(num_layers=L, batch_size=8, d_model=16, d_hidden=32, num_classes=8, seed=2027)
    assert scaling[4]["full_recompute"].peak_elements == scaling[25]["full_recompute"].peak_elements
    assert scaling[25]["standard"].peak_elements > 5 * scaling[4]["standard"].peak_elements
    assert scaling[25]["sqrt_segment"].peak_elements < 3 * scaling[4]["sqrt_segment"].peak_elements

    print(
        f"PASS test_5_memory_flops_tradeoff_and_scaling "
        f"(L=16: std={m_std.peak_elements}, sqrt={m_sqrt.peak_elements} [-{mem_save_sqrt:.1%}, {flops_ratio_sqrt:.3f}x], "
        f"full={m_full.peak_elements} [-{mem_save_full:.1%}, {flops_ratio_full:.3f}x])"
    )


def test_6_edge_cases_non_divisible_segments_and_training() -> None:
    """验证非整除分段（L=10, K=3）、no_grad 零构图以及多步 SGD 损失下降完全一致。"""
    model_a = mc.DeepResidualMLP(num_layers=10, d_model=8, d_hidden=16, num_classes=4, seed=606)
    model_b = mc.DeepResidualMLP(num_layers=10, d_model=8, d_hidden=16, num_classes=4, seed=606)
    rng = random.Random(607)
    x = mc.Tensor.randn((6, 8), rng, scale=0.7, requires_grad=False)
    targets = [0, 1, 2, 3, 1, 2]

    # 验证 no_grad 不构建计算图且不留存激活
    tracker = mc.ActivationMemoryTracker()
    with mc.track_memory(tracker), mc.no_grad():
        h = x
        for blk in model_a.blocks:
            h = blk(h)
        assert not h.requires_grad and len(h._parents) == 0
        assert tracker.live_elements == 0

    # 连续 5 步 SGD 更新，对比标准反向传播与 L=10, K=3（分段 3+3+3+1）检查点轨迹
    lr = 0.08
    losses_a = []
    losses_b = []
    for _ in range(5):
        la, _ = mc.run_standard_step(model_a, x, targets)
        lb, _ = mc.run_sqrt_checkpoint_step(model_b, x, targets, segment_size=3)
        losses_a.append(la)
        losses_b.append(lb)
        for pa, pb in zip(model_a.parameters(), model_b.parameters()):
            assert pa.grad is not None and pb.grad is not None
            for i in range(pa.numel):
                pa.data[i] -= lr * pa.grad[i]
                pb.data[i] -= lr * pb.grad[i]

    max_loss_diff = mc.max_abs_diff(losses_a, losses_b)
    assert max_loss_diff < 1e-12, f"多步训练损失轨迹不一致: {max_loss_diff:.3e}"
    assert losses_a[-1] < losses_a[0], f"5 步 SGD 后损失未下降: {losses_a[0]:.4f} -> {losses_a[-1]:.4f}"
    print(
        f"PASS test_6_edge_cases_non_divisible_segments_and_training "
        f"(L=10 K=3, loss {losses_a[0]:.4f}->{losses_a[-1]:.4f}, diff={max_loss_diff:.2e})"
    )


def _normalize_block(code: str) -> list[str]:
    return [line.rstrip() for line in textwrap.dedent(code).strip().splitlines()]


def _is_verbatim_slice(block_lines: list[str], src_lines: list[str]) -> bool:
    n = len(block_lines)
    if n == 0 or n > len(src_lines):
        return False
    for i in range(len(src_lines) - n + 1):
        cand = textwrap.dedent("\n".join(src_lines[i : i + n])).splitlines()
        cand_norm = [line.rstrip() for line in cand]
        if cand_norm == block_lines:
            return True
    return False


def test_7_verbatim_code_consistency() -> None:
    """校验 content.md 与 slides.md 中引用的核心 Python 代码块与 micrograd_ckpt.py 原文一致。"""
    lab_dir = os.path.dirname(SCRIPT_DIR)
    src_text = open(os.path.join(SCRIPT_DIR, "micrograd_ckpt.py"), encoding="utf-8").read()
    src_lines = [line.rstrip() for line in src_text.splitlines()]

    checked_blocks = 0
    for doc_name in ("content.md", "slides.md"):
        doc_path = os.path.join(lab_dir, doc_name)
        if not os.path.exists(doc_path):
            continue
        doc_text = open(doc_path, encoding="utf-8").read()
        blocks = re.findall(r"```python\n(.*?)```", doc_text, flags=re.DOTALL)
        for idx, blk in enumerate(blocks, 1):
            norm_lines = _normalize_block(blk)
            if _is_verbatim_slice(norm_lines, src_lines):
                checked_blocks += 1
            else:
                # 若为独立调用示例脚本，则实际执行以校验其可运行性与无错性
                ns = {"mc": mc}
                try:
                    exec(compile("\n".join(norm_lines), f"{doc_name}:block_{idx}", "exec"), ns)
                    checked_blocks += 1
                except Exception as exc:
                    raise AssertionError(
                        f"{doc_name} 第 {idx} 个 Python 代码块既非 micrograd_ckpt.py 原文片段，也无法直接运行: {exc}"
                    ) from exc

    print(f"PASS test_7_verbatim_code_consistency (verified_python_blocks={checked_blocks})")


def main() -> None:
    test_1_tensor_ops_and_broadcast_backward()
    test_2_matmul_layernorm_softmax_ce_gradcheck()
    test_3_diamond_dag_shared_node_no_double_visit()
    test_4_deep_residual_mlp_checkpoint_grad_identity()
    test_5_memory_flops_tradeoff_and_scaling()
    test_6_edge_cases_non_divisible_segments_and_training()
    test_7_verbatim_code_consistency()
    print("ALL 7 TESTS PASSED")


if __name__ == "__main__":
    main()
