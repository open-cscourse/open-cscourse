# 学习方法与软件工程素养

## 本节逻辑脉络与核心问题

<!-- 大纲 科学求证、学术诚信与定量表达 -->

![](fig/roadmap.svg){width=74%}

从百行语法练习迈向数万行真实系统，工具之上更依赖人的工程纪律。本节依次剖析科学实验求证闭环与学术诚信、定量技术表达与最小可复现提问、抽象契约与小步增量开发，以及防御式编码与大型源码双轨阅读。

## 系统课程科学求证闭环与学术诚信底线

![](fig/learning_loop.svg){width=75%}

摒弃同时乱改多处参数的盲目试错，依托一手手册与源码建立心智模型、推导可证伪预测并执行单变量最小受控实验；辅助工具可用于辨析概念，提交的每一行代码与数据必须亲自核验并独立承担全部工程责任。

## 定量技术表达与最小可复现示例自动缩减

```python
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
```

技术报告须以明确基线、测试床参数与中位数及 P95 尾延迟取代模糊形容词；高效提问应借助分块二分裁剪提交最小可复现示例。

## 抽象规格契约、表示独立性与表示不变量

<!-- 大纲 抽象契约、模块化与小步增量开发 -->

![](fig/abstraction_contract.svg){width=74%}

规格契约以前置条件与后置条件在调用方和实现方之间筑起防火墙，赋予模块替换底层结构的表示独立性，并以 `check_rep()` 守护不变量。

## 封装环形队列的表示不变量自检实现

::: {.并排 left=50%}
```python
    def check_rep(self):
        """校验环形队列的表示不变量，一旦内部状态失真立即触发断言失败。"""
        assert self._cap > 0 and len(self._buf) == self._cap
        assert 0 <= self._head < self._cap
        assert 0 <= self._size <= self._cap
        for offset in range(self._size, self._cap):
            phys_idx = (self._head + offset) % self._cap
            assert self._buf[phys_idx] is None, "unused slot must be cleared"
```

```python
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
```
:::

私有化环形数组并在每次状态更新出口调用 `check_rep()`，既杜绝了外部篡改的表示暴露，又能在游标或清零出错时当场捕获。

## 一次性大爆炸集成与小步垂直切片增量开发

![](fig/incremental_dev.svg){width=75%}

将 $k$ 个未验证模块留到截止前夕一次性拼装会产生 $2^k - 1$ 种嫌疑交互组合；首日打通端到端最小可行骨架并每次仅叠加单个薄切片配合自动化回归测试，可将单步排错范围恒定锁在 $O(1)$。

## 防御式契约断言拦截静默脏数据扩散

<!-- 大纲 防御式整洁编码与大型源码阅读 -->

```python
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
```

可维护代码要求意图命名携带物理单位、函数单一职责且注释聚焦契约与取舍；在模块边界执行尽早失败的前置与后置断言，可防止负数计时或 `NaN` 静默污染下游报表。

## 陌生大规模系统源码的双轨交叉阅读法

![](fig/code_reading.svg){width=75%}

面对数万行以上陌生代码库切忌按文件名顺序通读，应纵向从入口或单元测试提取 3 至 5 层主干调用链，横向锁定核心数据结构状态字段的创建与改写位置，在两轨交汇处通过加断言实证闭环。
