# 数据库与图计算

## 行式分槽数据页与列式向量化扫描
<!-- 大纲 应用数据存储与数据库 -->

![](fig/row_vs_columnar.svg){width=64%}

- 联机事务处理采用行式分槽页将整条元组连续存放，配合关系代数谓词下推与代价优化器，使高并发单键点查与整行修改仅接触单张数据页。
- 联机分析处理采用列式存储按属性列垂直拆解，精准跳过无关宽列读取，结合同构编码压缩与单指令多数据流寄存器并行归约成倍提升聚合吞吐。

## 列式游程编码压缩与混合过滤机制对比

::: {.并排 left=55%}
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
def rle_filter_count(runs: list[tuple[str, int]], target: str) -> int:
    """直接在游程编码压缩态上统计满足等值谓词的行数而无需解压整列。"""
    return sum(cnt for val, cnt in runs if val == target)
```
:::

游程编码把排序后连续重复的属性列浓缩为数值与计数二元组，`rle_filter_count` 无需将列块还原为原始宽数组即可直接在压缩态完成谓词过滤计数。

## 倒排文件粗桶剪枝与乘积量化查表

![](fig/ivfpq_quantization.svg){width=64%}

- 高维空间薄壳效应令精确空间划分树退化为线性扫描，倒排文件先用粗聚类将搜索范围收敛至最近的 `nprobe` 个桶以剪除绝大多数无关候选。
- 乘积量化将 768 维单精度向量切分为 48 段正交子向量并映射为 1 B 码本编号，使亿级底库压缩码仅占 4.47 GiB，并借非对称查表消除浮点乘法。

## 乘积量化入桶编码与非对称距离检索

::: {.并排 left=55%}
```python
    def search(self, query: list[float], top_k: int, nprobe: int) -> tuple[list[int], int]:
        """仅探测最近 nprobe 个桶，并用非对称距离查表（ADC）估算近似最近邻。"""
        probed = sorted(
            range(len(self.coarse)), key=lambda i: _sq_l2(query, self.coarse[i])
        )[:nprobe]
        adc_table = [
            [
                _sq_l2(query[m * self.sub_dim : (m + 1) * self.sub_dim], cent)
                for cent in self.codebooks[m]
            ]
            for m in range(self.m_sub)
        ]
        scored: list[tuple[float, int]] = []
        for b_id in probed:
            for vec_id, codes in self.buckets[b_id]:
                approx_d = sum(adc_table[m][codes[m]] for m in range(self.m_sub))
                scored.append((approx_d, vec_id))
        scored.sort(key=lambda item: item[0])
        return [vid for _, vid in scored[:top_k]], len(scored)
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

`add` 在建库期将高维向量离散化为定长字节码串，`search` 在查询期预先算好查询子向量到各码本质心的距离表，将高维内积转化为高速查表累加。

## 分层可导航小世界图与内联位图过滤

![](fig/hnsw_routing.svg){width=64%}

- 分层可导航小世界图在稀疏高层利用长程边执行纯贪心快跳定位目标邻域，下沉至第 0 层全量图后维护宽度为 `efSearch` 的动态队列精细搜索。
- 附带元数据条件时，低选择率令后置过滤召回塌缩，高选择率令前置过滤破坏图连通，内联位图允许路由借道禁入桥接顶点并仅将合法顶点纳入结果。

## 预写式日志落盘序与三阶段幂等恢复
<!-- 大纲 崩溃一致性与存储引擎 -->

![](fig/wal_aries_recovery.svg){width=64%}

- 缓冲池采用允许未提交脏页换出且提交免刷数据页的 Steal 与 No-Force 策略，依靠脏页落盘前先刷前像日志和提交时顺序刷日志两条规则兑现原子持久性。
- 断电重启后 ARIES 自最近模糊检查点出发，依次执行正向分析定出未提交事务、按 `pageLSN` 正向重演全部历史以及逆向回滚并追加补偿日志保证幂等。

## 脏页淘汰先刷日志与提交仅刷日志实现

::: {.并排 left=55%}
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

`steal_flush_page` 强制在脏数据页覆写磁盘前刷盘关联前像日志以保障可回滚原子性，`commit` 将随机页写转化为紧凑顺序日志追加以提升提交吞吐。

## 原地页更新平衡树与日志结构合并树

![](fig/btree_vs_lsm.svg){width=64%}

- B+ 树凭借常驻内存的高扇出路由页实现单次读盘点查与高效范围扫描，但百字节随机修改也须原地刷回整张 16 KiB 脏页并引发页分裂写放大。
- 日志结构合并树将增改与删除墓碑先写入内存 `MemTable`，冻结后整块顺序刷为不可变 SSTable 并由后台线程分层归并，彻底把随机写转为顺序流。

## 位数组布隆过滤器剪枝空查读放大

::: {.并排 left=55%}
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

```python
    def get(self, key: str) -> str | None:
        """由新到旧依次探测 MemTable 与各层 SSTable，借布隆过滤器跳过不含目标键的文件。"""
        if key in self.memtable:
            return self.memtable[key]
        for lvl_tables in self.levels:
            for tbl in reversed(lvl_tables):
                if not tbl.bloom.might_contain(key):
                    self.bloom_skips += 1
                    continue
                self.sst_probes += 1
                lo, hi = 0, len(tbl.entries) - 1
                while lo <= hi:
                    mid = (lo + hi) // 2
                    mk, mv = tbl.entries[mid]
                    if mk == key:
                        return mv
                    if mk < key:
                        lo = mid + 1
                    else:
                        hi = mid - 1
        return None
```
:::

每个不可变 SSTable 在内存中附带每键约 10 比特的布隆过滤器，发现任一哈希比特为 0 即可断定目标键缺失，以 0.82% 的极低误报率拦截空查读盘。

## 压缩稀疏行双数组与整体同步并行超步
<!-- 大纲 图计算系统 -->

![](fig/csr_bsp_superstep.svg){width=64%}

- 压缩稀疏行利用 `row_ptr` 行偏移数组与 `col_idx` 连续邻居数组消除每条边的指针开销，结合社区局部性重编号大幅改善处理器缓存行命中率。
- 分布式图引擎采用站在单个顶点视角的局部计算接口，按整体同步并行超步依次完成局部状态更新、本地消息预合并浓缩与全局同步屏障推进。

## 幂律超级枢纽图边切分与顶点切分对比

![](fig/edge_vs_vertex_cut.svg){width=64%}

- 自然图服从幂律度分布，传统按顶点分机的边切分使持有百万度超级枢纽的单机独自遍历两百万条边并承受百余万条跨网消息，沦为严重拖尾慢节点。
- 按边分机的顶点切分将枢纽关联边均摊至 16 台机器并行执行 Gather 局部归约，经主从镜像同步把围绕该枢纽的跨机流量压至封顶 30 条标量消息。

## 超步消息聚合与度感知顶点切分实现

::: {.并排 left=55%}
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

超步循环沿 `col_idx` 连续切片累加邻居贡献并在屏障处同步更新状态；度感知顶点切分将边聚簇至低度端点机器，仅拆分高阶枢纽以摊平计算热点。

## 五类核心数据存储与图计算底座选型对照

| 系统范式 | 内存与外存核心布局 | 关键加速与一致性机制 | 典型系统与应用场景 |
|---|---|---|---|
| 行式关系库（OLTP） | 分槽页整行连续存放配 B+ 树 | 代价优化器、MVCC 与 WAL 恢复 | PostgreSQL、MySQL，在线会话账本 |
| 列式分析库（OLAP） | 按列独立连续分块（SoA） | 游程字典压缩、SIMD 向量化批扫 | ClickHouse、Parquet，海量语料统计 |
| 向量数据库（ANN） | IVF-PQ 码本或 HNSW 多层图 | 粗桶剪枝加 ADC 查表、内联位图过滤 | Faiss、Milvus，RAG 语义向量检索 |
| 追加合并键值（LSM） | 内存有序表加多层不可变 SSTable | 后台分层归并压缩、内存布隆过滤器 | RocksDB、TiKV，高吞吐状态存储 |
| 分布式图计算系统 | CSR 平坦双数组加局部性重编号 | BSP 超步预合并、顶点切分 GAS | Pregel、PowerGraph、DGL，图推理 |

应用层结构化状态、高维向量索引与稀疏图拓扑的数据底座确立后，下一小节将转向十万亿词元级离线预训练语料的清洗、去重与配比流水线。
