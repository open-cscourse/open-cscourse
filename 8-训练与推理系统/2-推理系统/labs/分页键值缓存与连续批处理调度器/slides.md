# 分页键值缓存与连续批处理调度器实验

## 实验背景：自回归推理的显存与调度双瓶颈

<!-- 大纲 实验目标与核心瓶颈剖析 -->

大语言模型推理包含计算密集型预填充（Prefill）与访存密集型解码（Decode）两阶段，请求长度差异大且输出长度未知，使传统方案面临显存浪费与队头阻塞双重困境。

| 基线参数 | 实验设定 | 核心对比维度 |
| --- | --- | --- |
| 物理键值块池 | 1024 块，`block_size = 16` | KV 显存浪费率与峰值物理块 |
| 序列与并发上限 | `max_seq_len = 2048`，`max_batch_size = 16` | 生成吞吐量与总吞吐量 |
| 混合到达负载 | 48 请求（2/3 短对话 + 1/3 长 RAG） | TTFT 与 TPOT 的 p50、p99 |
| 令牌预算护栏 | `token_budget = 192` | 前缀命中块数与抢占恢复数 |

本实验用纯 Python 3 标准库构建仿真引擎，定量剖析分页分配、前缀共享、连续批处理与分块预填充四项核心机制。

## 连续预分配碎片与分页键值缓存映射

![](fig/paged_vs_contiguous.svg){width=58%}

连续预分配按 `max_seq_len = 2048` 预留槽位，造成 76.06% 显存浪费并将并发锁死在 8 路；PagedAttention 通过逻辑块表与 16 词元物理块按需分配，将浪费压降至 1% 以内并释放 16 路并发。

## 链式前缀缓存与写时复制引用隔离

![](fig/prefix_cow.svg){width=58%}

系统提示词按前驱哈希串联建立前缀索引，跨请求零拷贝复用并跳过重复预填充；多序列共享块写入时触发 `copy_on_write` 隔离，引用归零块进入 `evictable_cache` 接受 LRU 延迟驱逐。

## 静态批处理空泡与迭代级连续批处理

<!-- 大纲 批处理调度与分块尾延迟控制 -->

![](fig/batching_timeline.svg){width=58%}

静态批处理受限于整批最长的 RAG 请求，先结束的短对话留下大片队头阻塞空泡；迭代级连续批处理在结束符触发当步即刻回收物理块并补入新请求，大幅提升吞吐并压低 TTFT。

## 长预填充阻塞、分块预填充与抢占恢复

![](fig/chunked_preemption.svg){width=58%}

非分块长预填充会霸占整步算力使共驻解码卡顿至 223.7 毫秒；分块预填充按 `token_budget = 192` 混合调度并摊薄权重读开销，紧显存时由后进先出抢占与重算兜底零泄漏。

## 核心代码一：链式前缀匹配与任务检查点

::: {.并排 left=56%}
```python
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
```

- 任务一（分页分配器）：核验 `allocate_block`、`free_block` 与 `logical_to_physical`，防重复释放且完结后 `in_use_blocks == 0`。
- 任务二（前缀缓存）：整块长度对齐时至少留 1 词元参与前向计算，遇首个哈希失配即中止匹配以守恒因果依赖。
- 复用收益：标准 48 请求负载中累计命中 488 个系统提示词块，跳过 7808 个重复词元预填充。
:::

## 核心代码二：写时复制与显存抢占驱逐

::: {.并排 left=52%}
```python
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
```

```python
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
```
:::

左图在 `refcount > 1` 时分配私有块防止污染共享者；右图按后进先出保护即将完工的老序列，重入队头无损重算。

## 核心代码三：迭代耗时模型与实操命令

<!-- 大纲 代码实现、基准实测与评分细则 -->

::: {.并排 left=55%}
```python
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
```

- 终端实操验证命令：
  `cd code && python3 paged_serving_sim.py && python3 test.py`
- 任务三（策略对照）：对比 `static_contiguous`、`continuous_paged` 与 `paged_prefix_chunked` 的显存、吞吐与尾延迟。
- 任务四（高压压测）：280 物理块运行 24 条请求，验证两分页策略分别经历 30 次与 49 次抢占后零丢词元、零泄漏。
:::

## 三策略定量对比：显存、吞吐与尾延迟

![](fig/policy_metrics.svg){width=58%}

相比静态批处理，完整方案将 KV 浪费率由 76.06% 降至 1.01%、吞吐提升 2.20 倍；相比非分块分页方案，TPOT p99 由 223.7 毫秒压降至 36.7 毫秒（降幅 83.6%），峰值块由 1024 降至 877。

## 预期基准指标与实验评分细则

| 服务策略 | KV 浪费率 | 生成吞吐 | TTFT p50 / p99 | TPOT p50 / p99 | 命中块 / 峰值块 |
| --- | --- | --- | --- | --- | --- |
| `static_contiguous` | 76.06% | 214.8 tok/s | 5722.7 / 11438.2 ms | 12.5 / 12.7 ms | 0 / 1024 |
| `continuous_paged` | 0.80% | 398.3 tok/s | 639.0 / 3071.3 ms | 16.5 / 223.7 ms | 0 / 1024 |
| `paged_prefix_chunked` | 1.01% | 473.2 tok/s | 355.1 / 1698.2 ms | 17.4 / 36.7 ms | 488 / 877 |

- 自动化验证（60 分）：分页生命周期与映射 20 分、前缀缓存与写时复制 20 分、三策略收益与高压抢占恢复 20 分。
- 分析报告（30 分）：复现上表全部指标并扫描 `token_budget`，阐释吞吐、TTFT 与 TPOT 的工程权衡。
- 拓展挑战（10 分）：实现换出与重算代价建模、显存水位准入控制或预填充解码分离架构中任一项。
