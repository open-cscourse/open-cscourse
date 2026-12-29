"""Quantitative models and discrete-event simulators for Section 8.2.4:
1. Multi-node LLM inference parallelism Pareto frontier (TP / PP / DP).
2. Colocated continuous batching vs. Prefill-Decode (PD) disaggregation.
3. Event-driven KV-cache-aware and load-aware request routing.
"""

from dataclasses import dataclass, field
import hashlib
from typing import Dict, List, Optional, Sequence, Tuple


@dataclass(frozen=True)
class ClusterSpec:
    total_gpus: int = 16
    gpus_per_node: int = 8
    hbm_gb: float = 80.0
    reserve_gb: float = 4.0
    hbm_bw_gbs: float = 3350.0
    peak_tflops: float = 989.0
    nvlink_bw_gbs: float = 450.0
    rdma_bw_gbs: float = 50.0


@dataclass(frozen=True)
class DenseModelSpec:
    params_b: float = 70.0
    weight_gb: float = 140.0
    layers: int = 80
    hidden: int = 8192
    kv_heads: int = 8
    kv_kb_per_tok: float = 320.0


@dataclass(frozen=True)
class ParetoPoint:
    config: str
    tp: int
    pp: int
    dp: int
    batch_per_replica: int
    step_ms: float
    tok_s_user: float
    tok_s_gpu: float


def eval_decode_point(
    tp: int,
    pp: int,
    dp: int,
    batch_per_replica: int,
    ctx_len: int = 1024,
    cluster: ClusterSpec = ClusterSpec(),
    model: DenseModelSpec = DenseModelSpec(),
) -> Optional[ParetoPoint]:
    if tp * pp * dp != cluster.total_gpus:
        return None
    w_gb = model.weight_gb / (tp * pp)
    kv_shards = min(tp, model.kv_heads)
    kv_req_gb = (ctx_len * model.kv_kb_per_tok / (1024.0 * 1024.0)) / (kv_shards * pp)
    usable_kv_gb = cluster.hbm_gb - cluster.reserve_gb - w_gb
    if usable_kv_gb <= 0 or batch_per_replica * kv_req_gb > usable_kv_gb:
        return None

    mb = max(1.0, batch_per_replica / pp)
    t_mem_ms = ((w_gb + mb * kv_req_gb) / cluster.hbm_bw_gbs) * 1000.0

    lin_gflop = 2.0 * (model.params_b / (tp * pp)) * mb
    attn_gflop = 4.0 * (model.layers / pp) * (model.hidden / tp) * ctx_len * mb / 1e9
    eff_table = {1: 0.78, 2: 0.75, 4: 0.72, 8: 0.62, 16: 0.52}
    eff = eff_table.get(tp, 0.50)
    t_comp_ms = (lin_gflop + attn_gflop) / (eff * cluster.peak_tflops)
    t_kern_ms = max(t_mem_ms, t_comp_ms)

    t_tp_ms = 0.0
    if tp > 1:
        intra = tp <= cluster.gpus_per_node
        bw = cluster.nvlink_bw_gbs if intra else cluster.rdma_bw_gbs
        lat_ms = (0.014 if tp <= 4 else 0.022) if intra else 0.060
        vol_gb = 2.0 * (2.0 * (tp - 1) / tp) * mb * model.hidden * 2.0 / 1e9
        t_tp_ms = (model.layers / pp) * (lat_ms + (vol_gb / bw) * 1000.0)

    t_pp_ms = 0.0
    if pp > 1:
        cross_node = (tp * pp) > cluster.gpus_per_node
        pp_bw = cluster.rdma_bw_gbs if cross_node else cluster.nvlink_bw_gbs
        pp_lat_ms = 0.025 if cross_node else 0.005
        t_pp_ms = pp_lat_ms + ((mb * model.hidden * 2.0 / 1e9) / pp_bw) * 1000.0

    step_ms = pp * (t_kern_ms + t_tp_ms + t_pp_ms)
    tok_s_user = 1000.0 / step_ms
    tok_s_gpu = (dp * batch_per_replica) / (step_ms / 1000.0) / cluster.total_gpus
    return ParetoPoint(
        config=f"TP{tp}-PP{pp}-DP{dp}",
        tp=tp,
        pp=pp,
        dp=dp,
        batch_per_replica=batch_per_replica,
        step_ms=step_ms,
        tok_s_user=tok_s_user,
        tok_s_gpu=tok_s_gpu,
    )


def compute_pareto_frontier(points: Sequence[ParetoPoint]) -> List[ParetoPoint]:
    sorted_pts = sorted(points, key=lambda p: (-p.tok_s_user, -p.tok_s_gpu))
    frontier: List[ParetoPoint] = []
    best_gpu_tput = -1.0
    for pt in sorted_pts:
        if pt.tok_s_gpu > best_gpu_tput:
            frontier.append(pt)
            best_gpu_tput = pt.tok_s_gpu
    return frontier


@dataclass
class RequestTrace:
    req_id: int
    arrival_ms: float
    prompt_tokens: int
    output_tokens: int
    ttft_ms: float = 0.0
    itl_list_ms: List[float] = field(default_factory=list)


def prefill_exec_ms(tokens: int, history_tokens: int = 0) -> float:
    # 8B BF16 on single H100: linear GEMM + causal attention at 680 TFLOP/s effective
    lin_tflop = 2.0 * 8.0 * tokens / 1e3
    avg_ctx = history_tokens + 0.5 * tokens
    attn_tflop = 4.0 * 32.0 * 4096.0 * tokens * avg_ctx / 1e12
    return ((lin_tflop + attn_tflop) / 680.0) * 1000.0 + 0.4


def decode_exec_ms(active_kv_tokens: int, batch_size: int) -> float:
    # 8B BF16 on single H100: 16 GB weights + 128 KiB/tok KV read over 3350 GB/s HBM
    if batch_size <= 0:
        return 0.0
    kv_gb = active_kv_tokens * 128.0 / (1024.0 * 1024.0)
    t_mem_ms = ((16.0 + kv_gb) / 3350.0) * 1000.0
    t_comp_ms = ((2.0 * 8.0 * batch_size / 1e3) / (0.72 * 989.0)) * 1000.0
    return max(t_mem_ms, t_comp_ms) + 0.8


def rdma_kv_transfer_ms(
    prompt_tokens: int,
    rdma_bw_gbs: float = 50.0,
    layer_pipelined: bool = True,
    num_layers: int = 32,
) -> float:
    # 8B BF16 KV cache: 128 KiB per token transferred across 50 GB/s RDMA
    kv_bytes = prompt_tokens * 128.0 * 1024.0
    full_ms = (kv_bytes / (rdma_bw_gbs * 1e9)) * 1000.0
    exposed_ms = full_ms / num_layers if layer_pipelined else full_ms
    return 0.15 + exposed_ms


def rate_match_pd_ratio(
    avg_prompt: int,
    avg_output: int,
    target_decode_batch: int = 32,
) -> float:
    # Ratio N_P / N_D matching prefill producer rate with decode consumer rate
    t_p = prefill_exec_ms(avg_prompt)
    avg_ctx = avg_prompt + avg_output // 2
    t_d_step = decode_exec_ms(target_decode_batch * avg_ctx, target_decode_batch)
    t_d_per_req = (avg_output * t_d_step) / target_decode_batch
    return t_p / t_d_per_req


def simulate_colocated(
    requests: Sequence[Tuple[float, int, int]],
    num_gpus: int = 4,
    chunk_size: Optional[int] = None,
) -> List[RequestTrace]:
    traces = [RequestTrace(i, arr, p, o) for i, (arr, p, o) in enumerate(requests)]
    per_gpu: List[List[RequestTrace]] = [[] for _ in range(num_gpus)]
    for idx, tr in enumerate(traces):
        per_gpu[idx % num_gpus].append(tr)

    for queue in per_gpu:
        now = 0.0
        waiting = list(queue)
        prefilling: List[List[object]] = []  # [trace, done_prompt_toks]
        decoding: List[List[object]] = []    # [trace, gen_toks, last_tok_ms]

        while waiting or prefilling or decoding:
            if not prefilling and not decoding and waiting:
                now = max(now, waiting[0].arrival_ms)
            while waiting and waiting[0].arrival_ms <= now:
                prefilling.append([waiting.pop(0), 0])

            if prefilling:
                tr_obj, done_toks = prefilling[0]
                tr = tr_obj  # type: ignore[assignment]
                rem = tr.prompt_tokens - int(done_toks)  # type: ignore[arg-type]
                take = rem if chunk_size is None else min(rem, chunk_size)
                step_t = prefill_exec_ms(take, int(done_toks))  # type: ignore[arg-type]
                if chunk_size is not None and decoding:
                    kv_sum = sum(
                        d[0].prompt_tokens + int(d[1])  # type: ignore[union-attr,arg-type]
                        for d in decoding
                    )
                    step_t += decode_exec_ms(kv_sum, len(decoding))
                    now_end = now + step_t
                    finished_dec = []
                    for d in decoding:
                        d_tr = d[0]  # type: ignore[assignment]
                        d_tr.itl_list_ms.append(now_end - float(d[2]))  # type: ignore[arg-type]
                        d[1] = int(d[1]) + 1  # type: ignore[arg-type]
                        d[2] = now_end
                        if int(d[1]) >= d_tr.output_tokens:
                            finished_dec.append(d)
                    for fd in finished_dec:
                        decoding.remove(fd)
                now += step_t
                done_new = int(done_toks) + take  # type: ignore[arg-type]
                if done_new >= tr.prompt_tokens:
                    prefilling.pop(0)
                    tr.ttft_ms = now - tr.arrival_ms
                    if tr.output_tokens > 1:
                        decoding.append([tr, 1, now])
                else:
                    prefilling[0][1] = done_new
            elif decoding:
                kv_sum = sum(
                    d[0].prompt_tokens + int(d[1])  # type: ignore[union-attr,arg-type]
                    for d in decoding
                )
                step_t = decode_exec_ms(kv_sum, len(decoding))
                now += step_t
                finished_dec = []
                for d in decoding:
                    d_tr = d[0]  # type: ignore[assignment]
                    d_tr.itl_list_ms.append(now - float(d[2]))  # type: ignore[arg-type]
                    d[1] = int(d[1]) + 1  # type: ignore[arg-type]
                    d[2] = now
                    if int(d[1]) >= d_tr.output_tokens:
                        finished_dec.append(d)
                for fd in finished_dec:
                    decoding.remove(fd)
    return traces


def simulate_pd_disagg(
    requests: Sequence[Tuple[float, int, int]],
    num_p_gpus: int = 2,
    num_d_gpus: int = 2,
    rdma_bw_gbs: float = 50.0,
    layer_pipelined: bool = True,
) -> List[RequestTrace]:
    traces = [RequestTrace(i, arr, p, o) for i, (arr, p, o) in enumerate(requests)]
    p_free_at = [0.0] * num_p_gpus
    d_queues: List[List[Tuple[float, RequestTrace]]] = [[] for _ in range(num_d_gpus)]

    for tr in sorted(traces, key=lambda r: r.arrival_ms):
        p_idx = min(range(num_p_gpus), key=lambda i: p_free_at[i])
        start_p = max(tr.arrival_ms, p_free_at[p_idx])
        end_p = start_p + prefill_exec_ms(tr.prompt_tokens)
        p_free_at[p_idx] = end_p
        ready_d = end_p + rdma_kv_transfer_ms(
            tr.prompt_tokens, rdma_bw_gbs=rdma_bw_gbs, layer_pipelined=layer_pipelined
        )
        tr.ttft_ms = ready_d - tr.arrival_ms
        if tr.output_tokens > 1:
            d_queues[tr.req_id % num_d_gpus].append((ready_d, tr))

    for d_waiting in d_queues:
        d_waiting.sort(key=lambda item: item[0])
        now = 0.0
        active: List[List[object]] = []  # [trace, gen_toks, last_tok_ms]
        while d_waiting or active:
            if not active and d_waiting:
                now = max(now, d_waiting[0][0])
            while d_waiting and d_waiting[0][0] <= now:
                ready_t, tr = d_waiting.pop(0)
                active.append([tr, 1, ready_t])
            if active:
                kv_sum = sum(
                    a[0].prompt_tokens + int(a[1])  # type: ignore[union-attr,arg-type]
                    for a in active
                )
                step_t = decode_exec_ms(kv_sum, len(active))
                now += step_t
                done_list = []
                for a in active:
                    a_tr = a[0]  # type: ignore[assignment]
                    a_tr.itl_list_ms.append(now - float(a[2]))  # type: ignore[arg-type]
                    a[1] = int(a[1]) + 1  # type: ignore[arg-type]
                    a[2] = now
                    if int(a[1]) >= a_tr.output_tokens:
                        done_list.append(a)
                for da in done_list:
                    active.remove(da)
    return traces


def summarize_slo(
    traces: Sequence[RequestTrace],
    ttft_slo_ms: float = 850.0,
    itl_slo_ms: float = 25.0,
) -> Dict[str, float]:
    all_itls = sorted(itl for tr in traces for itl in tr.itl_list_ms)
    p99_idx = min(len(all_itls) - 1, int(0.99 * len(all_itls)))
    p99_itl = all_itls[p99_idx] if all_itls else 0.0
    p95_ttft_list = sorted(tr.ttft_ms for tr in traces)
    p95_ttft = p95_ttft_list[min(len(traces) - 1, int(0.95 * len(traces)))]
    good = 0
    for tr in traces:
        req_p99_itl = 0.0
        if tr.itl_list_ms:
            s = sorted(tr.itl_list_ms)
            req_p99_itl = s[min(len(s) - 1, int(0.99 * len(s)))]
        if tr.ttft_ms <= ttft_slo_ms and req_p99_itl <= itl_slo_ms:
            good += 1
    return {
        "p95_ttft_ms": p95_ttft,
        "p99_itl_ms": p99_itl,
        "goodput_ratio": good / max(1, len(traces)),
    }


def compute_block_hashes(
    tokens: Sequence[int],
    block_size: int = 16,
    mm_hashes: Optional[Dict[int, str]] = None,
) -> List[str]:
    hashes: List[str] = []
    parent = "root"
    for start in range(0, len(tokens) - block_size + 1, block_size):
        chunk = tokens[start : start + block_size]
        mm_tag = ""
        if mm_hashes:
            tags = [f"{i}:{mm_hashes[i]}" for i in range(start, start + block_size) if i in mm_hashes]
            mm_tag = "|".join(tags)
        payload = f"{parent}:{chunk}:{mm_tag}".encode("utf-8")
        h = hashlib.sha256(payload).hexdigest()[:16]
        hashes.append(h)
        parent = h
    return hashes


@dataclass
class WorkerView:
    worker_id: int
    queued_tokens: int = 0
    cached_blocks: set = field(default_factory=set)


class KVCacheAwareRouter:
    def __init__(
        self,
        num_workers: int,
        block_size: int = 16,
        prefill_tok_per_ms: float = 40.0,
    ) -> None:
        self.workers = [WorkerView(i) for i in range(num_workers)]
        self.block_size = block_size
        self.prefill_tok_per_ms = prefill_tok_per_ms

    def on_cache_event(self, worker_id: int, block_hash: str, inserted: bool = True) -> None:
        cache = self.workers[worker_id].cached_blocks
        if inserted:
            cache.add(block_hash)
        else:
            cache.discard(block_hash)

    def prefix_match_tokens(
        self,
        worker_id: int,
        block_hashes: Sequence[str],
    ) -> int:
        cache = self.workers[worker_id].cached_blocks
        matched = 0
        for bh in block_hashes:
            if bh in cache:
                matched += self.block_size
            else:
                break
        return matched

    def route(
        self,
        tokens: Sequence[int],
        mm_hashes: Optional[Dict[int, str]] = None,
        policy: str = "kv_load_aware",
    ) -> Tuple[int, float]:
        b_hashes = compute_block_hashes(tokens, self.block_size, mm_hashes)
        best_id = 0
        best_score = float("inf")

        for w in self.workers:
            hit_toks = self.prefix_match_tokens(w.worker_id, b_hashes)
            miss_toks = len(tokens) - hit_toks
            est_ttft_ms = (w.queued_tokens + miss_toks) / self.prefill_tok_per_ms
            if policy == "min_load":
                score = float(w.queued_tokens)
            elif policy == "max_prefix":
                score = float(-hit_toks * 1e6 + w.queued_tokens)
            else:
                score = est_ttft_ms
            if score < best_score:
                best_score = score
                best_id = w.worker_id

        chosen = self.workers[best_id]
        hit = self.prefix_match_tokens(best_id, b_hashes)
        actual_ttft_ms = (chosen.queued_tokens + (len(tokens) - hit)) / self.prefill_tok_per_ms
        return best_id, actual_ttft_ms
