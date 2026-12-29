#!/usr/bin/env python3
"""显存优化小节可运行回归测试：验证显存账本、重计算权衡、主权重防舍入吞没、FP8 分块缩放与 ZeRO 三阶段。"""

import math
from pathlib import Path
import re
from memory_opt_sim import (
    DynamicLossScaler,
    TransformerSpec,
    bf16_round,
    count_parameters,
    estimate_activation_bytes,
    fp16_round,
    fp8_quant_dequant_rmse,
    simulate_master_weight_updates,
    simulate_zero_step,
    zero_resident_bytes,
)


def test_memory_ledger_and_recomputation() -> None:
    spec_7b = TransformerSpec(layers=32, hidden=4096, heads=32, vocab=128000)
    n_params = count_parameters(spec_7b)
    assert 6_900_000_000 < n_params < 7_050_000_000

    # 70 亿参数基准：16 字节/参数 = 112 GB
    assert zero_resident_bytes(7_000_000_000, dp_degree=1, stage=0) == 112_000_000_000.0

    act_none, extra_none = estimate_activation_bytes(spec_7b, seq_len=4096, micro_batch=1, mode="none")
    act_sel, extra_sel = estimate_activation_bytes(spec_7b, seq_len=4096, micro_batch=1, mode="selective")
    act_full, extra_full = estimate_activation_bytes(spec_7b, seq_len=4096, micro_batch=1, mode="full")

    # s=4096 未融合激活约 104.15 GB，选择性重计算降至 18.25 GB（节省 82.5%，额外算力 < 5%）
    assert 104.0e9 < act_none < 104.3e9
    assert extra_none == 0.0
    assert 18.2e9 < act_sel < 18.3e9
    assert 0.04 < extra_sel < 0.05
    # 全层检查点重计算压至约 1.64 GB，额外算力严格等于 1/3
    assert 1.6e9 < act_full < 1.7e9
    assert abs(extra_full - (1.0 / 3.0)) < 1e-9
    print("PASS test_memory_ledger_and_recomputation")


def test_master_weights_and_loss_scaling() -> None:
    # BF16 在 w=1.0 附近最小步长为 2^-7 = 0.0078125，步长 5e-4 在纯 BF16 下被完全舍入吞没
    w_bf16, w_master = simulate_master_weight_updates(init_w=1.0, lr=1e-3, grad=0.5, steps=1000)
    assert w_bf16 == 1.0
    assert abs(w_master - 0.5) < 1e-3

    # FP16 微小梯度 1e-8 直接舍入下溢为 0，动态损失缩放 S=65536 可无损保留
    assert fp16_round(1e-8) == 0.0
    scaler = DynamicLossScaler(init_scale=65536.0, growth_interval=3)
    w, ok = scaler.step_with_fp16_grad(w_master=1.0, raw_grad=1e-8, lr=1e4)
    assert ok and w < 1.0

    # 注入大梯度触发 FP16 上溢（65536 * 2.0 > 65504）：必须跳过更新并将缩放因子减半
    w_before = w
    w_after, ok_overflow = scaler.step_with_fp16_grad(w_master=w_before, raw_grad=2.0, lr=0.1)
    assert (not ok_overflow) and (w_after == w_before) and (scaler.scale == 32768.0)

    # 连续 3 步无溢出后缩放因子自动翻倍回 65536
    for _ in range(3):
        w_after, ok_clean = scaler.step_with_fp16_grad(w_master=w_after, raw_grad=0.01, lr=0.1)
        assert ok_clean
    assert scaler.scale == 65536.0
    print("PASS test_master_weights_and_loss_scaling")


def test_fp8_blockwise_scaling() -> None:
    # 构造 8 个词元、隐藏维 h=4096 的激活张量（常规幅值约 0.01）并在单个离群位置注入幅值 800.0
    n_elems = 8 * 4096
    vals = [0.01 * math.sin(i * 0.37) for i in range(n_elems)]
    vals[17] = 800.0
    rmse_per_tensor = fp8_quant_dequant_rmse(vals, block_size=n_elems)
    rmse_tile_128 = fp8_quant_dequant_rmse(vals, block_size=128)
    # 整张量缩放令常规激活落入 E4M3 次正规与下溢区，1x128 分块缩放将受损范围限制在单个子块内
    assert rmse_per_tensor > 4.0 * rmse_tile_128
    assert bf16_round(1.0) == 1.0
    print("PASS test_fp8_blockwise_scaling")


def test_zero_stages_equivalence_and_accounting() -> None:
    dp_degree = 4
    layers = [
        [0.1 * ((i % 7) - 3) + 0.25 for i in range(16)],
        [-0.15 * ((i % 5) - 2) + 0.5 for i in range(16)],
        [0.05 * (i + 1) for i in range(16)],
    ]
    rank_inputs = [
        [0.4, -0.3, 0.2],
        [-0.2, 0.5, 0.1],
        [0.3, 0.1, -0.4],
        [0.1, -0.1, 0.3],
    ]
    total_params = len(layers) * len(layers[0])

    s0 = simulate_zero_step(layers, rank_inputs, dp_degree=dp_degree, stage=0)
    s1 = simulate_zero_step(layers, rank_inputs, dp_degree=dp_degree, stage=1)
    s2 = simulate_zero_step(layers, rank_inputs, dp_degree=dp_degree, stage=2)
    s3 = simulate_zero_step(layers, rank_inputs, dp_degree=dp_degree, stage=3)

    # 四个阶段更新后的半精度参数必须逐位完全相等
    assert s0.updated_weights == s1.updated_weights
    assert s0.updated_weights == s2.updated_weights
    assert s0.updated_weights == s3.updated_weights

    # 核对常驻显存公式：16N -> 4N + 12N/P -> 2N + 14N/P -> 16N/P（P=4 时分别为 16N, 7N, 5.5N, 4N）
    assert s0.resident_bytes_per_rank == 16 * total_params
    assert s1.resident_bytes_per_rank == 7 * total_params
    assert int(s2.resident_bytes_per_rank) == int(5.5 * total_params)
    assert s3.resident_bytes_per_rank == 4 * total_params

    # 核对通信元素量：ZeRO-1/2 与 DDP 完全一致，ZeRO-3 严格为 DDP 的 1.5 倍
    assert abs(s1.comm_elements_per_rank - s0.comm_elements_per_rank) < 1e-9
    assert abs(s2.comm_elements_per_rank - s0.comm_elements_per_rank) < 1e-9
    assert abs(s3.comm_elements_per_rank - 1.5 * s0.comm_elements_per_rank) < 1e-9
    print("PASS test_zero_stages_equivalence_and_accounting")


def test_markdown_code_blocks_match() -> None:
    root = Path(__file__).resolve().parent.parent
    sim_src = (root / "code" / "memory_opt_sim.py").read_text(encoding="utf-8")
    pattern = re.compile(r"```python\n(.*?)```", re.DOTALL)
    checked = 0
    for md_name in ("content.md", "slides.md"):
        md_text = (root / md_name).read_text(encoding="utf-8")
        for block in pattern.findall(md_text):
            assert block.strip("\n") in sim_src, f"{md_name} 中存在未与实现逐字对齐的代码片段"
            checked += 1
    assert checked >= 6
    print("PASS test_markdown_code_blocks_match")


if __name__ == "__main__":
    test_memory_ledger_and_recomputation()
    test_master_weights_and_loss_scaling()
    test_fp8_blockwise_scaling()
    test_zero_stages_equivalence_and_accounting()
    test_markdown_code_blocks_match()
    print("ALL TESTS PASSED")
