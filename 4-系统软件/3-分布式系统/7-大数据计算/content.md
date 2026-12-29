# 大数据计算

在由两千台普通双路服务器组成的分析集群上，假设需要清洗并按域名聚合一份总容量达 100 TB 的网页抓包语料与访问日志。依照第 4.3.6 节谷歌文件系统（Google File System，简称 GFS，将海量文件切分为固定大块并在多台商用服务器本地磁盘间维护多副本的分布式文件系统）与开源 Hadoop 分布式文件系统（Hadoop Distributed File System，简称 HDFS，沿用分块与三副本容错架构的开源分布式存储系统）的设计，这 100 TB 数据已被切分为约八十万个 128 MB 数据块，均匀散布在两千台机器的本地磁盘上。若沿用计算与存储分离模式，由远端计算节点跨网络拉取 100 TB 原始数据，在机架顶层交换机向上汇聚链路存在 4 比 1 至 8 比 1 带宽超额订阅比的数据中心网络中，顶层核心交换链路将拥塞数十分钟；反之，若将编译后仅数百千字节的清洗聚合代码直接推送到持有对应数据块副本的存储节点就地运行，跨机架控制流量比搬运原始数据便宜五个数量级以上，两千台服务器并行读取本地磁盘更可汇聚出每秒数百吉字节的顺序扫描总带宽。

把代码推送到数千台数据节点并发执行在化解网络带宽瓶颈的同时，立即面临常态化的硬件局部故障悬崖。当单次长作业横跨两千台机器、两万块硬盘与数千个交换端口持续运行数小时，单机内核崩溃、内存不可纠正错误、磁盘坏道反复重试寻道或处理器过热降频会频繁出现。在任何跨节点汇总阶段中，只要有一台工作机器中途崩溃丢失本地中间文件，或有一台慢机器掉队迟迟交不出分片结果，下游全局同步屏障就会被单点卡住。在屏蔽底层分片路由、跨网混洗与局部硬件故障的前提下提供简洁的数据并行抽象，并在批处理、内存多轮迭代、关系查询优化、大规模图传播、异构动态编排与无界流处理之间兼顾吞吐、延迟与精确状态一致性，构成了大数据计算系统的核心演进脉络。

## 本地化批处理与两阶段混洗容错

为兼顾网络本地性与千机自动容错，Jeffrey Dean 与 Sanjay Ghemawat 于 2004 年在谷歌提出的 MapReduce 批处理系统确立了两项核心原则[^437-dean-2004]。第一项原则是将计算移动到数据所在节点（move compute to data），工作节点与 GFS 块服务器同机混合部署；主协调器（Master）在调度前查询输入块三副本所在的物理节点与机架位置，优先把任务派给直接持有该块本地磁盘副本的同一服务器，槽位满载时次选同机架相邻机器，将原始输入扫描收敛在本地磁盘总线或架内交换机。第二项原则是受限的纯函数式算子抽象，框架禁止算子随意读写远端共享可变状态，仅暴露无副作用的映射函数 `Map` 与归约函数 `Reduce`；依托相同输入必然产出相同输出的确定性，运行时得以透明接管数据分片、跨网路由与故障重执行。

一次标准 MapReduce 作业按映射、混洗排序与归约三步推进。映射阶段将输入切分为键值记录 $(k_1, v_1)$，并发调用 $\text{Map}(k_1, v_1) \rightarrow \text{list}(k_2, v_2)$ 发射中间键值对，例如词频统计对每行文本切词并发射 `(word, 1)`。混洗与排序（shuffle and sort）阶段由框架自动执行，运行时按确定性哈希函数 $\text{hash}(k_2) \bmod R$（$R$ 为归约分区数）将全集群中间记录跨网路由至对应归约节点，并经外部多路归并排序将相同键 $k_2$ 的全部值聚拢为有序序列 $(k_2, \text{list}(v_2))$。归约阶段逐键调用 $\text{Reduce}(k_2, \text{list}(v_2)) \rightarrow \text{list}(v_3)$ 产出最终聚合值。

在词频统计或点击汇总等倾斜负载中，单个 128 MB 分片内的高频词可能重复上万次，原样跨网发送会浪费大量上行带宽。只要归约运算同时满足结合律与交换律（如求和、求极值，或求均值时累加 `(sum, count)` 二元组），开发者即可注册本地预归约器（Combiner，常直接复用 `Reduce` 函数）。映射任务在内存缓冲溢写磁盘前先对本机同键记录做一轮局部合并，把一万条重复记录浓缩为单条计数值再发往网络；对于直接求精确中位数等违背结合律的运算则不可套用同构预归约器。下面的 `run_mapreduce` 展示了支持可选 `combiner_fn` 预聚合的两阶段混洗与跨网记录统计。

```python
def run_mapreduce(splits, map_fn, reduce_fn, num_reducers=2, combiner_fn=None):
    """执行两阶段 MapReduce，可选启用本地 Combiner 并统计跨网混洗记录数。"""
    local_buckets = [[[] for _ in range(num_reducers)] for _ in splits]
    for m_idx, split in enumerate(splits):
        mapped = []
        for k1, v1 in split:
            mapped.extend(map_fn(k1, v1))
        if combiner_fn is not None:
            grouped = {}
            for k2, v2 in mapped:
                grouped.setdefault(k2, []).append(v2)
            mapped = [(k2, combiner_fn(k2, vs)) for k2, vs in grouped.items()]
        for k2, v2 in mapped:
            local_buckets[m_idx][stable_part(k2, num_reducers)].append((k2, v2))

    shuffle_records = sum(len(b[r]) for b in local_buckets for r in range(num_reducers))
    final_outputs = {}
    for r in range(num_reducers):
        pulled = [pair for m_idx in range(len(splits)) for pair in local_buckets[m_idx][r]]
        pulled.sort(key=lambda kv: kv[0])
        by_key = {}
        for k2, v2 in pulled:
            by_key.setdefault(k2, []).append(v2)
        final_outputs[r] = [(k2, reduce_fn(k2, vs)) for k2, vs in by_key.items()]
    return final_outputs, shuffle_records
```

以两份共含 14 个词次的文档分片为例，未启用本地预归约时需跨网传输 14 条中间记录；传入求和函数作为 `combiner_fn` 后，跨网混洗记录数直接减半至 7 条且最终词频字典完全一致。在生产集群中，这套数据流与容错闭环由主协调器与大批工作节点协同推进，整体机制如下图所示。

![MapReduce 依托块位置感知就近映射并经本地预归约写入本地分区桶，下游全对全拉取归并后以原子重命名写入三副本全局存储，配合不对称重跑与推测执行容错。](fig/mr_shuffle_fault.svg){width=94%}

物理执行时，输入文件划分为 $M$ 个输入分片（常令 $M$ 远大于节点总数以改善动态负载均衡），归约键空间划分为 $R$ 个分区。映射节点将输出写入环形内存缓冲，满阈值时按分区号及键序排序（可选执行预归约）溢写本机磁盘，分片读完后归并为本机磁盘上的 $R$ 个有序分区段（全集群共 $M \times R$ 个本地段）并上报主协调器。下游第 $r$ 号归约任务获知地址后，经第 4.3.1 节远程过程调用（remote procedure call，简称 RPC，将跨网络请求封装为类似本地函数调用的通信原语）从全部 $M$ 个映射节点发起全对全（all-to-all）拉取，通过外部多路归并排序流式聚合后写入三副本 GFS 全局文件 `part-0000r`。

当主协调器经心跳探测到节点失联时，确定性重执行在映射与归约阶段呈现不对称边界。一旦映射节点崩溃，除运行中任务需重派外，该节点此前已执行完毕的全部映射任务也必须作废重算；原因在于映射产出的 $R$ 个中间分区桶仅写在该崩溃节点的单机本地磁盘而非三副本 GFS，机器失联后未拉完数据的下游归约节点已无法读取该磁盘，重跑后主协调器还需通知归约节点切换拉取地址。相反，归约节点崩溃时仅未完任务需异地重跑，已完工的归约任务结果早已持久化于三副本全局存储，完全免于重算。

为确保故障重试或多实例并发具备严格幂等性（idempotence，多次重复执行与单次执行的外部可见状态完全等价），每个任务实例先写独占私有临时文件，刷盘闭合后调用底层文件系统的单步原子重命名（atomic rename）原语提交为 `part-0000r`（多输出文件由主协调器互斥仲裁）。在此底座上，面对磁盘坏道重试、资源争抢或温控降频引发的落伍慢节点（straggler），系统在某阶段临近尾声时为滞后任务在空闲节点并发拉起相同输入的推测备份任务（backup task）竞速，先完者经原子重命名胜出并终止慢实例。谷歌千机排序实测表明关闭备份任务会使总耗时上升 44%；在四分片阶段中，若三个正常任务耗时 8 至 10 秒而慢任务拖至 42.0 秒，在 15.0 秒阈值处启动耗时 5.0 秒的备份实例即可将整阶段同步屏障耗时从 42.0 秒压至 20.0 秒。

## 内存弹性数据集与关系代数优化

单趟批扫描在 MapReduce 上扩展性良好，但在 PageRank 网页排名、K-Means 聚类、梯度下降等多轮迭代算法以及连续即席查询中，逐轮写盘模式遭遇了严重输入输出瓶颈。由于相邻两轮 MapReduce 作业无法通过集群内存直接传递状态，每轮结束都必须将全部中间状态连同静态图结构序列化写入三副本分布式磁盘，下一轮再重新读回并反序列化，导致 90% 以上的时间耗费在磁盘读写、三副本跨网复制与序列化上。

为突破迭代磁盘瓶颈，Matei Zaharia 等人在 Apache Spark 中提出了弹性分布式数据集（resilient distributed dataset，简称 RDD，按分区跨节点并行组织且只读不可变的内存分布式集合抽象）[^437-zaharia-2012]。对需跨轮复用的热点 RDD 调用 `.cache()` 或 `.persist()` 后，执行器在首轮算出分区时即将其驻留于物理内存中供后续数十轮迭代高速直读，常比逐轮落盘快十倍至百倍。Spark 同时分离惰性转换算子（transformation，如 `map`、`filter`、`reduceByKey`）与动作算子（action，如 `count`、`collect`）；转换算子采用惰性求值，仅在驱动器端构造有向无环图（directed acyclic graph，简称 DAG，节点表征数据集或算子、有向边表征依赖且无环的计算拓扑）而不立即派发任务，直至遇到动作算子充当物化边界才由调度器全局融合并统一下发。

将数百吉字节状态驻留于易失性内存引出了容错代价矛盾。由于内存带宽比跨机架网络带宽高一至两个数量级，若对每次内存转换产出的 RDD 都做跨网多副本同步复制，网络将重新成为瓶颈。Spark 的解法是限制写接口粒度，强制一切状态更新只能通过作用于整批分区的粗粒度确定性转换生成新 RDD；常态下无需跨网复制任何内存数据字节，仅在驱动器中记录“子 RDD 由哪些父 RDD 经何种确定性算子派生”的轻量谱系（lineage）。一旦某台执行器宕机丢失若干内存分区，系统顺着谱系在存活节点上仅重算丢失的那几个分区即可恢复。

谱系重算代价取决于父子 RDD 分区消费拓扑，Spark 将依赖边划分为窄依赖（narrow dependency）与宽依赖（wide dependency，亦称混洗依赖），二者在阶段切分与局部恢复上的对比如下图所示。

![Spark 将连续窄依赖融合于单机内存流水线，沿宽依赖边界切分执行阶段并落盘混洗桶，节点故障丢失内存分区时仅顺着粗粒度谱系局部重算受影响分区。](fig/spark_lineage_stages.svg){width=94%}

窄依赖指父 RDD 的每个分区至多被子 RDD 的一个分区消费（如 `map`、`filter` 及同分区器对齐的协同 `join`）。它一方面支持单机内存流水线融合执行，连续多个 `filter` 与 `map` 可折叠进同一线程在处理器缓存内逐记录走完而无需落盘；另一方面支持极速局部恢复，子分区 $p$ 丢失仅需单机重算对应的父分区 $p$ 链。宽依赖指同一父分区需按不同键切片供给子 RDD 的多个分区消费（如 `groupByKey`、`reduceByKey` 与常规 `join`）。宽依赖既是 DAG 调度器反向遍历谱系切分物理阶段（Stage）的边界，又强制上游混洗映射阶段将分区桶物化写入本机磁盘以防全祖先重算放大。下面的 `plan_stages` 展示了沿宽依赖反向切分流水线阶段的逻辑。

```python
def plan_stages(target_rdd):
    """反向遍历 RDD 谱系，将窄依赖融合入同一流水线阶段并在宽依赖处切分阶段边界。"""
    stages, visited_wide = [], set()

    def build_stage(rdd):
        narrow_chain, shuffle_parents = [], []

        def collect_narrow(node):
            narrow_chain.append(node.name)
            if node.dep_type == "narrow":
                for p in node.parents:
                    collect_narrow(p)
            elif node.dep_type == "wide":
                for p in node.parents:
                    shuffle_parents.append(p)

        collect_narrow(rdd)
        for sp in shuffle_parents:
            if sp.name not in visited_wide:
                visited_wide.add(sp.name)
                build_stage(sp)
        stages.append(list(reversed(narrow_chain)))

    build_stage(target_rdd)
    return stages
```

依托混洗落盘，对依次经 `hdfs_logs`、`filter_ge4`、`scale2` 融合为第一阶段并在宽依赖 `sum_by_svc` 处切分衔接 `post_map` 的计算图，当 `sum_by_svc` 丢失第 1 号内存分区时，引擎仅拉取落盘混洗桶单独重算第 1 号分区一次，第 0 号健康分区与底层三份 `hdfs_logs` 源分区均零重算。当连续迭代数百轮使宽依赖谱系过深时，可周期将关键 RDD 异步写入三副本存储设立检查点（checkpointing）并切断旧祖先引用以限制最坏重算深度。

底层 RDD 接收的黑盒函数闭包隐藏了字段模式与过滤语义，且高级语言对象头与垃圾回收开销高昂。现代引擎为此在内存数据集之上构建了携带列类型模式的 DataFrame 与结构化查询语言（structured query language，简称 SQL，基于关系代数声明筛选、投影、连接与聚合意图并交由优化器生成物理计划的查询语言）执行层，如 Spark SQL 的 Catalyst 优化器与 Tungsten 向量化引擎[^437-armbrust-2015]，其核心物理优化如下图所示。

![分布式关系查询优化器通过列裁剪与谓词下推大幅削减底层扫描量，并将小维表广播至各工作节点内存执行本地哈希连接，彻底省去百吉字节大表的跨网混洗。](fig/sql_pushdown_broadcast.svg){width=94%}

第一项核心优化是配合 Apache Parquet 或 ORC 等列式文件格式实施列裁剪（column pruning）与谓词下推（predicate pushdown）。在典型企业宽表日志分析中，一张事实表往往包含上百个业务属性列，而单次聚合查询通常只涉及两三个度量字段与一个时间或地域过滤条件。行式文本文件迫使扫描算子把整行上百列全部从磁盘读入内存并逐字段切分反序列化；列式存储则将同一列的数据连续紧密排列并按固定行数切分为行组（row group），在每个行组头部维护该列的最大值、最小值与空值计数统计索引。查询优化器将列投影与过滤谓词一直下推至存储扫描层，使磁盘仅顺序读取查询实际引用的两列字节块，并对照行组最大最小值索引直接跳过整批不满足过滤谓词的冷数据块，常将物理磁盘扫描与解压吞吐量削减九成以上。读入堆外内存的紧凑二进制列批无需构造高级语言对象头，既消除了垃圾回收停顿，又能直接驱动处理器的单指令多数据流（single instruction, multiple data，简称 SIMD，单条硬件指令对向量寄存器中多组打包数据并行执行同一算术或比较运算的微体系结构机制）指令实现高吞吐向量化过滤与聚合。

第二项核心优化是基于代价物理统计的连接算子动态择优。设想将一张容量为 100 GB 的交易事实大表与一张仅 10 MB 的商户地域小维表按商户编号做等值连接。朴素的双表混洗排序归并连接（shuffle sort-merge join）必须对 100 GB 事实表与 10 MB 维表双双按连接键求哈希、跨核心交换机执行全网重分区混洗并在磁盘上做外部归并排序，产生百吉字节级的跨机架网络流量与本地磁盘溢写。优化器一旦通过表统计元数据识别出维表体积低于广播阈值，便自动将物理计划改写为广播哈希连接（broadcast hash join），先由驱动器构建紧凑内存哈希表并通过点对点树形网络将这 10 MB 维表单次分发至每台工作节点内存中，随后各节点扫描本地分片的 100 GB 事实表时直接在进程内查表探测完成连接，使百吉字节大表实现彻底的零跨网混洗与零磁盘排序。

## 整体同步并行图计算与异构动态编排

在十亿级社交图推理、网页超链接评估与全源最短路径等大规模图计算中，状态沿边向多跳邻居反复传播。若用扁平关系连接逐轮关联数十亿条静态边表与顶点表，即便缓存边表仍会产生沉重的全网键值混洗，在多数顶点早已收敛的中后期轮次尤为浪费。谷歌 Pregel 系统为此引入整体同步并行（bulk synchronous parallel，简称 BSP，将并行计算切分为由全局同步屏障隔开的离散超步并在超步内重叠局部计算与异步通信的并行模型）以顶点为中心编程范式[^437-malewicz-2010]，超步状态演进如下图所示。

![整体同步并行图计算按离散超步推进，活跃顶点并发处理入信并沿出边异步投递消息，经全局同步屏障对齐后唤醒目标顶点，直至全图休眠且零在途消息时收敛。](fig/bsp_pregel_superstep.svg){width=94%}

全图顶点连同各自归属的出边邻接表在初始化阶段按顶点哈希切分常驻多机内存，整个迭代周期内图拓扑结构原地不动，免除了静态边表的跨轮混洗。在第 $S$ 号超步中，所有处于活跃状态的顶点并发调用同一用户更新函数，读取其他顶点在超步 $S-1$ 发来的入信队列、更新本顶点权重或最短距离值，并沿着本顶点的出边向邻居发射将在超步 $S+1$ 生效的新消息；当单源最短路径取最小值或 PageRank 阻尼求和等消息聚合满足结合律与交换律时，发送节点可在出站缓冲内对发往同一远端目标顶点的多条消息预先合并，显著压缩跨网报文数量。若某顶点在本轮未收到有效更新或已完成局部传播，便主动投票停机（vote to halt）转入休眠状态，在后续超步中不再占用处理器算力；休眠顶点一旦在后续某轮收到邻居发来的新消息，运行时会自动将其重新唤醒参与计算。每轮超步末尾由一道全局同步屏障确认全集群顶点计算与在途异步消息投递全部收齐，再统一推进至超步 $S+1$；当某道屏障处全图所有顶点均处于休眠状态且全网零在途消息时，算法即达成全局不动点并精确终止。由于真实社交图与网页超链接图普遍服从幂律度分布，极少数连接数千万条边的超级热点顶点会在单轮超步内收发海量消息并拖慢全局同步屏障，PowerGraph 等后续图计算引擎为此引入切点分边（vertex-cut）策略，将单个高度数顶点的边集均匀切分至多台工作机器并行执行局部累加，再经轻量镜像同步消除单点木桶效应。

向更通用的静态数据流图演进时，微软 Dryad 支持任意多输入连接的有向无环通信图，顶点间可选用共享内存先进先出（first-in first-out，简称 FIFO，严格按写入先后顺序依次读出的队列通道）管道、本地文件或传输控制协议（transmission control protocol，简称 TCP，提供可靠有序字节流传输的传输层协议）套接字；Naiad 提出及时数据流（timely dataflow）[^437-murray-2013]，允许图内包含循环回边并为消息附加由外部批次纪元与内部迭代轮次组成的多维逻辑时间戳（呼应第 4.3.2 节逻辑时钟），通过追踪全网未完最小时间戳下界达成毫秒级增量循环汇聚。

然而静态无状态数据流图难以适配现代异构人工智能流水线。例如第 8.3.2 节预训练数据工程需将成千上万个不规则通用处理器（central processing unit，简称 CPU，擅长复杂分支与标量逻辑控制的通用微处理器）网页解析去重微任务实时对接常驻图形处理器（graphics processing unit，简称 GPU，集成数千并行核心与高带宽显存、专精高吞吐张量矩阵运算的加速处理器）显存的质量评估大模型；第 8.1.9 节强化学习训练则需并发编排长短不一的环境推演、策略采样与参数更新。若按无状态纯函数每次重新向 GPU 显存加载数十吉字节权重，初始化开销远超实际推理耗时。加州大学伯克利分校提出的 Ray 框架为此融合了两类核心原语[^437-moritz-2018]，架构如下图所示。

![Ray 将基于共享内存对象谱系恢复的无状态远程任务与常驻独占 GPU 显存的有状态 Actor 统一于同一编程接口，并依靠本地 Raylet 与全局控制存储实现高吞吐去中心化调度。](fig/ray_task_actor.svg){width=94%}

第一类原语是无状态远程任务（remote task），任意纯函数被异步远程调用时不会阻塞调用方，立即返回一个指向未来计算产物的全局不可变对象引用 `ObjectRef`；任务运行完毕后直接将结果写入本机共享内存对象库，同机多个消费者进程可通过内存映射零拷贝读取，跨节点消费者则按需异步拉取，且任意任务在执行中途均可依据动态分支条件继续嵌套派生子任务。系统在控制面记录每个 `ObjectRef` 由哪次函数调用及哪些输入引用派生而来的细粒度对象谱系；当某块中间分词对象因节点宕机或共享内存容量驱逐而遗失时，运行时顺着对象谱系自动重跑对应的上游纯函数任务透明重建数据。第二类原语是有状态行动者（Actor），将携带初始化模型权重或仿真环境的类实例化为独占指定 GPU 或 CPU 资源的常驻工作进程，在 GPU 显存中持久维护可变神经网络参数、键值缓存或环境内部状态，并按到达顺序串行执行发往该实例的方法调用，使大批弹性伸缩的 CPU 数据清洗任务与常驻 GPU 显存的推理打分 Actor 通过直接传递 `ObjectRef` 无缝流水协同。为支撑强化学习与数据工程中每秒数十万次的毫秒级微任务动态分派，Ray 采用自底向上的两层去中心化调度架构，每台节点上的本地调度守护进程（Raylet）优先在毫秒内就地满足本机任务资源请求，仅在本机满载或需申请远端异构加速卡时才按心跳负载视图溢出转发至对等节点，同时将对象位置目录、Actor 路由表与节点成员元数据统一剥离至高可用的全局控制存储（global control store，简称 GCS，集中持久化集群控制面元数据使调度进程本身无状态化的容错键值存储组件），彻底消除了单一中心调度器的吞吐瓶颈与故障单点。

## 无界流事件时间与单调水位线窗口

不同于作业启动前边界已封口的有界数据集，金融实时反欺诈、网约车动态调价与在线监控告警面对的是持续到达且逻辑上无终点的无界数据流。流执行引擎分为两条路线，早期 Spark Streaming 采用微批处理（micro-batching），按 0.5 至 2 秒将流切为微型 RDD 批次复用批引擎，吞吐高但延迟受批间隔制约；Apache Flink 采用原生连续流处理，所有算子常驻运行并逐记录流水推送，达成毫秒级端到端延迟。

跨网移动终端、网关与多分区队列的传输抖动及离线补报，常使事件抵达算子的顺序偏离真实发生顺序。原生流系统首先严格区分处理时间（processing time）与事件时间（event time）[^437-akidau-2015]。处理时间取算子机器本地墙上时钟，无需等待却随网络拥塞、队列积压或历史回放倍速而漂移，结果不可重现；事件时间提取事件在源头发生时嵌入载荷的原始时间戳，无论网络乱序还是高速重放历史归档，按事件时间在滚动窗口（tumbling window，相邻无重叠，如 $[100, 105)$）、滑动窗口（sliding window，窗口长大于步长）或会话窗口上聚合总能还原真实业务时序。

在乱序网络中，算子既不能无限死等迟到记录，也不能一见右界时间戳就盲目关窗。系统为此引入单调递增的事件时间进度标尺水位线（watermark，记作 $W(t)$），周期注入流中声明推断此后不再有时间戳 $e.\text{ts} \le t$ 的正常事件抵达。工程上最常用的有界乱序水位线按已观测最大时间戳扣除最大乱序容忍阈值 $\Delta$ 单调推进，即 $W = \max(W_{\text{prev}}, \max(\text{observed\_ts}) - \Delta)$；多输入合流算子取各输入通道水位线的最小值 $W_{\text{op}} = \min_i W_i$ 防止快通道抢跑。一旦 $W_{\text{op}} \ge t_{\text{end}}$，右界为 $t_{\text{end}}$ 的窗口立即触发输出；对窗口关闭后才抵达的超界迟到事件，引擎支持设置允许迟到宽限期发射增量修正，或安全分流至侧输出流（side output），完整机制如下图所示。

![乱序流按事件时间归入滚动窗口，由最大观测时间戳减去容忍阈值推进单调水位线并在越过窗口右边界时立即触发聚合输出，超界迟到事件则安全分流至侧输出流。](fig/stream_watermark_window.svg){width=94%}

下面的 `EventTimeWindowOperator.process_event` 方法实现了单调水位线推进、滚动窗口到期触发与超界迟到侧输出分流。

```python
    def process_event(self, event_ts, value):
        """按事件时间戳归入对应滚动窗口，推进单调水位线并触发已到期窗口。"""
        w_start = (event_ts // self.window_size) * self.window_size
        w_end = w_start + self.window_size
        if w_end in self.closed_ends or event_ts < self.watermark and w_end <= self.watermark:
            self.late_side_output.append((event_ts, value))
            return
        self.windows.setdefault((w_start, w_end), []).append(value)
        if event_ts > self.max_ts:
            self.max_ts = event_ts
            self.watermark = max(self.watermark, self.max_ts - self.delta)
        for (ws, we) in sorted(list(self.windows.keys())):
            if self.watermark >= we:
                vals = self.windows.pop((ws, we))
                self.closed_ends.add(we)
                self.emitted.append((ws, we, sum(vals)))
```

设窗口长度为 5、乱序容忍度 $\Delta = 5$，依次输入事件二元组 $(102, 10)$、$(108, 20)$、$(104, 15)$、$(110, 30)$ 与 $(103, 99)$。时间戳为 108 的第二条事件到达时水位线推至 $103 < 105$，窗口 $[100, 105)$ 保持敞开并顺利吸纳随后的乱序事件 $(104, 15)$；时间戳为 110 的第四条事件到达时水位线推至 $110 - 5 = 105$，越过窗口右界并立即触发输出三元组 $(100, 105, 25)$；此后抵达的超界迟到事件 $(103, 99)$ 因窗口已闭合，被无损收入 `late_side_output` 侧输出流供后续对账。

## 异步屏障快照与端到端精确一次一致性

常驻流算子在内存中持续维护窗口累加器与连接表，节点中途崩溃若无状态备份会造成漏算（至多一次语义），若上游消息队列回拨重放而下游状态未协同回退至同一一致割集又会导致重复累加（至少一次语义）；而周期暂停全网摄入做全局同步刷盘则会引发数秒级的延迟尖峰。承接第 4.3.2 节 Chandy-Lamport 全局快照算法，Paris Carbone 等人在 Apache Flink 中提出异步屏障快照（asynchronous barrier snapshotting，简称 ABS，在保序流通道内注入轻量检查点屏障切分事件前后缀并配合后台异步落盘达成无停顿精确一次一致性的快照机制）[^437-carbone-2015]。

依托算子间严格保序的 FIFO 传输通道，检查点协调器周期命令所有源算子记录当前持久化队列偏移量并向下游注入检查点屏障 $b_n$，自然将无界流划分为归属快照 $n$ 的前缀与归属快照 $n+1$ 的后缀。单输入算子读到 $b_n$ 时立即对本地键值状态执行微秒级写时复制定格，随即向下游转发 $b_n$ 并交后台线程异步刷写可靠存储。多输入合流算子在快慢通道传递屏障存在时差时执行屏障对齐（barrier alignment），流程如下图所示。

![多输入流算子对率先抵达屏障的快通道执行输入缓冲对齐，待慢通道屏障到齐瞬间以写时复制截取一致状态并交后台异步落盘，在不中断主流水线的前提下达成精确一次快照。](fig/chandy_lamport_abs.svg){width=94%}

当快通道 0 率先送达 $b_n$ 时，算子将该通道随后抵达的快照 $n+1$ 新记录暂存入对齐缓冲区 `align_buf`，同时继续正常消费慢通道 1 上的快照 $n$ 前缀记录；待全部输入通道的 $b_n$ 到齐瞬间，算子本地状态精确涵盖且仅涵盖所有上游在 $b_n$ 前发出的事件，当即完成写时复制快照并触发后台异步刷盘，向下游广播 $b_n$ 后排空 `align_buf` 恢复实时处理（极端反压场景下还可启用非对齐检查点将少量缓冲在途记录一并记入快照以限制对齐等待）。下面的 `BarrierAlignedOperator.process` 展示了多通道屏障对齐与精确快照截取。

```python
    def process(self, channel, item):
        """对先到屏障的快通道执行输入缓冲对齐，收齐全部通道屏障后生成一致性状态快照。"""
        if channel in self.blocked:
            self.align_buf[channel].append(item)
            return
        if isinstance(item, tuple) and item[0] == "BARRIER":
            snap_id = item[1]
            self.active_barrier = snap_id
            self.blocked.add(channel)
            if len(self.blocked) == self.num_channels:
                self.snapshots[snap_id] = dict(self.state)
                self.blocked.clear()
                self.active_barrier = None
                pending = [(c, x) for c in range(self.num_channels) for x in self.align_buf[c]]
                for c in range(self.num_channels):
                    self.align_buf[c] = []
                for c, x in pending:
                    self.process(c, x)
            return
        key, delta = item
        self.state[key] = self.state.get(key, 0) + delta
```

在双通道合流累加器的具体时序中，快通道 0 依次送入第一周期记录 `("clicks", 5)`、检查点屏障 `("BARRIER", 1)` 以及抢先抵达的第二周期超前增量 `("clicks", 100)`；由于通道 0 在收到屏障后立即加入了 `blocked` 挂起集合，这笔 $+100$ 增量被严密拦截在 `align_buf[0]` 缓冲队列内而未提前修改内存状态表。与此同时算子继续处理慢通道 1 送来的第一周期前缀记录 `("clicks", 7)`，直至慢通道 1 的 `("BARRIER", 1)` 抵达完成双通道屏障对齐；对齐瞬间第 1 号快照精确捕获到 `{"clicks": 12}` 的干净一致切面，随后算子清空挂起标记并自动排空回放缓冲区内的 $+100$，使运行态平滑推进至 112。倘若此后慢通道又处理了一笔未纳入快照的脏增量 $+50$ 时机器突然断电崩溃，恢复协调器只需指挥全图所有算子统一加载最近一次全局确认落盘的第 1 号快照状态 `{"clicks": 12}`，同时将上游消息队列分区消费游标精准回拨至第 1 号屏障记录的偏移量处，仅重放屏障之后的 `("clicks", 100)`，算子内存状态即不重不漏地精确恢复至 `{"clicks": 112}`。当流拓扑最末端的外部汇算子（Sink）进一步结合第 4.3.5 节分布式两阶段提交协议（每次收齐屏障时预提交外部数据库或文件系统事务，待检查点协调器确认全图快照全部持久化后再正式提交对外可见），整条流处理管道便达成了贯穿消息源、内部有状态算子与外部存储系统的端到端精确一次（end-to-end exactly-once）状态一致性。

从移动纯函数计算到磁盘分片并靠不对称重跑与推测执行兜底的 MapReduce，到依托粗粒度谱系、关系代数下推与广播连接消除磁盘和混洗开销的 Spark，再到 BSP 顶点超步图迭代、融合对象谱系与常驻 GPU Actor 的 Ray 异构编排，直至凭借事件时间水位线与异步屏障对齐达成毫秒级精确一次处理的连续流引擎，大数据计算始终围绕缩减跨网数据搬运、界定最小确定性恢复边界与消除同步长尾层层演进。在生产数据中心内，这些批处理、交互式 SQL、异构训练与常驻流管道往往共享同一座数万核物理集群，如何在多租户混部环境下对容器实施资源隔离、声明式调度与故障自愈，正是下一小节集群容器编排系统将要展开的核心议题。

## 参考来源

| 来源类型 | 文献或课程名称 | 核心对应内容 |
| --- | --- | --- |
| 学术论文 | Jeffrey Dean, Sanjay Ghemawat, “MapReduce: Simplified Data Processing on Large Clusters,” OSDI 2004 | 移动计算到数据、映射混洗归约、本地预归约、不对称崩溃重算、原子重命名与推测备份任务 |
| 学术论文 | Matei Zaharia et al., “Resilient Distributed Datasets: A Fault-Tolerant Abstraction for In-Memory Cluster Computing,” NSDI 2012 | 只读不可变 RDD、惰性转换与动作算子、窄依赖与宽依赖阶段切分、粗粒度谱系局部恢复与检查点 |
| 学术论文 | Michael Armbrust et al., “Spark SQL: Relational Data Processing in Spark,” SIGMOD 2015 | Catalyst 关系代数查询优化器、列裁剪与谓词下推、广播哈希连接及列式向量化执行 |
| 学术论文 | Grzegorz Malewicz et al., “Pregel: A System for Large-Scale Graph Processing,” SIGMOD 2010 | 整体同步并行 BSP 图计算、以顶点为中心超步消息传递、全局同步屏障与投票停机 |
| 学术论文 | Michael Isard et al., “Dryad,” EuroSys 2007；Derek G. Murray et al., “Naiad: A Timely Dataflow System,” SOSP 2013 | 通用有向无环通信图与携带多维偏序逻辑时间戳的增量循环及时数据流 |
| 学术论文 | Philipp Moritz et al., “Ray: A Distributed Framework for Emerging AI Applications,” OSDI 2018 | 无状态动态远程任务、共享内存对象谱系、常驻 GPU 有状态 Actor 与 Raylet 加 GCS 两层去中心化调度 |
| 学术论文 | Tyler Akidau et al., “The Dataflow Model,” VLDB 2015 | 无界流事件时间对比处理时间语义、有界乱序单调水位线、窗口触发与超界迟到分流模型 |
| 学术论文 | Paris Carbone et al., “Lightweight Asynchronous Snapshots for Distributed Dataflows,” arXiv:1506.08603 & IEEE Data Eng. Bull. 2015 | 基于 Chandy-Lamport 算法的异步屏障快照、多输入屏障对齐与端到端精确一次状态一致性 |
| 课程与专著 | MIT 6.5840 “Distributed Systems” Lectures 1 & 15；Martin Kleppmann, *Designing Data-Intensive Applications*, Ch. 10 & Ch. 11 | 批处理与流处理系统的分布式容错工程权衡、幂等提交与端到端精确一次语义 |

[^437-dean-2004]: Jeffrey Dean and Sanjay Ghemawat, “MapReduce: Simplified Data Processing on Large Clusters,” in *Proceedings of the 6th Symposium on Operating Systems Design and Implementation (OSDI)*, 2004, pp. 137–150.
[^437-zaharia-2012]: Matei Zaharia, Mosharaf Chowdhury, Tathagata Das, Ankur Dave, Justin Ma, Murphy McCauley, Michael J. Franklin, Scott Shenker, and Ion Stoica, “Resilient Distributed Datasets: A Fault-Tolerant Abstraction for In-Memory Cluster Computing,” in *Proceedings of the 9th USENIX Symposium on Networked Systems Design and Implementation (NSDI)*, 2012, pp. 15–28.
[^437-armbrust-2015]: Michael Armbrust, Reynold S. Xin, Cheng Lian, Yin Huai, Davies Liu, Joseph K. Bradley, Xiangrui Meng, Tomer Kaftan, Michael J. Franklin, Ali Ghodsi, and Matei Zaharia, “Spark SQL: Relational Data Processing in Spark,” in *Proceedings of the 2015 ACM SIGMOD International Conference on Management of Data*, 2015, pp. 1383–1394.
[^437-malewicz-2010]: Grzegorz Malewicz, Matthew H. Austern, Aart J. C. Bik, James C. Dehnert, Ilan Horn, Naty Leiser, and Grzegorz Czajkowski, “Pregel: A System for Large-Scale Graph Processing,” in *Proceedings of the 2010 ACM SIGMOD International Conference on Management of Data*, 2010, pp. 135–146.
[^437-murray-2013]: Derek G. Murray, Frank McSherry, Rebecca Isaacs, Michael Isard, Paul Barham, and Martín Abadi, “Naiad: A Timely Dataflow System,” in *Proceedings of the 24th ACM Symposium on Operating Systems Principles (SOSP)*, 2013, pp. 439–455.
[^437-moritz-2018]: Philipp Moritz, Robert Nishihara, Stephanie Wang, Alexey Tumanov, Richard Liaw, Eric Liang, Melih Elibol, Zongheng Yang, William Paul, Michael I. Jordan, and Ion Stoica, “Ray: A Distributed Framework for Emerging AI Applications,” in *Proceedings of the 13th USENIX Symposium on Operating Systems Design and Implementation (OSDI)*, 2018, pp. 561–577.
[^437-akidau-2015]: Tyler Akidau, Robert Bradshaw, Craig Chambers, Slava Chernyak, Rafael J. Fernández-Moctezuma, Reuven Lax, Sam McVeety, Daniel Mills, Frances Perry, Eric Schmidt, and Sam Whittle, “The Dataflow Model: A Practical Approach to Balancing Correctness, Latency, and Cost in Massive-Scale, Unbounded, Out-of-Order Data Processing,” *Proceedings of the VLDB Endowment*, vol. 8, no. 12, 2015, pp. 1792–1803.
[^437-carbone-2015]: Paris Carbone, Gyula Fóra, Stephan Ewen, Seif Haridi, and Kostas Tzoumas, “Lightweight Asynchronous Snapshots for Distributed Dataflows,” *arXiv:1506.08603*, 2015; see also Paris Carbone et al., “Apache Flink: Stream and Batch Processing in a Single Engine,” *IEEE Data Engineering Bulletin*, vol. 38, no. 4, 2015, pp. 28–38.
