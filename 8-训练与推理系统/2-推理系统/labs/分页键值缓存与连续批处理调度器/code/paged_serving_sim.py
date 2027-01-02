#!/usr/bin/env python3
"""分页键值缓存（PagedAttention KV Cache）与连续批处理调度器仿真引擎。

采用纯 Python 3 标准库实现，建模大语言模型推理服务中的核心显存与调度机制：
1. PagedBlockAllocator：按固定块大小（默认 16 tokens）分配物理 KV 块，维护逻辑块表、
   链式前缀哈希树（Prefix Caching）、引用计数与写时复制（Copy-on-Write）以及 LRU 驱逐池。
2. ServingSimulator：对比三种服务策略：
   - static_contiguous：静态批处理 + 连续预分配（按 max_seq_len 预留）
   - continuous_paged：迭代级连续批处理 + 分页 KV 缓存（无分块预填充）
   - paged_prefix_chunked：连续批处理 + 分页 KV 缓存 + 前缀缓存 + 分块预填充（Chunked Prefill）
3. 显存压力下的抢占与恢复（Preemption & Recompute）：当物理 KV 块耗尽时驱逐最新请求并无损重算恢复。
"""

from __future__ import annotations

import hashlib
import math
import random
from collections import OrderedDict, deque
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Tuple


def compute_block_hash(parent_hash: str, token_ids: Tuple[int, ...]) -> str:
    """计算基于前驱哈希与当前块词元序列的链式内容哈希。"""
    payload = f"{parent_hash}:{','.join(map(str, token_ids))}".encode("ascii")
    return hashlib.sha256(payload).hexdigest()[:16]


@dataclass
class PhysicalBlock:
    """单个物理 KV 显存块的元数据描述。"""

    block_id: int
    block_size: int
    refcount: int = 0
    block_hash: Optional[str] = None
    token_ids: Tuple[int, ...] = ()
    num_filled: int = 0


class PagedBlockAllocator:
    """支持链式前缀缓存与写时复制（COW）的分页 KV 块分配器。"""

    def __init__(
        self,
        total_blocks: int,
        block_size: int = 16,
        enable_prefix_cache: bool = True,
    ) -> None:
        if total_blocks <= 0 or block_size <= 0:
            raise ValueError("total_blocks 与 block_size 必须为正整数")
        self.total_blocks = total_blocks
        self.block_size = block_size
        self.enable_prefix_cache = enable_prefix_cache

        self.blocks: Dict[int, PhysicalBlock] = {
            bid: PhysicalBlock(block_id=bid, block_size=block_size)
            for bid in range(total_blocks)
        }
        self.free_blocks: deque[int] = deque(range(total_blocks))
        self.evictable_cache: OrderedDict[int, str] = OrderedDict()
        self.hash_to_block_id: Dict[str, int] = {}

        # 运行期统计计数
        self.prefix_cache_hits: int = 0
        self.prefix_blocks_saved: int = 0
        self.cow_copies: int = 0
        self.cache_evictions: int = 0

    @property
    def available_blocks(self) -> int:
        """立即可用块数（空闲池 + 可驱逐的零引用缓存块）。"""
        return len(self.free_blocks) + len(self.evictable_cache)

    @property
    def in_use_blocks(self) -> int:
        """当前处于活跃引用（refcount > 0）的物理块数。"""
        return self.total_blocks - self.available_blocks

    def _evict_lru_cached_block(self) -> int:
        """从零引用前缀缓存中按 LRU 策略驱逐一个物理块。"""
        bid, old_hash = self.evictable_cache.popitem(last=False)
        if self.hash_to_block_id.get(old_hash) == bid:
            del self.hash_to_block_id[old_hash]
        blk = self.blocks[bid]
        blk.block_hash = None
        blk.token_ids = ()
        blk.num_filled = 0
        self.cache_evictions += 1
        return bid

    def allocate_block(self) -> int:
        """分配一个空闲物理块（若空闲池耗尽则驱逐 LRU 缓存块）。"""
        if self.free_blocks:
            bid = self.free_blocks.popleft()
        elif self.evictable_cache:
            bid = self._evict_lru_cached_block()
        else:
            raise MemoryError("物理 KV 块耗尽，触发显存压力")

        blk = self.blocks[bid]
        blk.refcount = 1
        blk.block_hash = None
        blk.token_ids = ()
        blk.num_filled = 0
        return bid

    def retain_block(self, block_id: int) -> None:
        """增加物理块引用计数（如共享前缀或派生并行采样分支）。"""
        blk = self.blocks[block_id]
        if block_id in self.evictable_cache:
            del self.evictable_cache[block_id]
        blk.refcount += 1

    def free_block(self, block_id: int) -> None:
        """减少物理块引用计数；归零后按策略归还空闲池或进入 LRU 缓存池。"""
        blk = self.blocks[block_id]
        if blk.refcount <= 0:
            raise RuntimeError(f"物理块 {block_id} 发生重复释放（double free）")
        blk.refcount -= 1
        if blk.refcount == 0:
            if self.enable_prefix_cache and blk.block_hash is not None:
                self.evictable_cache[block_id] = blk.block_hash
                self.evictable_cache.move_to_end(block_id)
            else:
                if blk.block_hash and self.hash_to_block_id.get(blk.block_hash) == block_id:
                    del self.hash_to_block_id[blk.block_hash]
                blk.block_hash = None
                blk.token_ids = ()
                blk.num_filled = 0
                self.free_blocks.append(block_id)

    def match_prefix(self, token_ids: List[int]) -> Tuple[List[int], str]:
        """按链式哈希匹配可复用的满前缀块，返回匹配到的物理块表与末尾哈希。"""
        if not self.enable_prefix_cache:
            return [], "ROOT"
        matched: List[int] = []
        parent_hash = "ROOT"
        num_full_blocks = len(token_ids) // self.block_size
        # 至少保留最后一个词元参与前向计算以生成下一个输出词元
        max_matchable = num_full_blocks
        if len(token_ids) > 0 and len(token_ids) % self.block_size == 0:
            max_matchable = max(0, num_full_blocks - 1)

        for b_idx in range(max_matchable):
            start = b_idx * self.block_size
            chunk = tuple(token_ids[start : start + self.block_size])
            h = compute_block_hash(parent_hash, chunk)
            bid = self.hash_to_block_id.get(h)
            if bid is None:
                break
            self.retain_block(bid)
            matched.append(bid)
            self.prefix_cache_hits += 1
            if self.blocks[bid].refcount > 1:
                self.prefix_blocks_saved += 1
            parent_hash = h
        return matched, parent_hash

    def register_full_block(
        self,
        block_id: int,
        parent_hash: str,
        token_ids: Tuple[int, ...],
    ) -> str:
        """将已写满的物理块登记到前缀哈希表，供后续同前缀请求共享。"""
        h = compute_block_hash(parent_hash, token_ids)
        blk = self.blocks[block_id]
        blk.token_ids = token_ids
        blk.num_filled = len(token_ids)
        if self.enable_prefix_cache and len(token_ids) == self.block_size:
            if h not in self.hash_to_block_id:
                blk.block_hash = h
                self.hash_to_block_id[h] = block_id
        return h

    def copy_on_write(self, block_table: List[int], logical_idx: int) -> Tuple[int, bool]:
        """对指定逻辑块执行写时复制：若 refcount > 1 则分配新块并复制内容。"""
        old_id = block_table[logical_idx]
        old_blk = self.blocks[old_id]
        if old_blk.refcount == 1:
            if old_blk.block_hash is not None:
                if self.hash_to_block_id.get(old_blk.block_hash) == old_id:
                    del self.hash_to_block_id[old_blk.block_hash]
                old_blk.block_hash = None
            return old_id, False

        new_id = self.allocate_block()
        new_blk = self.blocks[new_id]
        new_blk.token_ids = old_blk.token_ids
        new_blk.num_filled = old_blk.num_filled
        self.free_block(old_id)
        block_table[logical_idx] = new_id
        self.cow_copies += 1
        return new_id, True

    def logical_to_physical(
        self, block_table: List[int], token_pos: int
    ) -> Tuple[int, int]:
        """将逻辑词元位置映射为（物理块号, 块内槽位偏移）。"""
        logical_block = token_pos // self.block_size
        slot_offset = token_pos % self.block_size
        if logical_block >= len(block_table):
            raise IndexError(f"逻辑块号 {logical_block} 超出块表长度 {len(block_table)}")
        return block_table[logical_block], slot_offset


@dataclass
class RequestSpec:
    """不可变的请求输入规格，用于跨策略公平对比。"""

    req_id: int
    arrival_ms: float
    prompt_tokens: List[int]
    output_len: int
    category: str  # "chat" 或 "rag"


@dataclass
class SequenceState:
    """单条请求在调度器中的运行期状态。"""

    spec: RequestSpec
    status: str = "WAITING"  # WAITING / RUNNING / PREEMPTED / FINISHED
    phase: str = "PREFILL"   # PREFILL / DECODE
    block_table: List[int] = field(default_factory=list)
    active_tokens: List[int] = field(default_factory=list)
    kv_len: int = 0
    generated_tokens: int = 0
    prefix_hit_tokens: int = 0
    last_block_hash: str = "ROOT"
    registered_blocks: int = 0
    first_token_ms: Optional[float] = None
    finish_ms: Optional[float] = None
    last_token_ms: Optional[float] = None
    inter_token_latencies_ms: List[float] = field(default_factory=list)
    preempt_count: int = 0

    def __post_init__(self) -> None:
        if not self.active_tokens:
            self.active_tokens = list(self.spec.prompt_tokens)

    @property
    def remaining_prefill(self) -> int:
        return len(self.active_tokens) - self.kv_len


@dataclass
class HardwareModel:
    """面向 8B FP16 单卡推理的迭代延迟解析模型。"""

    launch_overhead_ms: float = 1.5
    weight_load_ms: float = 8.5
    prefill_ms_per_token: float = 0.11
    decode_ms_per_token: float = 0.05
    kv_read_ms_per_token: float = 0.0004

    def step_latency_ms(
        self, prefill_tokens: int, decode_tokens: int, active_kv_tokens: int
    ) -> float:
        """计算单次前向迭代的端到端延迟（毫秒）。"""
        if prefill_tokens <= 0 and decode_tokens <= 0:
            return 0.0
        return (
            self.launch_overhead_ms
            + self.weight_load_ms
            + prefill_tokens * self.prefill_ms_per_token
            + decode_tokens * self.decode_ms_per_token
            + active_kv_tokens * self.kv_read_ms_per_token
        )


@dataclass
class SimulationMetrics:
    """单次策略仿真的汇总性能指标。"""

    policy: str
    completed_requests: int
    total_time_ms: float
    total_generated_tokens: int
    total_prompt_tokens: int
    gen_throughput_tok_s: float
    total_throughput_tok_s: float
    ttft_p50_ms: float
    ttft_p99_ms: float
    tpot_p50_ms: float
    tpot_p99_ms: float
    kv_waste_ratio: float
    peak_physical_blocks: int
    prefix_cache_hits: int
    prefix_blocks_saved: int
    prefix_tokens_skipped: int
    total_preemptions: int
    leaked_blocks: int


def percentile(values: List[float], p: float) -> float:
    """计算升序线性插值分位数（p 取 0 到 100）。"""
    if not values:
        return 0.0
    s = sorted(values)
    if len(s) == 1:
        return s[0]
    k = (len(s) - 1) * (p / 100.0)
    lo = math.floor(k)
    hi = math.ceil(k)
    if lo == hi:
        return s[lo]
    return s[lo] + (s[hi] - s[lo]) * (k - lo)


class ServingSimulator:
    """大语言模型推理服务调度与 KV 显存仿真器。"""

    def __init__(
        self,
        total_blocks: int = 1024,
        block_size: int = 16,
        max_seq_len: int = 2048,
        max_batch_size: int = 16,
        token_budget: int = 192,
        hardware: Optional[HardwareModel] = None,
    ) -> None:
        self.total_blocks = total_blocks
        self.block_size = block_size
        self.max_seq_len = max_seq_len
        self.max_batch_size = max_batch_size
        self.token_budget = token_budget
        self.hardware = hardware or HardwareModel()

    def _free_sequence_blocks(
        self, seq: SequenceState, allocator: PagedBlockAllocator
    ) -> None:
        for bid in seq.block_table:
            allocator.free_block(bid)
        seq.block_table.clear()

    def _ensure_blocks_for_tokens(
        self, seq: SequenceState, needed_tokens: int, allocator: PagedBlockAllocator
    ) -> bool:
        """为序列按需追加物理块以容纳 needed_tokens 个词元；若空间不足返回 False。"""
        needed_blocks = (needed_tokens + self.block_size - 1) // self.block_size
        to_alloc = needed_blocks - len(seq.block_table)
        if to_alloc <= 0:
            return True
        if allocator.available_blocks < to_alloc:
            return False
        for _ in range(to_alloc):
            seq.block_table.append(allocator.allocate_block())
        return True

    def _sync_block_metadata(
        self, seq: SequenceState, allocator: PagedBlockAllocator
    ) -> None:
        """将已填满的块登记进前缀缓存表，并更新尾块填充槽位数。"""
        full_blocks = seq.kv_len // self.block_size
        while seq.registered_blocks < full_blocks:
            idx = seq.registered_blocks
            start = idx * self.block_size
            chunk = tuple(seq.active_tokens[start : start + self.block_size])
            bid = seq.block_table[idx]
            seq.last_block_hash = allocator.register_full_block(
                bid, seq.last_block_hash, chunk
            )
            seq.registered_blocks += 1

        if seq.block_table:
            rem = seq.kv_len % self.block_size
            tail_filled = self.block_size if (rem == 0 and seq.kv_len > 0) else rem
            allocator.blocks[seq.block_table[-1]].num_filled = tail_filled

    def _preempt_victim(
        self,
        running: List[SequenceState],
        waiting: deque[SequenceState],
        allocator: PagedBlockAllocator,
    ) -> SequenceState:
        """显存耗尽时按 LIFO 驱逐最新运行的序列，释放全部 KV 块并转为重算恢复。"""
        victim = running.pop()
        self._free_sequence_blocks(victim, allocator)
        victim.kv_len = 0
        victim.phase = "PREFILL"
        victim.registered_blocks = 0
        victim.last_block_hash = "ROOT"
        victim.status = "PREEMPTED"
        victim.preempt_count += 1
        waiting.appendleft(victim)
        return victim

    def _run_static_contiguous(self, specs: List[RequestSpec]) -> SimulationMetrics:
        """策略 1：静态批处理 + 连续预分配（按 max_seq_len 一次性预留槽位）。"""
        seqs = [SequenceState(spec=s) for s in sorted(specs, key=lambda x: x.arrival_ms)]
        pending = deque(seqs)
        waiting: deque[SequenceState] = deque()
        finished: List[SequenceState] = []

        blocks_per_req = (self.max_seq_len + self.block_size - 1) // self.block_size
        max_kv_concurrency = max(1, self.total_blocks // blocks_per_req)
        eff_batch_cap = min(self.max_batch_size, max_kv_concurrency)

        now_ms = 0.0
        weighted_alloc_slots = 0.0
        weighted_used_slots = 0.0
        peak_blocks = 0

        while pending or waiting:
            while pending and pending[0].spec.arrival_ms <= now_ms:
                waiting.append(pending.popleft())
            if not waiting:
                now_ms = pending[0].spec.arrival_ms
                continue

            batch: List[SequenceState] = []
            while waiting and len(batch) < eff_batch_cap:
                s = waiting.popleft()
                s.status = "RUNNING"
                batch.append(s)

            batch_alloc_blocks = len(batch) * blocks_per_req
            batch_alloc_slots = len(batch) * self.max_seq_len
            peak_blocks = max(peak_blocks, batch_alloc_blocks)

            # 1) 静态整批预填充阶段
            prefill_tokens = sum(len(s.spec.prompt_tokens) for s in batch)
            dt_prefill = self.hardware.step_latency_ms(prefill_tokens, 0, 0)
            now_ms += dt_prefill
            weighted_alloc_slots += batch_alloc_slots * dt_prefill
            weighted_used_slots += prefill_tokens * dt_prefill

            for s in batch:
                s.kv_len = len(s.spec.prompt_tokens)
                s.generated_tokens = 1
                s.first_token_ms = now_ms
                s.last_token_ms = now_ms
                if s.generated_tokens >= s.spec.output_len:
                    s.finish_ms = now_ms
                    s.status = "FINISHED"

            # 2) 静态解码阶段：短请求完成后仍占据批内槽位，等待最长请求结束
            while any(s.status != "FINISHED" for s in batch):
                active_kv = sum(s.kv_len for s in batch)
                dt_dec = self.hardware.step_latency_ms(0, len(batch), active_kv)
                now_ms += dt_dec

                # 已完成请求所占槽位无法释放，构成队头阻塞空泡与显存浪费
                useful_kv = sum(s.kv_len for s in batch if s.status != "FINISHED")
                weighted_alloc_slots += batch_alloc_slots * dt_dec
                weighted_used_slots += useful_kv * dt_dec

                for s in batch:
                    if s.status == "FINISHED":
                        continue
                    s.inter_token_latencies_ms.append(
                        now_ms - (s.last_token_ms or now_ms)
                    )
                    s.last_token_ms = now_ms
                    s.kv_len += 1
                    s.generated_tokens += 1
                    if s.generated_tokens >= s.spec.output_len:
                        s.finish_ms = now_ms
                        s.status = "FINISHED"

            finished.extend(batch)

        return self._summarize(
            policy="static_contiguous",
            finished=finished,
            total_time_ms=now_ms,
            weighted_alloc_slots=weighted_alloc_slots,
            weighted_used_slots=weighted_used_slots,
            peak_blocks=peak_blocks,
            allocator=None,
            total_preemptions=0,
        )

    def _run_continuous_paged(
        self,
        specs: List[RequestSpec],
        enable_prefix_cache: bool,
        enable_chunked_prefill: bool,
        policy_name: str,
    ) -> SimulationMetrics:
        """策略 2 / 3：迭代级连续批处理 + 分页 KV 缓存（可选前缀缓存与分块预填充）。"""
        allocator = PagedBlockAllocator(
            total_blocks=self.total_blocks,
            block_size=self.block_size,
            enable_prefix_cache=enable_prefix_cache,
        )
        seqs = [SequenceState(spec=s) for s in sorted(specs, key=lambda x: x.arrival_ms)]
        pending = deque(seqs)
        waiting: deque[SequenceState] = deque()
        running: List[SequenceState] = []
        finished: List[SequenceState] = []

        now_ms = 0.0
        weighted_alloc_slots = 0.0
        weighted_used_slots = 0.0
        peak_blocks = 0
        total_preemptions = 0

        while pending or waiting or running:
            while pending and pending[0].spec.arrival_ms <= now_ms:
                waiting.append(pending.popleft())

            if not running and not waiting:
                now_ms = pending[0].spec.arrival_ms
                continue

            # 1) 准入新请求（或被抢占待恢复请求）
            while waiting and len(running) < self.max_batch_size:
                cand = waiting[0]
                matched_blocks, parent_hash = allocator.match_prefix(cand.active_tokens)
                matched_tokens = len(matched_blocks) * self.block_size

                if enable_chunked_prefill:
                    first_chunk = min(
                        self.token_budget, len(cand.active_tokens) - matched_tokens
                    )
                    init_tokens = matched_tokens + max(1, first_chunk)
                else:
                    init_tokens = len(cand.active_tokens)

                needed_total_blocks = (
                    init_tokens + self.block_size - 1
                ) // self.block_size
                extra_needed = max(0, needed_total_blocks - len(matched_blocks))

                if allocator.available_blocks < extra_needed:
                    for bid in matched_blocks:
                        allocator.free_block(bid)
                    break

                waiting.popleft()
                cand.block_table = matched_blocks
                cand.kv_len = matched_tokens
                if cand.preempt_count == 0:
                    cand.prefix_hit_tokens = matched_tokens
                cand.registered_blocks = len(matched_blocks)
                cand.last_block_hash = parent_hash
                cand.phase = "PREFILL"
                cand.status = "RUNNING"
                running.append(cand)

            # 2) 构建本次迭代的执行计划（混合分块 vs 整段预填充优先）
            step_prefill_tokens = 0
            step_decode_reqs: List[SequenceState] = []
            step_prefill_chunks: List[Tuple[SequenceState, int]] = []

            if enable_chunked_prefill:
                # 混合分块调度：优先保障全部解码请求（每条 1 token），余量分配给预填充
                decode_snapshot = [s for s in running if s.phase == "DECODE"]
                for s in decode_snapshot:
                    if s not in running:
                        continue
                    next_kv = s.kv_len + 1
                    while not self._ensure_blocks_for_tokens(s, next_kv, allocator):
                        if len(running) <= 1:
                            raise MemoryError("单条请求超出系统物理 KV 块总容量")
                        victim = self._preempt_victim(running, waiting, allocator)
                        total_preemptions += 1
                        if victim in step_decode_reqs:
                            step_decode_reqs.remove(victim)
                        if victim is s:
                            break
                    if s in running:
                        step_decode_reqs.append(s)

                budget_left = max(0, self.token_budget - len(step_decode_reqs))
                prefill_snapshot = [s for s in running if s.phase == "PREFILL"]
                for s in prefill_snapshot:
                    if s not in running or budget_left <= 0:
                        continue
                    chunk = min(s.remaining_prefill, budget_left)
                    target_tokens = s.kv_len + chunk
                    if not self._ensure_blocks_for_tokens(s, target_tokens, allocator):
                        if len(running) > 1 and not step_decode_reqs:
                            victim = self._preempt_victim(running, waiting, allocator)
                            total_preemptions += 1
                            step_prefill_chunks = [
                                item for item in step_prefill_chunks if item[0] is not victim
                            ]
                            step_prefill_tokens = sum(c for _, c in step_prefill_chunks)
                        continue
                    step_prefill_chunks.append((s, chunk))
                    step_prefill_tokens += chunk
                    budget_left -= chunk
            else:
                # 非分块连续批处理：存在待预填充请求时整段执行预填充，暂停共驻解码
                prefill_snapshot = [s for s in running if s.phase == "PREFILL"]
                if prefill_snapshot:
                    for s in prefill_snapshot:
                        if s not in running:
                            continue
                        chunk = s.remaining_prefill
                        while not self._ensure_blocks_for_tokens(
                            s, len(s.active_tokens), allocator
                        ):
                            if len(running) <= 1:
                                raise MemoryError("单条请求超出系统物理 KV 块总容量")
                            victim = self._preempt_victim(running, waiting, allocator)
                            total_preemptions += 1
                            step_prefill_chunks = [
                                item for item in step_prefill_chunks if item[0] is not victim
                            ]
                            step_prefill_tokens = sum(c for _, c in step_prefill_chunks)
                            if victim is s:
                                break
                        if s in running:
                            step_prefill_chunks.append((s, chunk))
                            step_prefill_tokens += chunk
                else:
                    decode_snapshot = list(running)
                    for s in decode_snapshot:
                        if s not in running:
                            continue
                        next_kv = s.kv_len + 1
                        while not self._ensure_blocks_for_tokens(s, next_kv, allocator):
                            if len(running) <= 1:
                                raise MemoryError("单条请求超出系统物理 KV 块总容量")
                            victim = self._preempt_victim(running, waiting, allocator)
                            total_preemptions += 1
                            if victim in step_decode_reqs:
                                step_decode_reqs.remove(victim)
                            if victim is s:
                                break
                        if s in running:
                            step_decode_reqs.append(s)

            # 3) 推进仿真时钟并更新各序列词元进度与物理块元数据
            active_decode_kv = sum(s.kv_len for s in step_decode_reqs)
            dt_ms = self.hardware.step_latency_ms(
                step_prefill_tokens, len(step_decode_reqs), active_decode_kv
            )
            now_ms += dt_ms
            peak_blocks = max(peak_blocks, allocator.in_use_blocks)

            for s, chunk in step_prefill_chunks:
                s.kv_len += chunk
                self._sync_block_metadata(s, allocator)
                if s.kv_len >= len(s.active_tokens):
                    if s.first_token_ms is None:
                        s.first_token_ms = now_ms
                    else:
                        s.inter_token_latencies_ms.append(
                            now_ms - (s.last_token_ms or now_ms)
                        )
                    s.last_token_ms = now_ms
                    s.generated_tokens += 1
                    s.active_tokens.append(
                        800000 + s.spec.req_id * 1000 + s.generated_tokens
                    )
                    s.phase = "DECODE"

            for s in step_decode_reqs:
                s.kv_len += 1
                self._sync_block_metadata(s, allocator)
                s.inter_token_latencies_ms.append(now_ms - (s.last_token_ms or now_ms))
                s.last_token_ms = now_ms
                s.generated_tokens += 1
                s.active_tokens.append(
                    800000 + s.spec.req_id * 1000 + s.generated_tokens
                )

            # 按唯一物理块统计活跃 KV 显存利用率与尾块内部碎片
            step_alloc_slots = 0
            step_used_slots = 0
            counted_physical: set[int] = set()
            for s in running:
                n_blks = len(s.block_table)
                for b_idx, bid in enumerate(s.block_table):
                    if bid in counted_physical:
                        continue
                    counted_physical.add(bid)
                    step_alloc_slots += self.block_size
                    if b_idx < n_blks - 1:
                        step_used_slots += self.block_size
                    else:
                        rem = s.kv_len % self.block_size
                        step_used_slots += (
                            self.block_size if (rem == 0 and s.kv_len > 0) else rem
                        )

            weighted_alloc_slots += step_alloc_slots * dt_ms
            weighted_used_slots += step_used_slots * dt_ms

            # 4) 立即回收已完成请求（EOS）的物理块与批处理槽位
            still_running: List[SequenceState] = []
            for s in running:
                if s.generated_tokens >= s.spec.output_len:
                    s.finish_ms = now_ms
                    s.status = "FINISHED"
                    self._free_sequence_blocks(s, allocator)
                    finished.append(s)
                else:
                    still_running.append(s)
            running = still_running

        return self._summarize(
            policy=policy_name,
            finished=finished,
            total_time_ms=now_ms,
            weighted_alloc_slots=weighted_alloc_slots,
            weighted_used_slots=weighted_used_slots,
            peak_blocks=peak_blocks,
            allocator=allocator,
            total_preemptions=total_preemptions,
        )

    def _summarize(
        self,
        policy: str,
        finished: List[SequenceState],
        total_time_ms: float,
        weighted_alloc_slots: float,
        weighted_used_slots: float,
        peak_blocks: int,
        allocator: Optional[PagedBlockAllocator],
        total_preemptions: int,
    ) -> SimulationMetrics:
        ttfts = [
            (s.first_token_ms - s.spec.arrival_ms)
            for s in finished
            if s.first_token_ms is not None
        ]
        tpots = [lat for s in finished for lat in s.inter_token_latencies_ms]
        total_gen = sum(s.generated_tokens for s in finished)
        total_prompt = sum(len(s.spec.prompt_tokens) for s in finished)
        elapsed_s = max(total_time_ms / 1000.0, 1e-9)
        waste = (
            1.0 - (weighted_used_slots / weighted_alloc_slots)
            if weighted_alloc_slots > 0
            else 0.0
        )
        return SimulationMetrics(
            policy=policy,
            completed_requests=len(finished),
            total_time_ms=total_time_ms,
            total_generated_tokens=total_gen,
            total_prompt_tokens=total_prompt,
            gen_throughput_tok_s=total_gen / elapsed_s,
            total_throughput_tok_s=(total_gen + total_prompt) / elapsed_s,
            ttft_p50_ms=percentile(ttfts, 50.0),
            ttft_p99_ms=percentile(ttfts, 99.0),
            tpot_p50_ms=percentile(tpots, 50.0),
            tpot_p99_ms=percentile(tpots, 99.0),
            kv_waste_ratio=waste,
            peak_physical_blocks=peak_blocks,
            prefix_cache_hits=allocator.prefix_cache_hits if allocator else 0,
            prefix_blocks_saved=allocator.prefix_blocks_saved if allocator else 0,
            prefix_tokens_skipped=sum(s.prefix_hit_tokens for s in finished),
            total_preemptions=total_preemptions,
            leaked_blocks=allocator.in_use_blocks if allocator else 0,
        )

    def run(self, specs: List[RequestSpec], policy: str) -> SimulationMetrics:
        """按指定策略运行完整请求轨迹仿真。"""
        if policy == "static_contiguous":
            return self._run_static_contiguous(specs)
        if policy == "continuous_paged":
            return self._run_continuous_paged(
                specs,
                enable_prefix_cache=False,
                enable_chunked_prefill=False,
                policy_name=policy,
            )
        if policy == "paged_prefix_chunked":
            return self._run_continuous_paged(
                specs,
                enable_prefix_cache=True,
                enable_chunked_prefill=True,
                policy_name=policy,
            )
        raise ValueError(f"未知调度策略：{policy}")


def generate_mixed_workload(
    num_requests: int = 48, seed: int = 42
) -> List[RequestSpec]:
    """生成短对话与长上下文检索增强（RAG）混合到达轨迹，并注入共享系统提示词前缀。"""
    rng = random.Random(seed)
    # 两组高复用共享系统提示词：256 词元（16 块）与 128 词元（8 块）
    rag_sys_prompt = [1000 + i for i in range(256)]
    chat_sys_prompt = [2000 + i for i in range(128)]

    specs: List[RequestSpec] = []
    cur_ms = 0.0
    for req_id in range(num_requests):
        # 约 2/3 短对话请求，1/3 长上下文 RAG 请求
        is_rag = (req_id % 3 == 2)
        if is_rag:
            doc_len = rng.randint(896, 1344)
            suffix = [300000 + req_id * 2000 + j for j in range(doc_len)]
            prompt = rag_sys_prompt + suffix
            out_len = rng.randint(96, 168)
            cat = "rag"
        else:
            user_len = rng.randint(48, 128)
            suffix = [100000 + req_id * 500 + j for j in range(user_len)]
            prompt = chat_sys_prompt + suffix
            out_len = rng.randint(24, 56)
            cat = "chat"

        specs.append(
            RequestSpec(
                req_id=req_id,
                arrival_ms=round(cur_ms, 2),
                prompt_tokens=prompt,
                output_len=out_len,
                category=cat,
            )
        )
        # 平均约 75 ms 到达一条请求（~13.3 req/s），形成稳定并发竞争
        cur_ms += rng.uniform(40.0, 110.0)
    return specs


def run_benchmark() -> Dict[str, SimulationMetrics]:
    """在标准混合负载上运行三策略对照实验并返回结构化指标。"""
    workload = generate_mixed_workload(num_requests=48, seed=42)
    sim = ServingSimulator(
        total_blocks=1024,
        block_size=16,
        max_seq_len=2048,
        max_batch_size=16,
        token_budget=192,
    )
    results: Dict[str, SimulationMetrics] = {}
    for policy in ("static_contiguous", "continuous_paged", "paged_prefix_chunked"):
        results[policy] = sim.run(workload, policy)
    return results


if __name__ == "__main__":
    res = run_benchmark()
    header = (
        f"{'Policy':<22} {'Waste%':>7} {'GenTok/s':>9} {'TotTok/s':>9} "
        f"{'TTFT50':>8} {'TTFT99':>8} {'TPOT50':>8} {'TPOT99':>8} "
        f"{'HitBlk':>7} {'SaveBlk':>7} {'PeakBlk':>8} {'Preempt':>7}"
    )
    print(header)
    print("-" * len(header))
    for p, m in res.items():
        print(
            f"{p:<22} {m.kv_waste_ratio * 100:>6.2f}% "
            f"{m.gen_throughput_tok_s:>9.1f} {m.total_throughput_tok_s:>9.1f} "
            f"{m.ttft_p50_ms:>8.1f} {m.ttft_p99_ms:>8.1f} "
            f"{m.tpot_p50_ms:>8.1f} {m.tpot_p99_ms:>8.1f} "
            f"{m.prefix_cache_hits:>7d} {m.prefix_blocks_saved:>7d} "
            f"{m.peak_physical_blocks:>8d} {m.total_preemptions:>7d}"
        )
