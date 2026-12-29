"""Discrete-event online inference serving, dynamic batching,
and device-cloud cascade simulator (Python 3 standard library only).
"""

from dataclasses import dataclass
import math
import random


def kv_cache_bytes_per_token(
    num_layers: int = 32,
    num_kv_heads: int = 8,
    head_dim: int = 128,
    dtype_bytes: int = 2,
) -> int:
    """Per-token KV cache bytes across all layers (K and V tensors)."""
    return num_layers * 2 * num_kv_heads * head_dim * dtype_bytes


@dataclass(frozen=True)
class CascadeConfig:
    device_ms: float = 4.5
    wan_rtt_ms: float = 38.0
    cloud_ms: float = 11.5
    device_easy_acc: float = 0.972
    cloud_acc: float = 0.968


def evaluate_cascade(
    forward_ratio: float, cfg: CascadeConfig = CascadeConfig()
) -> dict[str, float]:
    if not (0.0 <= forward_ratio <= 1.0):
        raise ValueError("forward_ratio must be in [0, 1]")
    local_ratio = 1.0 - forward_ratio
    remote_ms = cfg.wan_rtt_ms + cfg.cloud_ms
    avg_ms = cfg.device_ms + forward_ratio * remote_ms
    p99_ms = cfg.device_ms if forward_ratio < 0.01 else cfg.device_ms + remote_ms
    acc = local_ratio * cfg.device_easy_acc + forward_ratio * cfg.cloud_acc
    return {
        "avg_ms": avg_ms, "p99_ms": p99_ms,
        "cloud_qps_saving": local_ratio, "accuracy": acc,
    }


@dataclass(frozen=True)
class BatchCostModel:
    base_ms: float = 3.20
    per_item_ms: float = 0.25

    def exec_ms(self, batch_size: int) -> float:
        return self.base_ms + self.per_item_ms * batch_size


@dataclass(frozen=True)
class BatchPolicy:
    name: str
    max_batch_size: int
    max_wait_ms: float
    min_batch_size: int = 1


def percentile(sorted_vals: list[float], q: float) -> float:
    if not sorted_vals:
        return 0.0
    idx = min(len(sorted_vals) - 1, max(0, math.ceil(q * len(sorted_vals)) - 1))
    return sorted_vals[idx]


def generate_poisson_arrivals(
    qps: float, count: int = 5000, seed: int = 42
) -> list[float]:
    rng = random.Random(seed)
    t = 0.0
    arrivals: list[float] = []
    rate_per_ms = qps / 1000.0
    for _ in range(count):
        t += rng.expovariate(rate_per_ms)
        arrivals.append(t)
    return arrivals


def collect_next_batch(
    arrivals_ms: list[float], idx: int, gpu_free_ms: float, policy: BatchPolicy
) -> tuple[int, float]:
    deadline = arrivals_ms[idx] + policy.max_wait_ms
    trigger_ms = max(gpu_free_ms, deadline)
    limit = min(len(arrivals_ms), idx + policy.max_batch_size)
    end = idx + 1
    while end < limit and (
        (end - idx) < policy.min_batch_size or arrivals_ms[end] <= trigger_ms
    ):
        end += 1
    last_arr = arrivals_ms[end - 1]
    full = (end - idx) >= policy.max_batch_size or math.isinf(policy.max_wait_ms)
    return end, (last_arr if full else max(last_arr, deadline))


def simulate_batching(
    arrivals_ms: list[float],
    cost: BatchCostModel,
    policy: BatchPolicy,
    slo_ms: float = 25.0,
    warmup: int = 400,
) -> dict[str, float]:
    n, idx, gpu_free_ms = len(arrivals_ms), 0, 0.0
    latencies: list[float] = []
    batch_sizes: list[int] = []
    t_start = arrivals_ms[warmup] if n > warmup else arrivals_ms[0]
    t_end = t_start

    while idx < n:
        end, ready_ms = collect_next_batch(
            arrivals_ms, idx, gpu_free_ms, policy
        )
        batch_n = end - idx
        start_ms = max(gpu_free_ms, ready_ms)
        finish_ms = start_ms + cost.exec_ms(batch_n)
        gpu_free_ms = finish_ms

        if end > warmup:
            if idx >= warmup:
                batch_sizes.append(batch_n)
            for j in range(max(idx, warmup), end):
                latencies.append(finish_ms - arrivals_ms[j])
            t_end = finish_ms
        idx = end

    lat_sorted = sorted(latencies)
    span_s = max(1e-6, (t_end - t_start) / 1000.0)
    ok_count = sum(1 for x in lat_sorted if x <= slo_ms)
    return {
        "throughput_qps": len(lat_sorted) / span_s,
        "goodput_qps": ok_count / span_s,
        "slo_attainment": ok_count / max(1, len(lat_sorted)),
        "p50_ms": percentile(lat_sorted, 0.50),
        "p99_ms": percentile(lat_sorted, 0.99),
        "avg_batch": sum(batch_sizes) / max(1, len(batch_sizes)),
    }


def find_peak_goodput(
    cost: BatchCostModel,
    policy: BatchPolicy,
    slo_ms: float = 25.0,
    qps_step: int = 50,
    max_qps: int = 3400,
) -> dict[str, float]:
    best = {"qps": 0.0, "goodput_qps": 0.0, "p99_ms": 0.0, "avg_batch": 0.0}
    for qps in range(qps_step, max_qps + 1, qps_step):
        arr = generate_poisson_arrivals(float(qps), count=5000, seed=42)
        res = simulate_batching(arr, cost, policy, slo_ms=slo_ms)
        if res["p99_ms"] <= slo_ms and res["goodput_qps"] > best["goodput_qps"]:
            best = {
                "qps": float(qps),
                "goodput_qps": res["goodput_qps"],
                "p99_ms": res["p99_ms"],
                "avg_batch": res["avg_batch"],
            }
    return best
