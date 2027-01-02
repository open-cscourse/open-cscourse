#!/usr/bin/env python3
"""Multi-level set-associative cache simulator with 3C miss classification.

Pure Python 3 standard library implementation for the Cache Hierarchy and
Memory Locality Lab. Supports configurable L1/L2 hierarchies, LRU/FIFO/Random
replacement, Write-Back/Write-Allocate vs Write-Through/No-Write-Allocate,
exact Hill-Smith 3C miss decomposition, and classic locality trace generators.
"""

from __future__ import annotations

from collections import OrderedDict
from dataclasses import dataclass
import math
import random
from typing import Iterable, Iterator, Sequence


TraceOp = tuple[str, int]  # ("R" or "W", byte_address)


def _is_power_of_two(value: int) -> bool:
    return value > 0 and (value & (value - 1)) == 0


@dataclass(frozen=True)
class CacheConfig:
    """Configuration for a single level of set-associative cache."""

    name: str
    capacity_bytes: int
    block_size: int = 64
    associativity: int = 4
    hit_latency: int = 4
    replacement: str = "lru"  # "lru", "fifo", "random"
    write_policy: str = "write_back"  # "write_back", "write_through"
    write_allocate: bool | None = None
    seed: int = 42

    def __post_init__(self) -> None:
        if not _is_power_of_two(self.capacity_bytes):
            raise ValueError(f"capacity_bytes must be power of 2, got {self.capacity_bytes}")
        if not _is_power_of_two(self.block_size):
            raise ValueError(f"block_size must be power of 2, got {self.block_size}")
        if self.associativity < 1:
            raise ValueError(f"associativity must be >= 1, got {self.associativity}")
        total_lines = self.capacity_bytes // self.block_size
        if total_lines % self.associativity != 0:
            raise ValueError("total lines must be divisible by associativity")
        num_sets = total_lines // self.associativity
        if not _is_power_of_two(num_sets):
            raise ValueError(f"num_sets must be power of 2, got {num_sets}")
        if self.replacement not in ("lru", "fifo", "random"):
            raise ValueError(f"unsupported replacement policy: {self.replacement}")
        if self.write_policy not in ("write_back", "write_through"):
            raise ValueError(f"unsupported write policy: {self.write_policy}")
        if self.write_allocate is None:
            object.__setattr__(self, "write_allocate", self.write_policy == "write_back")

    @property
    def num_lines(self) -> int:
        return self.capacity_bytes // self.block_size

    @property
    def num_sets(self) -> int:
        return self.num_lines // self.associativity

    @property
    def offset_bits(self) -> int:
        return int(math.log2(self.block_size))

    @property
    def index_bits(self) -> int:
        return int(math.log2(self.num_sets))

    @property
    def index_mask(self) -> int:
        return (1 << self.index_bits) - 1

    @property
    def offset_mask(self) -> int:
        return (1 << self.offset_bits) - 1

    def decode_address(self, addr: int) -> tuple[int, int, int]:
        """Split a byte address into (tag, set_index, block_offset)."""
        offset = addr & self.offset_mask
        set_index = (addr >> self.offset_bits) & self.index_mask
        tag = addr >> (self.offset_bits + self.index_bits)
        return tag, set_index, offset

    def reconstruct_block_addr(self, tag: int, set_index: int) -> int:
        """Rebuild the block-aligned byte address from (tag, set_index)."""
        return ((tag << self.index_bits) | set_index) << self.offset_bits


@dataclass
class CacheLine:
    """Metadata for a single cache line."""

    valid: bool = False
    dirty: bool = False
    tag: int = 0
    inserted_seq: int = 0
    last_used_seq: int = 0


@dataclass
class LevelStats:
    """Counters collected for one cache level."""

    accesses: int = 0
    reads: int = 0
    writes: int = 0
    hits: int = 0
    misses: int = 0
    demand_accesses: int = 0
    demand_misses: int = 0
    evictions: int = 0
    writebacks: int = 0
    write_throughs: int = 0

    @property
    def hit_rate(self) -> float:
        return (self.hits / self.accesses) if self.accesses else 0.0

    @property
    def miss_rate(self) -> float:
        return (self.misses / self.accesses) if self.accesses else 0.0

    @property
    def demand_miss_rate(self) -> float:
        return (self.demand_misses / self.demand_accesses) if self.demand_accesses else 0.0


class CacheLevel:
    """Single set-associative cache level with configurable policies."""

    def __init__(self, config: CacheConfig) -> None:
        self.config = config
        self.sets: list[list[CacheLine]] = [
            [CacheLine() for _ in range(config.associativity)]
            for _ in range(config.num_sets)
        ]
        self.stats = LevelStats()
        self._seq = 0
        self._rng = random.Random(config.seed)

    def _select_victim(self, ways: list[CacheLine]) -> CacheLine:
        """Choose an invalid line first, otherwise apply the replacement policy."""
        for line in ways:
            if not line.valid:
                return line
        policy = self.config.replacement
        if policy == "lru":
            return min(ways, key=lambda ln: ln.last_used_seq)
        if policy == "fifo":
            return min(ways, key=lambda ln: ln.inserted_seq)
        return self._rng.choice(ways)

    def access(self, op: str, addr: int, is_writeback: bool = False) -> tuple[bool, int | None, bool]:
        """Execute one access and return (hit, evicted_dirty_addr, needs_lower_write)."""
        is_write = op == "W"
        self._seq += 1
        self.stats.accesses += 1
        if is_write:
            self.stats.writes += 1
        else:
            self.stats.reads += 1
        if not is_writeback:
            self.stats.demand_accesses += 1

        tag, set_index, _ = self.config.decode_address(addr)
        ways = self.sets[set_index]

        for line in ways:
            if line.valid and line.tag == tag:
                self.stats.hits += 1
                line.last_used_seq = self._seq
                if is_write:
                    if self.config.write_policy == "write_back":
                        line.dirty = True
                    else:
                        self.stats.write_throughs += 1
                        return True, None, True
                return True, None, False

        self.stats.misses += 1
        if not is_writeback:
            self.stats.demand_misses += 1

        if is_write and not self.config.write_allocate:
            self.stats.write_throughs += 1
            return False, None, True

        victim = self._select_victim(ways)
        evicted_dirty_addr: int | None = None
        if victim.valid:
            self.stats.evictions += 1
            if victim.dirty:
                self.stats.writebacks += 1
                evicted_dirty_addr = self.config.reconstruct_block_addr(victim.tag, set_index)

        victim.valid = True
        victim.tag = tag
        victim.dirty = is_write and (self.config.write_policy == "write_back")
        victim.inserted_seq = self._seq
        victim.last_used_seq = self._seq

        needs_lower_write = is_write and (self.config.write_policy == "write_through")
        if needs_lower_write:
            self.stats.write_throughs += 1
        return False, evicted_dirty_addr, needs_lower_write


@dataclass
class ThreeCReport:
    """Hill-Smith 3C miss decomposition for a single cache geometry."""

    total_accesses: int
    total_misses: int
    compulsory: int
    capacity: int
    conflict: int

    @property
    def miss_rate(self) -> float:
        return (self.total_misses / self.total_accesses) if self.total_accesses else 0.0


class ThreeCClassifier:
    """Exact 3C miss classifier comparing target LRU vs infinite & fully-associative LRU."""

    def __init__(self, config: CacheConfig) -> None:
        if config.replacement != "lru":
            raise ValueError("3C decomposition requires LRU replacement")
        self.config = config
        self.target = CacheLevel(config)
        self._seen_blocks: set[int] = set()
        self._fa_lru: OrderedDict[int, None] = OrderedDict()
        self._fa_capacity_lines = config.num_lines
        self._compulsory = 0
        self._fa_misses = 0

    def access(self, op: str, addr: int) -> None:
        block_id = addr >> self.config.offset_bits
        self.target.access(op, addr)
        if block_id not in self._seen_blocks:
            self._seen_blocks.add(block_id)
            self._compulsory += 1
        if block_id in self._fa_lru:
            self._fa_lru.move_to_end(block_id)
        else:
            self._fa_misses += 1
            if len(self._fa_lru) >= self._fa_capacity_lines:
                self._fa_lru.popitem(last=False)
            self._fa_lru[block_id] = None

    def run(self, trace: Iterable[TraceOp]) -> ThreeCReport:
        for op, addr in trace:
            self.access(op, addr)
        return self.report()

    def report(self) -> ThreeCReport:
        total_misses = self.target.stats.misses
        capacity = self._fa_misses - self._compulsory
        conflict = total_misses - self._fa_misses
        return ThreeCReport(
            total_accesses=self.target.stats.accesses,
            total_misses=total_misses,
            compulsory=self._compulsory,
            capacity=capacity,
            conflict=conflict,
        )


@dataclass
class HierarchyResult:
    """End-to-end simulation summary for a multi-level cache hierarchy."""

    total_accesses: int
    level_stats: dict[str, LevelStats]
    mem_reads: int
    mem_writes: int
    mem_traffic_bytes: int
    amat: float


class CacheHierarchy:
    """Multi-level cache hierarchy (e.g., L1D -> L2 -> DRAM)."""

    def __init__(self, configs: Sequence[CacheConfig], mem_latency: int = 100) -> None:
        if not configs:
            raise ValueError("at least one cache level is required")
        self.levels = [CacheLevel(cfg) for cfg in configs]
        self.mem_latency = mem_latency
        self.total_accesses = 0
        self.mem_reads = 0
        self.mem_writes = 0
        self.mem_traffic_bytes = 0
        self._demand_cycles = 0

    def _propagate_write(self, level_idx: int, addr: int, byte_width: int, is_writeback: bool) -> None:
        """Forward a writeback or write-through to lower levels / DRAM."""
        if level_idx >= len(self.levels):
            self.mem_writes += 1
            self.mem_traffic_bytes += byte_width
            return
        level = self.levels[level_idx]
        hit, evicted_dirty, lower_write = level.access("W", addr, is_writeback=is_writeback)
        if not hit and level.config.write_allocate:
            self._propagate_read(level_idx + 1, addr, is_demand=False)
        if evicted_dirty is not None:
            self._propagate_write(
                level_idx + 1, evicted_dirty, level.config.block_size, is_writeback=True
            )
        if lower_write:
            self._propagate_write(level_idx + 1, addr, byte_width, is_writeback=False)

    def _propagate_read(self, level_idx: int, addr: int, is_demand: bool) -> None:
        """Serve a block fill from lower cache levels or DRAM."""
        if level_idx >= len(self.levels):
            self.mem_reads += 1
            self.mem_traffic_bytes += self.levels[-1].config.block_size
            if is_demand:
                self._demand_cycles += self.mem_latency
            return
        level = self.levels[level_idx]
        if is_demand:
            self._demand_cycles += level.config.hit_latency
        hit, evicted_dirty, _ = level.access("R", addr, is_writeback=not is_demand)
        if not hit:
            self._propagate_read(level_idx + 1, addr, is_demand=is_demand)
        if evicted_dirty is not None:
            self._propagate_write(
                level_idx + 1, evicted_dirty, level.config.block_size, is_writeback=True
            )

    def access(self, op: str, addr: int, access_bytes: int = 8) -> None:
        """Simulate one CPU memory access ('R' or 'W') at byte address addr."""
        self.total_accesses += 1
        l1 = self.levels[0]
        self._demand_cycles += l1.config.hit_latency
        hit, evicted_dirty, lower_write = l1.access(op, addr, is_writeback=False)
        if not hit and (op == "R" or l1.config.write_allocate):
            self._propagate_read(1, addr, is_demand=True)
        if evicted_dirty is not None:
            self._propagate_write(1, evicted_dirty, l1.config.block_size, is_writeback=True)
        if lower_write:
            self._propagate_write(1, addr, access_bytes, is_writeback=False)

    def run(self, trace: Iterable[TraceOp]) -> HierarchyResult:
        for op, addr in trace:
            self.access(op, addr)
        return self.result()

    def result(self) -> HierarchyResult:
        amat = (self._demand_cycles / self.total_accesses) if self.total_accesses else 0.0
        return HierarchyResult(
            total_accesses=self.total_accesses,
            level_stats={lv.config.name: lv.stats for lv in self.levels},
            mem_reads=self.mem_reads,
            mem_writes=self.mem_writes,
            mem_traffic_bytes=self.mem_traffic_bytes,
            amat=amat,
        )


# ---------------------------------------------------------------------------
# Classic Locality Workload Trace Generators
# ---------------------------------------------------------------------------

def trace_matrix_traversal(
    rows: int,
    cols: int,
    order: str = "row",
    elem_bytes: int = 8,
    base: int = 0x10000,
) -> Iterator[TraceOp]:
    """Generate load trace for row-major or column-major 2D matrix traversal."""
    if order == "row":
        for i in range(rows):
            row_base = base + i * cols * elem_bytes
            for j in range(cols):
                yield ("R", row_base + j * elem_bytes)
    elif order == "col":
        for j in range(cols):
            for i in range(rows):
                yield ("R", base + (i * cols + j) * elem_bytes)
    else:
        raise ValueError(f"order must be 'row' or 'col', got {order}")


def trace_stride_thrash(
    num_elements: int = 8,
    stride_bytes: int = 512,
    repeats: int = 64,
    base: int = 0x20000,
) -> Iterator[TraceOp]:
    """Repeatedly scan num_elements spaced by stride_bytes to expose set conflicts."""
    for _ in range(repeats):
        for k in range(num_elements):
            yield ("R", base + k * stride_bytes)


def trace_gemm_naive(
    n: int,
    elem_bytes: int = 8,
    base_a: int = 0x100000,
    base_b: int = 0x200000,
    base_c: int = 0x300000,
    row_pad_elems: int = 0,
) -> Iterator[TraceOp]:
    """Naive i-j-k matrix multiplication C += A * B with register-accumulated inner k."""
    ld = n + row_pad_elems
    for i in range(n):
        for j in range(n):
            for k in range(n):
                yield ("R", base_a + (i * ld + k) * elem_bytes)
                yield ("R", base_b + (k * ld + j) * elem_bytes)
            c_addr = base_c + (i * ld + j) * elem_bytes
            yield ("R", c_addr)
            yield ("W", c_addr)


def trace_gemm_tiled(
    n: int,
    tile: int = 8,
    elem_bytes: int = 8,
    base_a: int = 0x100000,
    base_b: int = 0x200000,
    base_c: int = 0x300000,
    row_pad_elems: int = 0,
) -> Iterator[TraceOp]:
    """Blocked (tiled) matrix multiplication C += A * B with tile x tile sub-blocks."""
    ld = n + row_pad_elems
    for ii in range(0, n, tile):
        i_end = min(ii + tile, n)
        for jj in range(0, n, tile):
            j_end = min(jj + tile, n)
            for kk in range(0, n, tile):
                k_end = min(kk + tile, n)
                for i in range(ii, i_end):
                    for j in range(jj, j_end):
                        for k in range(kk, k_end):
                            yield ("R", base_a + (i * ld + k) * elem_bytes)
                            yield ("R", base_b + (k * ld + j) * elem_bytes)
                        c_addr = base_c + (i * ld + j) * elem_bytes
                        yield ("R", c_addr)
                        yield ("W", c_addr)


def default_l1_l2_configs() -> tuple[CacheConfig, CacheConfig]:
    """Standard pedagogical hierarchy: 2 KiB 4-way L1D + 16 KiB 8-way L2."""
    l1 = CacheConfig(
        name="L1D",
        capacity_bytes=2048,
        block_size=64,
        associativity=4,
        hit_latency=4,
        replacement="lru",
        write_policy="write_back",
    )
    l2 = CacheConfig(
        name="L2",
        capacity_bytes=16384,
        block_size=64,
        associativity=8,
        hit_latency=12,
        replacement="lru",
        write_policy="write_back",
    )
    return l1, l2


def run_benchmark_suite() -> list[dict[str, object]]:
    """Run all standard lab workloads and return structured quantitative results."""
    l1_cfg, l2_cfg = default_l1_l2_configs()
    workloads: list[tuple[str, list[TraceOp]]] = [
        ("Row-Major 64x64", list(trace_matrix_traversal(64, 64, order="row"))),
        ("Col-Major 64x64", list(trace_matrix_traversal(64, 64, order="col"))),
        ("Stride-512B (L1 Thrash)", list(trace_stride_thrash(8, 512, 64))),
        ("Stride-576B (Padded)", list(trace_stride_thrash(8, 576, 64))),
        ("Stride-2048B (L1+L2)", list(trace_stride_thrash(10, 2048, 64))),
        ("Stride-2112B (Padded)", list(trace_stride_thrash(10, 2112, 64))),
        ("Naive GEMM 32x32", list(trace_gemm_naive(32))),
        ("Tiled GEMM 32x32 (B=8)", list(trace_gemm_tiled(32, tile=8))),
        ("Tiled+Pad8 GEMM 32x32", list(trace_gemm_tiled(32, tile=8, row_pad_elems=8))),
    ]
    rows: list[dict[str, object]] = []
    for name, trace in workloads:
        hier = CacheHierarchy([l1_cfg, l2_cfg], mem_latency=100)
        res = hier.run(trace)
        three_c = ThreeCClassifier(l1_cfg).run(trace)
        l1_s = res.level_stats["L1D"]
        l2_s = res.level_stats["L2"]
        rows.append(
            {
                "workload": name,
                "accesses": res.total_accesses,
                "l1_miss_rate": l1_s.miss_rate,
                "l2_demand_miss_rate": l2_s.demand_miss_rate,
                "compulsory": three_c.compulsory,
                "capacity": three_c.capacity,
                "conflict": three_c.conflict,
                "l1_writebacks": l1_s.writebacks,
                "mem_traffic_kb": res.mem_traffic_bytes / 1024.0,
                "amat": res.amat,
            }
        )
    return rows


if __name__ == "__main__":
    summary = run_benchmark_suite()
    header = (
        f"{'Workload':<24} {'Accesses':>8} {'L1 Miss%':>9} {'L2 Miss%':>9} "
        f"{'Comp':>6} {'Cap':>6} {'Conf':>6} {'L1 WB':>6} {'DRAM KiB':>9} {'AMAT':>7}"
    )
    print(header)
    print("-" * len(header))
    for r in summary:
        print(
            f"{r['workload']:<24} {r['accesses']:>8d} "
            f"{r['l1_miss_rate'] * 100:>8.2f}% {r['l2_demand_miss_rate'] * 100:>8.2f}% "
            f"{r['compulsory']:>6d} {r['capacity']:>6d} {r['conflict']:>6d} "
            f"{r['l1_writebacks']:>6d} {r['mem_traffic_kb']:>9.1f} {r['amat']:>7.2f}"
        )
