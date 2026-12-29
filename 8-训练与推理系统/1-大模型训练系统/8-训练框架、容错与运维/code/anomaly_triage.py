"""Gray-failure straggler localization and gradient-spike rollback controller."""

import math
import statistics


def locate_straggler_rank(
    pair_latencies_ms: list[tuple[int, int, float]], num_ranks: int
) -> int:
    """Identify a degraded rank from pairwise communication probe latencies."""
    all_vals = [lat for _, _, lat in pair_latencies_ms]
    baseline = statistics.median(all_vals)
    threshold = baseline * 1.8

    slow_hits = [0] * num_ranks
    total_hits = [0] * num_ranks
    for r_a, r_b, lat in pair_latencies_ms:
        total_hits[r_a] += 1
        total_hits[r_b] += 1
        if lat > threshold:
            slow_hits[r_a] += 1
            slow_hits[r_b] += 1

    best_rank = -1
    best_ratio = 0.0
    for r in range(num_ranks):
        if total_hits[r] > 0:
            ratio = slow_hits[r] / total_hits[r]
            if ratio > best_ratio:
                best_ratio = ratio
                best_rank = r
    return best_rank if best_ratio >= 0.6 else -1


def is_grad_norm_spike(
    loss: float, grad_norm: float, norm_history: list[float], sigma_limit: float = 7.0
) -> bool:
    """Detect NaN/Inf or >7-sigma pre-clipping gradient norm excursion."""
    if not (math.isfinite(loss) and math.isfinite(grad_norm)):
        return True
    if len(norm_history) < 10:
        return False
    mean = statistics.fmean(norm_history)
    std = statistics.pstdev(norm_history)
    return (grad_norm - mean) > sigma_limit * max(std, 1e-6)


class SpikeRecoveryController:
    """Monitor pre-clipping gradient norm and orchestrate deterministic rollback."""

    def __init__(self, window_size: int = 50, sigma_limit: float = 7.0) -> None:
        self.window_size = window_size
        self.sigma_limit = sigma_limit
        self.norm_history: list[float] = []
        self.last_ckpt_step = 0
        self.skipped_batches: set[int] = set()
        self.consecutive_rollbacks = 0

    def save_checkpoint(self, step: int) -> None:
        self.last_ckpt_step = step

    def is_spike(self, loss: float, grad_norm: float) -> bool:
        recent = self.norm_history[-self.window_size :]
        return is_grad_norm_spike(loss, grad_norm, recent, self.sigma_limit)

    def observe_step(self, step: int, batch_id: int, loss: float, grad_norm: float) -> dict:
        if self.is_spike(loss, grad_norm):
            self.consecutive_rollbacks += 1
            if self.consecutive_rollbacks >= 2:
                return {
                    "action": "isolate_hardware_or_halt",
                    "resume_step": self.last_ckpt_step,
                    "skip_batch": batch_id,
                }
            self.skipped_batches.add(batch_id)
            return {
                "action": "rollback_and_skip_batch",
                "resume_step": self.last_ckpt_step,
                "skip_batch": batch_id,
            }

        self.consecutive_rollbacks = 0
        self.norm_history.append(grad_norm)
        return {"action": "continue", "resume_step": step + 1, "skip_batch": None}
