# 大数据计算

## 本节逻辑脉络与核心问题

<!-- 大纲 批处理编程与执行容错 -->

![](fig/roadmap.svg){width=74%}

承接分布式存储与全局快照，围绕海量数据并行处理依次推演批处理编程、不对称重执行容错、内存谱系恢复、动态 Actor 编排与流式精确一次计算。

## MapReduce 两阶段映射混洗与本地预归约

```python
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
```

系统配合块位置感知移动计算到数据；对满足结合律与交换律的归约启用本地 `combiner_fn` 预聚合，可将词频测试的跨网混洗记录数从 `14` 条压至 `7` 条。

## MapReduce 全对全执行、容错与推测备份

![](fig/mr_execution_fault.svg){width=65%}

Map 中间文件仅写本机磁盘，机器宕机后已完成 Map 也必须重算；Reduce 输出已入三副本 GFS 无需重算，配合临时文件原子重命名与推测备份斩断长尾。

## 落伍慢节点推测执行与原子提交模拟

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

阶段尾声为超过阈值 `backup_trigger` 的落伍慢任务并发启动备份实例竞速，先完者经原子重命名幂等胜出，将测试阶段总耗时从 `42` 秒压至 `20` 秒。

## Spark 窄宽依赖划分与谱系局部恢复

<!-- 大纲 内存谱系恢复与通用计算图 -->

![](fig/spark_lineage_stages.svg){width=66%}

热 RDD 驻留集群内存消除多轮迭代磁盘开销；常态仅记录粗粒度转换谱系，节点分区丢失时按窄依赖单链回溯或从宽依赖上游落盘混洗桶局部重建。

## 沿宽依赖边界反向切分流水线阶段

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

调度器从动作算子反向遍历谱系，将连续窄依赖融合进同一单机内存流水线阶段，遇宽依赖则切分阶段并强制混洗落盘，超长迭代链辅以检查点截断。

## 通用数据流图与 Ray 动态任务加 Actor

![](fig/dag_actor_ray.svg){width=66%}

Dryad 与 Naiad 将拓扑扩展至带逻辑时间戳循环的数据流图；Ray 融合无状态远程任务与常驻 GPU 的有状态 Actor，依托两层去中心化调度支撑智能计算。

## 流式事件时间水位线与异步屏障快照

<!-- 大纲 有状态流处理与精确一次快照 -->

![](fig/stream_watermark_abs.svg){width=64%}

原生连续流引擎以源头事件时间保证结果可重现，靠单调水位线触发乱序窗口，并借 Chandy-Lamport 异步屏障对齐在不暂停流水线下达成精确一次状态快照。

## 有界乱序水位线推进与滚动窗口触发

```python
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

水位线按最大已见事件时间戳减去容忍度 $\Delta$ 单调推进，越过窗口右边界即触发聚合输出，超界迟到事件则安全分流至 `late_side_output` 侧输出流。

## 多通道屏障对齐与精确一次快照捕获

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

先收到屏障的快通道将后续记录挂入 `align_buf`，待全通道屏障对齐瞬间捕获精确前缀状态快照并释放缓冲，故障回滚重放即可达成不重不漏的精确一次语义。
