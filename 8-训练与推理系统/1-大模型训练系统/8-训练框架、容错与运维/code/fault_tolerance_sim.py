"""Cluster MTBF, Young-Daly optimal checkpointing, and ETTR simulator."""

import math
import random


def cluster_mtbf_hours(single_gpu_mtbf_hours: float, num_gpus: int) -> float:
    """Compute synchronous cluster MTBF under independent exponential failures."""
    if num_gpus <= 0 or single_gpu_mtbf_hours <= 0:
        raise ValueError("num_gpus and single_gpu_mtbf_hours must be positive")
    return single_gpu_mtbf_hours / num_gpus


def checkpoint_bytes_adamw(num_params: int) -> int:
    """Mixed-precision BF16 + AdamW checkpoint size: 2 + 4 + 4 + 4 = 14 B/param."""
    return 14 * num_params


def young_daly_interval(ckpt_cost_s: float, mtbf_s: float) -> float:
    """Return Young-Daly optimal checkpoint interval tau* = sqrt(2 * C * MTBF)."""
    if ckpt_cost_s <= 0 or mtbf_s <= 0:
        raise ValueError("ckpt_cost_s and mtbf_s must be positive")
    return math.sqrt(2.0 * ckpt_cost_s * mtbf_s)


def analytical_ettr(
    interval_s: float, ckpt_cost_s: float, mtbf_s: float, restart_cost_s: float
) -> float:
    """First-order analytical Effective Training Time Ratio (ETTR)."""
    cycle_wall = interval_s + ckpt_cost_s
    fault_rate = 1.0 / mtbf_s
    expected_waste_per_fault = 0.5 * interval_s + restart_cost_s
    total_wall_per_useful = cycle_wall + cycle_wall * fault_rate * expected_waste_per_fault
    return interval_s / total_wall_per_useful


def simulate_ettr(
    total_hours: float,
    mtbf_hours: float,
    ckpt_cost_s: float,
    restart_cost_s: float,
    interval_s: float | None = None,
    seed: int = 42,
) -> dict[str, float]:
    """Monte Carlo discrete-event simulation of synchronous cluster training."""
    mtbf_s = mtbf_hours * 3600.0
    tau = interval_s if interval_s is not None else young_daly_interval(ckpt_cost_s, mtbf_s)
    rng = random.Random(seed)

    horizon_s = total_hours * 3600.0
    wall_s = 0.0
    useful_s = 0.0
    uncommitted_s = 0.0
    faults = 0
    ckpts = 0
    next_fault_in = rng.expovariate(1.0 / mtbf_s)

    while wall_s < horizon_s:
        need_train = tau - uncommitted_s
        if next_fault_in < need_train:
            wall_s += next_fault_in
            uncommitted_s = 0.0
            faults += 1
            wall_s += restart_cost_s
            next_fault_in = rng.expovariate(1.0 / mtbf_s)
        else:
            wall_s += need_train
            next_fault_in -= need_train
            uncommitted_s = tau
            if next_fault_in < ckpt_cost_s:
                wall_s += next_fault_in
                uncommitted_s = 0.0
                faults += 1
                wall_s += restart_cost_s
                next_fault_in = rng.expovariate(1.0 / mtbf_s)
            else:
                wall_s += ckpt_cost_s
                next_fault_in -= ckpt_cost_s
                useful_s += tau
                uncommitted_s = 0.0
                ckpts += 1

    return {
        "tau_s": tau,
        "ettr": useful_s / wall_s,
        "faults": float(faults),
        "ckpts": float(ckpts),
    }
