"""4.3.7 大数据计算教学示意代码，涵盖 MapReduce、Spark 谱系、Actor 任务与流式计算。"""
import zlib


def stable_part(key, num_parts):
    """使用确定性 CRC32 哈希将中间键映射到归约分区编号。"""
    return zlib.crc32(str(key).encode("utf-8")) % num_parts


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


def simulate_fault_and_straggler(map_durations, backup_trigger=15.0, backup_duration=5.0):
    """对比已完成 Map/Reduce 节点崩溃的重算差异，并模拟推测备份任务与原子重命名提交。"""
    # Map 中间文件位于崩溃节点本地磁盘，即便已完成也必须重跑；Reduce 输出在 GFS 三副本，已完成无需重跑
    rerun_on_map_crash = 1
    rerun_on_reduce_crash = 0
    committed = {}
    finish_times = []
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
    return {
        "rerun_completed_map": rerun_on_map_crash,
        "rerun_completed_reduce": rerun_on_reduce_crash,
        "no_spec_makespan": max(map_durations),
        "spec_makespan": max(finish_times),
        "committed": committed,
    }


class MiniRDD:
    """不可变弹性分布式数据集教学模型，记录粗粒度转换谱系与窄宽依赖类型。"""

    def __init__(self, name, num_parts, dep_type, parents, compute_fn=None, data=None, agg_fn=None):
        self.name = name
        self.num_parts = num_parts
        self.dep_type = dep_type  # "source" | "narrow" | "wide"
        self.parents = list(parents)
        self.compute_fn = compute_fn
        self.source_data = data
        self.agg_fn = agg_fn
        self.persisted = False

    def map(self, fn, name="map"):
        return MiniRDD(name, self.num_parts, "narrow", [self], compute_fn=lambda recs: [fn(x) for x in recs])

    def filter(self, pred, name="filter"):
        return MiniRDD(name, self.num_parts, "narrow", [self], compute_fn=lambda recs: [x for x in recs if pred(x)])

    def reduce_by_key(self, agg_fn, num_parts=None, name="reduceByKey"):
        out_parts = num_parts or self.num_parts
        return MiniRDD(name, out_parts, "wide", [self], agg_fn=agg_fn)

    def cache(self):
        self.persisted = True
        return self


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


class LineageEngine:
    """支持内存分区缓存、混洗桶落盘、单分区故障局部谱系重算与检查点截断的执行引擎。"""

    def __init__(self):
        self.mem_cache = {}
        self.shuffle_files = {}
        self.checkpoints = {}
        self.eval_counts = {}

    def checkpoint(self, rdd):
        """将指定 RDD 全部分区持久化至可靠检查点存储，并截断其上游祖先谱系。"""
        self.checkpoints[rdd.name] = [list(self.eval_partition(rdd, p)) for p in range(rdd.num_parts)]
        rdd.parents = []
        rdd.dep_type = "source"

    def drop_memory_partition(self, rdd, part_id):
        """模拟执行器节点内存丢失指定 RDD 的单个缓存分区。"""
        self.mem_cache.pop((rdd.name, part_id), None)

    def _ensure_shuffle(self, wide_rdd):
        parent = wide_rdd.parents[0]
        key = (wide_rdd.name, parent.name)
        if key in self.shuffle_files:
            return self.shuffle_files[key]
        buckets = [[[] for _ in range(wide_rdd.num_parts)] for _ in range(parent.num_parts)]
        for p in range(parent.num_parts):
            for k, v in self.eval_partition(parent, p):
                buckets[p][stable_part(k, wide_rdd.num_parts)].append((k, v))
        self.shuffle_files[key] = buckets
        return buckets

    def eval_partition(self, rdd, part_id):
        """按谱系惰性求值单个分区，故障后仅重算受影响的丢失分区分支。"""
        if (rdd.name, part_id) in self.mem_cache:
            return self.mem_cache[(rdd.name, part_id)]
        if rdd.name in self.checkpoints:
            return list(self.checkpoints[rdd.name][part_id])

        self.eval_counts[(rdd.name, part_id)] = self.eval_counts.get((rdd.name, part_id), 0) + 1
        if rdd.dep_type == "source":
            res = list(rdd.source_data[part_id])
        elif rdd.dep_type == "narrow":
            parent_recs = self.eval_partition(rdd.parents[0], part_id)
            res = rdd.compute_fn(parent_recs)
        else:
            buckets = self._ensure_shuffle(rdd)
            grouped = {}
            for m_idx in range(len(buckets)):
                for k, v in buckets[m_idx][part_id]:
                    grouped.setdefault(k, []).append(v)
            res = []
            for k in sorted(grouped):
                acc = grouped[k][0]
                for item in grouped[k][1:]:
                    acc = rdd.agg_fn(acc, item)
                res.append((k, acc))

        if rdd.persisted:
            self.mem_cache[(rdd.name, part_id)] = res
        return res

    def collect(self, rdd):
        out = []
        for p in range(rdd.num_parts):
            out.extend(self.eval_partition(rdd, p))
        return out


class MiniRayRuntime:
    """无状态远程任务（共享对象谱系恢复）与有状态 Actor 混合编排教学运行时。"""

    def __init__(self):
        self.object_store = {}
        self.object_lineage = {}
        self.actors = {}
        self._seq = 0

    def remote_task(self, fn, *args):
        self._seq += 1
        obj_id = f"obj_{self._seq}"
        self.object_lineage[obj_id] = (fn, args)
        resolved = [self.get(a) if isinstance(a, str) and a.startswith("obj_") else a for a in args]
        self.object_store[obj_id] = fn(*resolved)
        return obj_id

    def evict_object(self, obj_id):
        self.object_store.pop(obj_id, None)

    def get(self, obj_id):
        if obj_id not in self.object_store:
            fn, args = self.object_lineage[obj_id]
            resolved = [self.get(a) if isinstance(a, str) and a.startswith("obj_") else a for a in args]
            self.object_store[obj_id] = fn(*resolved)
        return self.object_store[obj_id]

    def create_actor(self, name, cls, *args):
        self.actors[name] = cls(*args)
        return name

    def call_actor(self, name, method, *args):
        resolved = [self.get(a) if isinstance(a, str) and a.startswith("obj_") else a for a in args]
        return getattr(self.actors[name], method)(*resolved)


class EventTimeWindowOperator:
    """基于事件时间与有界乱序水位线的滚动窗口聚合算子。"""

    def __init__(self, window_size, max_out_of_orderness):
        self.window_size = window_size
        self.delta = max_out_of_orderness
        self.max_ts = -10**9
        self.watermark = -10**9
        self.windows = {}
        self.closed_ends = set()
        self.emitted = []
        self.late_side_output = []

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


class BarrierAlignedOperator:
    """基于 Chandy-Lamport 双通道屏障对齐的有状态流算子精确一次快照模拟。"""

    def __init__(self, num_channels=2):
        self.num_channels = num_channels
        self.state = {}
        self.blocked = set()
        self.align_buf = {c: [] for c in range(num_channels)}
        self.snapshots = {}
        self.active_barrier = None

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

    def restore(self, snap_id):
        self.state = dict(self.snapshots[snap_id])
        self.blocked.clear()
        for c in range(self.num_channels):
            self.align_buf[c] = []
