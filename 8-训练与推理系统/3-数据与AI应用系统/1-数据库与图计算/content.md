# 数据库与图计算

在现代人工智能系统的数据底座中，四类核心负载在物理存储布局与中央处理器（central processing unit，简称 CPU）缓存局部性上面临根本冲突。线上网关处理一笔对话请求时，需按会话主键精确读写并原子更新单条配额记录，要求整行属性连续存放以避免跨页寻址；离线语料团队在百余列、数十亿行的网页元数据宽表上统计词元分布时，单次查询仅访问两三个数值列，若沿用整行连续布局，每条 64 B 缓存行与每张 16 KiB 磁盘页中逾 95% 的带宽都会被无关正文摘要浪费；检索增强生成（retrieval-augmented generation，简称 RAG，在生成回答前先从外部知识库召回相关片段注入上下文）需在上亿条 768 维至 4096 维稠密向量中毫秒级找出语义最近邻，而高维几何特性会使传统空间划分树退化为全表扫描；多跳知识推理还需沿巨型稀疏图逐跳传播，占比不足 0.1% 却连接数百万条边的幂律超级枢纽顶点会同时制造内存随机跳转与跨机通信倾斜。这些截然不同的访问局部性诉求，驱动底层演化出面向事务与分析的关系引擎、高维近似最近邻索引、预写式日志崩溃恢复内核与分布式图计算系统。

## 行式事务存储与列式向量化分析引擎

面向联机事务处理（online transaction processing，简称 OLTP，服务高并发短耗时单键点查与行级增删改的业务负载）的关系数据库（relational database），代表系统包括 PostgreSQL、MySQL 以及第 4.3.5 节至第 4.3.6 节介绍的分布式关系库 Spanner、TiDB 与 Aurora。1970 年 Edgar F. Codd 提出关系模型[^831-codd-1970]，将数据抽象为由行（元组，tuple）与属性列组成的二维表，使应用程序脱离物理磁盘指针，改用声明式的结构化查询语言（structured query language，简称 SQL，仅声明目标结果逻辑条件而不规定物理执行步骤的查询语言）描述读写需求。由于 OLTP 由主键点查与整行增删改主导，关系引擎默认采用行式存储（row-oriented storage），将同一条记录的全部列紧挨打包在 8 KiB 或 16 KiB 分槽数据页内，与第 5.2.6 节的结构体数组（array of structures，简称 AoS，将单个对象全部字段连续存放的内存布局）同构，单次点查或行级修改仅触碰单张数据页。

当负载转向联机分析处理（online analytical processing，简称 OLAP，围绕海量历史记录执行多维过滤与分组聚合的分析负载）时，如第 8.3.2 节语料清洗统计百亿文档的域名分布，宽表常达上百列而单次查询仅读其中两三列，行式页会把上千字节无关列一并读入内存与缓存。列式存储（columnar storage）为此将表按列垂直拆开，令同一列的所有元素在磁盘块与内存中连续排布，对应第 5.2.6 节的数组结构体（structure of arrays，简称 SoA，将同类字段单独抽出组成连续同构数组的布局），代表系统与格式包括 ClickHouse、DuckDB 与 Apache Parquet。两种布局的缓存行利用率差异如下图所示。

![行式分槽数据页将整条元组连续存放以服务单键点查，列式压缩数据块按列独立排布以跳过无关列并驱动单指令多数据流寄存器并行归约。](fig/row_vs_columnar.svg){width=92%}

将声明式 SQL 转化为高效物理算子流水线的核心组件是查询优化器（query optimizer）[^831-selinger-1979]。优化器先执行逻辑关系代数改写，把查询表示为选择算子 $\sigma$（行过滤）、投影算子 $\pi$（截取目标列）与连接算子 $\bowtie$（多表关联）构成的代数树，运用等价规则实施谓词下推（predicate pushdown）与列裁剪（projection pruning），将过滤和列截取压至基表扫描处以尽早削减中间行数。随后的基于代价的优化（cost-based optimization，简称 CBO，依据统计量估算候选执行计划的输入输出与计算代价并择优的机制）利用后台采样的列基数直方图（histogram）测算谓词选择率（selectivity，满足条件的行数占比）。选择率低于 1% 时走二级索引回表远快于全表扫描，选择率升至 40% 时大量随机回表反而不如顺序表扫。面对多表关联，CBO 借动态规划搜索连接次序，并在嵌套循环连接（nested-loop join，小表驱动带索引内表）、哈希连接（hash join，小表建内存哈希表后流式探测大表）与排序归并连接（sort-merge join，两侧输入已按键有序）之间生成最低代价计划。

列式垂直拆解在跳过无关列磁盘读取之外，还带来同构压缩与硬件向量化双重收益。同列数据类型齐一，排序后常有长串重复值；字典编码（dictionary encoding）将重复字符串映射为短整数编号，游程编码（run-length encoding，简称 RLE，把连续相同元素浓缩为数值与连续次数二元组的无损压缩算法）进一步将连续重复值折叠，压缩比常达 3 倍至 10 倍，且算子可直接在压缩态完成过滤计数，如下列函数所示。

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


def rle_filter_count(runs: list[tuple[str, int]], target: str) -> int:
    """直接在游程编码压缩态上统计满足等值谓词的行数而无需解压整列。"""
    return sum(cnt for val, cnt in runs if val == target)
```

在执行层，传统行式引擎采用一次一元组触发 `next()` 虚函数调用的火山迭代器，分支与调用开销高昂。现代列式引擎改用向量化批执行（vectorized execution），每次传递 1024 个至 4096 个连续列元素驻留一级数据缓存，契合第 3.2.6 节的单指令多数据流（single instruction, multiple data，简称 SIMD，单条指令同时对宽向量寄存器内多通道数据执行相同运算的硬件机制），借 AVX-512 或 NEON 指令单周期并行完成过滤与归约。

## 高维语义嵌入与近似最近邻向量索引

在第 8.3.5 节的语义检索中，编码器模型将文本块或图像映射为高维空间 $\mathbb{R}^D$（常见 $D$ 为 768 至 4096）中的稠密嵌入向量（embedding vector，用连续高维实数坐标表征离散对象语义的向量）。语义相近对应更小的欧氏距离（$L_2$）或更大的余弦相似度，检索遂转化为在 $N$ 条向量中找出距离查询向量 $\mathbf{q}$ 最近的前 $K$ 项（Top-$K$），代表向量数据库与检索库包括 Faiss、Milvus、Qdrant 与 pgvector。

当 $N$ 达亿级时，$O(N \cdot D)$ 暴力扫描耗时数百毫秒；而在低维空间高效的精确划分树（如 KD-Tree）进入 $D \ge 100$ 的高维空间后会遭遇维度灾难（curse of dimensionality）。高维超球体体积高度集中于紧贴表面的薄壳，查询球面几乎会同所有超矩形划分盒相交，迫使树搜索回溯近乎全部节点。工业界因此采用近似最近邻（approximate nearest neighbor，简称 ANN，允许极低概率漏检以换取数个数量级加速与内存缩减的索引机制），用前 $K$ 项召回率（$\text{Recall}@K$，返回前 $K$ 项与真实精确前 $K$ 项的交集占比，线上常取 0.90 至 0.99）衡量精度，主流架构分化为倒排文件乘积量化与分层可导航小世界图。

倒排文件乘积量化（inverted file with product quantization，简称 IVF-PQ）[^831-jegou-pq-2011]面向内存受限的超大规模底库，分粗聚类剪枝与子空间码本压缩两步协同运作，如下图所示。

![倒排文件乘积量化先借粗聚类桶剪枝候选集，再将高维向量切分为正交子空间量化为单字节码本编号并依托非对称距离查表快速估距。](fig/ivfpq_quantization.svg){width=94%}

第一步倒排文件（IVF）在建库期用 K-Means 将空间划分为 $C_{\text{list}}$ 个聚类桶，向量归入最近桶质心的倒排表；查询时仅扫描离 $\mathbf{q}$ 最近的 `nprobe` 个桶（$\text{nprobe} \ll C_{\text{list}}$），剪除约 $1 - \text{nprobe} / C_{\text{list}}$ 的候选。第二步乘积量化（PQ）将 $D$ 维向量（或残差向量）均分为 $M$ 段 $D / M$ 维正交子向量，在各子空间独立聚类出含 $K^* = 256$ 个子质心的码本（codebook）。每段子向量被替换为最近子质心的 1 B 无符号编号（$2^8 = 256$），整条向量即压为 $M$ 字节定长码串。在线估距采用非对称距离计算（asymmetric distance computation，简称 ADC，保持查询向量精确浮点而仅量化底库向量以降低误差的估距法），先拿查询子向量与码本质心预算出规模仅 $M \times 256$ 的平方距离表，再对桶内每条候选做 $M$ 次查表加法即可估距，如下列 `search` 方法所示。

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

以一亿条（$N = 10^8$）维度 $D = 768$ 的单精度浮点数（single-precision floating-point，简称 FP32，每维占 4 B）向量库核算，直接驻留原始向量需耗费 $10^8 \times 768 \times 4\ \text{B} = 307.2 \times 10^9\ \text{B} \approx 286.10\ \text{GiB}$ 动态随机存取存储器（dynamic random-access memory，简称 DRAM，断电易失的主存介质），暴力全扫需约 $7.68 \times 10^{10}$ 次乘加。改用粗桶数 $C_{\text{list}} = 16384$、$\text{nprobe} = 32$、子空间数 $M = 48$（子维度 16）、$K^* = 256$ 的 IVF-PQ 后，单条压缩码仅 48 B，一亿条码串共占 $4.8 \times 10^9\ \text{B} \approx 4.47\ \text{GiB}$（连同 8 B 文档编号共约 5.22 GiB），缩减为原始体积的六十四分之一；全局 48 张码本仅占 $48 \times 256 \times 16 \times 4\ \text{B} = 768\ \text{KiB}$，可常驻处理器缓存。均匀分桶期望下，单次查询仅对 $10^8 \times (32 / 16384) \approx 1.95 \times 10^5$ 条候选做 48 步查表加法，计算量下降逾三个数量级；配合固态硬盘按需读取前 100 至 200 条原始向量精确重排，即可兼顾低内存与高召回。

在主存充裕且追求毫秒内 0.98 以上高召回的场景下，工业界普遍采用分层可导航小世界图（hierarchical navigable small world，简称 HNSW）[^831-malkov-hnsw-2018]，其多层路由与底层混合过滤结构如下图所示。

![分层可导航小世界图依托高层稀疏长程边贪心路由逼近目标邻域，抵达底层全量近邻图后结合内联位图核验维护候选队列完成混合过滤精搜。](fig/hnsw_routing.svg){width=92%}

HNSW 将小世界近邻图与概率多层跳表融合，第 0 层包含全部 $N$ 个顶点并维护有界出度（常取 16 至 64）的双向边；新顶点按指数衰减概率抽取最高层号，使高层指数级稀疏并充当跨区域长程边。查询从顶层入口以宽度 1 贪心快跳并逐层下沉，抵达第 0 层后改用宽度为 `efSearch`（$\ge K$）的优先队列做束搜索，线上直接调大 `efSearch` 即可平滑提升召回率，代价是主存须保留向量与每顶点百余字节图边指针。当检索附带权限或时效元数据条件时，先取前 $K$ 项再按条件剔除的后置过滤（post-filtering）在 1% 低选择率下极易把结果删空而引发召回塌缩；先筛合法集合再算距离的前置过滤（pre-filtering）在 30% 高选择率下又会因抠除禁入顶点破坏图连通而退化为数千万条线性扫描。现代向量库因此结合高基数租户物理分区与底层图遍历内联位图（bitmap）核验，允许路由借道禁入桥接顶点维持连通，仅将位图核验合法的顶点推入结果队列。

## 缓冲池预写式日志与三阶段崩溃恢复

单机数据库存储引擎横跨易失性的主存缓冲池（buffer pool，在内存中缓存磁盘页以吸收高频读写的托管区）与按 4 KiB 至 16 KiB 块访问的非易失固态硬盘。一笔业务事务常跨越主表页与多张索引页，块设备无法保证多页原子落盘，中途断电会在盘上留下半截脏态。数据库事务遵循原子性、一致性、隔离性与持久性（atomicity, consistency, isolation, durability，合称 ACID）。其中并发隔离性由读写锁或多版本并发控制（multi-version concurrency control，简称 MVCC，在元组头部维护事务号与历史回滚版本链以提供无锁一致快照读的机制）守卫；未提交修改必可抹除的原子性与提交确认后断电不丢的持久性，则由缓冲池策略与崩溃恢复协议兑现。

缓冲池若要求每次提交都把全部 16 KiB 脏数据页同步随机写盘（Force 策略），事务延迟会受限于磁盘随机写；若禁止未提交大事务的脏页提前换出（No-Steal 策略），有限主存又会被脏页耗尽。主流引擎一致采用性能最优的 Steal 与 No-Force 策略，允许未提交脏页随时换出落盘，且提交时免刷随机脏数据页，依靠预写式日志（write-ahead logging，简称 WAL，规定数据页改动生效或落盘前必先将改动日志顺序追加至持久存储的协议）与 C. Mohan 等确立的语义并发与恢复算法（algorithms for recovery and isolation exploiting semantics，简称 ARIES）[^831-mohan-aries-1992]保证崩溃一致性，如下图所示。

![预写式日志记录页面修改前像与后像，崩溃重启后自模糊检查点出发依次执行正向分析、按序重演历史与逆向追加补偿日志的三阶段幂等恢复。](fig/wal_aries_recovery.svg){width=94%}

WAL 将每次页面修改记为含单调递增日志序列号（log sequence number，简称 LSN）、事务号、页号、修改前旧值（前像）与修改后新值（后像）的记录，每张数据页头同步维护最新修改序号 `pageLSN`。引擎严格遵守两条写序规则。第一条是先写撤销日志规则，未提交脏页经 Steal 换出覆写磁盘前，序号不超过其 `pageLSN` 的含前像日志必先刷盘，确保盘上脏页必有回滚依据；第二条是提交刷日志规则（force-log-at-commit），事务提交时免刷 16 KiB 数据页，仅将含后像直至 `COMMIT` 的日志顺序刷盘（`fsync`）后即确认提交，高并发下借组提交（group commit）将多笔百字节日志合并为单次顺序写，如下列核心方法所示。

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

    def commit(self, txid: str) -> int:
        """No-Force 策略提交时免刷脏数据页，仅将 COMMIT 日志强制刷入磁盘。"""
        lsn = self.next_lsn
        self.next_lsn += 1
        self.wal_buffer.append({"lsn": lsn, "type": "COMMIT", "txid": txid})
        self.flush_wal_up_to(lsn)
        return lsn
```

为截断恢复扫描起点，后台定期写入不阻塞前台读写的模糊检查点（fuzzy checkpoint），将当时活跃事务表（active transaction table，简称 ATT，登记未提交活跃事务）与脏页表（dirty page table，简称 DPT，登记各脏页最早未落盘修改序号 `recLSN`）记入 WAL。崩溃重启后，ARIES 分三阶段恢复。第一阶段分析（Analysis）自最近检查点正向扫至日志尾，定出未见 `COMMIT` 的待回滚未提交事务集与 DPT 最小 `recLSN`。第二阶段重做（Redo）自最小 `recLSN` 正向重演全部历史（repeating history），无论记录归属何事务，只要磁盘页序号小于当前日志序号便补写后像，把盘面精确还原至崩溃前状态。第三阶段撤销（Undo）自日志尾逆向回滚未提交事务前像，每回滚一步即顺序追加一条只做重做、绝不再撤销的补偿日志记录（compensation log record，简称 CLR）；即便恢复途中二次断电，重启重做 CLR 后也会跳过已补偿序号，确保崩溃恢复严格幂等。

## 原地页更新树与日志结构合并树权衡

在磁盘索引组织上，存储引擎分化为读优原地更新的平衡多路查找树（B+ 树）与写优追加合并的日志结构合并树两大架构，读写路径对比如下图所示。

![平衡多路查找树依托常驻内存路由页实现单次读盘点查但承受整页随机改写，日志结构合并树将随机写转为顺序追加并借布隆过滤器剪枝空查。](fig/btree_vs_lsm.svg){width=94%}

PostgreSQL 与 MySQL InnoDB 采用的 B+ 树将有序键值对齐至 8 KiB 或 16 KiB 物理页；内部路由页仅存分隔键与子页号，扇出达 500 至 1200，十亿行表树高仅 3 至 4 层且内部页常驻缓冲池，使点查至多触发 1 次随机读盘，叶子页双向链表则天然适配范围预取。但在高频随机写入下，改写 128 B 记录也须原地刷回整张 16 KiB 脏页并在满页时触发页分裂，产生高昂写放大（write amplification，简称 WA，物理落盘字节数与逻辑有效写入字节数之比），还会叠加第 3 章固态硬盘闪存转换层的块擦除垃圾回收。

1996 年 Patrick O'Neil 等提出的日志结构合并树（log-structured merge-tree，简称 LSM-Tree）[^831-oneil-lsm-1996]（LevelDB、RocksDB、TiKV 采用）将随机增改与删除（删除直接追加带标记的墓碑记录 tombstone）全部转为顺序写。前台写入顺序追加 WAL 后插入内存有序跳表 `MemTable` 即刻返回；`MemTable` 满阈值（如 64 MiB）后冻结并整块顺序刷入磁盘 L0 层，生成不可变的有序字符串表（sorted string table，简称 SSTable）。后台压缩合并线程（compaction）持续归并相邻层键区间重叠的文件，清理旧版本与沉底墓碑。其中分层压缩（leveled compaction）维持 L1 至 $L_k$ 各层内部无重叠且层容量按倍数 $T$（常取 10）递增，严控空间冗余与读探测数；分级压缩（size-tiered compaction）攒齐 $T$ 个同级文件才归并一次，写放大更低但暂态空间与多文件读开销更高。

为化解不存在冷键逐层探测引发的读放大（read amplification，简称 RA，单次逻辑查询触发的磁盘读取次数），LSM-Tree 为每个 SSTable 配备内存稀疏索引与位数组概率结构布隆过滤器（Bloom filter）。布隆过滤器用 $m$ 个比特与 $h$ 个哈希函数表征 $n$ 个键，查询时只要对应 $h$ 位中有任一位为 0 即可断定该键绝不存在（零假阴性）并跳过读盘，如下列 `get` 方法所示。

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

布隆过滤器的碰撞误报率满足 $p \approx (1 - e^{-hn/m})^h$，每键仅配 10 比特（1.25 B）内存即可将误报率压至约 0.82%。以单条记录 128 B、工作集远超缓冲池的随机负载对比 16 KiB 页 B+ 树与 4 层分层 LSM-Tree（L1 至 L4 层比 $T = 10$，L0 含 4 个文件，每键 10 比特布隆过滤器），B+ 树随机改写单条记录并换出单改脏页需写 16384 B 页加约 150 B 日志，随机写放大达 $16534 / 128 \approx 129$ 倍，但点查至多 1 次读盘。分层 LSM-Tree 逐层归并至 L4 的累计写放大约为 20 至 35 倍且全为数兆字节大块顺序流；因约 90% 数据沉淀在 L4，上层旧版本冗余不超过 $1 / (T - 1) \approx 11.1\%$，空间放大（space amplification，简称 SA，磁盘总占用与逻辑有效字节数之比）收敛于 1.11 倍；空键点查核验 4 个 L0 文件与 L1 至 L4 各 1 个候选文件的布隆过滤器，期望误报读盘仅 $8 \times 0.0082 \approx 0.066$ 次，仅宽范围扫描仍需归并多层迭代器。这体现了读开销、更新开销与存储开销权衡（read, update, and memory overhead trade-off，简称 RUM）规律，引擎须按负载读写比针对性取舍。

## 稀疏图紧凑布局与幂律图分布式计算

支撑第 8.3.5 节图检索增强生成（graph-based retrieval-augmented generation，简称 GraphRAG，沿知识图谱关系边执行多跳子图召回与社区摘要的架构）、网页权威度排名（PageRank）、金融环路风控以及图神经网络（graph neural network，简称 GNN，沿图邻接边逐层传播聚合节点特征向量的神经网络）的核心对象，是由顶点集 $V$ 与边集 $E$ 组成的巨型稀疏图 $G = (V, E)$（$|E| \ll |V|^2$）。若用关系表存十亿条边并以 SQL 四次自连接表达四跳探索，中间结果集在去重前会组合膨胀耗尽内存，亟需专用图计算引擎。

大规模自然图受制于两道瓶颈。其一是极低算术强度与失序随机访存，沿边 $(u, v)$ 传递常仅一次乘加，但邻居 $v$ 随机散落在数亿顶点数组各处，读取 `ranks[v]` 频繁触发缓存未命中，搬运 64 B 缓存行却只用其中 4 B 至 8 B 标量。其二是自然图普遍服从幂律度分布（power-law degree distribution），度数 $d$ 近似满足 $P(d) \propto d^{-\alpha}$（$2.0 < \alpha < 2.5$），逾 90% 普通顶点仅有寥寥数边，不足 0.1% 的超级枢纽顶点（super-hubs，如顶流账号或核心概念“人工智能”）却汇集数百万条边，极易引发单核争用与跨机通信倾斜。

单机内存层摒弃充斥指针跳转的邻接链表，改用压缩稀疏行（compressed sparse row，简称 CSR，利用行偏移数组与连续列索引数组无损编码稀疏图的平坦布局），配合集群同步超步模型如下图所示。

![压缩稀疏行利用行偏移数组与连续邻居数组消除链表指针开销，配合整体同步并行超步内的局部计算、消息预合并与全局屏障驱动迭代收敛。](fig/csr_bsp_superstep.svg){width=94%}

CSR 仅用长度 $|V| + 1$ 的偏移数组 `row_ptr` 与长度 $|E|$ 的连续邻居数组 `col_idx` 编码全图，顶点 $u$ 的出边邻居即连续切片 `col_idx[row_ptr[u] : row_ptr[u + 1]]`，既省去指针开销又适配硬件顺序预取；配合广度优先或社区聚类局部性重编号（locality reordering）将相邻顶点映射为连续编号，可显著提升顶点状态数组的缓存行复用率。扩展至多机集群后，Google Pregel[^831-malewicz-pregel-2010]（开源对应 Apache Giraph 与 Spark GraphX）确立了“以顶点为中心”（vertex-centric，站在单个顶点局部视角编写收发消息与状态更新逻辑）接口，依托整体同步并行（bulk synchronous parallel，简称 BSP，由全局同步屏障隔开离散超步的并行执行模型）迭代推进。每个超步（superstep）内，活跃顶点并行执行 `compute` 更新状态并沿出边发消息，收敛后投票休眠；发送端借本地消息预合并器（combiner）把发往同一远端顶点的满足交换结合律的消息浓缩为单条标量，超步末尾经全局同步屏障收齐消息后迈入下一超步，如下列 `bsp_pagerank` 函数所示。

```python
def bsp_pagerank(graph: CSRGraph, damping: float = 0.85, supersteps: int = 25) -> list[float]:
    """在 CSR 图上按 BSP 超步模型执行带本地消息预合并的迭代 PageRank 计算。"""
    n = graph.num_vertices
    ranks = [1.0 / n] * n
    base = (1.0 - damping) / n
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
    return ranks
```

Pregel 默认采用按顶点分机的边切分（edge-cut），在幂律图上既随机切断约 $1 - 1 / P$ 的跨机边，又令持有百万度超级枢纽的单机独自遍历数百万边并收发海量消息，沦为每道屏障前的拖尾慢节点。PowerGraph 为此提出按边分机的顶点切分（vertex-cut）与收集、应用与分发（gather-apply-scatter，简称 GAS，将枢纽计算拆为沿边并行归约、主顶点更新与沿边分发三拍的模型）[^831-gonzalez-powergraph-2012]，两者对比如下图所示。

![传统边切分令百万度超级枢纽所在节点独自承担扫边与跨网通信热点，顶点切分将边均摊至各机并借主从镜像三步归约将通信压至标量级。](fig/edge_vs_vertex_cut.svg){width=94%}

顶点切分将全图的边均衡（或按低度端点亲和度聚簇）派往 $P$ 台机器，仅让高阶超级枢纽跨机设一个主顶点（master）与至多 $P - 1$ 个轻量镜像副本（mirror）。GAS 第一拍 Gather 由各机并行归约本地 $1 / P$ 入边并仅向主顶点发 1 条标量，第二拍 Apply 由主顶点汇总更新状态后广播回镜像，第三拍 Scatter 由各机并行触发本地出边。以入度与出度均为 1000000（共两百万条边）的超级枢纽在 $P = 16$ 台节点集群单轮迭代核算，随机边切分下持有该枢纽的节点须独自处理两百万条边，无跨源合并时产生约 $2000000 \times (15 / 16) = 1875000$ 条跨机边消息；改用均衡顶点切分与 GAS 后，每机仅并行扫描 $2000000 / 16 = 125000$ 条本地边，单机峰值降至十六分之一，15 台镜像在 Gather 与 Apply 各收发 1 条标量，围绕该枢纽的跨机通信总量封顶仅为 $2 \times (16 - 1) = 30$ 条标量消息。

演进至图神经网络（GNN）后，每顶点携带 128 维至 1024 维稠密特征（占 512 B 至 4 KiB），还需在图形处理器（graphics processing unit，简称 GPU，具备高带宽显存与数千流处理器的加速芯片）上执行矩阵乘与反向传播。数千万边的中小图可在显存内做全图训练，调用第 7.4 节的稀疏矩阵乘稠密矩阵（sparse-dense matrix multiplication，简称 SpMM，以 CSR 邻接矩阵左乘稠密特征矩阵的算子）推进每层；但在十亿级幂律大图上，全图激活值远超显存容量，且三跳全展开触碰百万度枢纽便会拉入近乎全图而引发邻居爆炸（neighbor explosion）。PyTorch Geometric 与 Deep Graph Library（简称 DGL）因而采用小批量固定扇出邻居采样（mini-batch neighbor sampling），每跳仅采样固定上限个邻居（如 15 与 10）将显存峰值约束在常数预算内；针对随之转移到 CPU 侧采样与跨高速串行计算机扩展总线（peripheral component interconnect express，简称 PCIe，连接主机内存与外部加速卡的高速互连总线）搬运离散特征上的瓶颈，系统进一步结合统一虚拟寻址零拷贝与显存静态缓存高频枢纽特征（以不足 10% 显存拦截逾 70% 跨总线拉取），实现大图与硬件加速栈的高效协同。

五类核心数据存储与图计算底座的工程分工汇总如下表。确立了应用层结构化状态、向量索引与图拓扑的数据底座之后，第 8.3.2 节将踏入大模型离线的语料入口，剖析十万亿词元级预训练数据的清洗、去重与配比流水线。

| 系统范式 | 内存与外存核心布局 | 关键加速与一致性机制 | 读写与通信代价特征 | 典型系统与应用场景 |
|---|---|---|---|---|
| 行式关系库（OLTP） | 分槽页整行连续存放（AoS）配 B+ 树 | 关系代数下推、CBO 代价优化、MVCC 与 WAL | 点查至多 1 次读盘，随机改页写放大高 | PostgreSQL、MySQL，在线会话与权限账本 |
| 列式分析库（OLAP） | 按列独立连续分块（SoA） | 游程与字典压缩、一级缓存 SIMD 批执行 | 精准跳过无关列，高吞吐聚合但单行改写慢 | ClickHouse、DuckDB、Parquet，海量语料统计 |
| 向量数据库（ANN） | IVF-PQ 子空间码本或 HNSW 多层近邻图 | 粗桶剪枝加 ADC 查表、跳表路由与位图过滤 | 用微幅可控召回折损换取百至千倍检索提速 | Faiss、Milvus、Qdrant，RAG 语义向量召回 |
| 追加合并键值（LSM） | 内存有序表加多层不可变 SSTable | 后台分层或分级归并压缩、内存布隆过滤器 | 随机写全转顺序写，布隆内存剪枝空查读放大 | RocksDB、TiKV，高吞吐状态与向量元数据 |
| 分布式图计算系统 | CSR 平坦双数组加局部性重编号 | BSP 超步消息预合并、顶点切分 GAS、邻居采样 | 枢纽镜像将跨机通信压至 $O(P)$，采样抑爆炸 | Pregel、PowerGraph、DGL，GraphRAG 与 GNN |

## 参考来源

| 来源类型 | 课程、专著或文献名称 | 关联核心知识点 |
|---|---|---|
| 大学公开课 | 卡内基梅隆大学 CMU 15-445/645《Database Systems》（Andy Pavlo 主讲，2023 年秋与 2024 年秋）第 3 至 8 讲、第 11 至 14 讲与第 19 至 20 讲 | 行式与列式存储布局、B+ 树与 LSM-Tree 引擎、缓冲池管理、向量化执行、基于代价的查询优化器及 ARIES 恢复协议 |
| 经典教材 | Abraham Silberschatz、Henry F. Korth 与 S. Sudarshan，《Database System Concepts》（第 7 版，McGraw-Hill，2019 年）第 12 至 16 章与第 19 章 | 磁盘多路平衡索引、关系代数等价改写、多表连接算法代价模型与预写式日志恢复系统 |
| 奠基论文 | Edgar F. Codd，A Relational Model of Data for Large Shared Data Banks，《Communications of the ACM》，1970 年 | 关系数据模型、二维关系表抽象与声明式集合查询理论根基 |
| 奠基论文 | Patricia G. Selinger 等，Access Path Selection in a Relational Database Management System，《ACM SIGMOD》，1979 年 | IBM System R 基数直方图选择率估算与动态规划多表连接次序优化器 |
| 核心论文 | C. Mohan 等，ARIES: A Transaction Recovery Method Supporting Fine-Granularity Locking and Partial Rollbacks Using Write-Ahead Logging，《ACM TODS》，1992 年 | Steal 与 No-Force 缓冲池预写式日志、`pageLSN` 追踪、模糊检查点及带补偿日志的三阶段幂等恢复 |
| 核心论文 | Patrick O'Neil 等，The Log-Structured Merge-Tree (LSM-Tree)，《Acta Informatica》，1996 年；Manos Athanassoulis 等，Designing Access Methods: The RUM Conjecture，《EDBT》，2016 年 | 内存有序表加后台多层归并架构，以及读开销、更新开销与存储开销三元权衡规律 |
| 核心论文 | Hervé Jégou、Matthijs Douze 与 Cordelia Schmid，Product Quantization for Nearest Neighbor Search，《IEEE TPAMI》，2011 年 | 倒排文件粗聚类剪枝、正交子空间码本乘积量化与非对称距离查表（ADC） |
| 核心论文 | Yu. A. Malkov 与 D. A. Yashunin，Efficient and Robust Approximate Nearest Neighbor Search Using Hierarchical Navigable Small World Graphs，《IEEE TPAMI》，2018 年 | 概率跳表指数衰减分层长程路由与有界度数小世界近邻图检索 |
| 核心论文 | Grzegorz Malewicz 等，Pregel: A System for Large-Scale Graph Processing，《ACM SIGMOD》，2010 年 | 以顶点为中心的局部消息编程接口与整体同步并行（BSP）超步屏障迭代模型 |
| 核心论文 | Joseph E. Gonzalez 等，PowerGraph: Distributed Graph-Parallel Computation on Natural Graphs，《USENIX OSDI》，2012 年；William L. Hamilton 等，Inductive Representation Learning on Large Graphs，《NeurIPS》，2017 年 | 幂律自然图按边分机的顶点切分、主从镜像 GAS 三步分解以及图神经网络固定扇出邻居采样 |

[^831-codd-1970]: Edgar F. Codd 于 1970 年在《Communications of the ACM》发表《A Relational Model of Data for Large Shared Data Banks》，确立了以二维关系表与声明式集合运算替代底层物理磁盘指针导航的关系数据库理论根基。

[^831-selinger-1979]: Patricia G. Selinger 等在 1979 年《ACM SIGMOD》发表《Access Path Selection in a Relational Database Management System》，在 IBM System R 中奠定了利用列基数直方图估算选择率并用动态规划搜索多表连接顺序的基于代价优化器范式。

[^831-jegou-pq-2011]: Hervé Jégou、Matthijs Douze 与 Cordelia Schmid 于 2011 年在《IEEE TPAMI》发表《Product Quantization for Nearest Neighbor Search》，系统提出了正交子空间码本乘积量化、非对称距离查表计算（ADC）及结合粗聚类的 IVF-PQ 大规模向量检索架构，成为现代向量检索库 Faiss 的核心基石。

[^831-malkov-hnsw-2018]: Yu. A. Malkov 与 D. A. Yashunin 于 2018 年在《IEEE TPAMI》发表《Efficient and Robust Approximate Nearest Neighbor Search Using Hierarchical Navigable Small World Graphs》，将跳表式指数衰减分层长程路由与有界度数近邻图结合，成为当前高召回内存向量检索的工业事实标准。

[^831-mohan-aries-1992]: C. Mohan、Don Haderle、Bruce Lindsay、Hamid Pirahesh 与 Peter Schwarz 于 1992 年在《ACM TODS》发表长文《ARIES: A Transaction Recovery Method Supporting Fine-Granularity Locking and Partial Rollbacks Using Write-Ahead Logging》，确立了现代关系与键值存储引擎通用的 `pageLSN` 跟踪、模糊检查点、正向重演历史及带补偿日志（CLR）撤销恢复算法。

[^831-oneil-lsm-1996]: Patrick O'Neil 等在 1996 年《Acta Informatica》发表《The Log-Structured Merge-Tree (LSM-Tree)》，提出利用内存有序表承接随机更新并在后台滚动归并磁盘不可变有序组件，奠定了 Bigtable、LevelDB 与 RocksDB 等现代写优存储引擎的共同原型。

[^831-malewicz-pregel-2010]: Grzegorz Malewicz 等在 2010 年《ACM SIGMOD》发表《Pregel: A System for Large-Scale Graph Processing》，将整体同步并行（BSP）超步屏障与站在单个顶点接收和发送消息的编程接口结合，开创了分布式迭代图计算系统的先河。

[^831-gonzalez-powergraph-2012]: Joseph E. Gonzalez 等在 2012 年《USENIX OSDI》发表《PowerGraph: Distributed Graph-Parallel Computation on Natural Graphs》，定量揭示了真实自然图幂律度分布对传统边切分的破坏，并提出按边均衡分机、跨机镜像复制超级枢纽顶点的顶点切分与 Gather-Apply-Scatter 三阶段抽象。
