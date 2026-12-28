"""验证 4.3.7 大数据计算配套代码与正文及幻灯片一致性（运行命令为 python3 test.py）。"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import bigdata_compute as bc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. MapReduce 两阶段混洗与本地 Combiner 削减跨网混洗记录数验证
doc_splits = [
    [(0, "spark gfs spark spark"), (1, "mapreduce gfs spark")],
    [(2, "flink spark flink flink"), (3, "gfs gfs mapreduce")],
]
map_wc = lambda _k, line: [(w, 1) for w in line.split()]
sum_fn = lambda _k, vs: sum(vs)

out_plain, shuf_plain = bc.run_mapreduce(doc_splits, map_wc, sum_fn, num_reducers=2)
out_comb, shuf_comb = bc.run_mapreduce(doc_splits, map_wc, sum_fn, num_reducers=2, combiner_fn=sum_fn)
flat_plain = dict(kv for part in out_plain.values() for kv in part)
flat_comb = dict(kv for part in out_comb.values() for kv in part)
report(
    "mapreduce_and_combiner",
    flat_plain == flat_comb == {"flink": 3, "gfs": 4, "mapreduce": 2, "spark": 5}
    and shuf_plain == 14
    and shuf_comb == 7,
    f"shuffle_records plain={shuf_plain} -> combiner={shuf_comb}",
)

# 2. Map/Reduce 崩溃不对称重算边界与落伍慢节点推测执行 + 原子重命名幂等提交
sim = bc.simulate_fault_and_straggler([8.0, 9.0, 10.0, 42.0], backup_trigger=15.0, backup_duration=5.0)
report(
    "mr_fault_and_straggler",
    sim["rerun_completed_map"] == 1
    and sim["rerun_completed_reduce"] == 0
    and sim["no_spec_makespan"] == 42.0
    and sim["spec_makespan"] == 20.0
    and sim["committed"][3] == "backup_3",
    f"makespan={sim['no_spec_makespan']}->{sim['spec_makespan']} winner={sim['committed'][3]}",
)

# 3. Spark 窄依赖/宽依赖阶段切分、单分区丢失局部谱系恢复与检查点截断
raw = bc.MiniRDD(
    "hdfs_logs",
    3,
    "source",
    [],
    data=[
        [("api", 10), ("db", 4)],
        [("api", 20), ("cache", 2)],
        [("db", 16), ("api", 5)],
    ],
)
parsed = raw.filter(lambda kv: kv[1] >= 4, name="filter_ge4").map(lambda kv: (kv[0], kv[1] * 2), name="scale2")
agg = parsed.reduce_by_key(lambda a, b: a + b, num_parts=2, name="sum_by_svc").cache()
final_rdd = agg.map(lambda kv: (kv[0], kv[1] + 1), name="post_map")

stages = bc.plan_stages(final_rdd)
engine = bc.LineageEngine()
first_res = sorted(engine.collect(final_rdd))
before_crash_raw_evals = sum(v for (rname, _), v in engine.eval_counts.items() if rname == "hdfs_logs")

# 模拟丢失 sum_by_svc 的第 1 号内存分区，验证仅局部重算该分区且上游无需重新扫描 HDFS
engine.drop_memory_partition(agg, 1)
recovered_res = sorted(engine.collect(final_rdd))
after_crash_raw_evals = sum(v for (rname, _), v in engine.eval_counts.items() if rname == "hdfs_logs")
agg_p0_evals = engine.eval_counts[("sum_by_svc", 0)]
agg_p1_evals = engine.eval_counts[("sum_by_svc", 1)]

# 设置检查点后截断上游谱系
engine.checkpoint(agg)
report(
    "spark_stages_and_lineage",
    stages == [["hdfs_logs", "filter_ge4", "scale2"], ["sum_by_svc", "post_map"]]
    and first_res == recovered_res == [("api", 71), ("db", 41)]
    and before_crash_raw_evals == after_crash_raw_evals == 3
    and agg_p0_evals == 1
    and agg_p1_evals == 2
    and agg.parents == [],
    f"stages={stages} agg_evals=({agg_p0_evals},{agg_p1_evals})",
)


# 4. Ray 风格动态远程任务（对象谱系重建）与有状态 GPU Actor 混合协同
class ScoringActor:
    def __init__(self, weight):
        self.weight = weight
        self.calls = 0

    def score_and_update(self, tokens):
        self.calls += 1
        val = len(tokens) * self.weight
        self.weight += 1
        return val


ray_rt = bc.MiniRayRuntime()
obj_tokens = ray_rt.remote_task(lambda text: [w.lower() for w in text.split()], "Distributed Ray Actor Pipeline")
ray_rt.evict_object(obj_tokens)  # 模拟共享内存对象驱逐丢失，按对象谱系透明重算
actor_ref = ray_rt.create_actor("gpu_scorer", ScoringActor, 10)
s1 = ray_rt.call_actor(actor_ref, "score_and_update", obj_tokens)
s2 = ray_rt.call_actor(actor_ref, "score_and_update", obj_tokens)
report(
    "ray_task_and_actor",
    s1 == 40 and s2 == 44 and ray_rt.actors["gpu_scorer"].calls == 2,
    f"scores=({s1},{s2})",
)

# 5. 流式事件时间水位线滚动窗口与超界迟到事件侧输出分流
win_op = bc.EventTimeWindowOperator(window_size=5, max_out_of_orderness=5)
# 依次到达 ts = 102, 108, 104(乱序但在容忍界内), 110(推进水位线至 105 触发 [100,105)), 103(超界迟到)
for ts, val in [(102, 10), (108, 20), (104, 15), (110, 30), (103, 99)]:
    win_op.process_event(ts, val)
report(
    "event_time_watermark_window",
    win_op.emitted == [(100, 105, 25)] and win_op.late_side_output == [(103, 99)],
    f"emitted={win_op.emitted} late={win_op.late_side_output}",
)

# 6. Chandy-Lamport 异步屏障对齐快照与精确一次故障回滚一致性
abs_op = bc.BarrierAlignedOperator(num_channels=2)
abs_op.process(0, ("clicks", 5))
abs_op.process(0, ("BARRIER", 1))
# 快通道 0 在屏障 1 之后抢先到达的快照 2 增量必须被暂存，不得污染快照 1
abs_op.process(0, ("clicks", 100))
abs_op.process(1, ("clicks", 7))
abs_op.process(1, ("BARRIER", 1))  # 慢通道 1 屏障抵达，对齐完成生成快照 1 (clicks=12)，随后释放暂存 +100
state_after_align = dict(abs_op.state)
# 模拟快照 1 之后发生故障，回滚至快照 1 并仅重放屏障 1 之后的事件 ("clicks", 100)
abs_op.process(1, ("clicks", 50))  # 崩溃前的脏增量
abs_op.restore(1)
abs_op.process(0, ("clicks", 100))
report(
    "chandy_lamport_abs_exactly_once",
    abs_op.snapshots[1] == {"clicks": 12}
    and state_after_align == {"clicks": 112}
    and abs_op.state == {"clicks": 112},
    f"snap1={abs_op.snapshots[1]} recovered={abs_op.state}",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])

print("代码一致性检查完成")
sys.exit(0 if ok else 1)
