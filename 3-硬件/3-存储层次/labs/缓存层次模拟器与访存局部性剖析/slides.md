# 缓存层次模拟器与访存局部性剖析实验

## 实验目标与两级存储层次基线

<!-- 大纲 实验背景、架构与地址映射 -->

基于纯 Python 3 标准库构建多级组相联缓存模拟器，量化局部性与硬件组织对平均访存时间（AMAT）的决定性影响。

| 存储层级 | 容量 | 块大小 | 相联度 | 组数与组周期 | 命中延迟 | 默认策略 |
| --- | --- | --- | --- | --- | --- | --- |
| 一级数据缓存 L1D | 2 KiB | 64 B | 4 路 | 8 组 / 512 B | 4 周期 | LRU、写回加写分配 |
| 二级统一缓存 L2 | 16 KiB | 64 B | 8 路 | 32 组 / 2048 B | 12 周期 | LRU、写回加写分配 |
| 片外主存 DRAM | 无上限 | 64 B | 全域 | 物理主存 | 100 周期 | 整块填充与写回 |

两级平均访存时间由各级命中延迟与需求缺失率逐层嵌套决定：

$$\text{AMAT} = T_{\text{L1}} + m_{\text{L1}} \times (T_{\text{L2}} + m_{\text{L2,demand}} \times T_{\text{mem}})$$

## 物理地址切分与 4 路组相联查找

![](fig/addr_lookup.svg){width=56%}

32 位字节地址按低 6 位块内偏移、中间 3 位组索引、高 23 位标签切分，目标组内 4 路并行比对有效位与标签；组索引每 512 B 循环一次，埋下步长冲突隐患。

## Hill-Smith 3C 缺失分类与步长冲突颠簸

![](fig/three_c_thrash.svg){width=56%}

以无限缓存分离强制缺失、以同容量全相联 LRU 分离容量缺失，余项即为冲突缺失。512 B 步长 8 元素循环扫描产生 504 次冲突缺失，加 64 B 填充后冲突立即归零。

## 组内 LRU 替换与写回脏位状态机

![](fig/lru_writeback.svg){width=56%}

命中时刷新最近访问序号并升至 MRU，缺失时按 LRU、FIFO 或 Random 选汰；写回策略把同块多次写合并为驱逐时的一次整块传输，写事务仅为写直达的二十分之一。

## 核心模块代码：地址编解码与替换选汰

<!-- 大纲 模拟器核心实现与局部性实验 -->

::: {.并排 left=54%}
```python
    def decode_address(self, addr: int) -> tuple[int, int, int]:
        """Split a byte address into (tag, set_index, block_offset)."""
        offset = addr & self.offset_mask
        set_index = (addr >> self.offset_bits) & self.index_mask
        tag = addr >> (self.offset_bits + self.index_bits)
        return tag, set_index, offset

    def reconstruct_block_addr(self, tag: int, set_index: int) -> int:
        """Rebuild the block-aligned byte address from (tag, set_index)."""
        return ((tag << self.index_bits) | set_index) << self.offset_bits
```

```python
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
```
:::

位掩码切分与块首地址重建构成寻址与脏行写回闭环；`_select_victim` 优先填补无效槽位，组满后按配置策略选出淘汰行。

## 核心模块代码：3C 分类与脏行驱逐逻辑

::: {.并排 left=50%}
```python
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
```

```python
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
```
:::

左侧借助 `OrderedDict` 以均摊常数时间同步维护全相联 LRU 参照系；右侧在驱逐有效脏行时触发写回计数并重建 64 B 对齐写回地址。

## 矩阵乘法分块与行填充的工作集演变

![](fig/gemm_tiling.svg){width=56%}

8×8 循环分块将活跃工作集压至 1.5 KiB，容量缺失骤降 43.7 倍；3C 诊断随即暴露 256 B 行跨度导致的 20352 次冲突，叠加 64 B 行填充后冲突降至 84 次。

## 分块矩阵乘法轨迹生成与运行命令

::: {.并排 left=58%}
```python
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
```

```bash
cd code
# 运行九组典型局部性基准对比
python3 cache_sim.py

# 执行八项自动化单元测试与文档一致性校验
python3 test.py
```

- 关键调优旋钮一：`tile` 决定子块总工作集能否驻留 2 KiB L1D。
- 关键调优旋钮二：`row_pad_elems` 调整物理行跨度，打破组索引周期对齐。
:::

## 多负载 L1 缺失率与两级 AMAT 实测对比

<!-- 大纲 实测数据分析、拓展与评分 -->

![](fig/amat_compare.svg){width=56%}

行优先较列优先将两级 AMAT 从 116.00 周期降至 18.00 周期；2112 B 填充步长压缩 20.17 倍至 5.75 周期；分块加填充 GEMM 将 L1 缺失率压降 30.9 倍至 1.68%。

## 核心预期指标、拓展方向与评分细则

| 考核模块 | 分值 | 验收标准与预期实测指标 |
| --- | --- | --- |
| 地址编解码与单级查找 | 25 分 | 2 的幂次参数校验，`decode_address` 与块首地址重建零误差 |
| 替换策略与写回机制 | 20 分 | LRU / FIFO / Random 正确；GEMM 写回 204 次对比写直达 4096 次 |
| Hill-Smith 3C 分类 | 20 分 | 复现 512 B 步长 504 次冲突与 576 B 填充后 0 次冲突 |
| 多级层次与局部性实测 | 25 分 | 行列遍历 AMAT 18.00 对比 116.00；GEMM 分块加填充 L1 缺失 1.68% |
| 实验报告与拓展挑战 | 10 分 | 剖析分块后冲突激增根因，或拓展步长预取器、包含性缓存策略 |

全部八项 `code/test.py` 自动化测试须依次打印 `PASS` 并以退出码 0 通过。
