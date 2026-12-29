# 程序验证与漏洞查找

## 确定性软件缺陷与双轨治理脉络

<!-- 大纲 程序规约与形式化验证 -->

![](fig/roadmap.svg){width=73%}

硬件冗余仅能掩蔽独立随机故障，同源软件缺陷会在全副本一致算错。本节贯通形式化验证数理支柱、核心系统软件端到端精化证明与千万行级自动化漏洞挖掘。

## 霍尔逻辑、最弱前置条件与 SMT 求解闭环

![](fig/hoare_wp_smt.svg){width=73%}

循环不变式与秩函数将无界循环拆解为有限条验证条件；取反后交由 SMT 位向量求解器裁决，返回 `UNSAT` 即证全输入空间无错，返回 `SAT` 则直接吐出具体溢出反例。

## 定长位向量二分中点规约验证与溢出反例提取

$$\text{VC} \equiv (0 \le \text{low} \le \text{high} < 2^w) \Rightarrow (\text{low} \le \text{mid} \le \text{high})$$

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

直接相加公式在 `low=1, high=255` 处发生模 256 回绕并被求解器当场捕获为 `SAT` 反例；先求差再右移公式则在全定义域被证明为 `UNSAT`。

## 并发协议有限状态模型检测与最短反例迹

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

模型检测器穷举非确定性线程交错状态图，5 步揪出朴素标志协议同时闯入临界区的违规执行迹，并在全部可达状态上验证 Peterson 互斥协议。

## 系统软件形式化验证里程碑与精化证明边界

<!-- 大纲 系统软件的形式化验证 -->

![](fig/verified_systems.svg){width=73%}

seL4、CompCert、FSCQ 与 EverCrypt 闭合了从抽象规约经可信编译至机器码及断电恢复的信任链；受限于 5 至 20 倍证明脚本膨胀比，工程上聚焦投入极小 TCB 核心。

## 灰盒模糊测试、混合符号执行与消毒器协同

<!-- 大纲 自动化漏洞查找 -->

![](fig/fuzz_symex_asan.svg){width=73%}

灰盒变异凭基本块边位图高速铺开常规分支，混合符号执行在停滞窄魔数分支处翻转路径约束精确破关，ASan 影子内存全程将静默越界放大为即时崩溃。

## 覆盖率引导灰盒模糊测试对比随机黑盒测试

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

面对 32 位四字节魔数门卫，纯随机黑盒测试期望需 $2^{32} \approx 4.29 \times 10^9$ 次盲猜，而保留新边种子的灰盒进化将突破步数压降至四千次量级。

## 地址消毒器（ASan）影子内存与红区越界拦截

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

每 8 字节对齐应用内存右移映射为 1 个有符号影子字节，配合对象两侧红区与释放隔离队列，仅凭约 2 倍运行耗时即可零漏报捕获 1 字节静默越界与 UAF。

## 形式化验证与自动化漏洞挖掘技术对比

| 技术路线 | 核心作用机理 | 数学保证与优势 | 主要瓶颈与适用规模 |
|---|---|---|---|
| 演绎验证（Hoare / SMT） | WP 推演、循环不变式与位向量求解 | 全输入空间完备无错证明 | 5 至 20 倍证明脚本，适用万行级核心 TCB |
| 模型检测（TLA+ / Spin） | 有限状态转移图可达搜索与时序逻辑 | 自动暴露极端并发与掉电交错 | 状态空间指数爆炸，适用核心并发共识协议 |
| 灰盒模糊测试加消毒器 | 边覆盖率位图进化加影子内存红区 | 每秒万次高吞吐与零静默漏报 | 仅证有错难证无错，适用千万行通用软件 |
| 混合符号执行（KLEE / SAGE） | 具体轨迹收集符号约束并翻转分支求解 | 一步算穿 32 位魔数与线性校验 | $2^d$ 路径爆炸与哈希不可逆，按需协同破关 |

核心可信计算基依靠形式化证明筑牢数学无错底线，外围庞大软件栈依靠混合模糊测试与动态消毒器全天候持续猎杀深层漏洞。
