# 测试方法

## 测试证伪本质与测试金字塔经济学
<!-- 大纲 测试金字塔与确定性隔离 -->

![](fig/test_pyramid.svg){width=64%}

静态缺陷须依次满足可达、感染、传播与预言显露四步条件方能被测试捕获。以七成微秒级隔离单元测试为基座配合持续回归测试网，可将缺陷拦截在低修复成本的本地编码阶段。

## 等价类边界探测与测试替身隔离

![](fig/boundary_isolation.svg){width=64%}

差一错误密集爆发于等价类分界线两侧，边界值分析专门紧贴区间上下界与系统极值取样。依赖注入利用测试桩件提供固定输入并用模拟对象记录外发副作用，根除偶发失效测试。

## 时钟桩件与模拟对象的确定性单测

::: {.并排 left=55%}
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

限流守卫函数剥离了操作系统物理墙钟与真实网络套接字耦合，全部通过参数注入的 `clock` 与 `alert_sink` 完成外部交互。

测试时注入返回固定时间戳的 `StubClock` 与记录调用列表的 `MockAlertSink`，无需真实休眠即可在微秒级精确断言超限告警载荷。
:::

## 控制流图与百分百语句覆盖盲区
<!-- 大纲 控制流覆盖与自动激励生成 -->

![](fig/cfg_blindspot.svg){width=64%}

省略显式假分支时，单条全真用例即可跑满全部五条显式语句拿到 100% 语句覆盖率。两条虚线隐式假分支均未触达，分支覆盖率仅 50%，导致零窗口除零崩溃从门禁逃逸。

## 批处理配额函数的分支覆盖追踪

::: {.并排 left=55%}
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

常规用例 `(12, 10, True, 4)` 令两个布尔判定均取真并返回正常配额 3，五条显式语句全部执行但假分支全数漏检。

唯有补齐 `win=0` 假分支并按修正条件判定覆盖准则独立翻转每个原子布尔条件，才能当场暴露末尾整除语句的除零异常。
:::

## 覆盖率强度阶梯与变异测试杀死率

![](fig/mcdc_mutation.svg){width=64%}

结构覆盖率仅度量缺陷可达性而不衡量断言显露能力，无断言测试可刷出虚假高覆盖。变异测试自动向源码植入边界与算术变异体，凭测试集报错杀死率定量审计测试预言的真实强度。

## 性质测试不变量与最小反例自动收缩

![](fig/property_shrinking.svg){width=64%}

性质测试声明全体合法输入须满足的往返恒等律或守恒不变量，突破手工样例的同源思维盲区。撞出含噪失败样本后，贪心收缩引擎自动折半删减片段并归零数值以提炼极小复现反例。

## 往返恒等不变量与游程截断缺陷检出

::: {.并排 left=55%}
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

短样例测试极易漏掉 `min(run, 8)` 在连续相同符号超过 8 个时漏做跨块拆分的静默截断缺陷。

声明编解码往返恒等性质并接入贪心收缩器后，可从 28 元素含噪随机失败序列自动收敛至 9 个连续 0 的极简复现边界。
:::

## 覆盖率引导灰盒模糊测试边反馈闭环

![](fig/greybox_fuzzing.svg){width=64%}

多层协议魔数校验构成指数级概率高墙，令无内部反馈的黑盒盲目随机测试寸步难行。灰盒模糊测试依托编译插桩采集转移边覆盖位图，将解锁新分支的变异样本持续晋升回种子语料库。

## 边哈希插桩与灰盒进化模糊循环

::: {.并排 left=55%}
```python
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
```

基本块插桩通过移位异或哈希 `(prev_bb >> 1) ^ curr_bb` 打破对称交换律，准确区分双向跳转方向并记录命中计数桶。

进化循环将解锁新转移边的样本晋升入库，从全零种子出发仅用 5218 步均匀单字节变异即穿透五层魔数校验捕获深层溢出。
:::

## 处理器软硬件协同与提交级差分锁步
<!-- 大纲 差分测试与处理器协同验证 -->

![](fig/processor_difftest.svg){width=64%}

复杂随机指令流缺乏简短公式预言，差分测试以串行无冒险的黄金参考模拟器充当在线标尺。受约束随机指令聚焦热点寄存器激发冒险，在每条指令退休提交点当拍核对架构状态。

## 流水线旁路优先级缺陷与提交锁步核验

::: {.并排 left=55%}
```python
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

连续两拍改写同号热点寄存器时，旁路多路器若先匹配写回级再匹配访存级会误取两拍前的陈旧结果。

锁步引擎在每条指令退休当拍逐项比对六元组状态，即时冻结目的寄存器写回值失配与除零精确异常写使能违例的第一现场。
:::
