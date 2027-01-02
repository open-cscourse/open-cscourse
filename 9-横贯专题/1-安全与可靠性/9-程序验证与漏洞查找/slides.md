# 程序验证与漏洞查找

## 程序规约、霍尔逻辑与循环不变式
<!-- 大纲 形式化规约与演绎验证 -->

![](fig/hoare_loop_invariant.svg){width=54%}

形式化规约区分“坏事永不发生”的安全属性与“好事终将发生”的活性属性；霍尔逻辑借循环不变式与非负严格递减秩函数将无界循环归纳为四条有限纯数学验证义务。

## 最弱前置条件推演与验证条件生成

![](fig/wp_vc_pipeline.svg){width=54%}

最弱前置条件（WP）沿赋值、顺序与分支规则自后向前机械重写，将程序正确性化归为逻辑蕴含式 $P \Rightarrow \text{wp}(C, Q)$，在定长位向量语义下直接暴露中点加法回绕漏洞。

## DPLL(T) 与 CDCL(T) 自动定理证明求解

![](fig/cdcl_smt_arch.svg){width=54%}

SMT 求解器将布尔冲突驱动子句学习（CDCL）与位向量、数组和整数理论求解器耦合，对取反查询 $\neg \text{VC}$ 返回 UNSAT 即证全输入空间无错，返回 SAT 则吐出精确反例。

## 定长位向量二分中点反证求解实现

::: {.并排 left=58%}
```python
def verify_bv8_midpoint(use_safe_formula: bool) -> tuple[str, dict[str, int] | None]:
    """对 8 位无符号位向量二分中点规约执行最弱前置条件取反求解，判定 UNSAT 或输出反例。"""
    for low in range(256):
        for high in range(low, 256):
            if use_safe_formula:
                mid = (low + (((high - low) & 0xFF) >> 1)) & 0xFF
            else:
                mid = ((low + high) & 0xFF) >> 1
            if not (low <= mid <= high):
                return ("SAT", {"low": low, "high": high, "mid": mid})
    return ("UNSAT", None)
```

直接相加在 `low=1, high=255` 处模 256 回绕得 `mid=0`，被求解器立刻捕获为 SAT 反例；改用差值右移后遍历全部 32,896 组合法输入返回 UNSAT。
:::

## 双线程互斥协议有限状态模型检测

::: {.并排 left=58%}
```python
def model_check_mutex(use_peterson: bool) -> dict[str, object]:
    """对双线程并发状态图做广度优先可达性搜索，核验临界区互斥安全属性并提取最短反例迹。"""
    init = (0, 0, False, False, 0)
    queue = deque([init])
    parent: dict[tuple[int, int, bool, bool, int], tuple[int, int, bool, bool, int] | None] = {init: None}
    while queue:
        cur = queue.popleft()
        if cur[0] == 2 and cur[1] == 2:
            trace, node = [], cur
            while node is not None:
                trace.append(node)
                node = parent[node]
            return {"status": "VIOLATION", "trace": trace[::-1], "states": len(parent)}
        for nxt in _next_mutex_states(cur, use_peterson):
            if nxt not in parent:
                parent[nxt] = cur
                queue.append(nxt)
    return {"status": "VERIFIED", "trace": [], "states": len(parent)}
```

模型检测穷举非确定性并发交错图，5 步揪出朴素标志协议同时进入临界区的最短违规轨迹，并在 10 个可达状态上验证 Peterson 互斥协议。
:::

## 覆盖率引导灰盒模糊测试进化闭环
<!-- 大纲 模糊测试与混合符号执行 -->

![](fig/greybox_fuzz_loop.svg){width=54%}

编译器在基本块入口注入轻量边覆盖探针并更新 64 KiB 共享位图，凡触发新控制流边的变异样本即晋升语料库，将 32 位魔数盲猜从 $2^{32}$ 次压降至四千次量级。

## 灰盒进化与纯随机黑盒魔数突破对比

::: {.并排 left=58%}
```python
def fuzz_magic_bytes(target: bytes, max_steps: int, greybox: bool, seed: int = 42) -> dict[str, object]:
    """对比覆盖率引导灰盒模糊测试与纯随机黑盒模糊测试在多级字节分支目标上的突破步数。"""
    rng, n = random.Random(seed), len(target)
    corpus, seen_edges = [bytes(n)], {0}
    for step in range(1, max_steps + 1):
        if greybox:
            buf = bytearray(corpus[-1])
            buf[rng.randrange(n)] = rng.randrange(256)
            cand = bytes(buf)
        else:
            cand = bytes(rng.randrange(256) for _ in range(n))
        edge = _probe_prefix_edges(cand, target)
        if greybox and edge not in seen_edges:
            seen_edges.add(edge)
            corpus.append(cand)
        if edge == n:
            return {"cracked": True, "steps": step, "edges": len(seen_edges)}
    return {"cracked": False, "steps": max_steps, "edges": len(seen_edges)}
```

针对四字节目标，固定种子下灰盒模式沿四级边覆盖阶梯仅 4359 步成功破关，与理论期望 4096 步吻合，而 8000 步黑盒随机测试未能突破。
:::

## 符号执行、混合执行与混合模糊测试

![](fig/concolic_hybrid_flow.svg){width=54%}

混合执行在原生运行具体种子时旁路收集符号存储与路径约束，单点翻转未达分支交由 SMT 求解器一步破关，按需为停滞的灰盒模糊测试输送破门钥匙种子。

## 地址消毒器影子内存与红区拦截布局
<!-- 大纲 运行时动态消毒器 -->

![](fig/asan_shadow_redzone.svg){width=54%}

ASan 将每 8 字节对齐应用内存右移映射为 1 个有符号影子字节，配合对象两侧中毒红区与释放隔离队列，以约 2 倍耗时零漏报拦截 1 字节越界与释放后重用。

## 迷你地址消毒器红区与释放拦截实现

::: {.并排 left=58%}
```python
    def free(self, addr: int) -> None:
        """将已释放堆块对应的影子字节统一标记为 -2 并押入隔离区，拦截释放后重用。"""
        span_qwords = self.alloc_chunks.pop(addr)
        for q in range(span_qwords):
            self.shadow[(addr >> 3) + q] = -2

    def check_access(self, addr: int, length: int = 1) -> str:
        """在每次访存前核查 addr >> 3 处的有符号影子值，即时捕获 1 字节越界与 UAF。"""
        for a in range(addr, addr + length):
            s = self.shadow[a >> 3]
            if s != 0 and (a & 7) >= s:
                return "USE_AFTER_FREE" if s == -2 else "HEAP_BUFFER_OVERFLOW"
        return "OK"
```

由于红区与释放区影子值均为负数，单条有符号比较 `s != 0 and (a & 7) >= s` 即可同步捕获左越界、1 字节尾越界与释放后重用。
:::

## 端到端形式化验证系统与工程成本边界
<!-- 大纲 端到端验证系统与协同防线 -->

![](fig/verified_systems_chain.svg){width=54%}

seL4、CompCert、FSCQ 与 EverCrypt 闭合了从抽象规约到机器码及断电恢复的信任链；因证明脚本膨胀 5 至 20 倍，工业界将其精准投向万行级核心可信计算基。

## 形式化验证与自动化漏洞查找技术对照

| 技术路线 | 核心作用机理 | 保障强度与优势 | 主要瓶颈与适用规模 |
| --- | --- | --- | --- |
| 演绎验证（Hoare / SMT） | WP 推演、循环不变式与位向量求解 | 全输入空间数学无错证明 | 5 至 20 倍证明脚本，适用万行级 TCB |
| 模型检测（TLA+ / Spin） | 有限状态图可达搜索与时序逻辑 | 自动提取极端并发反例迹 | 状态空间指数爆炸，适用核心共识协议 |
| 灰盒模糊测试与消毒器 | 边位图语料进化加影子内存红区 | 每秒万次吞吐与零静默漏报 | 仅证有错难证无错，适用千万行软件 |
| 混合符号执行（KLEE / SAGE） | 具体轨迹收集约束并翻转分支求解 | 一步算穿 32 位魔数与线性校验 | $2^d$ 路径爆炸与哈希不可逆，按需破关 |

最小可信计算基依托形式化证明筑牢数学底线，庞大外围软件生态依托混合模糊测试与动态消毒器全天候持续排雷。
