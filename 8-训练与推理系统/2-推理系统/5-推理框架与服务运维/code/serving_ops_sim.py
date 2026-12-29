#!/usr/bin/env python3
"""Quantitative budget, dual-SLO goodput, and KV-aware autoscaling simulator
for an H100 80 GB instance serving an 8B GQA model (128 KiB KV per token).
"""

from __future__ import annotations

import sys

sys.dont_write_bytecode = True

from dataclasses import dataclass


def kv_budget_core(util=0.90, chunk=2048):
    kv_gib = 80.0 * util - 16.0 - 6.0
    toks = int(kv_gib * 1024 * 1024 // 128)
    step_ms = round(chunk * 16.0 / 700.0, 2)
    return toks, toks // 16, step_ms


def plan_h100_kv_budget(
    total_hbm_gib: float = 80.0, weight_gib: float = 16.0,
    workspace_gib: float = 6.0, gpu_memory_utilization: float = 0.90,
    kv_kib_per_token: int = 128, block_tokens: int = 16,
    max_num_batched_tokens: int = 2048,
) -> dict[str, float]:
    usable_gib = total_hbm_gib * gpu_memory_utilization
    kv_pool_gib = max(0.0, usable_gib - weight_gib - workspace_gib)
    tokens = int((kv_pool_gib * 1024 * 1024) // kv_kib_per_token)
    step_ms = round((max_num_batched_tokens * 16.0) / 700.0, 2)
    return {"kv_pool_gib": round(kv_pool_gib, 2), "max_kv_tokens": tokens,
            "num_blocks": tokens // block_tokens, "prefill_step_ms": step_ms}


@dataclass
class RequestTrace:
    prompt_tokens: int
    output_tokens: int
    ttft_ms: float
    tpot_p99_ms: float


def evaluate_goodput(
    traces: list[RequestTrace], window_sec: float,
    ttft_slo_ms: float = 500.0, tpot_slo_ms: float = 50.0,
) -> dict[str, float]:
    out_toks = sum(r.output_tokens for r in traces)
    ok = [r for r in traces if r.ttft_ms <= ttft_slo_ms and r.tpot_p99_ms <= tpot_slo_ms]
    return {"bare_rps": round(len(traces) / window_sec, 2),
            "bare_tok_s": round(out_toks / window_sec, 1),
            "goodput_rps": round(len(ok) / window_sec, 2),
            "slo_attainment": round(len(ok) / max(1, len(traces)), 3)}


def goodput_rps(traces, sec, t_slo=500, p_slo=50):
    ok = [r for r in traces
          if r.ttft_ms <= t_slo
          and r.tpot_p99_ms <= p_slo]
    return round(len(ok) / sec, 2)


def scale_replicas(rep: int, kv: float, q_steps: float) -> int:
    if kv >= 0.82 or q_steps >= 3.0:
        return rep + 1
    if kv <= 0.35 and q_steps < 0.5 and rep > 1:
        return rep - 1
    return rep


def decide_autoscaling(
    current_replicas: int, sm_compute_util: float,
    kv_cache_usage: float, queued_prefill_tokens: int,
    max_batched_tokens: int = 2048,
) -> tuple[int, str]:
    naive = current_replicas + (1 if sm_compute_util > 0.75 else 0)
    queue_steps = queued_prefill_tokens / max_batched_tokens
    if kv_cache_usage >= 0.82 or queue_steps >= 3.0:
        return current_replicas + 1, f"scale_out(naive={naive})"
    if kv_cache_usage <= 0.35 and queue_steps < 0.5 and current_replicas > 1:
        return current_replicas - 1, f"scale_in(naive={naive})"
    return current_replicas, f"steady(naive={naive})"


def estimate_decode_step_metrics(
    active_seqs: int,
    context_len: int,
    kv_kib_per_token: int = 128,
    weight_gb: float = 16.0,
    effective_hbm_bw_gbs: float = 2800.0,
    peak_tflops: float = 989.0,
) -> dict[str, float]:
    """Model memory-bandwidth-bound decode step latency and Tensor Core util."""
    resident_tokens = active_seqs * context_len
    kv_read_gb = (resident_tokens * kv_kib_per_token) / (1024.0 * 1024.0) * 1.07374
    total_hbm_read_gb = weight_gb + kv_read_gb
    step_ms = (total_hbm_read_gb / effective_hbm_bw_gbs) * 1000.0
    linear_tflops = (active_seqs * 16.0) / 1000.0
    attn_tflops = (active_seqs * context_len * 4 * 32 * 128 * 4) / 1e12
    total_tflops_work = linear_tflops + attn_tflops
    achieved_tflops = total_tflops_work / (step_ms / 1000.0)
    sm_compute_util = achieved_tflops / peak_tflops
    return {
        "resident_tokens": resident_tokens,
        "hbm_read_gb": round(total_hbm_read_gb, 2),
        "step_ms": round(step_ms, 2),
        "sm_compute_util": round(sm_compute_util, 4),
    }


def simulate_workload_sweep(
    arrival_rps: float,
    prompt_tokens: int = 2048,
    output_tokens: int = 256,
    max_num_batched_tokens: int = 2048,
    window_sec: float = 10.0,
) -> dict[str, float]:
    """Simulate a steady-state window on H100 80 GB + 8B GQA under dual SLOs."""
    budget = plan_h100_kv_budget(max_num_batched_tokens=max_num_batched_tokens)
    max_kv_tokens = int(budget["max_kv_tokens"])
    prefill_chunk_ms = budget["prefill_step_ms"]

    num_requests = max(1, int(round(arrival_rps * window_sec)))
    avg_seq_tokens = prompt_tokens + output_tokens // 2
    # Capacity ceiling bounded by prefill throughput and KV cache pool
    max_prefill_rps = (1000.0 / prefill_chunk_ms) * (
        max_num_batched_tokens / prompt_tokens
    ) * 0.65
    effective_rps = min(arrival_rps, max_prefill_rps)
    completed = max(1, int(round(effective_rps * window_sec)))

    active_seqs = max(1, int(round(arrival_rps * (output_tokens * 0.025))))
    decode_info = estimate_decode_step_metrics(active_seqs, avg_seq_tokens)
    resident_tokens = int(decode_info["resident_tokens"])

    overload_ratio = arrival_rps / max_prefill_rps
    kv_pressure = resident_tokens / max_kv_tokens

    traces: list[RequestTrace] = []
    for idx in range(completed):
        # Jitter across requests inside the measurement window
        skew = 0.85 + 0.35 * ((idx % 10) / 9.0)
        queue_ms = 0.0
        if overload_ratio > 0.85:
            queue_ms = ((overload_ratio - 0.85) * 1650.0) * skew
        chunks = max(1.0, prompt_tokens / max_num_batched_tokens)
        ttft_ms = (chunks * prefill_chunk_ms + decode_info["step_ms"]) * skew + queue_ms

        preemption_penalty_ms = 0.0
        if kv_pressure > 0.90:
            preemption_penalty_ms = (kv_pressure - 0.90) * 120.0 * skew
        # Mixed prefill-decode step time determines p99 TPOT
        mixed_step_ms = decode_info["step_ms"] + 0.45 * prefill_chunk_ms
        tpot_p99_ms = (mixed_step_ms + preemption_penalty_ms) * (0.95 + 0.15 * ((idx % 5) / 4.0))
        traces.append(
            RequestTrace(
                prompt_tokens=prompt_tokens,
                output_tokens=output_tokens,
                ttft_ms=ttft_ms,
                tpot_p99_ms=tpot_p99_ms,
            )
        )

    metrics = evaluate_goodput(traces, window_sec=window_sec)
    metrics["kv_usage"] = round(min(1.0, kv_pressure), 3)
    metrics["sm_util"] = round(decode_info["sm_compute_util"], 3)
    return metrics


if __name__ == "__main__":
    kv = plan_h100_kv_budget()
    print("H100 80GB KV Budget:", kv)
    for rps in (8.0, 13.0, 15.5, 18.0):
        print(f"RPS={rps:4.1f} ->", simulate_workload_sweep(rps))
