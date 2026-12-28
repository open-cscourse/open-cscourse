# 数据库与图计算

经过第 8.1 节大规模并行训练与第 8.2 节高性能推理部署之后，训练完毕的大语言模型在数学上成为一个参数固定的函数。该函数对外界知识的感知完全取决于两处数据入口，一处是离线阶段塑造底层参数知识的十万亿词元级训练语料流水线（第 8.3.2 节与第 8.3.3 节），另一处是在线运行阶段提供实时事实依据的上下文窗口、外部知识检索与工具状态（第 8.3.5 节与第 8.3.6 节）。两处入口背后都必须托管并高速查询海量持久化数据。离线语料工程需要反复扫描数十太字节（Terabyte，简称 TB）的文档元数据表以统计质量与领域配比，线上智能体应用需要毫秒级读写用户会话、权限账本与工具调用状态，检索增强生成（Retrieval-Augmented Generation，简称 RAG，第 8.3.5 节）需要在上亿条数千维稠密语义嵌入向量中即时召回最相近的文本块，复杂多跳推理还需要顺着实体关联边在巨型稀疏图上逐跳传播聚合。这些系统的外部接口形态各异，底层却在回答同一个核心命题，即按什么方式向数据提问，就应当在内存与非易失外存上按什么方式组织数据、维护崩溃一致性并调度并行计算。

为便于初学者建立清晰坐标，本小节预先明确三点约定。第一，运行数据库内核、向量索引或图计算进程的通用服务器统称为中央处理器（Central Processing Unit，简称 CPU）主机；内存页、闪存块与缓存容量采用基于 $2^{10}$ 的二进制前缀（如 `4 KiB`、`16 KiB`、`64 MiB` 与 `1 GiB`），数据集规模与整盘标称容量引述采用十进制前缀。第二，单机持久化承接第 3 章“磁盘与闪存存储”小节 NAND 闪存“页读写、块擦除、禁原地覆写”的物理约束与第 4.1 节“崩溃一致性”小节的落盘模型，多版本隔离与跨机扩展则与第 4.3.3 节至第 4.3.7 节前后呼应。第三，配套仓库路径 `code/db_graph_sim.py` 提供了纯 Python 标准库编写的教学示意代码，覆盖列式游程压缩扫描、倒排乘积量化向量检索与混合过滤、预写式日志与三阶段幂等崩溃恢复、带布隆过滤器的日志结构合并树以及压缩稀疏行图计算与顶点切分对比，全部机制均可经 `code/test.py` 直接运行核验。全节按从上层数据布局与检索索引、到底层崩溃恢复与磁盘引擎、再到跨机大规模图计算的脉络展开，逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕大模型离线语料入口与在线检索应用入口背后的海量数据持久化与检索需求，依次剖析面向事务点查、列式统计分析与高维语义近邻检索的三类应用数据库索引，剖析内存缓冲池与非易失闪存之间的预写式日志崩溃恢复协议及 B+ 树对比 LSM-Tree 存储引擎权衡，最后剖析应对幂律度分布与随机访存瓶颈的稀疏图存储布局、整体同步并行超步模型与顶点切分架构。](fig/roadmap.svg){width=95%}

全节第一部分将从工作负载的提问方式出发，系统对比三类核心应用数据库，包括面向高并发行级事务的在线事务处理关系库与声明式查询优化器、面向海量语料与特征聚合扫描的在线分析处理列式存储与向量化批执行引擎，以及面向语义相似度搜索的向量数据库与近似最近邻索引，阐明高维维度灾难的成因，定量推导倒排文件乘积量化的内存压缩比与分层可导航小世界图的贪心路由权衡，并分析结合结构化元数据的混合过滤策略。

第二部分将深入单机数据库存储引擎内核，解答易失内存缓冲池与非易失固态硬盘之间如何兼顾读写吞吐与断电原子持久性，拆解允许未提交脏页换出且提交免刷数据页策略下的两条预写式日志写序铁律，推演分析、重做、撤销三阶段崩溃恢复闭环与模糊检查点截断机制，并定量对比读优原地页更新的 B+ 树与写优追加合并的日志结构合并树在读放大、写放大与空间放大间的三元取舍。

第三部分将转向表达实体关联拓扑的图计算系统，指出大规模自然图在幂律度分布超级枢纽顶点与跨内存随机指针追逐下的双重瓶颈，详解消除指针开销的压缩稀疏行紧凑布局与局部性重编号，剖析以顶点为中心的整体同步并行超步消息模型，阐明将跨机切边转化为枢纽镜像聚合的顶点切分与收集-应用-分发分解原理，最后讨论图神经网络在全图训练与小批量邻居采样间的系统权衡。

读完本小节，读者应当能够依据点查更新、宽表列聚合与高维近邻搜索三类负载选定行式、列式或近似最近邻向量存储方案，核算倒排乘积量化内存占用并说明分层小世界图参数及元数据混合过滤的影响；能够阐明预写式日志两条铁律与三阶段幂等崩溃恢复流程，定量对比 B+ 树与日志结构合并树及布隆过滤器的读写放大特征；能够解释幂律图局部性缺失与负载倾斜的根源，利用压缩稀疏行表示稀疏图，并定量对比边切分与顶点切分在超级枢纽图上的通信开销及图神经网络邻居采样瓶颈（正文末尾附有简明参考解答，供学完对照自检）。

## 应用数据存储与数据库

在互联网服务与人工智能应用栈中，数据面临三类截然不同的提问模式。在线网关每处理一笔对话请求，都要按会话主键精确读取几行上下文记录并在扣减配额后立即写回；离线数据团队统计百亿篇网页语料的词元长度分布与语种占比时，仅扫描百余列宽表中的两三列；第 8.3.5 节检索增强生成模块收到用户提问时，则要在上亿条 `768` 维至 `4096` 维浮点向量中找出语义距离最近的前十个片段。单一物理布局无法同时在三种提问方式下均达最优，现代数据底座遂分化为在线事务处理关系库、在线分析处理列式引擎与高维向量数据库三条路线，结构对比如下图所示。

![行式在线事务处理、列式在线分析处理与两类主流近似最近邻向量索引的结构对比。左栏对比按整行连续存放的 OLTP 行式数据页与按列独立存放并实施游程字典压缩及 SIMD 批扫描的 OLAP 列式数据块；中栏展示 IVF-PQ 先经粗聚类桶剪枝搜索范围、再将高维向量切分为正交子空间量化为 1 字节码本索引并借非对称查表快速估距的流程；右栏展示 HNSW 依托概率跳表分层长程边快速路由至目标邻域、再于底层稠密近邻图维护候选队列精搜的架构。](fig/oltp_olap_vector.svg){width=95%}

第一类是面向在线事务处理（Online Transaction Processing，简称 OLTP）的关系数据库（Relational Database），代表系统包括 PostgreSQL、MySQL 以及第 4.3.5 节与第 4.3.6 节的分布式关系库 Spanner、TiDB 与 Aurora。1970 年 Edgar F. Codd 提出关系模型[^831-codd-1970]，将数据组织为由行（元组，Tuple）和属性列构成的二维表，使应用程序脱离底层磁盘指针，改用声明式的结构化查询语言（Structured Query Language，简称 SQL）描述逻辑结果条件。由于 OLTP 由高并发单键点查及整行增删改主导，关系库默认采用行式存储（Row-Oriented Storage），将同一条记录的所有列紧挨着打包在 `8 KiB` 或 `16 KiB` 分槽数据页内，与第 5.2.6 节的结构体数组（Array of Structures，简称 AoS）布局同构，单次点查或行更新仅触碰单张数据页。

声明式 SQL 只指定所需数据的逻辑条件而不规定物理执行步骤，将其翻译为高效执行计划的核心组件是查询优化器（Query Optimizer）[^831-selinger-1979]。SQL 语句依次经历逻辑关系代数改写与基于代价的物理优化两步。在逻辑改写阶段，优化器将查询表示为选择算子 $\sigma$（行过滤）、投影算子 $\pi$（取目标列）与连接算子 $\bowtie$（多表关联）组成的关系代数树，利用等价律实施谓词下推（Predicate Pushdown）与列裁剪（Projection Pruning），把过滤与投影压到连接之前的基表扫描处尽早执行以缩减中间结果行数。在基于代价的优化（Cost-Based Optimization，简称 CBO）阶段，优化器依据后台采样的列基数直方图（Histogram）估算谓词选择率（Selectivity，满足条件的行数占比）并为候选物理路径计价。当选择率低于 `1%` 时，走二级索引回表远快于全表扫描；当选择率高达 `40%` 时，大量随机回表反而不如直接全表顺序读。面对多表连接，CBO 借动态规划搜索连接次序，并在嵌套循环连接（Nested-Loop Join，适合小表驱动带索引内表）、哈希连接（Hash Join，对小表建内存哈希表后流式探测大表）与排序归并连接（Sort-Merge Join，适合已按键有序的大表）之间择优拍板。

第二类是面向在线分析处理（Online Analytical Processing，简称 OLAP）的列式存储引擎，代表系统与文件格式包括 ClickHouse、DuckDB 以及预训练语料工程广泛采用的 Apache Parquet。在大模型语料清洗（第 8.3.2 节）或线上评测监控（第 8.3.4 节）中，元数据表常宽达上百列、深达数十亿行，而单次统计查询仅读取 `domain` 与 `token_count` 两列做分组求和。若沿用行式页，为取每行十余字节的目标列就必须把上千字节的正文摘要与抓取头一并读入内存与处理器缓存，逾 `95%` 的带宽被无关列浪费。

列式存储（Columnar Storage）把表按列垂直拆开，让同一列的所有行值在磁盘块与内存中连续紧凑排布，对应第 5.2.6 节的数组结构体（Structure of Arrays，简称 SoA）布局，带来三重协同收益。其一是精准输入输出裁剪，查询仅读取涉及的列块，无关列实现零磁盘读取。其二是同构类型的极高压缩率与压缩态直接执行；同列数值类型齐一且排序后常有长串重复值，引擎可施加游程编码（Run-Length Encoding，简称 RLE，将连续 `50` 个 `"web"` 记为 `("web", 50)`）、字典编码（Dictionary Encoding，把重复字符串映射为短整数编号）及差值位打包，将体积压缩 `3` 至 `10` 倍，并能像 `code/db_graph_sim.py` 中的 `rle_filter_count` 那样直接在压缩态完成过滤计数。其三是贴合第 3.2.6 节单指令多数据流（Single Instruction, Multiple Data，简称 SIMD）硬件的向量化批执行（Vectorized Execution），摒弃传统一次一元组频繁触发虚函数调用的火山迭代器，改为每次传递 `1024` 至 `4096` 个连续列元素驻留一级数据缓存，交由 `AVX-512` 或 `NEON` 宽向量指令单周期并行归约。

第三类是面向语义相似度搜索的向量数据库（Vector Database）与近似最近邻索引库，代表系统包括 Faiss、Milvus、Qdrant 及 `pgvector`。编码器模型将文本块或图像映射为高维空间 $\mathbb{R}^D$（常见 $D$ 为 `768` 至 `4096`）中的稠密嵌入向量（Embedding Vector），语义相近对应更小的欧氏距离（$L_2$）或更大的余弦相似度，语义检索遂转化为在 $N$ 条向量中寻找距离查询向量 $\mathbf{q}$ 最近的前 $K$ 个邻居（Top-$K$）。

当 $N$ 达亿级时，$O(N \cdot D)$ 暴力扫描耗时数百毫秒以上；而在三维以下高效的精确空间划分树（如 KD-Tree）进入 $D \ge 100$ 的高维空间后会因维度灾难（Curse of Dimensionality）彻底退化。高维超球体的体积高度集中在紧贴表面的薄壳上，查询球面几乎会与每一个超矩形划分盒相交，迫使树搜索回溯近乎全部节点。工业界因而转向近似最近邻（Approximate Nearest Neighbor，简称 ANN）索引，允许极微小的漏检，用略低于 `1.0` 的召回率（`Recall@K`，返回前 $K$ 项与真实精确前 $K$ 项的交集占比，线上常取 `0.90` 至 `0.99`）换取两至三个数量级的提速与内存缩减，主流架构为倒排文件乘积量化与分层可导航小世界图。

倒排文件乘积量化（Inverted File with Product Quantization，简称 IVF-PQ）[^831-jegou-pq-2011]针对内存受限的超大规模向量库，分粗聚类剪枝与子空间码本有损压缩两步运作（见前图中栏）。第一步倒排文件（IVF）在建库期用 K-Means 将空间划分为 $C_{\text{list}}$ 个聚类桶，向量归入最近桶质心的倒排表；查询时仅扫描离 $\mathbf{q}$ 最近的 `nprobe` 个桶（$\text{nprobe} \ll C_{\text{list}}$），剪除约 $1 - \text{nprobe}/C_{\text{list}}$ 的候选。第二步乘积量化（PQ）将每条 $D$ 维向量（或减去粗质心后的残差向量）均分为 $M$ 段互不重叠的 $D/M$ 维正交子向量，在每个子空间独立聚类出含 $K^* = 256$ 个子质心的码本（Codebook）。每段子向量被替换为最近子质心的 `1` 字节无符号编号（$2^8 = 256$），整条向量即压缩为 $M$ 字节紧凑码串。查询期采用非对称距离计算（Asymmetric Distance Computation，简称 ADC），先用精确查询子向量与各码本质心预算出规模仅 $M \times 256$ 的平方距离表，随后对桶内每个候选仅做 $M$ 次一维查表加法即可估距，如下方取自 `code/db_graph_sim.py` 的代码所示。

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

此处选取一亿条（$N = 10^8$）维度 $D = 768$ 的单精度浮点（`FP32`，每维 `4 B`）嵌入向量的内存容量与单次查询计算量核算作为示例。之所以选择该规模与维度参数，是因为它代表了亿级知识库检索增强服务在单机内存做容量规划的典型分水岭。直接驻留原始向量需耗费 $10^8 \times 768 \times 4\ \text{B} = 307.2 \times 10^9\ \text{B} \approx 286.10\ \text{GiB}$ 主存，暴力全扫需约 $7.68 \times 10^{10}$ 次乘加。改用粗桶数 $C_{\text{list}} = 16384$、探测桶数 $\text{nprobe} = 32$、子空间数 $M = 48$（子维度 `16`）、码本质心数 $K^* = 256$ 的 IVF-PQ 后，单条压缩码仅 `48 B`，一亿条压缩码共占 $4.8 \times 10^9\ \text{B} \approx 4.47\ \text{GiB}$（连同每条 `8 B` 文档编号共约 `5.22 GiB`），仅为原始浮点体积的六十四分之一；全局 $48$ 张码本表仅占 $48 \times 256 \times 16 \times 4\ \text{B} = 768\ \text{KiB}$，可常驻处理器缓存。均匀分桶期望下，单次查询仅对 $10^8 \times (32 / 16384) \approx 1.95 \times 10^5$ 条候选做每次 `48` 步查表加法，计算量下降逾三个数量级；工程上常将原始向量置于 NVMe 固态硬盘，对初筛前 `100` 至 `200` 条候选做精确重排以兼顾低内存与高召回。

在内存充裕且追求毫秒内 `0.98` 以上高召回的场景下，工业界普遍采用分层可导航小世界图（Hierarchical Navigable Small World，简称 HNSW）[^831-malkov-hnsw-2018]（见前图右栏）。HNSW 将小世界近邻图与概率多层跳表融合，最底层第 `0` 层包含全部 $N$ 个顶点，每顶点保留有界数量（度数参数 `M`，常取 `16` 至 `64`）的双向边；新顶点按指数衰减概率随机抽取最高晋升层号，使高层顶点指数级稀疏，充当跨区域长程高速公路。查询从顶层入口点出发，在高层采取宽度为 `1` 的纯贪心快跳逼近目标邻域并逐层下落，抵达第 `0` 层后改用宽度为 `efSearch`（$\ge K$）的动态候选优先队列做束搜索。运行期无需重建图，调大 `efSearch` 即可平滑增加距离计算次数以换取更高召回，代价是内存需保留原始或半精度向量及每顶点约 $M \times 8$ 字节的图边指针。

当向量检索附带结构化权限或时间过滤条件时，系统还面临混合过滤（Hybrid Filtering）挑战。先跑 ANN 取前 $K$ 项再按条件剔除的后置过滤（Post-Filtering）在合法文档仅占 `1%` 的低选择率下极易把初筛结果删空而酿成召回塌缩（见 `code/test.py` 实测）；先筛出合法集合再逐一算距离的前置过滤（Pre-Filtering）在合法文档占 `30%`（数千万条）的高选择率下，又会因静态 HNSW 图扣掉禁入顶点后碎裂断连而退化为线性扫描。现代向量库因而采取按高基数租户物理分区与底层图遍历内联位图（Bitmap）核验相结合的融合过滤，允许路由借道不满足条件的桥接顶点维持连通，仅将合法顶点纳入结果队列。

## 崩溃一致性与存储引擎

单机数据库存储引擎位于易失性的动态随机存取内存缓冲池（Buffer Pool）与按 `4 KiB` 至 `16 KiB` 块访问的非易失固态硬盘之间。一笔业务事务常跨越主表页与多张索引页；正如第 4.1 节“崩溃一致性”小节所示，块设备不保证多页原子落盘，中途断电会在盘上留下半截脏态。在单机 ACID 契约中，并发隔离性（Isolation）由读写锁或与第 4.3.5 节呼应的单机多版本并发控制（Multi-Version Concurrency Control，简称 MVCC，在元组头部维护事务号与历史回滚版本链以提供无锁一致快照读）守卫；而未提交修改必可彻底抹除的原子性（Atomicity）与提交返回后断电绝不丢数据的持久性（Durability），则由缓冲池策略与预写式日志共同兑现。

缓冲池设计需要化解一对吞吐与容量的矛盾。若要求每次提交都把散布各处的 `16 KiB` 脏数据页同步随机写盘（`Force` 策略），内存事务吞吐会被磁盘随机写拖垮；若长事务修改百万行迟迟未提交而禁止缓冲池将其脏页换出（`No-Steal` 策略），有限内存又会被撑爆。主流引擎一致采用性能最优的 `Steal / No-Force` 策略，即允许未提交脏页随时换出落盘，且提交时免于立即刷写脏数据页。为化解 `Steal` 对原子性的威胁与 `No-Force` 对持久性的威胁，引擎引入预写式日志（Write-Ahead Logging，简称 WAL）与 C. Mohan 等确立的 ARIES 恢复协议（Algorithms for Recovery and Isolation Exploiting Semantics）[^831-mohan-aries-1992]，如下图所示。

![Steal/No-Force 缓冲池预写式日志铁律、ARIES 三阶段崩溃恢复时间轴以及 B+ 树对比 LSM-Tree 磁盘存储引擎图。上半部展示两条 WAL 写序不变量以及从模糊检查点出发依次执行分析、正向重做历史与逆向带补偿日志撤销的三阶段恢复轨迹；下半部左栏展示 B+ 树依托内存内部路由页实现单次读盘点查但承受 16 KiB 整页原地随机改写与分裂的架构，右栏展示 LSM-Tree 将随机写转化为 WAL 加内存有序表再整块顺序刷入多层不可变 SSTable、后台归并压缩并借内存布隆过滤器剪枝空查的架构。](fig/wal_btree_lsm.svg){width=95%}

WAL 将每次页面修改记为含单调递增日志序列号（Log Sequence Number，简称 LSN）、事务号、页号、修改前旧值（前像）与修改后新值（后像）的紧凑记录，每张数据页头同步维护最新修改序号 `pageLSN`。`Steal / No-Force` 引擎严格执行两条落盘先后铁律（配套实现见 `code/db_graph_sim.py` 中的 `WALStorageEngine`）。第一条是先写撤销日志铁律，未提交脏页被 `Steal` 换出落盘前，序号不超过其 `pageLSN` 的含前像日志必先刷入磁盘 WAL，确保盘上脏页必有回滚依据；第二条是提交刷日志铁律（`Force-Log-at-Commit`），唯有含后像的日志直至 `COMMIT` 记录顺序刷盘（`fsync`）后才向客户端确认提交，并发事务可通过组提交（Group Commit）将多条百字节日志合并为一次磁盘顺序写，把 `16 KiB` 脏页留待后台异步合并刷盘。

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

为截断恢复扫描起点，引擎后台定期写入无需停顿前台读写的模糊检查点（Fuzzy Checkpoint），把当时活跃事务表（Active Transaction Table，简称 ATT）与缓冲池脏页表（Dirty Page Table，简称 DPT，记录各脏页最早未落盘修改序号 `recLSN`）记入 WAL。崩溃重启后，ARIES 按三阶段闭环恢复（见前图右上角）。第一阶段分析（Analysis）自最近检查点正向扫至日志尾，敲定未见 `COMMIT` 的待回滚输家事务集与 DPT 最小 `recLSN`。第二阶段重做（Redo）自最小 `recLSN` 正向扫描重演全部历史（Repeating History），无论记录属于赢家或输家，只要盘面 `pageLSN` 小于日志 `LSN` 便补做写入，将盘面精确推进至崩溃前状态。第三阶段撤销（Undo）自日志尾逆向回滚所有输家事务的前像，每回滚一步即顺序追加一条只做重做绝不再被撤销的补偿日志记录（Compensation Log Record，简称 CLR）；即便恢复途中二次断电，再次重启时也会跳过已补偿记录，确保崩溃恢复严格幂等。

在磁盘数据组织上，存储引擎分化为读优原地更新的 B+ 树与写优追加合并的日志结构合并树两大架构（见前图下半部）。B+ 树（PostgreSQL、MySQL InnoDB 采用）将键值组织为对齐 `8 KiB` 或 `16 KiB` 物理页的多路平衡树；内部路由页仅存分隔键与页指针，扇出高达 `500` 至 `1200`，十亿行表树高仅 `3` 至 `4` 层且内部页常驻内存，使点查至多只需 `1` 次随机读盘，叶子页双向链表则天然适配范围扫描。但在高频随机写入下，改写百字节记录也须原地刷回整张 `16 KiB` 脏页并在满页时触发页分裂，造成显著的写放大（Write Amplification，简称 WA，物理落盘字节数与逻辑有效写入字节数之比），还会与第 3 章“磁盘与闪存存储”小节中闪存转换层的块垃圾回收叠加。

1996 年 Patrick O'Neil 等提出的日志结构合并树（Log-Structured Merge-Tree，简称 LSM-Tree）[^831-oneil-lsm-1996]（LevelDB、RocksDB、TiKV 采用）将随机增改删彻底转化为顺序写。前台写入或删除（删除无需定位磁盘旧记录抹除，直接追加一条带删除标记的墓碑记录 Tombstone）先顺序写 WAL，再插入内存有序跳表 `MemTable` 即刻返回；`MemTable` 满阈值（如 `64 MiB`）后冻结并整块顺序刷入磁盘 `L0` 层，生成不可变的有序字符串表（Sorted String Table，简称 SSTable）。后台压缩合并线程（Compaction）持续对相邻层键区间重叠的文件做多路归并排序，清理被覆盖的旧版本与沉底墓碑。其中分层压缩（Leveled Compaction）维持 `L1` 至 $L_k$ 各层内部全局无重叠且层容量按倍数 $T$（常取 `10`）递增，严控空间冗余与读探测数；分级压缩（Size-Tiered Compaction）攒够 $T$ 个同级有序段才合并一次，写放大更低但暂态空间与读探测数更高。

为化解冷键或不存在键需逐层检查多文件带来的读放大（Read Amplification，简称 RA），LSM-Tree 为每个 SSTable 配备内存稀疏块索引与位数组概率结构布隆过滤器（Bloom Filter）。布隆过滤器用 $m$ 个比特与 $h$ 个哈希函数表征文件内 $n$ 个键，查询时只要对应 $h$ 位中有任一位为 `0` 即可断定该键绝不存在并直接跳过读盘（零假阴性），仅以极小碰撞概率 $p \approx (1 - e^{-hn/m})^h$ 误报多读一次盘；每键仅配 `10` 比特（`1.25 B`）内存即可将误报率压至约 `0.82%`（见下方 `code/db_graph_sim.py` 中的 `SimpleLSMTree.get`）。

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

此处选取单条键值记录 `128 B`、页大小 `16 KiB`（`16384 B`）的 B+ 树与含 `4` 层非重叠层级（`L1` 至 `L4`，层比 $T = 10$，`L0` 含 `4` 个文件，每键配 `10` 比特布隆过滤器）的分层 LSM-Tree 在均匀随机写与不存在键点查下的读写空间开销核算作为示例。之所以选择该组参数，是因为它浓缩了云原生键值底座与大模型状态库选型的核心账本。当工作集远超缓冲池时，B+ 树随机改写一条 `128 B` 记录并换出单改脏页需写回 `16384 B` 页加约 `150 B` 日志，引擎随机写放大达 $16534 / 128 \approx 129$ 倍，但任意点查至多仅 `1` 次读盘。分层 LSM-Tree 将数据逐层归并至 `L4` 的总写放大约为 `20` 至 `35` 倍，且全以数兆字节大块顺序流写入闪存；因约 `90%` 数据沉淀在 `L4`，上层冗余旧版本不超过底层的 $1/(T-1) \approx 11.1\%$，空间放大（Space Amplification，简称 SA）收敛在 `1.11` 倍附近；点查不存在键时依次核查 `4` 个 `L0` 文件与 `L1` 至 `L4` 各 `1` 个候选文件的内存布隆过滤器，期望磁盘误报读仅为 $8 \times 0.0082 \approx 0.066$ 次（仅宽范围扫描仍需归并多层迭代器而慢于 B+ 树）。这正体现了读开销、写开销与空间开销不可兼得最优的 RUM 三元权衡。

## 图计算系统

关系表刻画同类结构化记录，稠密向量刻画语义相似性，而支撑第 8.3.5 节图检索增强生成（Graph-based Retrieval-Augmented Generation，简称 GraphRAG）的知识图谱多跳推理、百亿网页超链接排名（PageRank）、金融资金环路风控以及图神经网络（Graph Neural Network，简称 GNN），处理的核心对象都是由顶点集 $V$ 与边集 $E$ 组成的巨型稀疏图 $G = (V, E)$（$|E| \ll |V|^2$）。若用关系表存十亿条边并用 SQL 表达四跳邻居探索，四次大表自连接会使中间结果集在去重前组合爆炸，促使工业界设计专门的图计算系统。

大规模自然图在硬件与分布式系统上受制于两道瓶颈。第一道是极低算术强度与失序随机访存，沿边 $(u, v)$ 传播常仅做一次乘加，但目标顶点 `v` 随机散落在数亿顶点数组各处，读取 `val[v]` 频繁引发处理器缓存未命中，搬运整条 `64 B` 缓存行却只用其中 `4 B` 至 `8 B` 标量（第 5.2.6 节）。第二道是自然图普遍服从幂律度分布（Power-Law Degree Distribution），顶点度数 $d$ 近似满足 $P(d) \propto d^{-\alpha}$（$2.0 < \alpha < 2.5$），逾 `90%` 普通顶点仅有寥寥数边，占比不足 `0.1%` 的超级枢纽顶点（Super-Hubs，如热门大号或核心概念“人工智能”）却连接数百万条边，极易引发单核争用与跨机通信倾斜。稀疏图布局、同步超步模型与切分架构如下图所示。

![CSR 压缩稀疏行图表示、Pregel 整体同步并行超步循环以及幂律超级枢纽图上传统边切分对比顶点切分 GAS 架构图。左栏上半部展示利用偏移数组与连续邻居数组消除指针开销的 CSR 布局，下半部展示局部计算、本地消息预合并批发送与全局屏障同步三拍推进的 BSP 超步闭环及缓存重编号机制；右栏对比按顶点分机导致百万度超级枢纽单机计算与跨网切边双重拥塞的传统边切分，以及按边分机将枢纽拆为主顶点与跨机镜像并经 Gather-Apply-Scatter 三步仅传标量汇总值的顶点切分。](fig/csr_bsp_graphcut.svg){width=95%}

在单机内存层，图引擎摒弃充斥动态分配与指针跳转的邻接链表，改用压缩稀疏行（Compressed Sparse Row，简称 CSR）平坦双数组布局（见上图左上角，对应 `code/db_graph_sim.py` 中的 `CSRGraph`）。CSR 仅用长度为 $|V| + 1$ 的行偏移数组 `row_ptr` 与长度为 $|E|$ 的连续邻居数组 `col_idx` 无损编码全图，顶点 $u$ 的全部出边邻居即连续切片 `col_idx[row_ptr[u] : row_ptr[u + 1]]`。这既省去了每条边的指针开销，又把遍历单顶点邻居转化为硬件预取器友好的顺序扫描；配合按广度优先搜索或社区聚类的局部性重编号（Locality Reordering），令拓扑相邻顶点分到紧凑相连的整数编号，可大幅提升访问顶点状态数组时的缓存行命中率。

扩展至多机集群后，Google Pregel[^831-malewicz-pregel-2010]（开源对应 Apache Giraph 与 Spark GraphX）确立了“以顶点为中心”（Vertex-Centric，站在单个顶点上思考）的编程接口，依托整体同步并行（Bulk Synchronous Parallel，简称 BSP）模型按离散超步（Superstep）迭代推进（见前图左下角）。每个超步内，活跃顶点并发执行局部 `compute` 函数读取上步消息、更新自身值并向出边排入下步消息，收敛后可投票休眠；发送端节点对满足交换结合律的运算（如 PageRank 求和或最短路取小）先用本地消息预合并器（Combiner）将发往同一远端顶点的消息浓缩为单条标量再批量跨网投递；末尾由全局同步屏障（Global Barrier）确保全员收齐消息后才迈入下一超步，直至全员休眠且无在途消息终止。下方取自 `code/db_graph_sim.py` 的代码展示了 CSR 图上的 BSP PageRank 核心循环。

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

Pregel 默认采用按顶点分机的边切分（Edge-Cut），把跨机边切为网络消息。面对幂律自然图，边切分一方面在 $P$ 台机器上随机切断约 $1 - 1/P$ 的海量跨机边，另一方面令持有百万度超级枢纽的那台机器独自扫描百万条边并收发巨量消息，沦为每道 BSP 屏障前的严重拖尾慢节点（见前图右上角）。

PowerGraph 系统为此提出按边分机的顶点切分（Vertex-Cut）与收集-应用-分发（Gather-Apply-Scatter，简称 GAS）模型[^831-gonzalez-powergraph-2012]（见前图右下角）。顶点切分将全图的边均衡（或按低度端点亲和度，如 `code/db_graph_sim.py` 中的 `compare_edge_vs_vertex_cut`）派往 $P$ 台机器，仅让高阶超级枢纽跨机设一个主顶点（Master）与至多 $P - 1$ 个镜像副本（Mirror）。GAS 将枢纽计算拆为三拍，`Gather` 由各机并行归约本地 $1/P$ 边并仅向主顶点发 `1` 个标量累加值，`Apply` 由主顶点汇总更新状态后广播回各镜像，`Scatter` 由各机并行更新本地出边。

此处选取入度与出度均为 `1,000,000`（共关联 `2,000,000` 条边）的超级枢纽顶点在 $P = 16$ 台节点的集群中单轮迭代的负载与跨机消息数核算作为示例。之所以选择百万度枢纽与 `16` 节点集群，是因为它直观刻画了知识图谱核心实体在边切分与顶点切分下的数量级差距。在随机边切分下，持有该枢纽的节点须独自处理两百万条关联边事件，无跨源合并时该枢纽与其余 `15` 台机器间每轮产生约 $2,000,000 \times (15 / 16) = 1,875,000$ 次跨机边消息。改用均衡顶点切分与 GAS 后，每台机器仅并行扫描 $2,000,000 / 16 = 125,000$ 条本地边，单机峰值降至十六分之一；`15` 台镜像在 `Gather` 各发 `1` 条标量并在 `Apply` 各收 `1` 条更新，围绕该超级枢纽的跨机通信总量封顶仅为 $2 \times (16 - 1) = 30$ 条标量消息。

迈向图神经网络（GNN）后，每个顶点携带的从单一标量变为 `128` 维至 `1024` 维稠密特征向量（每顶点占 `512 B` 至 `4 KiB`），消息传递还须在图形处理器（Graphics Processing Unit，简称 GPU）上执行矩阵乘与反向传播。边数数千万以内的中小图可在显存内做全图训练（Full-Graph Training），借稀疏矩阵乘稠密矩阵（SpMM，第 7.4 节）无冗余算完每层聚合；但在十亿级幂律大图上，全图多层激活值远超显存上限，且三跳全展开一旦触碰百万度枢纽便会拉入近乎整张图，引发邻居爆炸（Neighbor Explosion）。PyTorch Geometric 与 Deep Graph Library（简称 DGL）因此普遍采用小批量固定扇出邻居采样（Mini-Batch Neighbor Sampling），每跳仅采样有界个邻居（如 `15` 与 `10`）构造微子图以锁定显存占用；针对随之转移到 CPU 侧 CSR 采样与 PCIe 稀疏特征搬运上的新瓶颈，现代引擎进一步利用统一虚拟寻址零拷贝与显存静态缓存高频枢纽特征（借幂律偏斜以不足 `10%` 显存拦截逾 `70%` 跨总线拉取），实现大图与加速器硬件栈的高效协同。

综观全节，五类核心数据存储与图计算底座的分工汇总如下表。下一小节（第 8.3.2 节）将踏入大模型离线的语料入口，剖析十万亿词元级预训练数据的清洗、去重与配比流水线。

| 系统范式 | 内存与外存核心布局 | 关键加速与一致性机制 | 读写与通信代价特征 | 典型系统与 AI 应用场景 |
|---|---|---|---|---|
| 行式关系库（OLTP） | 分槽页整行连续存放（AoS）配 B+ 树 | 关系代数下推、CBO 代价优化、MVCC 与 WAL | 点查至多 `1` 次读盘，随机改页写放大高 | `PostgreSQL`、`MySQL`，在线会话与账本 |
| 列式分析库（OLAP） | 按列独立连续分块（SoA） | 游程与字典压缩、一级缓存 `SIMD` 批执行 | 精准裁剪无关列，高吞吐聚合但慢于单行改 | `ClickHouse`、`DuckDB`、`Parquet`，语料统计 |
| 向量数据库（ANN） | IVF-PQ 子空间码本或 HNSW 多层近邻图 | 粗桶剪枝加 `ADC` 查表；跳表分层束搜索 | 用可控微幅召回折损换百至千倍检索提速 | `Faiss`、`Milvus`、`Qdrant`，RAG 语义检索 |
| 追加合并键值（LSM） | 内存跳表 `MemTable` 加多层不可变 `SSTable` | 后台分层或分级 `Compaction`、布隆过滤器 | 随机写全转顺序写，布隆内存剪枝空查读放大 | `RocksDB`、`TiKV`，高并发状态与向量元数据 |
| 分布式图计算系统 | `CSR` 平坦双数组加局部性重编号 | `BSP` 超步消息合并、顶点切分 `GAS`、邻居采样 | 枢纽镜像将跨机通信压至 $O(P)$，采样抑爆炸 | `Pregel`、`PowerGraph`、`DGL`，GraphRAG 与 GNN |

## 本节核心问题参考解答

对应开篇学习目标中的三组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于 OLTP、OLAP 与向量 ANN 索引的布局选型及混合过滤机理，行式 OLTP 将整行连续打包在数据页内（AoS），配合 SQL 查询优化器的关系代数谓词下推与基数直方图代价连接选择，使高并发点查与行级增删改仅触碰单页；列式 OLAP 按列独立连续存放（SoA），跳过无关列读取，施加游程与字典压缩并以数千元素批次装入缓存执行 SIMD 向量化扫描。高维嵌入空间因超球面几乎与所有空间划分盒相交导致传统空间树退化为全扫，须采用近似最近邻（ANN）索引。IVF-PQ 先经粗聚类桶缩至 `nprobe` 个桶，再切成 $M$ 个正交子空间量化为 `1 B` 码本编号（如 `768` 维 `FP32` 从 `3072 B` 压至 `48 B`）并借非对称查表（ADC）估距，适合内存受限亿级库；HNSW 用概率跳表高层长程边快跳定位，再在底层全量近邻图用宽度 `efSearch` 队列精搜，适合高召回低延迟场景。附带元数据时，低选择率令后置过滤召回塌缩，高选择率令破坏图连通的前置过滤退化为线性扫描，宜采用高基数物理分区加图遍历内联位图核验的融合过滤。

关于单机存储引擎崩溃恢复以及 B+ 树与 LSM-Tree 的权衡，引擎采用允许未提交脏页换出且提交免刷数据页的 `Steal / No-Force` 策略，靠两条 WAL 铁律守住 ACID，即未提交脏页落盘前含前像日志必先落盘（保原子性），提交时含后像与 `COMMIT` 日志必先顺序刷盘（保持久性）。重启后 ARIES 自最近模糊检查点出发，经分析阶段定出未提交输家与脏页最小 `recLSN`，重做阶段自最小 `recLSN` 正向重演历史（当盘面 `pageLSN < LSN` 时补写）还原崩溃前现场，撤销阶段逆向回滚输家并追加 `CLR` 补偿日志保证二次崩溃幂等。B+ 树内部路由页常驻内存，点查与范围读最优，但百字节随机改写也须刷 `16 KiB` 脏页并引发分裂；LSM-Tree 将增改与删除墓碑先写 WAL 与内存 `MemTable`，冻结后整块顺序刷为不可变 `SSTable` 并由后台 `Compaction` 归并去重，把随机写全转顺序写，配合每键约 `10` 比特的内存布隆过滤器拦截逾 `99%` 空查读盘，体现了读、写、空间三者间的 RUM 权衡。

关于大规模自然图瓶颈、CSR 与 BSP 模型以及顶点切分和 GNN 采样权衡，自然图受制于邻居随机散落造成的缓存未命中以及幂律度分布下极少数百万度超级枢纽引发的严重倾斜。单机采用 CSR 的 `row_ptr` 与 `col_idx` 平坦双数组消除指针开销并借局部性重编号提升缓存命中；集群采用 Pregel 站在顶点思考的局部函数，按整体同步并行（BSP）超步做计算、本地消息预合并与全局屏障同步。面对幂律图，按顶点分机的边切分切断海量跨机边并令枢纽所在单机严重拖尾；PowerGraph 改用按边分机的顶点切分，让超级枢纽跨机设主顶点与至多 $P - 1$ 个镜像，经 `Gather` 并行归约、`Apply` 更新广播与 `Scatter` 分发，将单个超级枢纽跨机通信压至至多 $2(P - 1)$ 条标量消息并均摊边负载。大图 GNN 因每顶点带高维特征且多跳全展开遭遇邻居爆炸，需采用小批量固定扇出邻居采样，并靠统一虚拟寻址与显存缓存高频枢纽特征化解 CPU 采样与 PCIe 搬运瓶颈。

## 参考来源

- 卡内基梅隆大学 15-445/645《Database Systems》（Andy Pavlo 主讲，2023 年秋与 2024 年秋）第 3 至第 8 讲、第 11 至第 14 讲与第 19 至第 20 讲，行式与列式存储布局、B+ 树与 LSM-Tree 引擎、缓冲池管理、向量化执行、基于代价的查询优化器及 ARIES 预写式日志恢复
- Abraham Silberschatz、Henry F. Korth 与 S. Sudarshan，《Database System Concepts》（第 7 版，McGraw-Hill，2019 年）第 12 至第 16 章与第 19 章，磁盘索引、关系代数查询优化与恢复系统
- Edgar F. Codd，A Relational Model of Data for Large Shared Data Banks，《Communications of the ACM》，1970 年，关系数据模型奠基论文
- Patricia G. Selinger 等，Access Path Selection in a Relational Database Management System，《ACM SIGMOD 1979》，System R 基于直方图与动态规划的查询优化器
- C. Mohan 等，ARIES, A Transaction Recovery Method Supporting Fine-Granularity Locking and Partial Rollbacks Using Write-Ahead Logging，《ACM Transactions on Database Systems》，1992 年，`Steal/No-Force` 预写式日志与三阶段恢复协议
- Patrick O'Neil、Edward Cheng、Dieter Gawlick 与 Elizabeth O'Neil，The Log-Structured Merge-Tree (LSM-Tree)，《Acta Informatica》，1996 年（及 Manos Athanassoulis 等《Designing Access Methods, The RUM Conjecture》，《EDBT 2016》），追加合并树与读写空间三元权衡
- Herve Jegou、Matthijs Douze 与 Cordelia Schmid，Product Quantization for Nearest Neighbor Search，《IEEE Transactions on Pattern Analysis and Machine Intelligence》，2011 年，倒排乘积量化与非对称查表检索
- Yu. A. Malkov 与 D. A. Yashunin，Efficient and Robust Approximate Nearest Neighbor Search Using Hierarchical Navigable Small World Graphs，《IEEE Transactions on Pattern Analysis and Machine Intelligence》，2018 年，HNSW 多层小世界图索引
- Grzegorz Malewicz 等，Pregel, A System for Large-Scale Graph Processing，《ACM SIGMOD 2010》，以顶点为中心与整体同步并行超步图计算
- Joseph E. Gonzalez、Yucheng Low、Haijie Gu、Danny Bickson 与 Carlos Guestrin，PowerGraph, Distributed Graph-Parallel Computation on Natural Graphs，《USENIX OSDI 2012》（及 William L. Hamilton 等《Inductive Representation Learning on Large Graphs》，《NeurIPS 2017》），幂律图顶点切分、GAS 分解与图神经网络邻居采样

[^831-codd-1970]: Edgar F. Codd 于 1970 年在《Communications of the ACM》发表《A Relational Model of Data for Large Shared Data Banks》，确立了以关系表与声明式集合运算替代底层物理指针导航的关系数据库理论根基。

[^831-selinger-1979]: Patricia G. Selinger 等在 1979 年《ACM SIGMOD》发表《Access Path Selection in a Relational Database Management System》，在 IBM System R 中奠定了利用基数直方图估算选择率并用动态规划搜索多表连接顺序的基于代价优化器范式。

[^831-jegou-pq-2011]: Herve Jegou、Matthijs Douze 与 Cordelia Schmid 于 2011 年在《IEEE TPAMI》发表《Product Quantization for Nearest Neighbor Search》，系统提出了正交子空间码本乘积量化、非对称距离查表计算（ADC）及结合粗聚类的 IVF-PQ 大规模向量检索架构，成为现代向量检索库 Faiss 的核心基石。

[^831-malkov-hnsw-2018]: Yu. A. Malkov 与 D. A. Yashunin 于 2018 年在《IEEE TPAMI》发表《Efficient and Robust Approximate Nearest Neighbor Search Using Hierarchical Navigable Small World Graphs》，将跳表式指数衰减分层长程路由与有界度数近邻图结合，成为当前高召回内存向量检索的工业事实标准。

[^831-mohan-aries-1992]: C. Mohan、Don Haderle、Bruce Lindsay、Hamid Pirahesh 与 Peter Schwarz 于 1992 年在《ACM TODS》发表长文《ARIES, A Transaction Recovery Method Supporting Fine-Granularity Locking and Partial Rollbacks Using Write-Ahead Logging》，确立了现代关系与键值存储引擎通用的 `pageLSN` 跟踪、模糊检查点、正向重演历史及带补偿日志（CLR）撤销恢复算法。

[^831-oneil-lsm-1996]: Patrick O'Neil 等在 1996 年《Acta Informatica》发表《The Log-Structured Merge-Tree (LSM-Tree)》，提出利用内存有序表承接随机更新并在后台滚动归并磁盘有序组件，奠定了 Bigtable、LevelDB 与 RocksDB 等现代写优存储引擎的共同原型。

[^831-malewicz-pregel-2010]: Grzegorz Malewicz 等在 2010 年《ACM SIGMOD》发表《Pregel, A System for Large-Scale Graph Processing》，将整体同步并行（BSP）超步屏障与站在单个顶点接收和发送消息的编程接口结合，开创了分布式迭代图计算系统的先河。

[^831-gonzalez-powergraph-2012]: Joseph E. Gonzalez 等在 2012 年《USENIX OSDI》发表《PowerGraph, Distributed Graph-Parallel Computation on Natural Graphs》，定量揭示了真实自然图幂律度分布对边切分的破坏，并提出按边均衡分机、跨机镜像复制枢纽顶点的顶点切分与 Gather-Apply-Scatter 三阶段抽象。
