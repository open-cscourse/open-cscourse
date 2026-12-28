# 大数据计算

在第 4.3.3 节至第 4.3.6 节介绍的共识复制、分布式事务与分布式存储系统中，核心目标是面向高并发在线请求安全持久地托管海量业务状态。其中第 4.3.6 节的谷歌文件系统（Google File System，简称 GFS）与开源 Hadoop 分布式文件系统（Hadoop Distributed File System，简称 HDFS），将拍字节（Petabyte，简称 PB）级的网页语料、访问日志与科学文件切分为 `64 MB` 或 `128 MB` 的数据块并以三副本散布在数千台商用服务器本地磁盘上，突破了单机容量与聚合磁盘带宽上限。然而一旦上层业务需要对横跨数千台服务器的数十太字节乃至数拍字节数据执行全量扫描、倒排索引生成、迭代图计算或实时流监控，系统便立即遭遇三道难题。第一是机架间网络带宽瓶颈，若沿用计算与存储分离模式将全部原始数据跨核心交换机拉回计算节点，顶层汇聚链路会迅速拥塞；第二是常态化的局部硬件与进程故障，数千台机器与数万块硬盘在单次长作业运行期间随时可能出现宕机或磁盘坏道降速；第三是分布式编程复杂度，由业务人员手工编写第 4.3.1 节远程过程调用、分片路由与故障恢复极易引入并发缺陷。如何在屏蔽底层分片、通信与故障细节的同时提供简洁的数据并行抽象，并在批处理、多轮内存迭代、异构动态任务编排与无界流处理中兼顾高吞吐、低延迟与精确状态一致性，正是本小节探讨的核心系统问题。

为保证术语清晰，本小节预先明确三点约定。第一，承担数据读取与算子执行的工作服务器统称为“工作节点”（Worker 或 Executor），负责全局任务分派、元数据跟踪或快照触发的控制进程依系统分别称为“主协调器”（Master）或“驱动器”（Driver）；第二，作业启动前边界已封口的静态文件集合称为“有界数据集”（Bounded Dataset），随业务持续产生且逻辑上无终点的事件序列称为“无界数据流”（Unbounded Data Stream）；第三，配套仓库路径 `code/bigdata_compute.py` 提供了纯 Python 标准库编写的教学示意代码，涵盖两阶段混洗与本地预归约、推测备份执行、窄宽依赖阶段切分与谱系局部重算、动态远程任务与有状态实例协同以及事件时间水位线与异步屏障快照，全部结论均可经 `code/test.py` 直接运行核验。全节按五步脉络递进展开，整体逻辑如下图所示。

![本小节的逻辑结构导图。承接 4.3.1 远程过程调用、4.3.2 全局快照与 4.3.6 分布式文件系统，依次剖析移动计算到数据的 MapReduce 与 Spark 批处理编程范式、MapReduce 全对全混洗执行与不对称容错及推测执行、Spark 窄宽依赖阶段切分与谱系恢复、面向复杂拓扑与异构智能负载的通用计算模型，以及依托事件时间水位线和异步屏障快照的有状态流式计算。](fig/roadmap.svg){width=95%}

全节第一部分将从数据中心网络带宽约束出发，阐述“将计算移动到数据所在节点”原则与受限纯函数式算子抽象，建立 MapReduce 两阶段编程模型与本地预归约优化，并分析多轮迭代算法在逐轮写盘模式下的输入输出瓶颈，引出 Apache Spark 基于内存驻留的弹性分布式数据集以及惰性转换算子与动作算子的协同机制。

第二部分将深入 MapReduce 集群执行引擎与容错设计，追踪 $M$ 个输入分片转化为 $M \times R$ 个本地中间分区文件并经全对全拉取混洗送达 $R$ 个归约任务的物理流程，对比节点宕机时“已完成映射任务必须重跑、已完成归约任务无需重跑”的不对称重执行边界，阐明私有临时文件配合原子重命名实现幂等提交的原理以及尾声推测执行缓解落伍慢节点的策略。

第三部分将聚焦 Apache Spark 如何在省去昂贵跨网多副本内存复制的前提下实现秒级故障恢复，严格界定窄依赖与宽依赖在分区消费拓扑上的差异，说明有向无环图调度器如何沿宽依赖切分内存流水线阶段并落盘混洗文件，剖析单节点分区丢失时的局部谱系重算以及长迭代链下利用周期检查点截断谱系的权衡。

第四部分将从固定批处理拓扑扩展至通用分布式计算模型，介绍支持任意连接与带时间戳循环迭代的 Dryad 与 Naiad 数据流图，并剖析结合无状态动态远程任务与常驻有状态行动者（Actor）的 Ray 混合模型及两层去中心化调度架构，衔接第 8.3.2 节预训练数据工程与第 8.1.9 节强化学习训练系统。

第五部分将跨入无界实时流式计算，对比微批处理与原生连续流引擎，系统阐释事件时间对比处理时间语义、容忍网络乱序迟到的单调水位线与窗口聚合机制，以及承接第 4.3.2 节 Chandy-Lamport 算法、不暂停主流水线即可达成端到端精确一次状态一致性的异步屏障快照。

读完本小节，读者应当能够解释批处理系统采用移动计算到数据与纯函数算子的原因，说明本地预归约适用条件及 Spark 克服多轮迭代磁盘瓶颈的原理；能够阐述 MapReduce 映射与归约节点崩溃重算不对称的根源，以及原子重命名与推测执行的机制；能够区分窄依赖与宽依赖，解释阶段切分、混洗落盘、谱系局部重算与检查点截断的配合；能够概括动态任务加有状态行动者模型的架构优势；能够运用事件时间水位线推导乱序窗口触发行为，并阐明多输入屏障对齐实现精确一次状态一致性的过程（正文末尾附有简明参考解答，供学完对照自检）。

## MapReduce 与 Spark 编程

在传统数据中心树形交换网络中，机架顶层交换机向上汇聚的核心链路普遍存在较高的带宽超额订阅比。如果把存储集群与计算集群分离部署，每次分析 `100 TB` 原始语料都将其跨核心交换机搬运一遍，顶层网络链路会迅速沦为吞吐瓶颈。为此，Jeffrey Dean 与 Sanjay Ghemawat 于 2004 年在谷歌提出的 **MapReduce** 确立了两条核心原则。第一是**将计算移动到数据所在节点**（Move Compute to Data），计算节点与第 4.3.6 节 GFS 存储节点同机混部，调度器向文件系统查询输入块三副本位置，优先将计算任务分派给直接持有该数据块本地磁盘副本的同一服务器（次选同机架服务器），使原始数据读取走高速本地磁盘总线。第二是**受限的纯函数式算子抽象**，框架禁止业务代码随意读写远端共享可变状态，仅暴露无副作用的 `Map`（映射）与 `Reduce`（归约）两个纯函数接口；依托相同输入必得相同输出的确定性，运行时得以自动接管分片并行、跨网通信与故障重试。

一次标准 MapReduce 作业由映射、混洗排序与归约三个阶段串联组成。在映射阶段，框架将输入切分为独立键值记录 $(k_1, v_1)$，并发调用用户函数 $\text{Map}(k_1, v_1) \rightarrow \text{list}(k_2, v_2)$ 提取并发射零至多条中间键值对（例如词频统计对文本行切词并发射 `(word, 1)`）。随后的**混洗与排序**（Shuffle and Sort）阶段完全由系统自动执行，运行时按哈希分区函数 $\text{hash}(k_2) \bmod R$（$R$ 为归约分区数）将全集群映射节点产出的中间记录跨网路由至对应归约节点，并经外部排序将相同键 $k_2$ 的全部值汇集为有序分组 $(k_2, \text{list}(v_2))$。在归约阶段，各归约节点逐键调用用户函数 $\text{Reduce}(k_2, \text{list}(v_2)) \rightarrow \text{list}(v_3)$ 产出聚合结果（例如对同一单词的计数列表求和）。

在词频统计等归约密集场景中，单个文本分片内高频词可能重复出现上万次，直接把上万条 `(word, 1)` 跨机架传输会浪费大量网络带宽。当归约运算满足**结合律**与**交换律**（如求和、求最大值或累加 `(sum, count)` 二元组）时，开发者可指定**本地预归约器**（Combiner，常直接复用 `Reduce` 函数）。启用后，每个 Map 任务在将内存缓冲写出前先在本机对同键记录做一轮局部归约，把一万条 `("spark", 1)` 浓缩为单条 `("spark", 10000)` 再发往网络。以下取自 `code/bigdata_compute.py` 的教学示意代码展示了支持可选 `combiner_fn` 的两阶段执行与混洗记录数统计。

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

在 `code/test.py` 的验证中，两份文档分片共含 `14` 个词次，启用 `combiner_fn` 后跨网混洗记录数从 `14` 条降至 `7` 条，且最终词频字典完全不变；反之，对直接求中位数等不满足结合律的运算则不可套用同构预归约。

尽管单趟批扫描在 MapReduce 上扩展性优异，但在 PageRank 网页排名、K-Means 聚类、图传播等多轮迭代算法以及连续交互式结构化查询语言（Structured Query Language，简称 SQL）分析中，MapReduce 遭遇了严重的输入输出瓶颈。由于相邻两轮 MapReduce 作业之间无法直接通过集群内存传递状态，每一轮归约结束都必须把全部中间数据连同静态图结构序列化写入三副本分布式磁盘文件系统，下一轮启动时再重新从磁盘读取并反序列化，导致 `90%` 以上的时间耗费在磁盘读写、多副本跨网同步与序列化上。

为攻克迭代磁盘瓶颈，Matei Zaharia 等设计了 **Apache Spark**，提出按分区并行组织且**只读不可变**的**弹性分布式数据集**（Resilient Distributed Dataset，简称 RDD）。Spark 带来三项编程范式演进。其一是**显式内存驻留**，对需跨轮复用的热 RDD 调用 `.cache()` 或 `.persist()` 后，执行器在首次算出各分区时即将其驻留于集群内存中供后续数十轮迭代直接高速扫描，常比每轮落盘的 MapReduce 快十倍至百倍。其二是分离**惰性转换算子**（Transformation，如 `map`、`filter`、`reduceByKey`、`join`）与**动作算子**（Action，如 `count`、`collect`、`saveAsTextFile`）；转换算子采用惰性求值，仅在驱动器端构造有向无环图（Directed Acyclic Graph，简称 DAG）而不立即触发集群运算，直至遇到动作算子充当物化屏障才由调度器全局优化并统一下发执行。其三是向上扩展出携带列类型模式的 **DataFrame** 与 Spark SQL，借助关系查询优化器自动实施谓词下推、列裁剪与紧凑二进制堆外内存执行。

## MapReduce 执行与容错

在数千台普通服务器上推进单次混洗作业时，底层运行时依靠单主协调器（Master）与大批工作节点（Worker）精密配合应对局部故障与慢节点，完整执行与容错链路如下图所示。

![MapReduce 集群两阶段执行流、本地预归约与容错机制图。顶部 Master 协调器跟踪任务进度、登记本地中间文件地址并触发故障重跑或尾声备份任务；中部展示 GFS 输入块就近读取、Map 节点执行映射与 Combiner 预归约后写 R 个本地磁盘桶、Reduce 节点全对全跨网拉取并经外部归并排序聚合后以私有临时文件原子重命名写入 GFS 三副本输出；底部总结 Map 与 Reduce 崩溃重算的不对称边界及推测执行机制。](fig/mr_execution_fault.svg){width=96%}

作业启动时，输入文件按 `64 MB` 块边界切分为 $M$ 个输入分片（常令 $M$ 远大于节点数以改善动态负载均衡），中间键空间划分为 $R$ 个归约分区。数据推进分为五步。第一步，Master 按块位置感知将 Map 任务优先派往存有该输入块副本的本地 Worker。第二步，Map Worker 调用 `Map` 函数将输出暂存内存缓冲区，满阈值时按分区号及键字典序排序（可选执行 Combiner）溢写至本地磁盘，分片读完后归并为恰好 $R$ 个**本地磁盘中间分区文件**（全集群共 $M \times R$ 个本地文件），并将地址上报 Master。第三步，Master 将已完成 Map 文件的套接字地址增量推送给 Reduce Worker，第 $r$ 号 Reduce 任务经第 4.3.1 节远程调用从全部 $M$ 个 Map 节点发起**全对全**（All-to-All）拉取混洗。第四步，Reduce Worker 对拉回的 $M$ 段有序流执行**外部多路归并排序**（External Merge-Sort），使同键记录连续相邻并流式喂入 `Reduce` 函数。第五步，聚合输出写入具备三副本容错的 GFS 全局文件 `part-0000r`。

面对机器死机或断网，Master 通过周期心跳探测失联节点并依托纯函数算子实施**确定性任务重执行**（Deterministic Task Re-execution），其中 Map 与 Reduce 节点崩溃呈现出鲜明的**不对称重算规则**。当一台 **Map Worker 崩溃**时，不仅其上正在运行的 Map 任务要重新分派，**就连该节点此前已执行完成的全部 Map 任务也必须重置为空闲并在健康节点上从头重算**；这是因为 Map 产出的 $R$ 个中间文件仅写在该崩溃节点的单机本地磁盘而非 GFS，机器失联后尚未拉完数据的下游 Reduce 任务已无法访问该磁盘，Master 重跑后还须通知下游 Reduce 改从新节点拉取。相比之下，当一台 **Reduce Worker 崩溃**时，仅未完成的运行中任务需异地重跑，**已完成的 Reduce 任务绝无需重算**，因为其最终结果早已持久化至三副本 GFS 全局存储中。

当崩溃重试或并发备份导致同一逻辑任务存在多个执行实例时，为确保多次尝试具备**幂等性**（Idempotence）而绝不交错污染输出，每个任务实例先向独占的私有临时文件写入数据，写完刷盘后依托底层文件系统的**原子重命名**（Atomic Rename）操作将其提交为最终文件名 `part-0000r`（多输出文件时由 Master 充当互斥仲裁者，仅批准首个完工实例提交并丢弃其余临时文件）。只要用户算子是确定性的，对外效果便严格等价于零故障顺序执行一次。

除彻底死机外，磁盘坏道反复重试、宿主机资源争抢或温控降频还会制造进度极其缓慢的**落伍慢节点**（Straggler），因木桶效应严重拖长整阶段完工时间。为此，MapReduce 在某阶段临近尾声、仅剩个别滞后任务时触发**推测执行**（Speculative Execution），在空闲节点上为慢任务并发启动相同输入的**备份任务**（Backup Task）。原实例与备份实例竞速运行，先完工者经原子重命名提交胜出，Master 随即终止落败实例。谷歌原始基准实测表明关闭备份任务会使排序总耗时增加 `44%`；`code/bigdata_compute.py` 中的 `simulate_fault_and_straggler` 与 `code/test.py` 同样验证了推测备份将含慢节点阶段的完工时间从 `42.0` 秒压缩至 `20.0` 秒并由备份实例幂等胜出。

## Spark 依赖与谱系恢复

将热点中间数据驻留在易失性集群内存中消除了逐轮写盘开销，但也带来了容错难题。由于内存带宽比跨机架网络带宽高出一至两个数量级，倘若像第 4.3.4 节共识状态机那样对每次内存转换产出的数百吉字节 RDD 都做跨网络多副本同步复制，网络传输将重新成为瓶颈并抵消内存优势。

Spark 破解该困局的关键在于**限制写接口粒度**。不同于允许单元素随机原地修改的分布式共享内存，RDD 强制所有更新只能通过作用于整批分区的**粗粒度确定性转换**（Coarse-Grained Deterministic Transformation）生成新 RDD。如此一来，常态下无需复制任何内存数据字节，仅需在驱动器中用极小开销记录“每个 RDD 由哪些父 RDD 经何种确定性算子派生而来”的有向无环图，即**谱系**（Lineage）。一旦某台执行器宕机丢失若干内存分区，系统顺着谱系回溯，在存活节点上**仅重算丢失的那几个分区**即可精确恢复。

谱系重算的代价取决于父子 RDD 分区的数据依赖拓扑，Spark 据此将依赖边严格划分为**窄依赖**（Narrow Dependency）与**宽依赖**（Wide Dependency，亦称混洗依赖 Shuffle Dependency），如下图所示。

![Spark 窄依赖与宽依赖划分、阶段流水线切分及谱系局部重算图。左区 Stage 0 内父子分区呈一对一窄依赖，连续转换在单机内存流水线融合执行而无需落盘；中间虚线标出宽依赖阶段切分边界，同一父分区按不同键供给多个子分区，上游混洗桶必须落盘；右区展示下游单分区丢失时按谱系局部重算及周期检查点截断长谱系，底部对比多轮迭代 I/O 路径。](fig/spark_lineage_stages.svg){width=96%}

**窄依赖**定义为**父 RDD 的每个分区至多被子 RDD 的一个分区消费**，典型算子包括 `map`、`filter`、`union` 以及同分区器协同分区的 `join`。窄依赖带来两项红利，一是**单节点内存流水线融合执行**（Pipelined Execution），同分区上连续多个 `filter` 与 `map` 可合并进单一物理任务逐记录在缓存内流水求值，无需落盘或整块物化；二是**极速局部恢复**，子分区 $p$ 丢失时仅需在单台存活节点重算唯一对应的父分区 $p$ 窄依赖链，与其余健康分区完全无关。

**宽依赖**定义为**父 RDD 的同一个分区需按不同键切片供给子 RDD 的多个分区共同消费**，典型算子包括 `groupByKey`、`reduceByKey`、`repartition` 与非协同分区 `join`。宽依赖构成两重硬边界。其一，它是 DAG 调度器切分执行**阶段**（Stage）的边界；调度器从目标动作算子反向遍历谱系，遇窄依赖并入当前流水线阶段，遇宽依赖则切分为上游混洗映射阶段（`ShuffleMapStage`）与下游阶段（`ResultStage`），如下列 `code/bigdata_compute.py` 示意代码所示。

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

其二，宽依赖上游产出的混洗桶**必须物化写入上游节点本地磁盘**。倘若上游不落盘，下游哪怕仅丢失 `C1` 一个分区，因其依赖上游所有父分区的键值切片，系统就不得不重算整个上游阶段的全部分区。依托本地混洗落盘（见 `LineageEngine._ensure_shuffle`），`code/test.py` 在模拟 `sum_by_svc` 丢失第 `1` 号内存分区时，仅拉取落盘混洗桶重算第 `1` 号分区一次，第 `0` 号健康分区与 HDFS 源分区均零重算。当连续迭代数百轮使宽依赖谱系过深时，系统可周期将关键中间 RDD 异步写入 HDFS 设置**检查点**（Checkpointing，见 `LineageEngine.checkpoint`）并切断历史父引用，限制最坏故障重算深度。

## 通用分布式计算模型

随着工作负载演进，分布式计算模型沿着“任意数据流图拓扑”与“动态任务加有状态实例混合编排”两个方向突破批处理边界，架构对比如下图所示。

![通用分布式数据流图与 Ray 动态任务及有状态 Actor 混合模型对比图。左栏展示 Dryad 任意连接有向无环图及 Naiad 携带纪元与轮次多维逻辑时间戳的及时数据流循环边；右栏展示 Ray 结合无状态远程任务（经共享内存对象库与对象谱系恢复）与常驻 GPU 显存有状态 Actor 的异构编排闭环，底部为本地 Raylet 与全局控制存储 GCS 两层去中心化调度架构。](fig/dag_actor_ray.svg){width=96%}

在通用数据流图方向，微软 **Dryad** 将作业推广为任意有向无环通信图，顶点进程间可选用共享内存先进先出（First-In First-Out，简称 FIFO）管道、本地文件或 TCP 套接字通道，在单图内原生表达多表连接与分叉聚合。针对动态收敛循环与增量更新，**Naiad** 提出**及时数据流**（Timely Dataflow），允许图内包含循环回边并为消息附加 `(外部纪元, 内部迭代轮次)` 多维逻辑时间戳（呼应第 4.3.2 节逻辑时钟），通过全局追踪未完最小时间戳下界实现毫秒级增量迭代汇合。

然而 Dryad、Naiad 与 Spark 均假定拓扑预先静态确定且算子无跨调用持久可变状态，难以适配现代异构人工智能系统。例如第 8.3.2 节大规模预训练数据工程需将成千上万个不规则通用处理器（CPU）网页解析去重微任务动态对接常驻图形处理器（GPU）显存的质量打分模型；第 8.1.9 节强化学习训练系统则需并发协调长短不一的环境推演、自回归策略推理与参数更新。若按无状态纯函数任务每次重新向 GPU 显存加载数十吉字节权重，开销完全不可接受。

为此，加州大学伯克利分校提出的 **Ray** 框架融合了两类核心原语。第一类是无状态**远程任务**（Remote Task），异步调用纯函数立即返回不可变对象引用（`ObjectRef`），结果存入节点共享内存对象库，一旦丢失即按对象谱系局部重算。第二类是有状态**行动者**（Actor），将类实例化为独占 GPU 等资源的常驻工作进程，在显存中持久维护可变模型权重或仿真环境并串行响应方法调用，使 CPU 清洗任务与 GPU 推理 Actor 经传递 `ObjectRef` 无缝流水协同（见 `code/bigdata_compute.py` 中的 `MiniRayRuntime`）。为支撑每秒数十万次微任务分派，Ray 采用**两层去中心化调度**，各节点本地调度器（Raylet）优先在本机快速派发，满载时向对等节点溢出，并将元数据统一剥离至高可用的**全局控制存储**（Global Control Store，简称 GCS），消除单点调度瓶颈。

## 流式计算

在金融实时反欺诈、网约车动态定价与在线监控告警场景中，业务事件以永不终结的**无界数据流**持续到达，要求数毫秒至数秒内增量输出结果。流引擎架构主要有两条路线，一是以早期 Spark Streaming 为代表的**微批处理**（Micro-Batching），按 `0.5` 至 `2` 秒将流切片为迷你 RDD 批次复用批引擎，吞吐高但延迟受限于批间隔；二是以 **Apache Flink** 为代表的**原生连续流处理**（Native Continuous Streaming），全部算子常驻运行并逐事件流水线推送，达成毫秒级延迟。原生有状态流引擎依托**事件时间、单调水位线窗口与异步屏障快照**三大支柱保障乱序与故障下的准确性，如下图所示。

![流式计算事件时间水位线窗口触发与异步屏障快照机制图。上半部分展示乱序事件时间流在容忍度为 5 下由 ts=110 推进水位线 W(105) 越过窗口 [100, 105) 右界并触发输出，后续超界迟到事件 e5 进入宽限修正或侧输出流；下半部分展示双输入 Chandy-Lamport 异步屏障快照对齐，快通道先到屏障后暂存新记录，待慢通道屏障对齐瞬间生成写时复制本地快照并异步刷盘，实现不中断流水线的端到端精确一次状态一致性。](fig/stream_watermark_abs.svg){width=96%}

第一大支柱是区分**处理时间**（Processing Time）与**事件时间**（Event Time）。处理时间取算子机器本地墙上时钟，无需等待却随网络抖动、队列积压或历史回放速率漂移而不可重现；事件时间取事件在源头实际发生时嵌入载荷的原始时间戳，无论终端离线补报还是高速重放历史日志，按事件时间做滚动窗口（Tumbling Window，相邻无重叠，如 `[100, 105)`）或滑动窗口（Sliding Window，窗口长度大于步长）聚合均能还原真实业务真相。

第二大支柱是度量事件时间进度的单调标尺**水位线**（Watermark，记作 $W(t)$）。在乱序网络流中，算子无法无限死等迟到记录；系统周期向流中注入单调递增的水位线令牌 $W(t)$，声明推断此后不再有时间戳 $e.\text{ts} \le t$ 的正常记录到达。常用的**有界乱序水位线**按已观测最大时间戳减去最大乱序容忍阈值 $\Delta$ 推进，即 $W = \max(\text{observed\_ts}) - \Delta$；多输入合流算子取各输入通道水位线的最小值 $W_{\text{op}} = \min_i W_i$。一旦 $W_{\text{op}} \ge t_{\text{end}}$，右界为 $t_{\text{end}}$ 的窗口立即触发输出；对于水位线越界后才抵达的超界迟到事件，可配置允许迟到宽限期增量修正或分流至**侧输出流**（Side Output），如下列 `code/bigdata_compute.py` 示意代码所示。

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

第三大支柱是保障常驻状态**端到端精确一次**（Exactly-Once）一致性的**异步屏障快照**（Asynchronous Barrier Snapshotting，简称 ABS）。若节点崩溃后上游消息队列回退重放而算子内存累加器未能协同回滚到同一一致割集，就会造成漏算（至多一次）或重复累加（至少一次）；而全局暂停流算子做同步快照又会引发严重延迟尖峰。承接第 4.3.2 节 Chandy-Lamport 全局快照算法，Apache Flink 周期向所有源算子注入检查点屏障 $b_n$；源算子记录当前队列偏移量后让 $b_n$ 随严格 FIFO 有序通道向下游流动，自然将无界流切分为快照 $n$ 前缀与快照 $n+1$ 后缀。

单输入算子读到 $b_n$ 时立即对本地键值状态创建写时复制轻量快照，随即将 $b_n$ 广播至下游并交后台线程异步刷写可靠存储。多输入合流算子在某条快通道率先收到 $b_n$ 时执行**屏障对齐**（Barrier Alignment），将快通道后续到达的快照 $n+1$ 记录暂存进对齐缓冲区，继续处理慢通道事件直至全部通道的 $b_n$ 到齐；对齐瞬间算子状态精确包含且仅包含所有上游在 $b_n$ 前发出的事件，当即生成本地快照、向下游转发 $b_n$ 并排空缓冲区恢复处理，如下列 `code/bigdata_compute.py` 示意代码所示。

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

待全部汇算子（Sink，配合第 4.3.5 节两阶段提交协议对外写出）收齐 $b_n$ 且各算子异步刷盘完成后，检查点 $n$ 全局生效；故障时全图统一回滚至最近完成快照 $n$ 的源偏移量与本地状态继续重放，如 `code/test.py` 验证的那样不重不漏恢复精确状态，并将在第 4.3.8 节进一步与集群容器编排系统协同部署。

## 本节核心问题参考解答

对应开篇学习目标中的五组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于移动计算到数据、本地预归约与 Spark 内存迭代原理，配合 GFS 或 HDFS 块位置感知将任务派往持有输入块副本的本机读取可规避机架间核心交换带宽瓶颈，受限纯函数算子则保障自动分片与确定性重试安全。归约运算满足结合律与交换律时可启用 Combiner 在映射端预聚合以削减跨网混洗流量。MapReduce 多轮迭代每轮强制写读三副本分布式磁盘导致严重 I/O 瓶颈；Spark 以只读不可变 RDD 将热数据集驻留集群内存跨轮复用，靠惰性转换算子累积 DAG 并由动作算子触发全局融合执行。

关于 MapReduce 崩溃重算的不对称边界、原子重命名与推测执行，Map 中间文件仅写本机磁盘，机器宕机后下游无法拉取，故已完成 Map 任务也必须异地重跑；Reduce 最终输出已写入三副本 GFS，已完成 Reduce 任务无需重算。多实例重试或竞速时先写独占私有临时文件再经原子重命名（配合 Master 仲裁）提交，保证确定性任务幂等。尾声推测执行在空闲节点为异常缓慢任务并发启动备份任务竞速，采纳先完者以消除木桶短板长尾延迟。

关于 Spark 窄宽依赖、阶段切分与谱系恢复，窄依赖指父 RDD 每分区至多被一个子分区消费（如 `map`、`filter`），支持单机内存流水线融合且单分区丢失仅重算单条父分区链；宽依赖指同一父分区按键切片供给多个子分区（如 `reduceByKey`），构成阶段切分边界并强制上游混洗桶落盘以防全祖先重算放大。超长迭代链下周期异步写可靠存储设置检查点可截断旧谱系。

关于通用计算模型演进，Dryad 与 Naiad 支持任意有向连接与带多维逻辑时间戳的增量循环，但仍受限于静态拓扑与无状态算子；面向第 8.3.2 节数据清洗与第 8.1.9 节强化学习推演等异构动态负载，Ray 融合无状态远程任务（对象谱系恢复）与常驻 GPU 的有状态 Actor，依托本地 Raylet 与全局控制存储 GCS 两层去中心化调度突破单点分派瓶颈。

关于流式事件时间水位线与异步屏障快照，事件时间采用源头发生时间戳保证乱序与回放结果可重现；水位线 $W(t)$（按 $\max(\text{ts}) - \Delta$ 生成，合流取 $\min_i W_i$）越过窗口右界即触发输出，超界迟到事件经宽限修正或侧输出分流。异步屏障快照让屏障 $b_n$ 随 FIFO 通道流动，多输入算子暂存快通道后续记录待全通道 $b_n$ 对齐瞬间创建写时复制快照并后台异步刷盘，故障后全图回滚至最近完成快照实现端到端精确一次状态一致性。

## 参考来源

- Jeffrey Dean 与 Sanjay Ghemawat，MapReduce, Simplified Data Processing on Large Clusters，《OSDI 2004》，移动计算到数据、映射混洗归约、本地预归约、不对称重执行容错、原子重命名与备份任务
- Matei Zaharia 等，Resilient Distributed Datasets, A Fault-Tolerant Abstraction for In-Memory Cluster Computing，《NSDI 2012》，不可变 RDD、惰性转换与动作算子、窄宽依赖阶段切分、粗粒度谱系局部恢复与检查点
- Michael Isard 等，Dryad，《EuroSys 2007》，以及 Derek G. Murray、Frank McSherry 等，Naiad, A Timely Dataflow System，《SOSP 2013》，通用有向无环通信图与带多维逻辑时间戳的增量循环数据流
- Philipp Moritz 等，Ray, A Distributed Framework for Emerging AI Applications，《OSDI 2018》，动态远程任务、有状态 Actor、共享对象谱系与 Raylet 加 GCS 两层去中心化调度
- Tyler Akidau 等，The Dataflow Model，《VLDB 2015》，无界流事件时间语义、单调水位线、窗口聚合与迟到处理模型
- Paris Carbone 等，Lightweight Asynchronous Snapshots for Distributed Dataflows，《arXiv 1506.08603》与 Apache Flink（《IEEE Data Engineering Bulletin》2015 年），基于 Chandy-Lamport 算法的异步屏障快照、屏障对齐与精确一次状态一致性
- 麻省理工学院 6.5840《Distributed Systems》第 1、15 讲，以及 Martin Kleppmann《设计数据密集型应用》第十章与第十一章
