# 编译优化与后端

同一份 512×512 双精度矩阵乘法 C 源码在同一台处理器上编译运行，关闭优化的 `-O0` 版本耗时 0.769 s，开启基础优化的 `-O1` 版本耗时骤降至 0.194 s，配合寄存器驻留与循环展开的 `-O3` 版本进一步缩短到 0.126 s；针对一维向量的归约求和，未优化代码的每元素周期数（cycles per element，简称 CPE，衡量循环处理单个元素平均消耗的时钟周期）高达 20 以上，经编译优化与循环变换后可降至 1.3 乃至 0.8 左右。不施优化的教学编译器会把一句简单的自增运算直译为栈帧读取、常数加载、相加与写回内存等十余条指令，优化编译器却能将内层循环变量保留在寄存器中，用两三条紧凑指令完成同等计算。前一小节生成的静态单赋值（static single assignment，简称 SSA，每个变量在程序文本中仅被赋值一次的中间表示）已经把控制流与数据依赖显式摊开，接下来编译器的中端优化器要在不破坏程序语义的前提下消除冗余计算，后端代码生成器则把与硬件无关的中间表示（intermediate representation，简称 IR）逐步降级为特定指令集架构（instruction set architecture，简称 ISA）的目标指令、有限物理寄存器与流水线发射次序，最终输出供下一小节汇编器与链接器处理的目标汇编文本。

## 状态机等价准则与编译优化的合法边界

编译优化追求的收益集中在四个方向，分别是删减重复或无用的指令条数、用移位和加减法替代高延迟的乘除指令、将高频数据驻留在寄存器中以规避访存等待，以及削减条件分支数量并改善流水线分支预测命中率。真正决定软件运行效率的是编译器产出的低层机器码质量，编译器自身的执行速度只影响构建时间。与此同时，编译优化存在清晰的工程边界。优化器通常只改善常数因子，不会替程序员把平方复杂度的冒泡排序改写成对数线性复杂度的快速排序；在 512×512 矩阵乘法实验中，提前转置矩阵以改善缓存空间局部性的源码改造，在各优化级别上都能保住收益，因为编译器无法凭空猜测数据结构的全局访存意图。

判断一项改写是否合法，需要严格的语义等价判据。从状态机视角审视，C 源程序是一台由栈帧序列与全局变量构成状态的抽象状态机，每执行一条语句触发一次状态转移；目标指令序列是另一台由通用寄存器、程序计数器与物理内存构成状态的物理状态机，每执行一条指令触发一次转移。假如要求每条 C 语句执行后的内存快照都与机器指令逐拍吻合，任何寄存器暂存或指令重排都将无从下手。合法的编译改写只需保证外部观测者无法区分改写前后的运行轨迹。C11 语言标准第 5.1.2.3 节将这一契约界定为程序可观测行为（observable behavior）一致性[^243-c11-obs]，要求目标程序满足三项不变式，即对 `volatile` 限定对象的读写严格遵照抽象机次序求值、程序终止时写入文件的全部数据与严格执行一致、交互式设备的输入输出动态与严格执行一致。从操作系统与应用程序二进制接口（application binary interface，简称 ABI，规定函数传参、寄存器保存责任与系统调用约定的底层二进制规范）视角概括，只要目标程序保持源程序的终止性、保持所有外部函数调用的参数及先后顺序、并且尊重 `volatile` 访存与内联汇编标注，中间过程减少多少临时变量或合并多少算术指令都完全合法。

可观测行为准则立刻导出若干反直觉却严谨的推论。对于必定终止且不产生外部输出或 `volatile` 访存的纯计算循环，优化编译器在 `-O1` 及以上级别可将整段循环彻底抹除，仅输出一条返回指令 `ret`。反过来，连续赋值 `a = 3; a = f(); a = 7;` 中向局部变量写入的数值虽从未被读取就被覆盖，三次存储动作均可消去，但中间对外部函数 `f()` 的调用绝不能删。外部函数的实现直到链接期才确定，内部可能打印输出、修改全局变量或发起系统调用，删去或外提该调用会直接篡改外部调用序列。

除了未知副作用的函数调用，迫使编译器放弃激进改写的另一大根源是内存别名（memory aliasing，两个不同指针在运行时指向同一片或相互重叠的内存单元）。C 语言允许自由的指针运算，当两个同类型指针形参传入函数时，编译器必须防范两者指向同一地址的边界输入。考察下面三个触及合法性边界的 C 内核函数：

```c
void twiddle_alias(int *xp, int *yp) {
    *xp += *yp;
    *xp += *yp;
}

void twiddle_restrict(int * restrict xp, const int * restrict yp) {
    *xp += *yp;
    *xp += *yp;
}

void wait_device_ready(volatile uint32_t *status_reg) {
    while ((*status_reg & 1u) == 0u) {
    }
}
```

表面上看，`twiddle_alias` 连续两次把 `*yp` 累加到 `*xp`，似乎只需读取一次 `*yp` 翻倍后加回 `*xp`。然而当调用者令两指针指向同一地址时，严格执行效果是先把该单元翻为 2 倍，第二次执行时重新读取已被改写的同一单元并翻为初始值的 4 倍；倘若编译器擅自合并为乘 2 累加，相同输入下结果就变成初始值的 3 倍，违背等价准则。因此即便在 `-O2` 下，GCC 也必须在第一次写回目标内存后重新从源地址加载数据再写回，累计产生 3 次内存读与 2 次内存写。而在 `twiddle_restrict` 中，程序员通过 C99 的 `restrict` 关键字立下契约，保证通过两指针访问的对象绝不重叠。编译器据此解除戒备，生成的 x86-64 汇编仅从源地址读取一次数据至寄存器 `eax`，寄存器内自加翻倍后执行一条内存加法指令写回目标地址，访存降至 2 次读与 1 次写。

![指针别名阻断寄存器复用与 restrict 关键字解锁合并读写的内存访存对比。](fig/aliasing_restrict.svg)

针对跨类型指针，C 标准制定了严格别名规则（strict aliasing，假定指向不同基本类型的指针不指向同一地址，字符指针除外），GCC 自 `-O2` 起默认开启 `-fstrict-aliasing` 消除跨类型写后的保守重读；依赖跨类型指针强转的底层代码常需显式传入 `-fno-strict-aliasing`。另一头的 `wait_device_ready` 展示了内存映射外设轮询的边界：若状态寄存器指针未加 `volatile`，编译器发现循环体内无任何写操作修改该地址，便合法地将加载提到循环外只读一次，一旦初值最低位为 0 就化为死循环。加上 `volatile` 后每次解引用皆属可观测行为，`-O2` 汇编严格保留每次迭代的内存读取与位测试指令。手写底层基准测试时也常插入 `asm volatile("" ::: "memory")` 充当编译器内存屏障，它不生成机器指令，专门阻断编译器跨越该点重排内存读写。

合法性契约还要求源程序自身不触发未定义行为（undefined behavior，简称 UB，语言标准未赋予任何语义约束的非法操作，如数组越界或有符号整数算术溢出）。一旦某路径触发未定义行为，编译器有权假定该情形永不发生。例如 C 语言规定无符号整数溢出按模 $2^w$ 回绕，有符号整数溢出则属未定义行为，编译器据此可将有符号比较表达式 $x + 1 > x$ 直接折叠为恒真常量 1。许多开 `-O2` 后才浮现的故障，根源在于源程序潜藏的未定义行为在优化推导中被放大。

## 从局部块到控制流图的中间表示优化遍

确立合法边界后，中端优化器在 SSA 中间表示上以模块化优化遍（optimization pass，遍历中间表示并将其改写为等价低代价形态的独立算法）流水作业。按作用域划分，局部优化（local optimization）在单个基本块（basic block，单入口单出口、内部无分支跳转的连续指令序列）内改写代码；全局优化（global optimization）则跨越整个函数的控制流图（control flow graph，简称 CFG，以基本块为节点、跳转关系为有向边的程序结构图，由 Frances Allen 于 1966 年引入）[^243-allen-cfg]。前一遍化简暴露出的常量与死变量往往成为后一遍继续化简的入口，形成级联效应。

为量化各优化遍的真实收益，我们考察二维网格行邻域卷积核 `stencil_row`。在内层循环中，每次迭代针对列下标读取上一行 $(row - 1) \times n + col$、当前行 $row \times n + col$ 与下一行 $(row + 1) \times n + col$ 三个元素，求和后乘以权重系数写回目标数组。未优化的 SSA 控制流图在循环前置块（preheader，位于循环头之前、每次进入循环仅执行一次的引导块）计算步长 $3 + 5$，而在迭代 100 次的循环体内按字面重复三次行偏移乘法、一次权重乘法及一处无用调试乘法。按整数乘法 3 周期、访存加载 4 周期、存储 2 周期、加减与移位 1 周期、合流节点 0 周期统计，基准版本运行 100 次迭代共耗费 4001 个周期。

我们在优化器上首先投入常量折叠（constant folding，编译期直接算出常量表达式的值）、常量传播（constant propagation，将已知常量值代入后续引用处）与代数强度削减（strength reduction，用廉价的移位或加减替代昂贵的乘除运算）。前置块中的 $3 + 5$ 折叠为常量 8 并传播进循环体，乘数 8 与 16 均为 2 的正整数次幂，强度削减随即将两处整数乘法改写为逻辑左移 3 位与 4 位，每次迭代省下 4 个周期，总开销从 4001 周期降至 3601 周期。强度削减在循环归纳变量（induction variable，随迭代按固定步长线性增减的变量）上同样常见，如循环内的乘积 $n \times i$ 可降级为每次迭代累加 $n$。需注意这项机器相关优化与硬件通路及数据类型的耦合：目标算术逻辑单元（arithmetic logic unit，简称 ALU）必须具备快速移位器才能兑现收益；反之若在 32 位机器上误将循环变量声明为窄类型 `uint16_t`，编译器为维持 16 位溢出截断语义必须在每次自增后额外插入零扩展指令，PULP RISC-V 实测显示这会使循环耗时从 425264 周期恶化到 1100850 周期。以下代码给出了常量折叠与幂次移位强度削减的实现：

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

第二步叠加公共子表达式消除（common subexpression elimination，简称 CSE，通过值编号识别重复计算的纯表达式，仅算一次并复用结果变量）。得益于 SSA 的单次赋值性质，行号与列宽在整个循环中指向唯一定义，值编号表首次记录行偏移乘法结果 `base0` 后，将后续两处重复乘法直接重定向至 `base0`，每次迭代砍掉两条 3 周期乘法，100 次迭代总成本从 3601 周期降至 3001 周期。

此时行基准偏移 `base0`、上下相邻行起始偏移以及移位权重的所有操作数均定义在循环外部，不随列归纳变量变化，却仍在循环内重复执行了 100 遍。第三步引入全局优化主力循环不变代码外提（loop-invariant code motion，简称 LICM，识别操作数不随迭代改变且无副作用的指令，将其迁移至循环前置块仅求值一次）。算法在控制流图上迭代扫描循环体，当 `base0` 因操作数不在循环定义集 `loop_defs` 中率先外提后，原本依赖它的上下行偏移在下一轮扫描中随之解锁并级联外提：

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

注意 `hoist_licm` 严格禁止外提非纯指令：循环头合流节点、可能暗藏副作用或读取被修改内存的函数调用（如把 `strlen` 留在循环条件中导致线性循环退化为二次复杂度）以及 `volatile` 读取均被拦在 `PURE_OPS` 之外；当循环上界为变量时，编译器还需通过前置条件跳转或 `do...while` 确认循环至少执行一次，以免在零次迭代路径上误触异常。经级联外提后，单次迭代开销从 30 周期降至 23 周期，总成本降至 2308 周期。最后执行死代码消除（dead code elimination，简称 DCE，从出口活跃变量与副作用指令逆向标记有用定义，清除无用纯指令），前置块中残留的常量赋值与调试移位 `dbg` 被彻底删去，总成本定格在 2306 周期，较基准削减 42.4%。

![控制流图经公共子表达式消除、移位强度削减、循环不变代码外提与死代码消除前后的动态周期对比。](fig/licm_cfg.svg)

消除标量冗余后，内层循环还可继续施加循环展开（loop unrolling，复制多份循环体并放大迭代步长以摊薄分支开销、拓宽调度窗口）与自动向量化（vectorization，将逐元素标量循环重排映射为单指令多数据流（single instruction, multiple data，简称 SIMD）宽向量指令）。循环展开须妥善补齐尾部余数收尾循环，且受 IEEE 754 浮点加法非结合律约束，未经许可默认不能将单累加器拆为多路并行累加；自动向量化本质上是把“逐次迭代读加写”重排为“多元素批量读、向量加、批量写”，必须仰仗循环依赖分析证明跨迭代间无写后读冲突。

## 优化级别取舍与突破编译单元边界

GCC 与 Clang 将上百个优化遍按运行速度、代码体积、编译耗时与可调试性打包成标准档位：

| 编译选项 | 优化侧重 | 启用的核心机制与工程适用场景 |
| :-- | :-- | :-- |
| `-O0` | 编译最快 | 默认档位，关闭优化，变量常驻栈帧，汇编与源码逐行对应以便单步调试 |
| `-Og` | 兼顾调试 | 仅启用不打乱源码执行层次与变量可见性的轻量优化，适合日常开发调试 |
| `-O1` | 基础提速 | 开启常量折叠、块内 CSE、DCE、基础寄存器驻留与单次调用函数内联 |
| `-O2` | 工程默认 | 开启几乎全部不显著膨胀体积的全局优化，含 LICM、严格别名与通用内联 |
| `-O3` | 激进吞吐 | 在 `-O2` 之上放开体积限制，启用激进循环展开、自动向量化与循环嵌套变换 |
| `-Os` / `-Oz` | 压缩体积 | 面向闪存与指令缓存受限环境，禁用导致机器码膨胀的改写，后者压得更紧 |
| `-Ofast` | 非标极限 | 在 `-O3` 之上放宽语言标准约束（如开放浮点结合律重排），结果可能偏离标准 |

工业界常规发布构建普遍采用 `-std=c99 -g -O2 -Wall -Werror`（生成调试信息的 `-g` 与优化完全兼容），`-O3` 因激进展开与内联可能增大指令缓存压力，须经实测确有正收益再采用。以 UC Berkeley CS61C 对 512×512 双精度矩阵乘法在各优化档位下的实测秒数为例，源码层面的访存重构与编译器的自动优化呈现出清晰的职责分工：

| 矩阵乘法源码版本 | `-O0` 耗时 | `-O1` 耗时 | `-O2` 耗时 | `-O3` 耗时 |
| :-- | --: | --: | --: | --: |
| 原始三重循环 | 0.769 s | 0.194 s | 0.197 s | 0.194 s |
| 手写局部变量寄存器累加 | 0.277 s | 0.191 s | 0.192 s | 0.126 s |
| 矩阵转置改善局部性加局部变量累加 | 0.205 s | 0.132 s | 0.132 s | 0.126 s |

表中数据揭示了两条关键规律：其一，从 `-O0` 到 `-O1` 消除了大量冗余栈帧访存，单步跃升接近 4 倍，而手写局部累加器在开启优化后很快被编译器的寄存器驻留能力追平，印证了“将常规寄存器指派与简单循环展开交给编译器”的工程经验；其二，预先转置矩阵把跨步跳跃访存改为连续顺序访存，在 `-O1` 与 `-O2` 下依然稳定快出三分之一，因为改变全局数据布局超出了常规标量优化遍的改写权限。开发者可用 `gcc -Q --help=optimizers -O2` 查看激活的选项，或用 `-fno-tree-vectorize` 等单项开关排查异常。需要注意，从 `-O3` 逐项关掉它比 `-O2` 多出的具名开关并不等价于 `-O2`，因为许多内部代价阈值直接绑定主级别且无命令行标志。若个别函数在 `-O3` 下出现性能回退，规范做法是通过编译指示单独锁定该函数的优化级别：

```c
#pragma GCC push_options
#pragma GCC optimize ("-O2")
int stable_accum(const int *arr, int n) {
    int sum = 0;
    for (int i = 0; i < n; i++) {
        sum += arr[i];
    }
    return sum;
}
#pragma GCC pop_options
```

与优化档位配合的还有目标架构选项，例如 RISC-V 下的 `-march=` 指定指令集扩展、`-mabi=` 指定调用约定、`-mtune=` 按具体微结构延迟调优调度、`-mcmodel=` 设定符号寻址跨度。微结构对齐选项有时能扭转乾坤：PULP 工具链实测同一矩阵乘法核时，仅因硬件循环首地址未对齐缓存行，指令缓存缺失便高达 127114 次；加上 `-mhwloopalign` 强制对齐后缺失骤降至 7300 次，周期数从 554784 降至 543175。

即便开到 `-O3`，传统分离编译仍受困于编译单元（translation unit，单个源文件经预处理展开后形成的独立编译输入）的视野边界。函数内联（function inlining，将被调用函数体复制到调用点以省去调用开销，并将调用点实参暴露给后续常量传播与死代码消除）在同文件内极为高效，一旦跨越两个 `.c` 文件便撞上隔墙。考察分处两个源文件的限幅缩放模块，被调用方定义如下：

```c
int clamp_and_scale(int x, int factor) {
    int clamped = x < 0 ? 0 : (x > 255 ? 255 : x);
    return clamped * factor;
}
```

调用方在另一文件的循环中固定传入常数 8 反复调用该函数：

```c
long transform_sum(const int *buf, size_t len) {
    long acc = 0;
    for (size_t i = 0; i < len; i++) {
        acc += clamp_and_scale(buf[i], 8);
    }
    return acc;
}
```

在传统分离编译下，编译被调用方时不知外部实参取值，只能生成通用有符号乘法指令 `imul`；编译调用方时看不见被调用函数体，只能在循环内保留每次迭代传参并执行 `call` 的完整开销，外加在函数入口压栈保护四个被调用者保存寄存器。

打破这道隔墙的方案是链接时优化（link-time optimization，简称 LTO，编译单文件时将中间表示写入目标文件专用节，推迟至链接期合并全程序中间表示统一优化并生成机器码）。在编译与链接命令中同时加上 `-flto` 后，GCC 将内部 GIMPLE 中间表示存入 ELF 目标文件节区，链接时由插件唤醒优化器合并两个模块。本机 GCC 14 实测反汇编证实，开启 `-O2 -flto` 后 `clamp_and_scale` 被彻底跨文件内联，`call` 指令完全消除，实参常量 8 传播进函数体把乘法化为移位，进而触发自动向量化生成 128 位打包左移指令 `pslld`，单次迭代并行处理 4 个整数。

![传统分离编译的目标文件隔墙与链接时优化推迟合并中间表示实现跨文件内联的对比。](fig/lto_boundary.svg)

全量 LTO 会显著抬高链接阶段的时间与内存开销。为此 LLVM 提供了 ThinLTO 机制，编译期仅为各模块生成轻量摘要索引，链接期在索引图上快速敲定跨模块内联与裁剪决策后分发给多线程并行优化，兼顾了跨模块收益与增量构建速度；嵌入式场景下配合链接器 `--gc-sections` 还能跨文件回收未引用死函数以压缩固件体积。另一条扩大信息量的路线是基于配置文件的优化（profile-guided optimization，简称 PGO，先运行插桩程序收集真实负载的分支走向与调用频度，再喂回二次编译指导内联与基本块布局）。Pettis 与 Hansen 在 1990 年提出按画像将高频路径排成不跳转的顺直序列以提高预取命中率，但面对恶意构造输入的网络服务时，仍须防范冷路径退化导致的最坏延迟风险。

## 指令选择与有限物理寄存器分配

中端优化完成后，编译器后端（compiler backend）负责将中间表示落地到目标处理器硬件。以 LLVM 后端为例，指令形态依次穿过四层降级：硬件无关的 LLVM IR 先转化为单基本块的数据流有向无环图（directed acyclic graph，简称 DAG）即 SelectionDAG，其节点代表待执行操作，普通有向边刻画数据流值依赖，同时辅以两类特殊约束边，一类是强制两条无数据依赖的访存或副作用操作保持先后次序的链边，另一类是强制相邻节点在发射时紧挨在一起、中间禁止插入其他指令的粘合边；经指令选择后降为带目标助记符但仍用无限虚拟寄存器的机器指令 MachineInstr；最终分配物理寄存器并排定次序，落为含二进制编码信息的底层指令 MCInst。

后端第一步是指令选择（instruction selection，将中间表示操作子图映射为等价且总代价最小的目标指令序列）。目标指令集常含复合指令（如比例变址加载或乘加融合），同一棵表达式树存在多种拼装方式。考察表达式 $load(base + (idx \ll 2)) + (a \times b)$ 的语法树：若逐节点一对一直译，需依次发出移位（1 周期）、地址加（1 周期）、加载（4 周期）、乘法（3 周期）与求和（1 周期）共 5 条指令、总代价 10 周期。主流后端采用树模式覆盖配合自底向上的动态规划求解最优组合，目标指令模式在 LLVM 中由声明式 TableGen `.td` 文件描述并自动生成匹配器（另有编译更快的 GlobalISel 选择器）。递推时节点 $u$ 的最小代价取所有能匹配 $u$ 的指令模板代价加上未覆盖边缘子树最小代价之和的最小值。本例左子树命中比例变址加载 `ldr_scaled`（4 周期），根节点与右乘法命中乘加融合 `madd`（3 周期），整棵树压缩至 2 条指令、7 周期。

![动态规划自底向上在表达式语法树上寻找最小代价目标指令模式覆盖。](fig/isel_tiling.svg)

指令选择后的代码仍使用无限虚拟寄存器，而硬件物理寄存器极为有限（如 x86-64 为 16 个通用整数寄存器，RISC-V 为 32 个）。后端第二步寄存器分配（register allocation，将虚拟寄存器映射至 $k$ 个物理寄存器并将超出容量的变量溢出至栈帧）必须遵守唯一铁律：任意执行点同时活跃（live，已赋值且在后续指令中还会被读取）的两个变量绝不能共用同一物理寄存器。

编译器通过逆向数据流活跃性分析算出各变量活跃区间，构造以变量为顶点、同时活跃关系为边的无向冲突图（interference graph），分配问题随即化为 NP 完全的无向图 $k$ 着色问题。Gregory Chaitin 于 1981 年提出的图着色启发式算法[^243-chaitin]利用“度数小于 $k$ 的顶点总能找到剩余可用颜色”的性质循环化简、选出溢出候选并逆序出栈着色：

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

当图中所有剩余顶点度数均不小于 $k$ 时（如图中 `v0`、`v1`、`v2` 与 `v_cold` 四者在末尾同时活跃构成完全图 $K_4$，而物理上限 $k = 3$），算法按“访存权重除以当前度数”最小原则挑出冷变量 `v_cold`（权重 1，其余三个热变量权重为 10）摘除压栈，使剩余三顶点度数降至 2 顺利化简。出栈时三个热变量依次分得 `r2`、`r1`、`r0`，最后弹出的 `v_cold` 因邻居占满 3 色被判定为寄存器溢出（register spilling，在栈帧分配槽位，改为定义后存栈、使用前读栈），保住高频热变量常驻寄存器。

![虚拟寄存器活跃区间重叠形成四元团冲突图并由图着色算法将低权重变量溢出至栈帧。](fig/regalloc_coloring.svg)

工程实践中，迭代寄存器合并可消除互不冲突变量间的拷贝搬运，分区布尔二次规划（partitioned boolean quadratic programming，简称 PBQP）则可用于建模不规则寄存器对或对齐约束；即时编译（just-in-time compilation，简称 JIT）常采用按活跃区间起点单趟分配的线性扫描算法换取低编译耗时。LLVM 早已淘汰线性扫描，其默认分配器虽名为 greedy，实则是结合优先级队列、重物化与活跃区间切分的全局算法。硬件架构也会改变分配权衡：GPU 流多处理器虽拥有海量寄存器，但单线程寄存器用量直接反比限制了并发驻留的线程束数量即占用率；分得太多会因并发线程束不足而藏不住显存延迟，分得太少又会溢入慢速局部内存，Triton 等编译器因此通过 `num_warps` 间接调控寄存器压力。

## 流水线指令调度与目标汇编输出

即便选好了目标指令并分妥了物理寄存器，指令排列次序仍直接左右流水线效率。当加载指令的数据尚未从缓存返回时，紧接着消费该寄存器的算术指令会触发写后读冒险并插入停顿气泡。后端第三步指令调度（instruction scheduling，在保持全部数据与内存依赖的前提下重排指令次序，用独立指令填补功能部件延迟窗口）在寄存器分配前后各运行一次：前调度倾向把长延迟访存尽早提前以隐藏等待，却会拉长变量生存期、抬高寄存器溢出风险；后调度则在物理寄存器确定后专门化解硬件资源冲突与加载使用停顿。

基本块内最常用的是列表调度（list scheduling）：先在数据依赖 DAG 上按指令延迟（如加载 3 周期、乘法 2 周期、加法 1 周期）自底向上算出各节点到出口的关键路径长度作为优先级，再逐拍从依赖已满足的就绪队列中挑优先级最高的指令发射：

```python
    while unscheduled:
        ready = [
            i for i in unscheduled
            if all(
                p in issue_time and issue_time[p] + lat <= cycle
                for p in preds[i]
                for nxt, lat in deps[p] if nxt == i
            )
        ]
        if ready:
            pick = max(ready, key=lambda i: (priority[i], -i))
            unscheduled.remove(pick)
            issue_time[pick] = cycle
            schedule.append((cycle, insts[pick]))
        cycle += 1
```

在两路加载加权求和基本块中，原始序列把每条消费指令紧贴在对应加载和乘法之后，累计触发 5 个停顿气泡、耗时 10 周期；经列表调度后，关键路径长达 6 周期的第二路加载 `ldr r3` 在第 0 周期率先发出，独立的第一路加载 `ldr r1` 在第 1 周期紧随发出填补访存延迟窗口，随后 `mul r4` 与 `add r2` 交替插入等待空隙，总耗时从 10 周期缩短至 6 周期，停顿仅剩 1 拍。

![列表指令调度依据关键路径优先级提前发射独立访存指令以填补加载使用流水线停顿。](fig/list_scheduling.svg)

单个基本块指令数有限，对依赖编译器每拍静态填满多条指令槽的超长指令字（very long instruction word，简称 VLIW）处理器尤显局促，找不到独立指令时只能填充空操作 `NOP`。为扩大调度窗口，循环层面采用软流水（software pipelining）将第 $i$ 次迭代取数、第 $i - 1$ 次计算与第 $i - 2$ 次写回折叠进同一稳态循环重叠执行（对应 GPU 异步拷贝多级缓冲 `num_stages`）；跨分支层面，Josh Fisher 提出踪迹调度将高频路径当直线调度，Wen-mei Hwu 等人于 1993 年提出超级块（superblock）[^243-superblock]，通过尾部复制把中途跳入高频路径的侧入口之后的基本块复制一份，消除侧入口补偿负担并顺带暴露跨块公共子表达式。

最后进入代码输出（code emission）阶段：后端按 ABI 围绕栈溢出尺寸与被改写的保存寄存器补齐建立与销毁栈帧的函数序言和尾声，完成窥孔收尾（如传统 MIPS 的分支延迟槽填充，现代 RISC-V 已取消延迟槽），开发者可用 `llc -print-after-all` 检视各遍落地产物。

![从静态单赋值中间表示经中端优化与后端三步降级直到产出目标汇编文本的完整流水线。](fig/backend_pipeline.svg)

至此，抽象的 SSA 控制流图已蜕变为指令紧凑、寄存器分配完备、流水线停顿已被重排隐藏的目标汇编文件 `.s`。这份汇编文本填妥了助记符、物理寄存器与栈内偏移，但对跨模块外部函数和全局符号最终装载的绝对地址仍只留有符号标签占位。如何将汇编助记符编码为二进制 ELF 目标文件，又如何跨模块解析符号并修补重定位地址，正是下一小节汇编器与链接器接棒登场的起点。

## 参考来源

| 来源 | 涵盖内容 |
| :-- | :-- |
| 一生一芯（ysyx v26.07）学习讲义“D1 从 C 代码到二进制程序”与“F4 计算机系统的状态机模型” | C 程序与 ISA 的状态机模型、编译优化正确性判据、优化级别与目标代码生成 |
| CMU 15-213 / 18-613《Introduction to Computer Systems》2026 秋季 Lecture 15、2015 秋季 Lecture 10 与 Lab 3 | 编译器优化能力与内存别名障碍、CPE 性能演进实测、常用 GCC 选项与构建配置 |
| 南京大学“计算机系统基础”实验（ICS PA）配套讲义《优化程序性能选讲》 | 循环不变代码外提、强度削减、公共子表达式消除与编译器保守边界 |
| 南京大学《操作系统：设计与实现》2026 春季第 2 讲与 2023 春季“理解编译器” | 编译正确性的外部调用序列不变式、可观测行为与 `volatile` 语义 |
| UC Berkeley CS61C《Great Ideas in Computer Architecture》“Loop Unrolling, GCC”“DGEMM (SISD)”与 2019 春季 Lecture 10 | 512×512 双精度矩阵乘法各优化级别实测、循环展开权衡与寄存器分配基础 |
| ETH Zürich《Digital Design and Computer Architecture》2026 春季 Lecture 18a/19 与《Computer Architecture》2025 秋季 Lecture 27 | SIMD 向量化执行次序重排、VLIW 静态调度、踪迹调度与超级块尾部复制 |
| PULP Platform 培训材料《Mastering the PULP GCC toolchain》 | 优化遍审视与开关、函数级 `#pragma GCC optimize`、`-mhwloopalign` 对齐与窄类型实测计数器 |
| nand2tetris（Part 2）Unit 5.12“Perspective”与 Unit 7.1“More Fun To Go” | 教学代码生成器与优化编译器的产出差距、移位强度削减跨硬件与汇编器的协同 |
| 《AISystem》（ZOMI）第三篇第一章“LLVM 后端代码生成” | LLVM 后端四层指令表示、SelectionDAG、寄存器分配、前后两次指令调度与代码输出 |
| FlagOS 开源课程《智能计算系统软硬件基础》课时 25“多芯片后端支持 I（Codegen）” | 树模式覆盖动态规划代价模型、Chaitin 冲突图着色、列表调度与软流水机制 |

[^243-c11-obs]: ISO/IEC 9899:2011 (C11 Standard) Section 5.1.2.3 Paragraph 6 明确规定了抽象机语义下的程序可观测行为（observable behavior）三条准则，即对 `volatile` 对象的访问严格按抽象机求值、程序终止时写入文件的数据一致，以及交互式设备的输入输出动态一致。
[^243-allen-cfg]: Frances E. Allen 在 1966 年发表的论文《Program Optimization》（Annual Review in Automatic Programming）与 1970 年的《Control Flow Analysis》中系统引入了控制流图与区间数据流分析方法，她也因对编译优化理论与实践的奠基性贡献于 2006 年获得图灵奖。
[^243-chaitin]: Gregory J. Chaitin 等人于 1981 年发表《Register Allocation via Coloring》（Computer Languages），首次将全局寄存器分配形式化为无向冲突图的 $k$ 着色问题，并给出了工程可行的化简与溢出启发式流程。
[^243-superblock]: Wen-mei W. Hwu 等人于 1993 年发表《The Superblock: An Effective Technique for VLIW and Superscalar Compilation》（The Journal of Supercomputing），提出通过尾部复制消除高频踪迹侧入口以简化跨基本块优化与静态指令调度。
