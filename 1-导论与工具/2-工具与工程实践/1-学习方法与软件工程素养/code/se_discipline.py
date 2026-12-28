"""1.2.1 学习方法与软件工程素养配套教学示意模型（纯 Python 标准库实现）。"""
import math


def reduce_failing_input(seq, is_failing):
    """通过分块二分裁剪将触发故障的长输入序列缩减为最小可复现示例（MRE）。"""
    assert is_failing(seq), "初始输入序列必须能够稳定复现目标故障"
    cur, gran = list(seq), 2
    while len(cur) >= 2 and gran <= len(cur):
        step = max(1, len(cur) // gran)
        for start in range(0, len(cur), step):
            cand = cur[:start] + cur[start + step :]
            if cand and is_failing(cand):
                cur, gran = cand, max(2, gran - 1)
                break
        else:
            gran = gran + 1 if gran == len(cur) else min(len(cur), gran * 2)
    return cur


class LeakyQueue:
    """反面示例，直接暴露底层可变列表导致外部代码可绕过容量约束破坏不变量。"""

    def __init__(self, capacity):
        self.capacity = capacity
        self.items = []

    def enqueue(self, val):
        if len(self.items) >= self.capacity:
            raise OverflowError("queue full")
        self.items.append(val)


class BoundedRingQueue:
    """封装内部环形数组并通过 check_rep 守护表示不变量的有界先进先出队列。"""

    def __init__(self, capacity):
        if capacity <= 0:
            raise ValueError("capacity must be positive")
        self._cap = capacity
        self._buf = [None] * capacity
        self._head = 0
        self._size = 0
        self.check_rep()

    def check_rep(self):
        """校验环形队列的表示不变量，一旦内部状态失真立即触发断言失败。"""
        assert self._cap > 0 and len(self._buf) == self._cap
        assert 0 <= self._head < self._cap
        assert 0 <= self._size <= self._cap
        for offset in range(self._size, self._cap):
            phys_idx = (self._head + offset) % self._cap
            assert self._buf[phys_idx] is None, "unused slot must be cleared"

    def enqueue(self, item):
        """前置条件为队列未满且元素非空；后置条件为元素追加至抽象序列尾部。"""
        if item is None:
            raise ValueError("None item is reserved for empty slots")
        if self._size == self._cap:
            raise OverflowError("BoundedRingQueue is full")
        tail = (self._head + self._size) % self._cap
        self._buf[tail] = item
        self._size += 1
        self.check_rep()

    def dequeue(self):
        """前置条件为队列非空；后置条件为弹出并返回抽象序列首元素且清空原槽位。"""
        if self._size == 0:
            raise IndexError("BoundedRingQueue is empty")
        item = self._buf[self._head]
        self._buf[self._head] = None
        self._head = (self._head + 1) % self._cap
        self._size -= 1
        self.check_rep()
        return item

    def to_list(self):
        """抽象函数映射，返回全新列表副本以防止外部修改破坏内部表示。"""
        return [self._buf[(self._head + i) % self._cap] for i in range(self._size)]


def compare_integration_strategies(num_modules, defect_prob):
    """定量对比一次性大爆炸联调与小步垂直切片增量集成的嫌疑故障范围。"""
    if num_modules <= 0 or not (0.0 <= defect_prob < 1.0):
        raise ValueError("invalid module count or defect probability")
    big_bang_suspect_subsets = (1 << num_modules) - 1
    big_bang_fail_prob = 1.0 - ((1.0 - defect_prob) ** num_modules)
    return {
        "big_bang_suspect_subsets": big_bang_suspect_subsets,
        "big_bang_fail_prob": round(big_bang_fail_prob, 4),
        "incremental_suspects_per_step": 1,
        "incremental_regression_runs": num_modules,
    }


def normalize_latencies(samples_ms, baseline_ms):
    """利用前置与后置契约断言拦截非法计时脏数据，计算中位数、P95 延迟与加速比。"""
    if not samples_ms or baseline_ms <= 0.0 or not math.isfinite(baseline_ms):
        raise ValueError("precondition failed: empty samples or invalid baseline")
    for val in samples_ms:
        if not math.isfinite(val) or val <= 0.0:
            raise ValueError("precondition failed: non-positive or NaN latency sample")
    ordered = sorted(samples_ms)
    n = len(ordered)
    median_ms = ordered[n // 2] if n % 2 == 1 else 0.5 * (ordered[n // 2 - 1] + ordered[n // 2])
    p95_idx = min(n - 1, max(0, math.ceil(0.95 * n) - 1))
    p95_ms = ordered[p95_idx]
    speedup = baseline_ms / median_ms
    assert p95_ms >= median_ms > 0.0 and speedup > 0.0, "postcondition violated"
    return {"median_ms": median_ms, "p95_ms": p95_ms, "median_speedup": round(speedup, 3)}


def trace_request_lifecycle(entry_fn, call_graph, field_ops, target_field):
    """沿入口函数提取主干调用链，并汇总目标核心状态字段的读写生命周期位置。"""
    spine, visited = [], set()
    stack = [entry_fn]
    while stack:
        fn = stack.pop(0)
        if fn in visited:
            continue
        visited.add(fn)
        spine.append(fn)
        for callee in call_graph.get(fn, []):
            if callee not in visited:
                stack.append(callee)
    writers = [fn for fn in spine if target_field in field_ops.get(fn, {}).get("writes", ())]
    readers = [fn for fn in spine if target_field in field_ops.get(fn, {}).get("reads", ())]
    return {"call_spine": spine, "writers": writers, "readers": readers}
