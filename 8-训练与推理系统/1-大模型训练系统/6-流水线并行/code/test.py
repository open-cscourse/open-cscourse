#!/usr/bin/env python3
"""流水线并行离散拍级调度器、数值梯度等价性与书稿代码片段一致性测试。"""

import sys

sys.dont_write_bytecode = True

import math
import os
import re
import shutil

import pipeline_sim as ps


def assert_close(a: float, b: float, label: str, tol: float = 1e-12) -> None:
    if not math.isclose(a, b, rel_tol=tol, abs_tol=tol):
        raise AssertionError(f"FAIL {label}: {a} != {b}")


def check_naive_and_gpipe() -> None:
    p, t_f, t_b = 4, 1, 2
    naive = ps.simulate_schedule(ps.build_naive_ops(p, t_f, t_b), p=p)
    assert naive.makespan == p * (t_f + t_b) == 12
    assert_close(naive.bubble_rate, (p - 1) / p, "naive bubble 3/4")
    assert naive.peak_activations == [1, 1, 1, 1]
    print(f"PASS 朴素按层切分 p=4: 总拍数={naive.makespan}, 气泡率={naive.bubble_rate:.3f}")

    for m, expected_peak in [(4, [4, 4, 4, 4]), (32, [32, 32, 32, 32])]:
        gp = ps.simulate_schedule(ps.build_gpipe_ops(p, m, t_f, t_b), p=p)
        assert gp.makespan == (m + p - 1) * (t_f + t_b)
        assert_close(gp.bubble_rate, (p - 1) / (m + p - 1), f"gpipe m={m}")
        assert gp.peak_activations == expected_peak
        assert gp.p2p_sends == 2 * (p - 1) * m
    print("PASS GPipe 调度 p=4, m=4/32: 气泡率严格符合 (p-1)/(m+p-1), 峰值激活 O(m)")


def check_1f1b_decoupling() -> None:
    p, t_f, t_b = 4, 1, 2
    for m in (4, 8, 32):
        gp = ps.simulate_schedule(ps.build_gpipe_ops(p, m, t_f, t_b), p=p)
        fb = ps.simulate_schedule(ps.build_1f1b_ops(p, m, t_f, t_b), p=p)
        assert fb.makespan == gp.makespan
        assert_close(fb.bubble_rate, gp.bubble_rate, f"1f1b bubble m={m}")
        assert fb.peak_activations == [4, 3, 2, 1]
        assert fb.p2p_sends == 2 * (p - 1) * m
    print("PASS 1F1B 调度 p=4, m=4/8/32: 总拍数与 GPipe 相同, 各阶段峰值激活封顶 [4, 3, 2, 1]")


def check_interleaved_1f1b() -> None:
    p, v, m = 4, 2, 8
    # 固定单步总工作量：将单阶段拆成 v=2 段后，每段耗时减半（用单段 t_f=1, t_b=2 对照非交错 t_f=2, t_b=4）
    non_inter = ps.simulate_schedule(ps.build_1f1b_ops(p, m, t_f=2, t_b=4), p=p)
    inter = ps.simulate_schedule(
        ps.build_interleaved_1f1b_ops(p, v, m, t_f=1, t_b=2), p=p, v=v
    )
    assert non_inter.makespan == (m + p - 1) * 6 == 66
    assert inter.makespan == (v * m + p - 1) * 3 == 57
    assert_close(inter.bubble_rate, (p - 1) / (v * m + p - 1), "interleaved bubble")
    assert inter.p2p_sends == 2 * (p * v - 1) * m
    assert non_inter.p2p_sends == 2 * (p - 1) * m
    print(
        f"PASS 交错式 1F1B p=4, v=2, m=8: 气泡率从 {non_inter.bubble_rate:.4f} 降至 "
        f"{inter.bubble_rate:.4f}, 跨卡点对点消息 {non_inter.p2p_sends} -> {inter.p2p_sends}"
    )


def check_zero_bubble_h1() -> None:
    p, m = 4, 8
    fb = ps.simulate_schedule(ps.build_1f1b_ops(p, m, t_f=1, t_b=2), p=p)
    zb = ps.simulate_schedule(
        ps.build_zb_h1_ops(p, m, t_f=1, t_b_act=1, t_w=1),
        p=p,
        split_bw=True,
    )
    assert fb.makespan == 33
    assert zb.makespan == 3 * m + (p - 1) == 27
    # 每阶段空转拍数从 3*(p-1)=9 缩减为 (p-1)=3，仅剩 1/3，且峰值激活仍不超过 p=4
    assert max(zb.peak_activations) == p
    assert_close(zb.bubble_rate, (p - 1) / (3 * m + p - 1), "zb-h1 bubble")
    print(
        f"PASS 零气泡 ZB-H1 p=4, m=8: 总拍数 {fb.makespan} -> {zb.makespan}, "
        f"气泡率 {fb.bubble_rate:.4f} -> {zb.bubble_rate:.4f}, 峰值激活={zb.peak_activations}"
    )


def check_gradient_equivalence() -> None:
    p, m, dim = 4, 8, 5
    xs, ys = ps.make_demo_dataset(batch_size=16, dim=dim, seed=11)

    # 4 层网络检验 Naive / GPipe / 1F1B / ZB-H1 与单设备整批训练梯度完全一致
    w4 = ps.make_demo_weights(num_layers=p, dim=dim, seed=29)
    ref_loss4, ref_grads4 = ps.reference_single_device_grads(w4, xs, ys)

    cases_4 = [
        ("Naive", ps.build_naive_ops(p), 1, 1, False),
        ("GPipe", ps.build_gpipe_ops(p, m), m, 1, False),
        ("1F1B", ps.build_1f1b_ops(p, m), m, 1, False),
        ("ZB-H1", ps.build_zb_h1_ops(p, m), m, 1, True),
    ]
    for name, ops, micro_m, v, split_bw in cases_4:
        loss, grads = ps.execute_pipeline_gradients(
            ops, w4, xs, ys, p=p, m=micro_m, v=v, split_bw=split_bw
        )
        assert_close(loss, ref_loss4, f"{name} loss")
        for layer in range(p):
            for r in range(dim):
                for c in range(dim):
                    assert_close(
                        grads[layer][r][c],
                        ref_grads4[layer][r][c],
                        f"{name} grad[{layer}][{r}][{c}]",
                    )

    # 8 层网络检验 Interleaved 1F1B (p=4, v=2) 与单设备整批训练梯度完全一致
    v = 2
    w8 = ps.make_demo_weights(num_layers=p * v, dim=dim, seed=37)
    ref_loss8, ref_grads8 = ps.reference_single_device_grads(w8, xs, ys)
    ops_inter = ps.build_interleaved_1f1b_ops(p, v, m)
    loss_inter, grads_inter = ps.execute_pipeline_gradients(
        ops_inter, w8, xs, ys, p=p, m=m, v=v, split_bw=False
    )
    assert_close(loss_inter, ref_loss8, "Interleaved 1F1B loss")
    for layer in range(p * v):
        for r in range(dim):
            for c in range(dim):
                assert_close(
                    grads_inter[layer][r][c],
                    ref_grads8[layer][r][c],
                    f"Interleaved grad[{layer}][{r}][{c}]",
                )
    print("PASS 多阶段数值梯度校验: Naive/GPipe/1F1B/Interleaved/ZB-H1 与单机整批误差 < 1e-12")


def check_markdown_code_snippets() -> None:
    here = os.path.dirname(os.path.abspath(__file__))
    sub_dir = os.path.dirname(here)
    src = open(os.path.join(here, "pipeline_sim.py"), encoding="utf-8").read()

    for md_name in ("content.md", "slides.md"):
        md_path = os.path.join(sub_dir, md_name)
        if not os.path.isfile(md_path):
            continue
        md_text = open(md_path, encoding="utf-8").read()
        blocks = re.findall(r"```python\n(.*?)```", md_text, flags=re.S)
        for idx, blk in enumerate(blocks, 1):
            snippet = blk.rstrip("\n")
            if snippet not in src:
                raise AssertionError(
                    f"FAIL {md_name} 第 {idx} 个 Python 代码块与 code/pipeline_sim.py 不一致"
                )
        print(f"PASS {md_name} 中 {len(blocks)} 处 Python 代码块与 code/pipeline_sim.py 逐字一致")


def cleanup_pycache() -> None:
    here = os.path.dirname(os.path.abspath(__file__))
    cache_dir = os.path.join(here, "__pycache__")
    if os.path.isdir(cache_dir):
        shutil.rmtree(cache_dir)


def main() -> None:
    try:
        check_naive_and_gpipe()
        check_1f1b_decoupling()
        check_interleaved_1f1b()
        check_zero_bubble_h1()
        check_gradient_equivalence()
        check_markdown_code_snippets()
    finally:
        cleanup_pycache()


if __name__ == "__main__":
    main()
