# 测试方法

## 本节逻辑脉络与核心问题

<!-- 大纲 测试本质与测试金字塔 -->

![](fig/roadmap.svg){width=74%}

测试在交付上线与芯片流片前主动构造激励与预言以暴露潜伏缺陷。本节依次探讨因果链与测试金字塔、控制流覆盖与依赖隔离、性质收缩与灰盒模糊以及处理器差分验证。

## 缺陷激活因果链与测试金字塔权衡

![](fig/fault_pyramid.svg){width=72%}

静态缺陷须依次满足可达、感染、传播与显露四项条件方能被捕获；以七成微秒级单元测试为基座配合持续回归测试，可将缺陷拦截在低修复成本的早期编码阶段。

## 控制流覆盖率盲区与外部依赖隔离

<!-- 大纲 控制流覆盖与依赖隔离 -->

![](fig/cfg_coverage.svg){width=72%}

省略显式假分支时百分百语句覆盖仍会漏检零窗口除零路径；借助测试桩件注入受控输入、借助模拟对象记录外发副作用，可消除时钟与网络引发的偶发失效。

## 百分百语句覆盖反例与确定性测试替身

::: {.并排 left=51%}
```python
def compute_batch_quota(requests, limit, bonus, win, cov):
    """计算单窗口批处理配额，含隐式假分支与零窗口除零边界缺陷。"""
    cov.stmt(1)
    if cov.branch("cap", requests > limit):
        cov.stmt(2)
        requests = limit
    cov.stmt(3)
    if cov.branch("bonus", bonus and win > 0):
        cov.stmt(4)
        requests += 4
    cov.stmt(5)
    return requests // win
```

```python
def guard_window_traffic(count, max_qps, window_start, clock, alert_sink):
    """借助注入的时钟桩件与告警模拟对象执行纯确定性的速率阈值守卫。"""
    elapsed = max(1, clock.now() - window_start)
    qps = count / elapsed
    if qps > max_qps:
        alert_sink.send("OVERLOAD", round(qps, 2))
        return False
    return True
```
:::

用例 `(12, 10, True, 4)` 跑满左栏全部语句却仅覆盖一半分支而漏掉 `win=0` 除零；右栏通过注入 `clock` 桩件与 `alert_sink` 模拟对象实现微秒级确定性断言。

## 性质测试反例收缩与灰盒模糊反馈闭环

<!-- 大纲 性质收缩与灰盒模糊 -->

![](fig/fuzz_shrinking.svg){width=72%}

性质测试声明全体输入须满足的通用不变量并通过贪心收缩自动提炼极简反例；灰盒模糊测试依托基本块转移边命中位图反馈，将指数级盲猜降维为逐级进化攀登。

## 往返恒等不变量与游程溢出缺陷检出

::: {.并排 left=52%}
```python
def rle_encode_buggy(items):
    """游程编码示意，连续元素超 8 个时静默截断。"""
    if not items:
        return []
    out = []
    cur, run = items[0], 1
    for x in items[1:]:
        if x == cur:
            run += 1
        else:
            out.append((min(run, 8), cur))
            cur, run = x, 1
    out.append((min(run, 8), cur))
    return out
```

```python
def rle_decode(pairs):
    """将游程编码对列表还原为原始序列。"""
    out = []
    for count, sym in pairs:
        out.extend([sym] * count)
    return out
```
:::

短样例极易漏掉 `min(run, 8)` 跨块截断；声明往返恒等律并配合贪心收缩，可从杂乱长序列自动收敛至 `9` 个连续 `0`。

## 编译插桩边覆盖追踪与灰盒进化模糊

::: {.并排 left=48%}
```python
    def enter(curr_bb, bucket=1):
        nonlocal prev_bb
        edges.add(((prev_bb >> 1) ^ curr_bb, bucket))
        prev_bb = curr_bb
```

```python
def coverage_guided_fuzz(seed_bytes, budget, rng):
    """基于边覆盖位图反馈的灰盒变异模糊测试循环。"""
    corpus = [bytearray(seed_bytes)]
    seen_edges = set()
    for step in range(1, budget + 1):
        parent = corpus[-1] if rng.random() < 0.7 else rng.choice(corpus)
        child = bytearray(parent)
        child[rng.randrange(len(child))] = rng.randrange(256)
        try:
            _, edges = parse_frame_instrumented(child)
        except ValueError as exc:
            return bytes(child), step, len(seen_edges) + 1, str(exc)
        if not edges.issubset(seen_edges):
            seen_edges.update(edges)
            corpus.append(child)
    return None, budget, len(seen_edges), ""
```
:::

转移边哈希 `(prev_bb >> 1) ^ curr_bb` 保留跳转方向并规避碰撞；解锁新边的均匀字节变异样本持续晋升入库，五千余步即穿透五层魔数校验捕获深层溢出。

## 差分测试与处理器提交级协同锁步验证

<!-- 大纲 差分测试与处理器验证 -->

![](fig/processor_difftest.svg){width=72%}

受约束随机指令流同步驱动串行黄金指令集模拟器与待测五级流水线，在每条指令退休提交点即时核对 `PC`、通用寄存器、CSR 与内存写轨迹，当拍冻结硬件状态偏差。

## 流水线旁路优先级缺陷与提交锁步核验

::: {.并排 left=47%}
```python
    def _read_op(self, rs):
        if rs == 0:
            return 0
        mem_rd, mem_val = self.pipe_mem
        wb_rd, wb_val = self.pipe_wb
        if self.bug_mode == "bypass_priority":
            if wb_rd == rs:
                return wb_val
            if mem_rd == rs:
                return mem_val
        else:
            if mem_rd == rs:
                return mem_val
            if wb_rd == rs:
                return wb_val
        return self.regs[rs]
```

```python
def run_difftest(prog, bug_mode=None):
    """驱动黄金参考模型与流水线待测模型逐条提交锁步比对，失配时立即返回第一现场。"""
    golden = GoldenISASim(prog)
    dut = PipelineDUT(prog, bug_mode=bug_mode)
    fields = ("pc", "wb_rd", "wb_val", "mepc", "mcause", "mem_w")
    for idx in range(len(prog)):
        g_rec = golden.step()
        d_rec = dut.step()
        if g_rec != d_rec:
            diff_key = next(fields[i] for i in range(len(fields)) if g_rec[i] != d_rec[i])
            return False, idx, diff_key, g_rec, d_rec
        if g_rec[0] != golden.pc and golden.pc == TRAP_VECTOR:
            break
    return True, len(prog), "", None, None
```
:::

连续两条指令写同号寄存器时，先匹配 `WB` 再匹配 `MEM` 会误取两拍前陈旧值；`run_difftest` 在退休当拍即时捕获目的寄存器写回值与精确异常写使能偏差。
