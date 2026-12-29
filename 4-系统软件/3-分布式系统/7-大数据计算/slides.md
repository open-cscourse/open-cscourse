# 大数据计算

## 本地分块映射、混洗归并与不对称容错
<!-- 大纲 批处理与内存关系优化 -->

![](fig/mr_shuffle_fault.svg){width=64%}

调度器结合块位置感知将纯函数代码推送至数据所在节点就地扫描，省去百太字节原始语料跨核心交换机搬运。映射中间桶仅写本机盘故宕机后已完任务也须重跑，归约输出已入三副本存储免于重算。

## 结合律本地预归约削减跨网混洗流量

::: {.并排 left=55%}
```python
    for m_idx, split in enumerate(splits):
        mapped = []
        for k1, v1 in split:
            mapped.extend(map_fn(k1, v1))
        if combiner_fn is not None:
            grouped = {}
            for k2, v2 in mapped:
                grouped.setdefault(k2, []).append(v2)
            mapped = [(k2, combiner_fn(k2, vs)) for k2, vs in grouped.items()]
```

当归约运算同时满足结合律与交换律时，映射端在溢写磁盘前调用 `combiner_fn` 对同键记录就地预聚合。在双分片词频统计中，本地预归约将跨网混洗记录数从 14 条直接压缩至 7 条且不改变最终结果。
:::

## 尾声推测备份竞速与原子重命名幂等提交

::: {.并排 left=55%}
```python
    for task_id, dur in enumerate(map_durations):
        eff_finish = dur
        winner = f"primary_{task_id}"
        if dur > backup_trigger:
            backup_finish = backup_trigger + backup_duration
            if backup_finish < dur:
                eff_finish = backup_finish
                winner = f"backup_{task_id}"
        # 仅首个完成尝试可通过原子重命名写入最终输出名
        committed.setdefault(task_id, winner)
        finish_times.append(eff_finish)
```

阶段临近尾声时为空闲节点派发超过阈值 `backup_trigger` 慢任务的同输入备份实例并发竞速。各实例先写独占临时文件再经单步原子重命名幂等转正，将含慢节点阶段的同步完工耗时从 42.0 秒压至 20.0 秒。
:::

## Spark 窄宽依赖划分与谱系局部重算

![](fig/spark_lineage_stages.svg){width=64%}

只读不可变弹性分布式数据集驻留集群内存消除多轮迭代落盘瓶颈，常态仅记录轻量粗粒度转换谱系而免除跨网内存复制。节点宕机丢失分区时顺着窄依赖单链或宽依赖上游落盘混洗桶仅重算受损分区。

## 沿宽依赖边界反向切分内存流水线阶段

::: {.并排 left=55%}
```python
        def collect_narrow(node):
            narrow_chain.append(node.name)
            if node.dep_type == "narrow":
                for p in node.parents:
                    collect_narrow(p)
            elif node.dep_type == "wide":
                for p in node.parents:
                    shuffle_parents.append(p)
```

调度器从动作算子沿谱系反向遍历，把一对一窄依赖折叠进同一单机内存流水线阶段逐记录融合求值。遇到一对多宽依赖则切分阶段并强制混洗桶落本地盘，超长迭代链辅以周期检查点截断历史祖先。
:::

## 分布式关系优化器下推与广播哈希连接

![](fig/sql_pushdown_broadcast.svg){width=64%}

关系优化器配合列式存储实施列裁剪与谓词下推，跳过无关列与冷行组并驱动紧凑堆外列批执行向量化求值。面对百吉字节大表关联十兆字节小维表，单次广播小表哈希结构即可在本地内存完成零混洗连接。

## 整体同步并行图计算与顶点超步消息
<!-- 大纲 图超步迭代与异构编排 -->

![](fig/bsp_pregel_superstep.svg){width=64%}

图拓扑与出边表原地驻留内存，活跃顶点按离散超步并发聚合入信、沿出边异步发信并在无更新时主动投票停机。超步间经全局同步屏障对齐并唤醒收信顶点，直至全图休眠且零在途消息时收敛终止。

## Ray 动态远程任务与常驻 GPU Actor

![](fig/ray_task_actor.svg){width=64%}

无状态远程任务异步返回共享内存不可变引用 `ObjectRef` 并按对象谱系恢复，有状态 Actor 常驻独占 GPU 显存维护可变模型权重。本地 Raylet 配合全局控制存储实现高吞吐两层去中心化微任务调度。

## 无界流事件时间与单调水位线窗口
<!-- 大纲 无界流处理与精确一次快照 -->

![](fig/stream_watermark_window.svg){width=64%}

原生连续流引擎依据源头嵌入的事件时间戳划窗聚合，确保网络乱序与历史高速回放下的计算结果严格可重现。单调水位线衡量事件时间进度并在越过窗口右边界时立即触发输出，超界迟到事件分流至侧输出流。

## 有界乱序水位线推进与滚动窗口触发

::: {.并排 left=55%}
```python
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

水位线按最大观测事件时间戳扣除乱序容忍阈值单调推进，多输入合流取各通道水位线木桶短板最小值。当时间戳 110 推进水位线至 105 时当即触发区间 100 至 105 窗口发射聚合值，后续迟到记录归入 `late_side_output`。
:::

## Chandy-Lamport 异步屏障对齐快照

![](fig/chandy_lamport_abs.svg){width=64%}

源算子登记队列偏移量后向保序通道注入检查点屏障，切分快照前后缀事件而无需全局暂停数据摄入。多输入算子暂存快通道屏障后新记录，待全通道屏障对齐瞬间以写时复制截取一致状态并交后台异步刷盘。

## 多通道屏障缓冲对齐与精确一次恢复

::: {.并排 left=55%}
```python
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
```

率先收到屏障的快通道被加入 `blocked` 并将超前增量挂入 `align_buf`，防止下一周期事件污染当前快照切面。全通道收齐屏障后立即定格 `snapshots` 并排空缓冲，故障后全图回滚重放即可达成端到端精确一次一致性。
:::
