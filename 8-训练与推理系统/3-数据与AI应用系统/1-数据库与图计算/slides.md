# 数据库与图计算

## 本节逻辑脉络与核心问题

<!-- 大纲 应用数据存储与数据库 -->

![](fig/roadmap.svg){width=63%}

围绕大模型离线语料入口与在线检索应用入口，数据底座须按提问方式定制物理布局。本节依次剖析三类应用数据库、崩溃恢复引擎与图计算系统。

## 行式事务、列式分析与高维向量近邻索引

![](fig/oltp_olap_vector.svg){width=65%}

OLTP 行式存储配代价优化器服务高并发点查更新，OLAP 列式存储借游程字典压缩与 SIMD 批扫描加速聚合，IVF-PQ 与 HNSW 实现近似最近邻检索。

## 列式游程压缩扫描与 IVF-PQ 子空间码本量化

::: {.并排 left=48%}
```python
def rle_encode_column(values: list[str]) -> list[tuple[str, int]]:
    """对列式存储中的连续重复属性列执行游程编码压缩。"""
    if not values:
        return []
    runs: list[tuple[str, int]] = []
    cur_val, count = values[0], 1
    for v in values[1:]:
        if v == cur_val:
            count += 1
        else:
            runs.append((cur_val, count))
            cur_val, count = v, 1
    runs.append((cur_val, count))
    return runs
```

```python
    def add(self, vec_id: int, vec: list[float]) -> None:
        """将向量归入最近粗聚类桶，并按正交子空间量化为紧凑码本编号。"""
        b_id = min(range(len(self.coarse)), key=lambda i: _sq_l2(vec, self.coarse[i]))
        codes: list[int] = []
        for m in range(self.m_sub):
            sub = vec[m * self.sub_dim : (m + 1) * self.sub_dim]
            c_id = min(
                range(len(self.codebooks[m])),
                key=lambda c: _sq_l2(sub, self.codebooks[m][c]),
            )
            codes.append(c_id)
        self.buckets[b_id].append((vec_id, tuple(codes)))
```
:::

游程编码将连续重复列值浓缩为计数二元组以直接在压缩态过滤；IVF-PQ 归入粗聚类桶后按正交子空间量化为 `1 B` 码本编号以大幅缩减内存。

## WAL 预写日志、ARIES 恢复与双引擎架构对比

<!-- 大纲 崩溃一致性与存储引擎 -->

![](fig/wal_btree_lsm.svg){width=63%}

`Steal/No-Force` 依托两条 WAL 铁律配合 ARIES 分析、重做历史与补偿日志撤销兑现原子持久性；底层引擎在读优 B+ 树与写优 LSM-Tree 间权衡。

## Steal/No-Force 两条预写式日志落盘铁律

::: {.并排 left=52%}
```python
    def steal_flush_page(self, page_id: str) -> None:
        """Steal 策略淘汰未提交脏页落盘前，必须先将关联 Undo 日志刷入磁盘。"""
        page = self.buffer_pool[page_id]
        if page["dirty"]:
            self.flush_wal_up_to(int(page["lsn"]))  # type: ignore[arg-type]
            self.disk_pages[page_id] = {
                "lsn": int(page["lsn"]),  # type: ignore[arg-type]
                "data": dict(page["data"]),  # type: ignore[arg-type]
            }
            page["dirty"] = False
```

```python
    def commit(self, txid: str) -> int:
        """No-Force 策略提交时免刷脏数据页，仅将 COMMIT 日志强制刷入磁盘。"""
        lsn = self.next_lsn
        self.next_lsn += 1
        self.wal_buffer.append({"lsn": lsn, "type": "COMMIT", "txid": txid})
        self.flush_wal_up_to(lsn)
        return lsn
```
:::

`steal_flush_page` 确保未提交脏页落盘前含旧值前像的日志必先落盘以守卫原子性；`commit` 免刷随机数据页而仅顺序刷提交日志以守卫持久性。

## LSM-Tree 位数组布隆过滤器剪枝空查读放大

```python
    def _positions(self, key: str) -> list[int]:
        digest = hashlib.sha256(key.encode("utf-8")).digest()
        h1 = int.from_bytes(digest[:8], "little")
        h2 = int.from_bytes(digest[8:16], "little") | 1
        return [(h1 + i * h2) % self.num_bits for i in range(self.num_hashes)]

    def add(self, key: str) -> None:
        for pos in self._positions(key):
            self.bits[pos >> 3] |= 1 << (pos & 7)

    def might_contain(self, key: str) -> bool:
        return all(self.bits[pos >> 3] & (1 << (pos & 7)) for pos in self._positions(key))
```

每个不可变 `SSTable` 附带每键约 `10` 比特的内存布隆过滤器，发现任一哈希位为零即可断定目标键缺失，以低于 `1%` 误报率拦截无效读盘。

## CSR 稀疏图存储、BSP 超步与顶点切分 GAS

<!-- 大纲 图计算系统 -->

![](fig/csr_bsp_graphcut.svg){width=64%}

自然图受困于随机访存与幂律超级枢纽倾斜。单机采用 CSR 平坦双数组与重编号改善缓存命中，集群经 BSP 超步协同并以顶点切分 GAS 消除枢纽热点。

## CSR 超步消息预合并与度感知顶点切分

::: {.并排 left=50%}
```python
    for _ in range(supersteps):
        inbox = [0.0] * n
        dangling_mass = 0.0
        for u in range(n):
            deg = graph.out_deg[u]
            if deg == 0:
                dangling_mass += ranks[u]
                continue
            share = ranks[u] / deg
            for idx in range(graph.row_ptr[u], graph.row_ptr[u + 1]):
                inbox[graph.col_idx[idx]] += share
        dangling_share = damping * dangling_mass / n
        ranks = [base + dangling_share + damping * msg for msg in inbox]
```

```python
    vc_worker_edges = [0] * num_parts
    mirrors: list[set[int]] = [set() for _ in range(num_vertices)]
    for u, v in edges:
        # 度感知顶点切分将边派往度数较低端点的归属节点，仅令高阶枢纽跨机生成镜像
        low_v = u if (deg[u], u) <= (deg[v], v) else v
        best_p = low_v % num_parts
        vc_worker_edges[best_p] += 1
        mirrors[u].add(best_p)
        mirrors[v].add(best_p)
    # GAS 每轮迭代中，每个非主镜像仅发 1 条 Gather 累加并收 1 条 Apply 状态更新
    gas_mirror_msgs = sum(2 * max(0, len(ms) - 1) for ms in mirrors)
```
:::

超步循环沿 `CSR` 连续切片累加消息并在屏障处同步更新；度感知顶点切分令低度顶点零镜像聚簇，仅拆分超级枢纽将跨机流量压至标量镜像级。

## 数据存储与图计算核心架构谱系选型对照

| 系统范式 | 内存与外存核心布局 | 关键加速与一致性机制 | 典型系统与 AI 场景 |
|---|---|---|---|
| 行式关系库（OLTP） | 分槽页整行连续存放配 B+ 树 | 代价优化器、MVCC 与 WAL 恢复 | `PostgreSQL`、`MySQL`，会话账本 |
| 列式分析库（OLAP） | 按列独立连续分块（SoA） | 游程字典压缩、`SIMD` 向量化批扫 | `ClickHouse`、`Parquet`，语料统计 |
| 向量数据库（ANN） | IVF-PQ 码本或 HNSW 多层图 | 粗桶剪枝加 `ADC` 查表、跳表束搜索 | `Faiss`、`Milvus`，RAG 语义检索 |
| 追加合并键值（LSM） | 内存 `MemTable` 加多层 `SSTable` | 后台归并 `Compaction`、布隆过滤器 | `RocksDB`、`TiKV`，高吞吐状态存储 |
| 分布式图计算系统 | `CSR` 双数组加局部性重编号 | `BSP` 超步合并、顶点切分 `GAS` | `Pregel`、`PowerGraph`、`DGL` |

五类数据底座确立后，第 8.3.2 节将踏入离线预训练语料入口，剖析十万亿词元级数据的清洗、去重与配比流水线。
