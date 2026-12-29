#!/usr/bin/env python3
"""8.1.7 混合并行与自动并行：可执行测试套件。"""

import sys
from pathlib import Path

sys.dont_write_bytecode = True

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from hybrid_parallel import (  # noqa: E402
    ClusterSpec,
    ModelSpec,
    ParallelConfig,
    build_3d_process_groups,
    comm_compute_ratios,
    evaluate_config,
    search_optimal_configs,
)
from sharding_propagation import (  # noqa: E402
    DeviceMesh,
    Replicated,
    Shard,
    ShardedTensorSpec,
    trace_two_layer_mlp,
)


def test_orthogonal_process_groups() -> None:
    # 1) 2x2x2 = 8 卡微型网格校验（对应正交进程组插图）
    coord_8, groups_8 = build_3d_process_groups(dp=2, pp=2, tp=2)
    assert len(coord_8) == 8
    assert groups_8[0]["tp"] == [0, 1]
    assert groups_8[0]["pp"] == [0, 2]
    assert groups_8[0]["dp"] == [0, 4]
    assert groups_8[5]["tp"] == [4, 5]
    assert groups_8[5]["pp"] == [5, 7]
    assert groups_8[5]["dp"] == [1, 5]

    # 2) 1024 卡 = 16 DP x 8 PP x 8 TP 生产级网格校验
    coord, groups = build_3d_process_groups(dp=16, pp=8, tp=8)
    assert len(coord) == 1024
    for r, g in groups.items():
        # 任意两个不同维度的进程组仅在当前 rank 处唯一相交（笛卡尔正交性）
        assert set(g["tp"]) & set(g["pp"]) == {r}
        assert set(g["tp"]) & set(g["dp"]) == {r}
        assert set(g["pp"]) & set(g["dp"]) == {r}
        # 最内层 TP=8 必须落在同一台 8 卡物理节点内（连续编号且同属 node_id = r // 8）
        node_ids = {x // 8 for x in g["tp"]}
        assert len(node_ids) == 1
    print("PASS [1/5] 3D orthogonal process groups (2x2x2 & 16x8x8=1024 GPUs)")


def test_overlap_criteria_and_zero3_conflict() -> None:
    # 复现 H100 512 卡 70B 算例（h=8192, 80 层, s=4096, 全局批 256 序列）
    cluster = ClusterSpec(num_gpus=512, gpus_per_node=8, hbm_gb=80.0)
    model = ModelSpec(
        params_b=70.0,
        num_layers=80,
        hidden_size=8192,
        num_heads=64,
        seq_len=4096,
        global_batch_seqs=256,
    )

    cfg_intra = ParallelConfig(tp=8, pp=8, dp=8, micro_batch=1, virtual_stages=2, zero_stage=1)
    r_intra = comm_compute_ratios(cfg_intra, model, cluster)
    # 机内 TP=8 比值约 0.94，跨机 PP 约 0.0075，跨机 DP (ZeRO-1) 约 0.13
    assert 0.90 <= r_intra["tp"] <= 0.98, r_intra
    assert r_intra["pp"] < 0.01, r_intra
    assert 0.10 <= r_intra["dp"] <= 0.16, r_intra

    # TP=16 跨出单节点后通信比值跃升近 20 倍（从 0.94 恶化到 > 18）
    cfg_cross_tp = ParallelConfig(tp=16, pp=8, dp=4, micro_batch=1, virtual_stages=1, zero_stage=1)
    r_cross_tp = comm_compute_ratios(cfg_cross_tp, model, cluster)
    assert r_cross_tp["tp"] > 15.0, r_cross_tp

    # ZeRO-3 与 PP=8（m=32 微批次）直接叠加时，重复全收集把 DP 通信比值放大 32 倍
    cfg_zero3_pp = ParallelConfig(tp=8, pp=8, dp=8, micro_batch=1, virtual_stages=2, zero_stage=3)
    r_zero3_pp = comm_compute_ratios(cfg_zero3_pp, model, cluster)
    assert r_zero3_pp["dp"] > 50.0, r_zero3_pp
    print("PASS [2/5] Four comm/compute overlap ratios & ZeRO-3 + PP conflict amplification")


def test_thousand_gpu_config_search() -> None:
    cluster = ClusterSpec(num_gpus=1024, gpus_per_node=8, hbm_gb=80.0)
    model = ModelSpec(
        params_b=300.0,
        num_layers=96,
        hidden_size=14336,
        num_heads=112,
        seq_len=4096,
        global_batch_seqs=1024,
    )
    top_configs = search_optimal_configs(model, cluster, top_k=5)
    assert len(top_configs) > 0
    best_cfg, best_metrics = top_configs[0]
    assert (best_cfg.tp, best_cfg.pp, best_cfg.dp) == (8, 8, 16), best_cfg
    assert best_cfg.zero_stage == 1, best_cfg
    assert best_metrics["bubble"] <= 0.10, best_metrics
    assert 0.43 <= best_metrics["mfu"] <= 0.50, best_metrics
    print(
        f"PASS [3/5] 1024-GPU 300B search -> best=(TP={best_cfg.tp}, PP={best_cfg.pp}, "
        f"DP={best_cfg.dp}, mb={best_cfg.micro_batch}, v={best_cfg.virtual_stages}), "
        f"mem={best_metrics['mem_gb']}GB, bubble={best_metrics['bubble']:.1%}, MFU={best_metrics['mfu']:.1%}"
    )


def test_gspmd_sharding_propagation() -> None:
    mesh = DeviceMesh(axis_names=("dp", "tp"), shape=(16, 8))
    # 输入 x: [batch*seq=65536, hidden=12288]，仅标注 batch 维沿 dp 切分
    x = ShardedTensorSpec((65536, 12288), (Shard(0), Replicated()))
    # Megatron 风格列并行 w1 + 行并行 w2
    w1 = ShardedTensorSpec((12288, 49152), (Replicated(), Shard(1)))
    w2_row = ShardedTensorSpec((49152, 12288), (Replicated(), Shard(0)))
    out_opt, comms_opt, bytes_opt = trace_two_layer_mlp(mesh, x, w1, w2_row)
    assert out_opt.placements == (Shard(0), Replicated())
    assert comms_opt == ["AllReduce(axis=tp)"]

    # 若错误地将 w2 也标成列切分 Shard(1)，传播器自动插入 AllGather 重排布，通信量上升 2 倍
    w2_bad = ShardedTensorSpec((49152, 12288), (Replicated(), Shard(1)))
    _, comms_bad, bytes_bad = trace_two_layer_mlp(mesh, x, w1, w2_bad)
    assert comms_bad == ["AllGather_Reshard(axis=tp)"]
    assert bytes_bad == 2 * bytes_opt, (bytes_opt, bytes_bad)
    print(
        f"PASS [4/5] GSPMD sharding propagation (optimal AllReduce={bytes_opt // (1024**2)} MiB "
        f"vs mismatched reshard={bytes_bad // (1024**2)} MiB)"
    )


def test_markdown_code_sync() -> None:
    import re

    code_corpus = "\n".join(
        p.read_text(encoding="utf-8") for p in sorted(HERE.glob("*.py")) if p.name != "test.py"
    )
    root = HERE.parent
    checked = 0
    for md_name in ("content.md", "slides.md"):
        md_text = (root / md_name).read_text(encoding="utf-8")
        blocks = re.findall(r"```python\n(.*?)```", md_text, flags=re.S)
        assert len(blocks) > 0, f"No python blocks found in {md_name}"
        for idx, blk in enumerate(blocks, 1):
            snippet = blk.rstrip()
            assert snippet in code_corpus, f"Mismatch in {md_name} block #{idx}"
            checked += 1
    print(f"PASS [5/5] Verbatim markdown code sync ({checked} python blocks across content.md & slides.md)")


if __name__ == "__main__":
    test_orthogonal_process_groups()
    test_overlap_criteria_and_zero3_conflict()
    test_thousand_gpu_config_search()
    test_gspmd_sharding_propagation()
    test_markdown_code_sync()
