# 编译优化与后端

## 状态机等价准则与可观测行为契约
<!-- 大纲 可观测行为与合法性边界 -->

| 可观测行为维度 | C11 抽象机与操作系统 ABI 施加的硬约束 |
| :-- | :-- |
| `volatile` 限定访存 | 每次读写严格按抽象机语句次序求值，禁止合并、外提或删去设备寄存器访问 |
| 终止时文件输出数据 | 程序正常结束时落盘文件的全部字节内容必须与逐句严格执行完全一致 |
| 交互式输入输出序列 | 终端与系统调用的参数及先后发生次序必须严格保持，外部函数不可擅自删除 |

只要外部观测者无法区分改写前后的可观测行为且终止性不变，中间过程删减多少临时变量或重排多少算术指令均属合法翻译。必定终止且无外部输出的纯计算循环可被合法化简为单条 `ret` 指令，但 `a = 3; a = f(); a = 7;` 中的三次无效存储消去后仍必须保留外部调用 `f()`。

## 指针别名障碍与 restrict 访存契约

::: {.并排 left=50%}
![](fig/aliasing_restrict.svg)

两指针指向同一地址时两次累加会使原值变为 4 倍，擅自合并为乘 2 累加则会算出错误的 3 倍。加上 `restrict` 承诺地址绝不重叠后，`-O2` 将 5 次内存读写压缩为单次读取、寄存器自加与单次写回。

```c
void twiddle_alias(int *xp, int *yp) {
    *xp += *yp;
    *xp += *yp;
}

void twiddle_restrict(int * restrict xp, const int * restrict yp) {
    *xp += *yp;
    *xp += *yp;
}
```
:::

## 外设轮询的 volatile 约束与未定义行为陷阱

::: {.并排 left=46%}
```c
void wait_device_ready(volatile uint32_t *status_reg) {
    while ((*status_reg & 1u) == 0u) {
    }
}
```

- 外设状态寄存器值由硬件异步改写，缺少 `volatile` 时编译器会将内存读取外提到循环前，导致轮询退化为死循环。
- 内联汇编 `asm volatile("" ::: "memory")` 不生成机器指令，专门用作阻断编译器跨点重排访存的软件内存屏障。
- C 语言将有符号整数算术溢出定义为未定义行为，优化器有权假定溢出永不发生并将有符号判断 $x + 1 > x$ 直接折叠为常量 1。
:::

许多在 `-O0` 下偶然运行正常、开启 `-O2` 后才暴露出的线上逻辑故障，根源在于源程序原本潜藏着越界、未初始化或有符号溢出等未定义行为。

## 常量折叠与代数强度削减
<!-- 大纲 中间表示上的级联优化遍 -->

::: {.并排 left=55%}
```python
def fold_and_reduce(block: List[Inst]) -> List[Inst]:
    consts: Dict[str, int] = {}
    out: List[Inst] = []
    for ins in block:
        a = consts.get(ins.a, ins.a) if isinstance(ins.a, str) else ins.a
        b = consts.get(ins.b, ins.b) if isinstance(ins.b, str) else ins.b
        if ins.op in PURE_OPS and isinstance(a, int) and isinstance(b, int):
            val = (a + b if ins.op == "add" else
                   a - b if ins.op == "sub" else
                   a * b if ins.op == "mul" else
                   a << b if ins.op == "shl" else a)
            consts[ins.dst] = val
            out.append(Inst(ins.dst, "mov", val, 0))
        elif ins.op == "mul" and isinstance(b, int) and b > 0 and (b & (b - 1)) == 0:
            out.append(Inst(ins.dst, "shl", a, b.bit_length() - 1))
        else:
            out.append(Inst(ins.dst, ins.op, a, b))
    return out
```

- 常量折叠与传播在编译期算出已知常数表达式并向后代入，往往能触发后续分支裁剪与级联化简。
- 强度削减利用硬件单周期移位器把乘以 2 的幂替换为逻辑左移，并将归纳变量乘法 $n \times i$ 转化为循环内步进加法。
- 在 32 位 RISC-V 平台上误用窄类型 `uint16_t` 充当循环计数器，会迫使每次自增后插入零扩展截断指令，实测周期从 425264 恶化至 1100850。
:::

## 公共子表达式消除与循环不变代码外提

::: {.并排 left=46%}
![](fig/licm_cfg.svg)

值编号将重复的 `row * n` 合并后，循环不变代码外提将其与移位权重级联迁入前置块，把 100 次迭代开销从 4001 周期压至 2306 周期。可能暗藏副作用的外部调用如 `strlen` 不在纯算术集合中，编译器绝不会越权外提。

```python
def hoist_licm(preheader: List[Inst], loop_body: List[Inst]) -> Tuple[List[Inst], List[Inst]]:
    pre = list(preheader)
    body = list(loop_body)
    changed = True
    while changed:
        changed = False
        loop_defs = {ins.dst for ins in body if ins.dst}
        next_body: List[Inst] = []
        for ins in body:
            uses = [x for x in (ins.a, ins.b) if isinstance(x, str)]
            if ins.op in PURE_OPS and all(u not in loop_defs for u in uses):
                pre.append(ins)
                loop_defs.discard(ins.dst)
                changed = True
            else:
                next_body.append(ins)
        body = next_body
    return pre, body
```
:::

## 标准优化档位与源码访存局部性分工
<!-- 大纲 优化级别取舍与链接时优化 -->

| 512×512 双精度矩阵乘法版本 | `-O0` 耗时 | `-O1` 耗时 | `-O2` 耗时 | `-O3` 耗时 |
| :-- | --: | --: | --: | --: |
| 原始三重循环 | 0.769 s | 0.194 s | 0.197 s | 0.194 s |
| 手写局部变量寄存器累加 | 0.277 s | 0.191 s | 0.192 s | 0.126 s |
| 矩阵转置改善局部性加局部变量累加 | 0.205 s | 0.132 s | 0.132 s | 0.126 s |

生产构建通常采用 `-std=c99 -g -O2 -Wall -Werror`，其中 `-O0` 到 `-O1` 接管了绝大部分寄存器驻留收益，而预先转置矩阵带来的缓存空间局部性提升在 `-O2` 下依旧快出三分之一。由于部分内部启发式阈值未暴露命令行开关，个别函数在 `-O3` 下回退时应使用 `#pragma GCC optimize ("-O2")` 单独降级。

## 链接时优化打破编译单元隔墙

![分离编译目标文件隔墙与链接时优化合并中间表示的对比。](fig/lto_boundary.svg)

传统分离编译把每个 `.c` 文件提前译成机器码目标文件，阻断了跨文件的函数内联与实参常量传播。编译与链接同时开启 `-flto` 后，编译器将 GIMPLE 或 bitcode 中间表示存入 ELF 节区并在链接期跨模块合并，使内层循环调用的限幅缩放函数被彻底内联并将乘 8 转化为 128 位 SIMD 移位指令；LLVM 的 ThinLTO 则借助轻量摘要索引实现了并行增量构建。

## 树模式覆盖与动态规划指令选择
<!-- 大纲 后端指令选择、寄存器与调度 -->

![动态规划在表达式语法树上求最小代价目标指令模式覆盖。](fig/isel_tiling.svg)

LLVM 后端将硬件无关中间表示依次经 SelectionDAG、虚拟寄存器指令 MachineInstr 降级至底层编码 MCInst。指令选择器利用 TableGen `.td` 描述的指令子树模板自底向上执行动态规划，将原本需要 5 条指令、10 个周期的移位寻址加载与乘加子树覆盖为 `ldr_scaled` 与 `madd` 两条复合目标指令，总代价降至 7 个周期。

## 活跃区间冲突图与物理寄存器分配

![虚拟寄存器活跃区间重叠形成四元团冲突图并将低权重变量溢出至栈帧。](fig/regalloc_coloring.svg)

任意时刻同时活跃的两个虚拟寄存器不能共用同一物理寄存器，逆向活跃性分析据此构建无向冲突图并将分配问题化归为 NP 完全的 $k$ 着色问题。CPU 后端致力于减少高代价的栈帧溢出读写，而 GPU 后端还必须在单线程寄存器用量与流多处理器并发驻留线程束占用率之间取得平衡。

## Chaitin 图着色化简与低权重溢出实现

::: {.并排 left=56%}
```python
def allocate_registers(adj: Dict[str, Set[str]], weights: Dict[str, float],
                       k: int) -> Dict[str, str]:
    remaining: Set[str] = set(adj.keys())
    stack: List[str] = []

    while remaining:
        low_deg = sorted(v for v in remaining if len(adj[v] & remaining) < k)
        if low_deg:
            pick = low_deg[0]
        else:
            pick = min(
                sorted(remaining),
                key=lambda v: weights.get(v, 1.0) / max(len(adj[v] & remaining), 1),
            )
        remaining.remove(pick)
        stack.append(pick)

    assignment: Dict[str, str] = {}
    while stack:
        v = stack.pop()
        forbidden = {assignment[n] for n in adj[v] if n in assignment and assignment[n] != "SPILLED"}
        chosen = next((f"r{c}" for c in range(k) if f"r{c}" not in forbidden), "SPILLED")
        assignment[v] = chosen
    return assignment
```

- 化简阶段反复摘除当前冲突度数小于 $k$ 的节点压栈，这类节点在逆序出栈时必定留有可用物理寄存器。
- 当剩余节点构成度数均不小于 $k$ 的稠密子图时，按访存权重与度数比值最小挑出冷变量 `v_cold` 溢出至栈帧槽位，保住热变量常驻寄存器。
- LLVM 现行默认分配器 greedy 在全局冲突分析之上融合了优先级队列、重物化与活跃区间切分，早已取代早年的线性扫描实现。
:::

## 列表指令调度隐藏流水线访存停顿

![列表指令调度按关键路径优先级重排独立指令填补加载使用停顿。](fig/list_scheduling.svg)

列表调度在数据依赖 DAG 上按节点至出口的关键路径长度赋予发射优先级，将互不依赖的两路内存加载与算术运算交错排布，使基本块总耗时从 10 周期缩减至 6 周期。为突破单基本块窗口限制并协调前调度拉长生存期带来的寄存器压力，后端在循环上采用软流水重叠相邻迭代，在跨分支高频路径上采用超级块尾部复制消除侧入口。

## 从中间表示到目标汇编的后端全流水

![从静态单赋值中间表示经中端优化与后端降级产出目标汇编的完整流水。](fig/backend_pipeline.svg)

代码输出阶段依据平台 ABI 围绕栈溢出尺寸与已改写的被调用者保存寄存器补齐函数序言与尾声，最终写出指令紧凑且流水线停顿已被抚平的目标汇编文件 `.s`。汇编文本中跨模块的外部函数与全局数据仍以符号标签占位，将其编码为二进制 ELF 目标文件并完成跨模块符号解析与重定位修补正是下一小节的核心任务。
