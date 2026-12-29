"""Virtual meta-device sharding ledger and numerical equivalence verification."""

from dataclasses import dataclass
import math
import random


@dataclass(frozen=True)
class ShardedParamSpec:
    """Metadata-only parameter descriptor mimicking meta-device deferred init."""

    name: str
    global_shape: tuple[int, ...]
    dtype_bytes: int
    shard_world_size: int
    tied_group: str | None = None

    def global_numel(self) -> int:
        n = 1
        for dim in self.global_shape:
            n *= dim
        return n

    def local_shard_bytes(self) -> int:
        local_elems = math.ceil(self.global_numel() / self.shard_world_size)
        return local_elems * self.dtype_bytes


def compare_init_host_memory(
    specs: list[ShardedParamSpec], ranks_per_node: int
) -> dict[str, int]:
    """Compare naive per-rank CPU FP32 instantiation vs meta-device sharded init."""
    fp32_full_bytes = sum(s.global_numel() * 4 for s in specs)
    naive_host_peak_bytes = ranks_per_node * fp32_full_bytes
    meta_host_peak_bytes = 0
    per_gpu_shard_bytes = sum(s.local_shard_bytes() for s in specs)
    return {
        "naive_host_peak_bytes": naive_host_peak_bytes,
        "meta_host_peak_bytes": meta_host_peak_bytes,
        "per_gpu_shard_bytes": per_gpu_shard_bytes,
    }


def _round_bf16_like(val: float) -> float:
    """Simulate 7-bit mantissa rounding of BF16 scalar arithmetic."""
    if val == 0.0:
        return 0.0
    mant, exp = math.frexp(val)
    quant_mant = round(mant * 256.0) / 256.0
    return math.ldexp(quant_mant, exp)


def verify_sharded_reduction_alignment(
    hidden_dim: int = 128, num_shards: int = 4, seed: int = 7
) -> dict[str, float]:
    """Contrast FP32 shard reduction vs low-precision BF16-like shard reduction."""
    rng = random.Random(seed)
    x = [1.0 if i == 0 else 1e-3 * rng.uniform(-1.0, 1.0) for i in range(hidden_dim)]
    w = [1.0 if i == 0 else 1e-2 * rng.uniform(-1.0, 1.0) for i in range(hidden_dim)]

    ref_out = sum(x[i] * w[i] for i in range(hidden_dim))
    chunk = hidden_dim // num_shards

    fp32_partials = []
    bf16_partials = []
    for s in range(num_shards):
        lo, hi = s * chunk, (s + 1) * chunk
        part = sum(x[i] * w[i] for i in range(lo, hi))
        fp32_partials.append(part)
        bf16_partials.append(_round_bf16_like(part))

    fp32_reduced = sum(fp32_partials)
    bf16_acc = 0.0
    for p in bf16_partials:
        bf16_acc = _round_bf16_like(bf16_acc + p)

    small_signal_ref = ref_out - (x[0] * w[0])
    small_signal_fp32 = fp32_reduced - (x[0] * w[0])
    small_signal_bf16 = bf16_acc - (x[0] * w[0])

    return {
        "fp32_rel_err": abs(small_signal_fp32 - small_signal_ref) / max(abs(small_signal_ref), 1e-12),
        "bf16_rel_err": abs(small_signal_bf16 - small_signal_ref) / max(abs(small_signal_ref), 1e-12),
    }
