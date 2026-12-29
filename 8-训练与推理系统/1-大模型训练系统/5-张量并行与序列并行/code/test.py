#!/usr/bin/env python3
"""张量并行与序列并行可运行单元测试。"""

import math
import random
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from tp_sp_sim import (  # noqa: E402
    CommTracker,
    ep_all_to_all_moe,
    gelu,
    matmul,
    ring_attention_causal,
    rmsnorm,
    sp_mlp_block,
    tp_linear_col_row_backward,
    tp_mlp_block,
    transpose,
    vocab_parallel_cross_entropy,
    zigzag_partition_indices,
)


def rand_mat(rows, cols, rng):
    return [[rng.uniform(-0.4, 0.4) for _ in range(cols)] for _ in range(rows)]


def max_abs_diff(a, b):
    return max(
        abs(a[i][j] - b[i][j])
        for i in range(len(a))
        for j in range(len(a[0]))
    )


def slice_cols(mat, lo, hi):
    return [row[lo:hi] for row in mat]


def slice_rows(mat, lo, hi):
    return [row[:] for row in mat[lo:hi]]


def full_causal_attention(q, k, v):
    s_len, d_head = len(q), len(q[0])
    scale = 1.0 / math.sqrt(d_head)
    out = []
    for i in range(s_len):
        scores = [
            sum(q[i][d] * k[j][d] for d in range(d_head)) * scale
            for j in range(i + 1)
        ]
        m = max(scores)
        exps = [math.exp(sc - m) for sc in scores]
        denom = sum(exps)
        out.append([
            sum(exps[j] * v[j][d] for j in range(i + 1)) / denom
            for d in range(d_head)
        ])
    return out


def test_col_row_tp_and_conjugate_grad():
    rng = random.Random(42)
    t, seq_len, hidden, ffn = 4, 8, 12, 24
    x = rand_mat(seq_len, hidden, rng)
    norm_w = [rng.uniform(0.8, 1.2) for _ in range(hidden)]
    w1 = rand_mat(hidden, ffn, rng)
    w2 = rand_mat(ffn, hidden, rng)

    # 单卡基准前馈块
    u_ref = rmsnorm(x, norm_w)
    z_ref = matmul(gelu(matmul(u_ref, w1)), w2)
    out_ref = [[x[i][j] + z_ref[i][j] for j in range(hidden)] for i in range(seq_len)]

    w1_shards = [slice_cols(w1, r * (ffn // t), (r + 1) * (ffn // t)) for r in range(t)]
    w2_shards = [slice_rows(w2, r * (ffn // t), (r + 1) * (ffn // t)) for r in range(t)]

    tracker = CommTracker(elem_bytes=2)
    out_tp = tp_mlp_block(x, norm_w, w1_shards, w2_shards, tracker)
    assert max_abs_diff(out_ref, out_tp) < 1e-12

    # 验证共轭算子反向梯度等价性
    dz = rand_mat(seq_len, hidden, rng)
    h_ref = matmul(x, w1)
    dw2_ref = matmul(transpose(h_ref), dz)
    dh_ref = matmul(dz, transpose(w2))
    dw1_ref = matmul(transpose(x), dh_ref)
    dx_ref = matmul(dh_ref, transpose(w1))

    bwd_tracker = CommTracker(elem_bytes=2)
    dx_tp, dw1_shards, dw2_shards = tp_linear_col_row_backward(
        x, w1_shards, w2_shards, dz, bwd_tracker
    )
    assert max_abs_diff(dx_ref, dx_tp) < 1e-12
    dw1_cat = [
        [val for r in range(t) for val in dw1_shards[r][i]]
        for i in range(hidden)
    ]
    dw2_cat = [row for r in range(t) for row in dw2_shards[r]]
    assert max_abs_diff(dw1_ref, dw1_cat) < 1e-12
    assert max_abs_diff(dw2_ref, dw2_cat) < 1e-12
    print("PASS [1/7] Column-then-Row TP forward & f/g conjugate backward match single-device baseline")


def test_h100_communication_ledger():
    # H100 SXM 80 GB 统一账本：h=8192, tokens=4096, BF16=2B, L=80, T=8
    tokens, hidden, elem_bytes, layers, t = 4096, 8192, 2, 80, 8
    tensor_bytes = tokens * hidden * elem_bytes
    assert tensor_bytes == 64 * 1024 * 1024  # 64 MiB

    tracker = CommTracker(elem_bytes=elem_bytes)
    for _ in range(layers * 4):
        tracker.record_ring(tokens * hidden, t, factor=2)

    exact_gib = tracker.bytes_sent / (1024 ** 3)
    asymp_per_ar_mib = (2 * tensor_bytes) / (1024 ** 2)
    asymp_total_gib = (layers * 4 * 2 * tensor_bytes) / (1024 ** 3)
    assert abs(exact_gib - 35.0) < 1e-9
    assert abs(asymp_per_ar_mib - 128.0) < 1e-9
    assert abs(asymp_total_gib - 40.0) < 1e-9

    t_nvswitch_ms = (asymp_total_gib * (1024 ** 3) / 450e9) * 1000.0
    t_rdma_ms = (asymp_total_gib * (1024 ** 3) / 50e9) * 1000.0
    assert 80.0 < t_nvswitch_ms < 110.0
    assert 750.0 < t_rdma_ms < 950.0
    print(
        f"PASS [2/7] 80-layer TP=8 ledger: 64 MiB tensor, {exact_gib:.0f}/{asymp_total_gib:.0f} GiB traffic, "
        f"NVSwitch={t_nvswitch_ms:.1f} ms vs RDMA={t_rdma_ms:.1f} ms"
    )


def test_vocab_parallel_cross_entropy():
    rng = random.Random(7)
    t, n_tok, vocab = 4, 16, 64
    v_per = vocab // t
    logits = rand_mat(n_tok, vocab, rng)
    targets = [rng.randrange(vocab) for _ in range(n_tok)]

    # 单卡交叉熵与解析梯度
    ref_losses = []
    ref_grad = []
    for i, row in enumerate(logits):
        m = max(row)
        exps = [math.exp(v - m) for v in row]
        s = sum(exps)
        ref_losses.append(-(row[targets[i]] - m - math.log(s)))
        g_row = [e / (s * n_tok) for e in exps]
        g_row[targets[i]] -= 1.0 / n_tok
        ref_grad.append(g_row)
    ref_loss = sum(ref_losses) / n_tok

    logits_shards = [slice_cols(logits, r * v_per, (r + 1) * v_per) for r in range(t)]
    tp_loss, grad_shards = vocab_parallel_cross_entropy(logits_shards, targets, v_per)
    grad_cat = [
        [val for r in range(t) for val in grad_shards[r][i]]
        for i in range(n_tok)
    ]
    assert abs(ref_loss - tp_loss) < 1e-12
    assert max_abs_diff(ref_grad, grad_cat) < 1e-12
    print("PASS [3/7] Vocab-parallel cross-entropy loss & gradients match single-device baseline")


def test_sequence_parallel_zero_extra_comm():
    rng = random.Random(99)
    t, seq_len, hidden, ffn = 4, 16, 12, 24
    x = rand_mat(seq_len, hidden, rng)
    norm_w = [rng.uniform(0.8, 1.2) for _ in range(hidden)]
    w1 = rand_mat(hidden, ffn, rng)
    w2 = rand_mat(ffn, hidden, rng)

    w1_shards = [slice_cols(w1, r * (ffn // t), (r + 1) * (ffn // t)) for r in range(t)]
    w2_shards = [slice_rows(w2, r * (ffn // t), (r + 1) * (ffn // t)) for r in range(t)]
    x_seq_shards = [slice_rows(x, r * (seq_len // t), (r + 1) * (seq_len // t)) for r in range(t)]

    tp_tracker = CommTracker(elem_bytes=2)
    sp_tracker = CommTracker(elem_bytes=2)
    out_tp = tp_mlp_block(x, norm_w, w1_shards, w2_shards, tp_tracker)
    out_sp_shards = sp_mlp_block(x_seq_shards, norm_w, w1_shards, w2_shards, sp_tracker)
    out_sp_full = [row for shard in out_sp_shards for row in shard]

    assert max_abs_diff(out_tp, out_sp_full) < 1e-12
    assert tp_tracker.bytes_sent == sp_tracker.bytes_sent
    tp_boundary_elems = len(x) * len(x[0])
    sp_boundary_elems = len(out_sp_shards[0]) * len(out_sp_shards[0][0])
    assert tp_boundary_elems == t * sp_boundary_elems
    print(
        f"PASS [4/7] Sequence Parallelism matches TP with {sp_tracker.bytes_sent}B=={tp_tracker.bytes_sent}B "
        f"comm and 1/{t} boundary activation memory"
    )


def test_ring_attention_and_zigzag():
    rng = random.Random(123)
    t, seq_len, d_head = 4, 16, 8
    q = rand_mat(seq_len, d_head, rng)
    k = rand_mat(seq_len, d_head, rng)
    v = rand_mat(seq_len, d_head, rng)
    out_ref = full_causal_attention(q, k, v)

    # Zig-Zag 对称配对切分
    zz_idx = zigzag_partition_indices(seq_len, t)
    valid_pairs_per_rank = [sum(pos + 1 for pos in idxs) for idxs in zz_idx]
    assert len(set(valid_pairs_per_rank)) == 1  # 所有卡有效因果计算对数严格相等

    q_shards = [[q[idx] for idx in idxs] for idxs in zz_idx]
    k_shards = [[k[idx] for idx in idxs] for idxs in zz_idx]
    v_shards = [[v[idx] for idx in idxs] for idxs in zz_idx]
    out_ring_shards = ring_attention_causal(q_shards, k_shards, v_shards, zz_idx)

    out_reconstructed = [[0.0] * d_head for _ in range(seq_len)]
    for r, idxs in enumerate(zz_idx):
        for local_i, global_i in enumerate(idxs):
            out_reconstructed[global_i] = out_ring_shards[r][local_i]

    assert max_abs_diff(out_ref, out_reconstructed) < 1e-12
    print(
        f"PASS [5/7] Ring Attention + Zig-Zag matches causal baseline (per-rank pairs={valid_pairs_per_rank})"
    )


def test_expert_parallel_all_to_all():
    rng = random.Random(2026)
    t, tok_per_rank, d_model, d_ff = 4, 6, 8, 16
    tokens_by_rank = [rand_mat(tok_per_rank, d_model, rng) for _ in range(t)]
    routes_by_rank = [
        [(rng.randrange(t), rng.uniform(0.3, 1.0)) for _ in range(tok_per_rank)]
        for _ in range(t)
    ]
    experts = [(rand_mat(d_model, d_ff, rng), rand_mat(d_ff, d_model, rng)) for _ in range(t)]

    ep_outputs = ep_all_to_all_moe(tokens_by_rank, routes_by_rank, experts)
    for r in range(t):
        ref_rank = []
        for vec, (exp_id, gate) in zip(tokens_by_rank[r], routes_by_rank[r]):
            w1, w2 = experts[exp_id]
            y = matmul(gelu(matmul([vec], w1)), w2)[0]
            ref_rank.append([gate * val for val in y])
        assert max_abs_diff(ref_rank, ep_outputs[r]) < 1e-12
    print("PASS [6/7] Expert Parallelism All-to-All dispatch & combine matches single-device MoE")


def test_markdown_code_snippets_verbatim():
    import re
    sub_dir = Path(__file__).resolve().parent.parent
    sim_src = (Path(__file__).resolve().parent / "tp_sp_sim.py").read_text(encoding="utf-8")
    total_blocks = 0
    for md_name in ("content.md", "slides.md"):
        md_text = (sub_dir / md_name).read_text(encoding="utf-8")
        blocks = re.findall(r"```python\n(.*?)```", md_text, flags=re.S)
        assert len(blocks) > 0, f"{md_name} has no python blocks"
        for idx, blk in enumerate(blocks):
            assert blk in sim_src, f"Mismatch in {md_name} block #{idx + 1}"
            total_blocks += 1
    print(f"PASS [7/7] All {total_blocks} Python blocks in content.md and slides.md match tp_sp_sim.py verbatim")


if __name__ == "__main__":
    test_col_row_tp_and_conjugate_grad()
    test_h100_communication_ledger()
    test_vocab_parallel_cross_entropy()
    test_sequence_parallel_zero_extra_comm()
    test_ring_attention_and_zigzag()
    test_expert_parallel_all_to_all()
    test_markdown_code_snippets_verbatim()
