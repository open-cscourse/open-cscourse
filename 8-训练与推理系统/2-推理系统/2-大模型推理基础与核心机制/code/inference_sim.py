"""Discrete-event simulator for LLM inference batching, scheduling, and PagedAttention KV cache.

Hardware & model anchor (Section 8.2 unified specification):
- GPU: H100 SXM 80 GB (989 TFLOP/s BF16, 3.35 TB/s HBM3, ridge point ~295 FLOP/B)
- Model: 8B GQA Transformer (L=32, d=4096, H_q=32, H_kv=8, d_h=128, BF16 weights ~16 GB)
- KV cache per token: 2 * 32 * 8 * 128 * 2 B = 131072 B = 128 KiB (16-token block = 2 MiB)
"""

from __future__ import annotations

from collections import OrderedDict, deque
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Tuple

KV_BYTES_PER_TOKEN = 2 * 32 * 8 * 128 * 2  # 131072 B = 128 KiB
BLOCK_TOKENS = 16  # 16 tokens * 128 KiB = 2 MiB per physical block

WEIGHT_READ_MS = 4.80
COMPUTE_PER_TOKEN_MS = 0.022
KV_READ_PER_BLOCK_MS = 0.0006
HOST_EAGER_MS = 3.20
HOST_PIECEWISE_GRAPH_MS = 0.35
GRAPH_BUCKETS = (1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096)


def pad_to_graph_bucket(num_tokens: int) -> int:
    for b in GRAPH_BUCKETS:
        if b >= num_tokens:
            return b
    return num_tokens


def step_latency_ms(active_tokens: int, total_kv_blocks: int, use_cuda_graph: bool = True) -> float:
    if use_cuda_graph:
        padded_tokens = pad_to_graph_bucket(active_tokens)
        host_ms = HOST_PIECEWISE_GRAPH_MS
    else:
        padded_tokens = active_tokens
        host_ms = HOST_EAGER_MS
    return (
        host_ms
        + WEIGHT_READ_MS
        + padded_tokens * COMPUTE_PER_TOKEN_MS
        + total_kv_blocks * KV_READ_PER_BLOCK_MS
    )


@dataclass
class RequestSpec:
    req_id: int
    arrival_ms: float
    prompt_tokens: Tuple[int, ...]
    output_len: int


@dataclass
class SequenceState:
    spec: RequestSpec
    prefilled: int = 0
    decoded: int = 0
    tokens: List[int] = field(default_factory=list)
    block_table: List[int] = field(default_factory=list)
    first_token_ms: Optional[float] = None
    finish_ms: Optional[float] = None
    itl_samples_ms: List[float] = field(default_factory=list)
    last_token_ms: Optional[float] = None


@dataclass
class PhysicalBlock:
    block_id: int
    ref_count: int = 0
    tokens: List[int] = field(default_factory=list)
    block_hash: Optional[int] = None


class PagedKVCache:
    """Paged KV block allocator with logical-to-physical block tables, CoW, and LRU prefix cache."""

    def __init__(self, num_blocks: int, block_size: int = BLOCK_TOKENS, enable_prefix_cache: bool = False):
        self.num_blocks = num_blocks
        self.block_size = block_size
        self.enable_prefix_cache = enable_prefix_cache
        self.blocks = [PhysicalBlock(i) for i in range(num_blocks)]
        self.free_ids: deque[int] = deque(range(num_blocks))
        self.cached_lru: OrderedDict[int, int] = OrderedDict()  # block_id -> block_hash
        self.hash_to_block: Dict[int, int] = {}
        self.prefix_hit_tokens = 0

    def available_blocks(self) -> int:
        return len(self.free_ids) + len(self.cached_lru)

    def used_blocks(self) -> int:
        return self.num_blocks - self.available_blocks()

    def _alloc_raw_block(self) -> int:
        if self.free_ids:
            bid = self.free_ids.popleft()
        elif self.cached_lru:
            bid, old_hash = self.cached_lru.popitem(last=False)
            if old_hash is not None and self.hash_to_block.get(old_hash) == bid:
                del self.hash_to_block[old_hash]
        else:
            raise MemoryError("Out of physical KV blocks")
        blk = self.blocks[bid]
        blk.ref_count = 1
        blk.tokens = []
        blk.block_hash = None
        return bid

    @staticmethod
    def _chain_hash(parent_hash: int, token_slice: Tuple[int, ...]) -> int:
        return hash((parent_hash, token_slice))

    def match_and_pin_prefix(self, seq: SequenceState) -> None:
        if not self.enable_prefix_cache:
            return
        prompt = seq.spec.prompt_tokens
        full_blocks = len(prompt) // self.block_size
        parent_h = 0
        for idx in range(full_blocks):
            chunk = prompt[idx * self.block_size : (idx + 1) * self.block_size]
            h = self._chain_hash(parent_h, chunk)
            bid = self.hash_to_block.get(h)
            if bid is None:
                break
            blk = self.blocks[bid]
            if blk.ref_count == 0:
                self.cached_lru.pop(bid, None)
            blk.ref_count += 1
            seq.block_table.append(bid)
            seq.tokens.extend(chunk)
            seq.prefilled += self.block_size
            self.prefix_hit_tokens += self.block_size
            parent_h = h

    def append_tokens(self, seq: SequenceState, new_tokens: List[int]) -> None:
        for tok in new_tokens:
            offset = len(seq.tokens) % self.block_size
            if offset == 0:
                seq.block_table.append(self._alloc_raw_block())
            else:
                last_bid = seq.block_table[-1]
                if self.blocks[last_bid].ref_count > 1:
                    self.blocks[last_bid].ref_count -= 1
                    copied_bid = self._alloc_raw_block()
                    self.blocks[copied_bid].tokens = list(self.blocks[last_bid].tokens)
                    seq.block_table[-1] = copied_bid
            cur_blk = self.blocks[seq.block_table[-1]]
            cur_blk.tokens.append(tok)
            seq.tokens.append(tok)
            if self.enable_prefix_cache and len(cur_blk.tokens) == self.block_size:
                blk_idx = len(seq.block_table) - 1
                parent_h = 0 if blk_idx == 0 else (self.blocks[seq.block_table[blk_idx - 1]].block_hash or 0)
                h = self._chain_hash(parent_h, tuple(cur_blk.tokens))
                cur_blk.block_hash = h
                self.hash_to_block[h] = cur_blk.block_id

    def fork_sequence(self, parent: SequenceState, new_spec: RequestSpec) -> SequenceState:
        child = SequenceState(
            spec=new_spec,
            prefilled=parent.prefilled,
            decoded=parent.decoded,
            tokens=list(parent.tokens),
            block_table=list(parent.block_table),
        )
        for bid in child.block_table:
            self.blocks[bid].ref_count += 1
        return child

    def free_sequence(self, seq: SequenceState) -> None:
        for bid in seq.block_table:
            blk = self.blocks[bid]
            blk.ref_count -= 1
            if blk.ref_count == 0:
                if self.enable_prefix_cache and blk.block_hash is not None:
                    self.cached_lru[bid] = blk.block_hash
                else:
                    blk.tokens = []
                    blk.block_hash = None
                    self.free_ids.append(bid)
        seq.block_table.clear()


@dataclass
class SimMetrics:
    total_time_ms: float
    throughput_tok_s: float
    mean_ttft_ms: float
    p99_itl_ms: float
    avg_kv_utilization: float
    prefix_hit_tokens: int


def percentile(values: List[float], q: float) -> float:
    if not values:
        return 0.0
    ordered = sorted(values)
    idx = min(len(ordered) - 1, max(0, int(round((len(ordered) - 1) * q))))
    return ordered[idx]


def simulate_static_contiguous(
    requests: List[RequestSpec],
    total_blocks: int,
    max_seq_len: int,
    use_cuda_graph: bool = False,
) -> SimMetrics:
    """Baseline: request-level static batching with contiguous max_seq_len reservation."""
    blocks_per_req = max_seq_len // BLOCK_TOKENS
    max_batch = max(1, total_blocks // blocks_per_req)
    clock_ms = 0.0
    idx = 0
    finished: List[SequenceState] = []
    util_num = 0.0
    util_den = 0.0

    while idx < len(requests):
        batch_specs = requests[idx : idx + max_batch]
        idx += len(batch_specs)
        clock_ms = max(clock_ms, max(r.arrival_ms for r in batch_specs))
        batch = [SequenceState(spec=r) for r in batch_specs]

        # Prefill entire static batch together (padded to max prompt length in batch)
        max_prompt = max(len(s.spec.prompt_tokens) for s in batch)
        prefill_tokens = max_prompt * len(batch)
        reserved_blocks = len(batch) * blocks_per_req
        dt = step_latency_ms(prefill_tokens, reserved_blocks, use_cuda_graph=use_cuda_graph)
        clock_ms += dt
        actual_tokens = sum(s.prefilled + s.decoded for s in batch)
        reserved_slots = max(len(batch) * max_seq_len, 1)
        util_num += dt * (actual_tokens / reserved_slots)
        util_den += dt

        for s in batch:
            s.prefilled = len(s.spec.prompt_tokens)
            s.decoded = 1
            s.first_token_ms = clock_ms
            s.last_token_ms = clock_ms
            if s.decoded >= s.spec.output_len:
                s.finish_ms = clock_ms

        # Decode in lockstep until the longest sequence in the batch completes
        max_out = max(s.spec.output_len for s in batch)
        for _ in range(1, max_out):
            dt = step_latency_ms(len(batch), reserved_blocks, use_cuda_graph=use_cuda_graph)
            clock_ms += dt
            actual_tokens = sum(s.prefilled + s.decoded for s in batch)
            reserved_slots = max(len(batch) * max_seq_len, 1)
            util_num += dt * (actual_tokens / reserved_slots)
            util_den += dt
            for s in batch:
                if s.decoded < s.spec.output_len:
                    s.decoded += 1
                    s.itl_samples_ms.append(clock_ms - (s.last_token_ms or clock_ms))
                    s.last_token_ms = clock_ms
                    if s.decoded == s.spec.output_len:
                        s.finish_ms = clock_ms
        finished.extend(batch)

    return _summarize(finished, clock_ms, util_num / max(util_den, 1e-9), 0)


def simulate_continuous_engine(
    requests: List[RequestSpec],
    total_blocks: int,
    token_budget: Optional[int] = None,
    enable_prefix_cache: bool = False,
    use_cuda_graph: bool = True,
) -> SimMetrics:
    """Iteration-level continuous batching with PagedAttention, optional chunked prefill & prefix cache."""
    cache = PagedKVCache(total_blocks, BLOCK_TOKENS, enable_prefix_cache=enable_prefix_cache)
    pending: deque[RequestSpec] = deque(sorted(requests, key=lambda r: r.arrival_ms))
    waiting: deque[SequenceState] = deque()
    running: List[SequenceState] = []
    finished: List[SequenceState] = []
    clock_ms = 0.0
    util_num = 0.0
    util_den = 0.0

    while pending or waiting or running:
        if not waiting and not running and pending:
            clock_ms = max(clock_ms, pending[0].arrival_ms)
        while pending and pending[0].arrival_ms <= clock_ms:
            waiting.append(SequenceState(spec=pending.popleft()))

        # Admit waiting sequences when physical KV blocks suffice
        while waiting:
            cand = waiting[0]
            if cand.prefilled == 0 and not cand.block_table:
                cache.match_and_pin_prefix(cand)
            rem_prompt = len(cand.spec.prompt_tokens) - cand.prefilled
            need_tokens = rem_prompt + 1 if token_budget is None else min(rem_prompt + 1, max(BLOCK_TOKENS * 2, token_budget))
            need_blocks = (need_tokens + BLOCK_TOKENS - 1) // BLOCK_TOKENS + 4
            if cache.available_blocks() >= need_blocks:
                running.append(waiting.popleft())
            else:
                break

        if not running:
            if pending:
                clock_ms = max(clock_ms, pending[0].arrival_ms)
                continue
            break

        # Build iteration schedule: decode-first under unified token budget
        decoding = [s for s in running if s.prefilled == len(s.spec.prompt_tokens)]
        prefilling = [s for s in running if s.prefilled < len(s.spec.prompt_tokens)]

        avail_blocks = cache.available_blocks()
        step_decode: List[SequenceState] = []
        for s in decoding:
            need_blk = 1 if (len(s.tokens) % BLOCK_TOKENS == 0 or cache.blocks[s.block_table[-1]].ref_count > 1) else 0
            if avail_blocks >= need_blk:
                avail_blocks -= need_blk
                step_decode.append(s)

        budget_left = 10**9 if token_budget is None else max(0, token_budget - len(step_decode))
        step_prefill: List[Tuple[SequenceState, int]] = []
        for s in prefilling:
            if budget_left <= 0 or avail_blocks <= 0:
                break
            rem = len(s.spec.prompt_tokens) - s.prefilled
            tail_free = (BLOCK_TOKENS - len(s.tokens) % BLOCK_TOKENS) % BLOCK_TOKENS
            if len(s.block_table) > 0 and cache.blocks[s.block_table[-1]].ref_count > 1:
                tail_free = 0
            max_new_tokens = tail_free + avail_blocks * BLOCK_TOKENS
            # Reserve 1 extra slot if prefill completes in this step
            usable_for_prompt = max_new_tokens - 1 if max_new_tokens >= rem + 1 else max_new_tokens
            if token_budget is None and usable_for_prompt < rem:
                break
            chunk = rem if token_budget is None else min(rem, budget_left, usable_for_prompt)
            if chunk > 0:
                added = chunk + (1 if s.prefilled + chunk == len(s.spec.prompt_tokens) else 0)
                blks_used = max(0, (added - tail_free + BLOCK_TOKENS - 1) // BLOCK_TOKENS)
                avail_blocks -= blks_used
                step_prefill.append((s, chunk))
                budget_left -= chunk
                if token_budget is None:
                    break

        active_tokens = len(step_decode) + sum(c for _, c in step_prefill)
        if active_tokens == 0:
            victim = running.pop()
            cache.free_sequence(victim)
            victim.prefilled = 0
            victim.decoded = 0
            victim.tokens.clear()
            waiting.appendleft(victim)
            continue

        # Allocate KV slots for this step
        for s in step_decode:
            cache.append_tokens(s, [900000 + s.decoded])
        for s, chunk in step_prefill:
            sl = list(s.spec.prompt_tokens[s.prefilled : s.prefilled + chunk])
            cache.append_tokens(s, sl)
            s.prefilled += chunk
            if s.prefilled == len(s.spec.prompt_tokens):
                cache.append_tokens(s, [900000])

        dt = step_latency_ms(active_tokens, cache.used_blocks(), use_cuda_graph=use_cuda_graph)
        clock_ms += dt
        active_blks = [b for b in cache.blocks if b.ref_count > 0]
        valid_slots = sum(len(b.tokens) for b in active_blks)
        alloc_slots = max(len(active_blks) * BLOCK_TOKENS, 1)
        util_num += dt * (valid_slots / alloc_slots)
        util_den += dt

        still_running: List[SequenceState] = []
        for s in running:
            if s in step_decode:
                s.decoded += 1
                s.itl_samples_ms.append(clock_ms - (s.last_token_ms or clock_ms))
                s.last_token_ms = clock_ms
            elif any(s is ps for ps, _ in step_prefill) and s.prefilled == len(s.spec.prompt_tokens):
                s.decoded = 1
                s.first_token_ms = clock_ms
                s.last_token_ms = clock_ms

            if s.prefilled == len(s.spec.prompt_tokens) and s.decoded >= s.spec.output_len:
                s.finish_ms = clock_ms
                cache.free_sequence(s)
                finished.append(s)
            else:
                still_running.append(s)
        running = still_running

    return _summarize(finished, clock_ms, util_num / max(util_den, 1e-9), cache.prefix_hit_tokens)


def _summarize(
    finished: List[SequenceState],
    total_ms: float,
    avg_util: float,
    prefix_hits: int,
) -> SimMetrics:
    total_out = sum(s.spec.output_len for s in finished)
    ttfts = [(s.first_token_ms or 0.0) - s.spec.arrival_ms for s in finished]
    itls = [x for s in finished for x in s.itl_samples_ms]
    return SimMetrics(
        total_time_ms=total_ms,
        throughput_tok_s=total_out / max(total_ms / 1000.0, 1e-9),
        mean_ttft_ms=sum(ttfts) / max(len(ttfts), 1),
        p99_itl_ms=percentile(itls, 0.99),
        avg_kv_utilization=avg_util,
        prefix_hit_tokens=prefix_hits,
    )


def build_benchmark_workload() -> List[RequestSpec]:
    """Mixed chat + long-context + shared-system-prompt workload (24 requests)."""
    sys_prompt = tuple(range(1000, 1384))  # 384-token shared system prompt (24 full blocks)
    reqs: List[RequestSpec] = []
    out_Cycle = [24, 96, 32, 160, 28, 48]
    for i in range(24):
        arrival = i * 18.0
        if i in (6, 15):
            # Long-document RAG requests causing head-of-line blocking if unchunked
            user_q = tuple(range(20000 + i * 2000, 20000 + i * 2000 + 1408))
            prompt = sys_prompt + user_q  # 1792 tokens
            out_len = 36
        else:
            user_q = tuple(range(5000 + i * 100, 5000 + i * 100 + 84))
            prompt = sys_prompt + user_q  # 468 tokens
            out_len = out_Cycle[i % len(out_Cycle)]
        reqs.append(RequestSpec(req_id=i, arrival_ms=arrival, prompt_tokens=prompt, output_len=out_len))
    return reqs


if __name__ == "__main__":
    workload = build_benchmark_workload()
    m_static = simulate_static_contiguous(workload, total_blocks=640, max_seq_len=2048, use_cuda_graph=False)
    m_cont = simulate_continuous_engine(workload, total_blocks=640, token_budget=None, enable_prefix_cache=False, use_cuda_graph=False)
    m_chunk = simulate_continuous_engine(workload, total_blocks=640, token_budget=256, enable_prefix_cache=False, use_cuda_graph=True)
    m_prefix = simulate_continuous_engine(workload, total_blocks=640, token_budget=256, enable_prefix_cache=True, use_cuda_graph=True)

    for name, m in [
        ("1. Static + Contiguous + Eager", m_static),
        ("2. Continuous + Paged + Eager", m_cont),
        ("3. + Chunked Prefill + Piecewise Graph", m_chunk),
        ("4. + Prefix Block Hash Cache", m_prefix),
    ]:
        print(
            f"{name:38s} | tok/s={m.throughput_tok_s:7.1f} | "
            f"TTFT={m.mean_ttft_ms:6.1f} ms | P99_ITL={m.p99_itl_ms:5.1f} ms | "
            f"KV_util={m.avg_kv_utilization*100:5.1f}% | hit_tok={m.prefix_hit_tokens}"
        )
