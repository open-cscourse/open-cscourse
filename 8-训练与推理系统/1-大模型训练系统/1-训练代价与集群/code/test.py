#!/usr/bin/env python3
"""验证训练代价账本、集群拓扑横截面带宽与 NCCL 总线带宽核算。"""

import math
from pathlib import Path
import subprocess

from cluster_accounting import (
    ClusterSpec,
    ModelSpec,
    estimate_memory_gb,
    estimate_training_budget,
    nccl_ring_allreduce_bw,
    simulate_cluster_allreduce,
)


def test_memory_accounting() -> None:
    llama_7b = ModelSpec("7B", params=7e9, layers=32, hidden_size=4096, num_heads=32)
    mem_raw = estimate_memory_gb(llama_7b, micro_batch=2, seq_len=4096, selective_recompute=False)
    mem_sel = estimate_memory_gb(llama_7b, micro_batch=2, seq_len=4096, selective_recompute=True)

    assert math.isclose(mem_raw["persistent_gb"], 112.0, rel_tol=1e-6)
    assert mem_raw["persistent_gb"] > 80.0
    assert math.isclose(mem_raw["activation_gb"], 208.305913856, rel_tol=1e-5)
    assert math.isclose(mem_sel["activation_gb"], 36.507222016, rel_tol=1e-5)
    print(
        f"PASS memory_accounting: 7B persistent={mem_raw['persistent_gb']:.1f} GB, "
        f"act_raw={mem_raw['activation_gb']:.1f} GB, act_sel={mem_sel['activation_gb']:.1f} GB"
    )


def test_6nd_compute_and_energy() -> None:
    k_cluster = ClusterSpec(num_nodes=128, gpus_per_node=8)  # 1024 GPUs
    b_7b = estimate_training_budget(params=7e9, tokens=1.5e13, cluster=k_cluster, mfu=0.40)
    assert math.isclose(b_7b["total_flops"], 6.3e23, rel_tol=1e-6)
    assert 50.0 < b_7b["single_gpu_years"] < 51.0
    assert math.isclose(b_7b["wall_days"], 17.99992, rel_tol=1e-4)

    big_cluster = ClusterSpec(num_nodes=1024, gpus_per_node=8)  # 8192 GPUs
    b_70b = estimate_training_budget(params=70e9, tokens=1.5e13, cluster=big_cluster, mfu=0.40)
    assert math.isclose(b_70b["total_flops"], 6.3e24, rel_tol=1e-6)
    assert math.isclose(b_70b["wall_days"], 22.49990, rel_tol=1e-4)
    assert math.isclose(b_70b["energy_mwh"], 4335.19, rel_tol=1e-3)
    print(
        f"PASS 6nd_compute_and_energy: 7B_1gpu={b_7b['single_gpu_years']:.1f} yr, "
        f"7B_1024gpu={b_7b['wall_days']:.1f} d, 70B_8192gpu_energy={b_70b['energy_mwh']/1e3:.2f} GWh"
    )


def test_nccl_and_fat_tree_simulation() -> None:
    algbw, busbw = nccl_ring_allreduce_bw(size_bytes=268_435_456, num_ranks=8, elapsed_sec=1097.0e-6)
    assert math.isclose(algbw, 244.6996, rel_tol=1e-3)
    assert math.isclose(busbw, 428.2243, rel_tol=1e-3)

    tapered_cluster = ClusterSpec(num_nodes=64, gpus_per_node=8, oversubscription=2.0, pod_nodes=32)
    intra = simulate_cluster_allreduce(2_000_000_000, job_nodes=1, cluster=tapered_cluster)
    in_pod_rail = simulate_cluster_allreduce(
        2_000_000_000, job_nodes=16, cluster=tapered_cluster, ranks_per_node=1
    )
    in_pod_full = simulate_cluster_allreduce(
        2_000_000_000, job_nodes=16, cluster=tapered_cluster, ranks_per_node=8
    )
    cross_pod_full = simulate_cluster_allreduce(
        2_000_000_000, job_nodes=64, cluster=tapered_cluster, ranks_per_node=8
    )

    assert math.isclose(intra["busbw_gbps"], 405.0, rel_tol=1e-6)
    assert math.isclose(in_pod_rail["busbw_gbps"], 48.0, rel_tol=1e-6)
    assert math.isclose(in_pod_full["busbw_gbps"], 384.0, rel_tol=1e-6)
    assert math.isclose(cross_pod_full["busbw_gbps"], 192.0, rel_tol=1e-6)
    print(
        f"PASS nccl_and_fat_tree: intra_busbw={intra['busbw_gbps']:.1f} GB/s, "
        f"single_rail={in_pod_rail['busbw_gbps']:.1f} GB/s, "
        f"in_pod_8nic={in_pod_full['busbw_gbps']:.1f} GB/s, "
        f"cross_pod_2to1={cross_pod_full['busbw_gbps']:.1f} GB/s"
    )


def test_slurm_script_syntax() -> None:
    script = Path(__file__).with_name("launch_slurm.sh")
    subprocess.run(["bash", "-n", str(script)], check=True)
    print("PASS slurm_script_syntax: launch_slurm.sh bash -n clean")


if __name__ == "__main__":
    test_memory_accounting()
    test_6nd_compute_and_energy()
    test_nccl_and_fat_tree_simulation()
    test_slurm_script_syntax()
