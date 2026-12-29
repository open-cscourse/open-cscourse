# 单核代码优化

即便打开编译器 `-O3` 最高优化开关，一段含指针别名假设、循环内函数调用和单累加器串行依赖链的数组归约内核仍只跑到单核浮点峰值的几十分之一。以 5.2 节统一采用的主频 3.0 GHz 基准处理器核心为例，该核心配备两条 512 位八路双精度融合乘加（fused multiply-add，简称 FMA，单条指令在一次舍入内完成乘法与加法）流水线，每拍可并发完成 16 次双精度乘加共 32 次浮点运算，单核理论算力峰值达 96.0 GFLOP/s。然而，当工作集经 5.2.4 缓存分块驻留于片上一级数据缓存并向右越过屋顶线平衡点后，未经微结构调优的朴素归约循环实测吞吐仅在 0.33 GFLOP/s 至 1.50 GFLOP/s 之间徘徊，逾 98% 的运算槽位闲置空转。片外带宽退居次席后，编译器的保守访存假设、跨迭代写后读延迟长链、有限架构寄存器配额以及随机分支冲刷气泡，共同构成了限制单核效率的四道关卡。

## 编译器保守边界与每元素周期数标尺

现代编译器在 `-O2` 或 `-O3` 下会在静态单赋值（static single assignment，简称 SSA，每个中间变量仅被赋值一次的中间表示）图上自动执行常量传播、公共子表达式消除、循环不变量外提（loop-invariant code motion，将循环期内取值恒定的计算移至循环入口之前）、寄存器分配与基础向量化。但编译器的第一铁律是在一切符合语言标准的合法输入下绝不改变可观察语义。只要某种极端合法输入可能改变输出，缺乏外部契约的编译器就必须退守保守策略。紧致循环中的保守阻断主要源于内存别名与过程调用副作用[^525-csapp-opt]。

第一道障碍是内存别名（memory aliasing），即两个不同名称的指针在运行期可能指向重叠的内存区间。考察双精度加权归约函数 `scale_acc_alias`，它将一级缓存内的数组 `a` 乘以常数 `alpha` 后累加至指针 `dest` 所指内存单元。

```c
void scale_acc_alias(const double *a, double *dest, double alpha, size_t n) {
    for (size_t i = 0; i < n; i++) {
        *dest += alpha * a[i];
    }
}
```

表面上看，`*dest` 始终指向同一汇总变量，理应先读入浮点寄存器累加 $n$ 次，循环结束后再写回一次。但在 C 标准语义下，调用者完全可能合法传入 `dest = &a[1]`，使目标地址与数组第二个元素重合。此时第 $i = 0$ 轮写入 `*dest` 会直接改写第 $i = 1$ 轮即将读取的 `a[1]`；若编译器擅自实施寄存器提升（register promotion，将频繁读写的内存对象暂存于寄存器直至循环结束再落盘），第 $i = 1$ 轮读到的仍是旧值，违背顺序语义。单独编译当前文件时无法预知实参地址，即便开启 `-O3`，编译器也只能在每轮生成“读取 `*dest`、标量乘加、写回 `*dest`”的往返指令。在乱序超标量核心（见 3.2.5）中，写操作先进入存储缓冲区（store buffer，暂存待提交写入数据的硬件队列），下一拍同地址读取虽可经存储到加载转发（store-to-load forwarding，从存储缓冲区直接旁路供数的硬件通路）获得结果，但转发通路本身需 5 至 6 拍延迟，叠加乘加指令的 4 拍延迟，单轮迭代被拉长至 10 个周期。

解除内存别名阻断有两条标准途径。其一是显式引入局部标量累加器，入口处用局部变量 `double acc = *dest;` 接管初值，循环内仅更新未被取地址的 `acc += alpha * a[i];`，退出后单次写回 `*dest = acc;`；局部变量绝不与外部指针重叠，编译器可立即将其驻留于浮点寄存器。其二是用 C99 `restrict` 指针限定符（`double * restrict dest`）立下无别名契约，承诺该指针生命周期内所指对象绝不经由其他指针访问；编译器据此既能对标量实施寄存器提升，又能在逐元素数组变换（如 `y[i] = alpha * x[i] + y[i]`）中生成宽向量读写指令，违背契约传入重叠地址则会触发未定义行为。

第二道障碍是过程调用副作用（function-call side effects），指函数除返回计算值外还修改全局状态、堆内存或触发输入输出。若循环边界写为 `for (size_t i = 0; i < vec_length(v); i++)` 且 `vec_length` 位于另一编译单元，编译器既无法排除它修改全局状态，也无法排除 `*dest` 写入改动结构体 `v` 的长度字段，只能每轮重复发起调用，将单元素耗时推高至 18 拍；若被调函数自身含线性遍历（如字符串求长 `strlen`），$O(n)$ 扫描更会退化为 $O(n^2)$。工程上应在循环入口前手动提纯边界 `size_t n = vec_length(v);`，对短小辅助函数采用头文件 `static inline` 或链接时优化（link-time optimization，简称 LTO，标志 `-flto`，在链接阶段跨目标文件统一内联与优化的技术），对外部无副作用函数则用 `__attribute__((const))` 或 `__attribute__((pure))` 声明纯度。两类保守阻断与解除契约后的执行流对比如图所示。

![潜在指针别名与跨编译单元函数调用迫使编译器每轮往返读写内存，引入纯度声明与无别名契约后即可将累加状态提升至寄存器。](fig/aliasing_side_effects.svg){width=92%}

扫除语义障碍之后，性能工程需要一把剥离外围噪声、直指核心流水线瓶颈的定量标尺。沿用 Randal E. Bryant 与 David R. O'Hallaron 在《深入理解计算机系统》（简称 CSAPP）中建立的度量体系[^525-csapp-opt]，处理长度为 $n$ 个元素的一维数组循环所消耗的总时钟周期数 $T(n)$ 满足线性关系

$$T(n) = T_0 + c \cdot n$$

式中截距 $T_0$ 代表与数组长度无关的固定启动与收尾开销，涵盖函数序言与尾声、被调用者保存寄存器压栈出栈以及尾部余数分支检查；斜率 $c$ 定义为每元素周期数（cycles per element，简称 CPE，稳态内层循环每多处理一个数组元素平均递增的处理器时钟周期数）。直接对单一小规模长度计算 $T(n) / n$ 会混入 $T_0 / n$ 的系统偏差；规范测量流程是在一级或二级缓存容量范围内选取一组递增向量长度 $(n_1, n_2, \dots, n_m)$ 实测总周期数，通过最小二乘线性回归剥离截距 $T_0$ 提取稳态斜率 $c$。当每个数组元素包含 $F_{\text{elem}}$ 次浮点运算且核心稳定运行于主频 $f_{\text{GHz}}$（单位 GHz）时，单核实测浮点吞吐率 $P$ 与 CPE 的换算关系为

$$P\;(\text{GFLOP/s}) = \frac{F_{\text{elem}}}{\text{CPE}} \times f_{\text{GHz}}$$

每元素周期数 $c$ 的物理极限由乱序超标量执行引擎（见 3.2.5）与单指令多数据流（single instruction, multiple data，简称 SIMD，单条指令同时对宽寄存器内多个同类型数据车道执行相同运算的并行机制，见 3.2.6）单元的参数共同界定。每种算术功能单元由三个微结构常数刻画，即单条指令从输入就绪到产出结果的运算延迟 $L_{\text{op}}$（单位为周期）、核心每周期最多投送同类独立指令的发射率 $R_{\text{issue}}$（两条对称全流水化单元对应 $R_{\text{issue}} = 2.0$）以及单条宽向量指令并行处理的同类型车道数 $W_{\text{SIMD}}$（标量运算 $W_{\text{SIMD}} = 1$，512 位双精度 FP64 向量 $W_{\text{SIMD}} = 8$）。

这三个硬件常数划定了归约循环的两道理论下界。第一道是功能单元延迟界（latency bound），当跨迭代更新按写后读（read after write，简称 RAW，后一条指令读取前一条指令尚未写出的目的寄存器所形成的真数据依赖）关系首尾相接排成单条串行链时，后一次更新必须等前一次走完 $L_{\text{op}}$ 拍方能启动，标量 CPE 绝不低于 $c_{\text{lat,scalar}} = L_{\text{op}}$（单条宽向量链延迟界则为 $L_{\text{op}} / W_{\text{SIMD}}$）。第二道是功能单元吞吐率界（throughput bound），即便指令流中提供充足的独立并发运算，硬件每周期至多发射 $R_{\text{issue}}$ 条算术指令、消费 $R_{\text{issue}} \cdot W_{\text{SIMD}}$ 个数组元素，标量与向量的算术吞吐率界分别为

$$c_{\text{thr,scalar}} = \frac{1}{R_{\text{issue}}}, \qquad c_{\text{thr,vec}} = \frac{1}{R_{\text{issue}} \cdot W_{\text{SIMD}}}$$

在 3.0 GHz 基准核心上，双精度加权归约 `acc += alpha * a[i]` 每元素计 $F_{\text{elem}} = 2$ 次浮点运算，乘加单元具备 $L_{\text{FMA}} = 4$ 拍、$R_{\text{issue}} = 2.0$ 与 $W_{\text{SIMD}} = 8$。解除跨模块调用与指针别名后，累加变量驻留寄存器 `%xmm0`，CPE 从 18.00 与 10.00 降至标量延迟界 4.00（对应 1.50 GFLOP/s），而标量吞吐率界 0.50（12.0 GFLOP/s）与八路向量吞吐率界 0.0625（96.0 GFLOP/s）则标示出后续指令级并行与向量化的全部提升空间。六阶 CPE 整体跌落阶梯如图所示，基准核常见运算的硬件双界列于表内，最小二乘拟合与双界核算函数 `fit_cpe_and_bounds` 紧随其后。

![主频 3.0 GHz 基准核心上双精度归约循环从跨单元调用、指针别名受限直至八路向量配八累加器抵达 96.0 GFLOP/s 峰值的六阶每元素周期数跌落阶梯。](fig/cpe_optimization_ladder.svg){width=92%}

| 3.0 GHz 基准核心运算类型 | 运算延迟 $L_{\text{op}}$ | 每拍发射率 $R_{\text{issue}}$ | 向量车道数 $W_{\text{SIMD}}$ | 标量延迟界 CPE | 标量吞吐界 CPE | 向量吞吐界 CPE | 单核理论峰值 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 64 位整数加法（`addq` / `vpaddq`） | 1 周期 | 2.0 条/周期 | 8 路 | 1.00 | 0.50 | 0.0625 | 48.0 GOp/s |
| 64 位整数乘法（`imulq`） | 3 周期 | 1.0 条/周期 | 8 路 | 3.00 | 1.00 | 0.1250 | 24.0 GOp/s |
| 双精度浮点加法（`vaddsd` / `vaddpd`） | 3 周期 | 2.0 条/周期 | 8 路 | 3.00 | 0.50 | 0.0625 | 48.0 GFLOP/s |
| 双精度融合乘加（`vfmadd231sd` / `vfmadd231pd`） | 4 周期 | 2.0 条/周期 | 8 路 | 4.00 | 0.50 | 0.0625 | 96.0 GFLOP/s |

```python
def fit_cpe_and_bounds(
    lengths: list[int], cycles: list[float],
    op_latency: int = 4, issue_rate: float = 2.0,
    simd_lanes: int = 8, freq_ghz: float = 3.0,
) -> dict[str, float]:
    """最小二乘拟合 T(n) = T0 + c * n 并计算微结构双界。"""
    nm = sum(lengths) / len(lengths)
    tm = sum(cycles) / len(cycles)
    num = sum((n - nm) * (t - tm)
              for n, t in zip(lengths, cycles))
    cpe = num / sum((n - nm) ** 2 for n in lengths)
    vw = issue_rate * simd_lanes
    return {
        "t0_cycles": tm - cpe * nm, "cpe": cpe,
        "gflops": (2.0 / cpe) * freq_ghz,
        "scalar_latency_cpe": float(op_latency),
        "scalar_throughput_cpe": 1.0 / issue_rate,
        "vector_throughput_cpe": 1.0 / vw,
    }
```

## 多路累加器重结合与寄存器溢出边界

把累加状态提升至寄存器后，标量双精度归约停留在 CPE 为 4.00 的延迟界上，与标量吞吐率界 0.50 相差 8 倍。面对这一差距，开发者最先尝试的代码变换通常是循环展开（loop unrolling，将循环步长扩大为 $u$ 并在单次迭代内平铺 $u$ 步元素更新以摊薄分支与索引开销的变换）。在 $u \times 1$ 单累加器展开中，主循环每次前进 $u$ 个下标，连续执行 $u$ 条乘加语句并汇入同一个累加器 `acc`，循环末尾再用步长为 1 的收尾循环处理不足 $u$ 个的余数元素。

单纯实施 $u \times 1$ 单累加器展开在整数加法与浮点归约上会呈现出截然不同的效果。对于延迟仅为 $L_{\text{op}} = 1$ 拍的 64 位整数加法归约，未展开的 1x1 循环每轮需提交数组加载、加法、下标自增、边界比较与条件跳转等约 6 条微操作，受五宽引退前端限制，实测 CPE 约为 1.20；实施 4x1 展开将循环控制微操作分摊至 4 个元素后，整数加法 CPE 便顺利降至 1.00 的延迟界。然而，将 4x1 乃至 8x1 单累加器展开应用于双精度浮点乘加归约时，实测 CPE 依旧纹丝不动地停留在 4.00。

绘制循环体的数据流依赖图并追踪关键路径（critical path，有向无环数据流图中总延迟最长的操作依赖链），就能直接定位瓶颈所在。依靠硬件寄存器重命名机制（见 3.2.5），乱序核心能够自动消除下标与临时寄存器的假数据依赖，提前数拍并发预读 `a[i]`、`a[i+1]` 等数组元素；唯独跨迭代累加器 `acc` 上的写后读真依赖受因果律约束无法逾越。在 4x1 单累加器展开中，四步更新按左结合顺序排成 `((((acc + x0) + x1) + x2) + x3)`，后一条乘加指令的加数输入恰是前一条乘加指令尚未产出的目的寄存器 `acc`，四条 4 周期指令严格首尾串联成 16 拍单链。推广至全长 $n$ 个元素，数据流图的关键路径仍由 $n$ 条 4 周期乘加串联而成，总执行时间至少需要 $4 n$ 个周期，每元素周期数自然无法跌破 4.00。

编译器在 `-O3` 下拒绝对上述浮点串行链自动做并行树状重排，根源在于 IEEE 754 有限精度浮点数的舍入非结合律（见 2.1.2）[^525-goldberg-fp]。双精度浮点数仅拥有 53 位有效尾数，两数相加对齐阶码时的舍入截断使得 $(x + y) + z$ 与 $x + (y + z)$ 在代数上不再等价。典型反例是取三数分别为 $10^{20}$、$-10^{20}$ 与 $1.0$，按左结合 $(10^{20} + (-10^{20})) + 1.0$ 运算时前两项先精确抵消为零，最终得出 $1.0$；按右结合 $10^{20} + ((-10^{20}) + 1.0)$ 运算时，内层括号因两数阶码相差逾 66 位导致 $1.0$ 在尾数对齐时被完全舍去，外层相加最终得出 $0.0$。严守语言规范的编译器在默认 `-O2` 与 `-O3` 下绝不擅自改动浮点求和结合次序。虽然传入放宽浮点语义的编译标志（如 `-ffast-math` 或 `-fassociative-math`）允许编译器自动重排归约树，但 `-ffast-math` 同时假定输入中不存在非数值 `NaN` 与无穷大 `Inf`，会破坏数值计算库中的误差补偿逻辑；因此在核心算子中由程序员评估数值稳定性后手工编写显式并行累加结构，是更为稳健的工程实践。

手工拆解单条写后读长链以释放指令级并行（instruction-level parallelism，简称 ILP，同一指令流中多条互无依赖指令在超标量流水线内重叠并发执行的并行度）主要有两种代数重写方式。第一种是 $u \times k$ 多路独立累加器变换（满足 $1 \le k \le u$ 且 $u$ 为 $k$ 的整数倍），显式声明 `acc0` 至 `acc_{k-1}` 共 $k$ 个互不相干的累加变量，将下标模 $k$ 同余的元素分流汇入各自专属的累加器，待主循环结束后再做一次树状汇总。以 4x4 多路累加为例，原本长 $n$ 的单条长链被拆分为 4 条长 $n / 4$ 且彼此零依赖的并发链，超标量调度器可在相邻时钟周期连续将不同链上的乘加投送入双流水线，每轮 4 个元素的关键路径由 16 拍骤缩至 4 拍，标量 CPE 随之降至 1.00。第二种是 $u \times 1$ 重新结合变换（reassociation transformation），在单累加器赋值右侧显式添加括号改写为 `acc = acc + ((alpha * a[i] + alpha * a[i+1]) + (alpha * a[i+2] + alpha * a[i+3]))`，括号内的局部乘加树不再依赖上一轮的 `acc`，因而能够先行并发求值；在融合乘加指令集上，多路独立累加器无需把乘加拆散为独立乘法与加法，功能单元端口利用率更为优越。单累加器串行长链与多路独立累加并发链的数据流结构对比如图所示。

![单累加器展开受浮点数非结合律制约维持 16 拍写后读串行长链，多路独立累加器将其拆解为并发短链使单步关键路径缩至 4 拍。](fig/critical_path_reassociation.svg){width=92%}

使核心内部所有算术流水线完全满载所需的最小独立累加路数 $k_{\min}$，可由 5.2.1 阐述的利特尔定律（Little's law，稳态并发系统中平均在途请求数等于稳态吞吐率与单个请求平均驻留时间之积）直接导出。单条乘加指令在流水线内的驻留时间为运算延迟 $L_{\text{op}}$ 个周期，满吞吐稳态下核心每周期需要连续发射 $R_{\text{issue}}$ 条指令，因此执行管道内必须时刻维持至少 $k_{\min}$ 条彼此无写后读依赖的在途指令方能彻底消除等待气泡，即

$$k_{\min} = L_{\text{op}} \times R_{\text{issue}}$$

当并行累加路数 $k < k_{\min}$ 时，循环处于延迟受限的线性爬坡区，理论标量 CPE 按 $L_{\text{op}} / k$ 成比例下降；当 $k \ge k_{\min}$ 时，算术发射端口达到饱和，标量 CPE 触及吞吐率界 $1 / R_{\text{issue}}$。对于 $L_{\text{FMA}} = 4$ 拍、双发射 $R_{\text{issue}} = 2.0$ 的基准核心，利特尔临界路数为 $k_{\min} = 4 \times 2 = 8$ 路。采用 8x8 标量独立累加器后，CPE 精确抵达 0.50，单核算力从 1.50 GFLOP/s 跃升 8 倍至 12.0 GFLOP/s，完整兑现了 5.2.3 屋顶线模型中的标量指令级并行子天花板。

并行累加路数并非越大越好，过度展开一旦越过指令集架构的寄存器容量上限，便会触发寄存器溢出（register spilling，活跃变量总数超出架构可用寄存器配额时编译器被迫将超额变量临时驱逐至内存栈帧并在每次使用时往返读写的退化现象）。尽管现代乱序核心内部拥有上百个物理重命名寄存器，机器指令编码字段所能寻址的架构逻辑向量寄存器总数却严格固定，x86-64 AVX2 架构仅提供 16 个逻辑向量寄存器（`%ymm0` 至 `%ymm15`），AVX-512 与 ARMv8 Neon 架构扩展至 32 个。在 16 寄存器配置下，扣除存放广播系数 `alpha`、数组加载缓冲以及临时地址偏移所需的约 4 个寄存器后，可供累加器常驻的架构寄存器配额约为 12 个。若程序员盲目编写 16x16 或 24x24 路累加器，编译器的图着色寄存器分配器只能把超额的 $k - 12$ 个活跃累加器溢出到 `%rsp` 栈指针寻址的局部栈帧内存上。每轮内层循环更新这些溢出累加器时，都会平白多出从栈内存加载旧值与向栈内存写回新值的访存指令，既挤占宝贵的一级缓存读写端口，又重新引入存储到加载转发延迟，导致 CPE 反转回升、吞吐率显著滑坡。

在基准核心（$L = 4$、$R = 2.0$、五宽引退前端、可用累加寄存器配额 12 个）上，将累加路数 $k$ 由 1 逐步扩展至 24 的标量与八路向量吞吐曲线如图所示，各典型配置下的定量指标汇总于表内，超标量关键路径与寄存器溢出模拟函数 `simulate_unroll_ilp_cpe` 紧随其后。

![基准核心单核实测算力在并行累加路数达到利特尔临界值 8 时触及 96.0 GFLOP/s 平顶，越过 12 个可用寄存器配额后因栈帧溢出读写显著回落。](fig/register_spill_curve.svg){width=90%}

| 展开与累加配置 | 标量 CPE | 标量算力（GFLOP/s） | 八路向量 CPE | 八路向量算力（GFLOP/s） | 溢出寄存器数 | 所处微结构运行区间 |
| --- | --- | --- | --- | --- | --- | --- |
| 1x1 单累加器基线 | 4.0000 | 1.50 | 0.5000 | 12.00 | 0 | 写后读串行延迟界 |
| 8x1 仅展开不拆链 | 4.0000 | 1.50 | 0.5000 | 12.00 | 0 | 浮点非结合律停留在延迟界 |
| 2x2 双路独立累加 | 2.0000 | 3.00 | 0.2500 | 24.00 | 0 | 延迟受限线性爬坡区 |
| 4x4 四路独立累加 | 1.0000 | 6.00 | 0.1250 | 48.00 | 0 | 延迟受限线性爬坡区 |
| 8x8 利特尔临界点 | 0.5000 | 12.00 | 0.0625 | 96.00 | 0 | 恰好达到双乘加单元吞吐界 |
| 12x12 寄存器满配额 | 0.5000 | 12.00 | 0.0625 | 96.00 | 0 | 满吞吐平台区上沿 |
| 16x16 超额四路溢出 | 0.6250 | 9.60 | 0.0781 | 76.80 | 4 | 栈帧溢出退化区（跌落 20%） |
| 24x24 超额十二路溢出 | 0.7500 | 8.00 | 0.0938 | 64.00 | 12 | 栈帧溢出退化区（跌落 33%） |

```python
def simulate_unroll_ilp_cpe(
    unroll_ops: int, accumulators: int,
    simd_lanes: int = 1, aliasing: bool = False,
    op_latency: int = 4, issue_rate: float = 2.0,
    avail_acc_regs: int = 12,
    retire_width: float = 5.0,
    spill_penalty: float = 1.5,
    freq_ghz: float = 3.0,
) -> dict[str, float]:
    """模拟别名、展开、多路累加、向量化与寄存器溢出的 CPE。"""
    if aliasing:
        cpe = (op_latency + 6.0) / simd_lanes
        return {"cpe": cpe,
                "gflops": (2.0 / cpe) * freq_ghz,
                "spilled_regs": 0.0}
    spilled = max(0, accumulators - avail_acc_regs)
    chain = unroll_ops / accumulators
    sp_lat = (spilled / accumulators) * chain
    crit = (chain * op_latency
            + sp_lat * spill_penalty * 2.0)
    fma_c = (unroll_ops / issue_rate
             + spilled * chain * 0.5)
    uops = (2.0 * unroll_ops + 4.0
            + 2.0 * spilled * chain)
    elems = unroll_ops * simd_lanes
    cpe = max(crit, fma_c, uops / retire_width) / elems
    return {"cpe": cpe,
            "gflops": (2.0 / cpe) * freq_ghz,
            "spilled_regs": float(spilled)}
```

## 宽向量车道归约与加载端口平衡

抵达标量吞吐率界 0.50（12.0 GFLOP/s）之后，标量算术指令仅启用了 512 位向量寄存器最低的 64 位车道，其余七条双精度车道全程闲置。要跨越最后八倍算力鸿沟，必须结合 2.3.5 与 3.2.6 的 SIMD 宽向量化机制，用单条 512 位打包乘加指令（例如 C 语言架构内建函数 `_mm512_fmadd_pd`，或配合 `restrict` 与 OpenMP `#pragma omp simd` 编译制导指令）一次性对 $W_{\text{SIMD}} = 8$ 个相邻双精度元素同步执行融合乘加。

工程实践中最易忽视的关键事实在于，SIMD 数据级并行与多累加器指令级并行是两个正交相乘的硬件维度。倘若在向量化改写时仅声明单个八路向量累加器 `vacc0`，每条打包乘加指令依然要等待前一条指令走完 $L_{\text{FMA}} = 4$ 个周期才能读取更新后的 `vacc0`；每 4 拍仅完成 8 个双精度元素，实测 CPE 停在 $4 / 8 = 0.50$（12.0 GFLOP/s），与 8x8 标量代码持平，两条向量流水线高达 75% 的发射槽位仍在空转。唯有同时维护 $k_{\min} = 8$ 个相互独立的八路向量累加器 `vacc0` 至 `vacc7`（单轮主循环跨越 $8 \times 8 = 64$ 个双精度元素共 512 B），两条八路乘加流水线才能在每个时钟周期满负荷并发吞吐 $2 \times 8 = 16$ 个元素，将 CPE 压至物理极限 $1 / (2 \times 8) = 0.0625$，从而令单核实测算力触及 96.0 GFLOP/s 理论屋顶。

编写生产级宽向量归约微核需要妥善落实三项内存布局与收尾规程，其整体数据流结构如图所示。第一项是缓存行边界对齐，使用 C11 标准库函数 `aligned_alloc(64, bytes)` 按 64 B 缓存行整数倍分配数组起始地址；若起始地址跨越两条缓存行边界，每次宽向量加载都会触发跨缓存行拆分访存（split load），使一级缓存加载端口有效吞吐折损近半。第二项是尾部残余元素剥离，任意业务输入长度 $n$ 未必能被主循环步长 64 甚至单向量宽度 8 整除，主循环仅处理前 $\lfloor n / 64 \rfloor \times 64$ 个对齐整块元素，末尾不足一个整块的零头元素交由简洁的标量收尾循环（或 AVX-512 掩码寄存器加载指令）逐一安全归入总和，杜绝越界读写。第三项是推迟跨车道水平归约，同一向量寄存器内部跨车道重排与水平相加指令通常需要多条混洗（shuffle）微操作且延迟高昂，绝不能放进最内层循环；正确做法是在主循环内全程保持八条车道各自纵向独立累加，待主循环退出后先用向量加法把 `vacc0` 至 `vacc7` 按二分树在 3 步内折叠为单个八路向量，最后仅执行一次跨车道水平求和并与尾部标量余数相加。

![按 64 B 缓存行对齐的输入数组在主循环中执行八车道打包乘加，循环外完成向量二分折叠与水平求和并用标量收尾处理尾部余数。](fig/simd_lane_tail.svg){width=92%}

推演至向量吞吐极限时，一级缓存加载端口带宽常取代算术发射率成为硬上限。设每元素需加载 $M_{\text{load}}$ 个新操作数、核心配备 $R_{\text{load}}$ 个同宽加载端口，则向量加载吞吐界为

$$c_{\text{load,vec}} = \frac{M_{\text{load}}}{R_{\text{load}} \cdot W_{\text{SIMD}}}$$

稳态极限 CPE 取算术吞吐界与加载吞吐界中的较大值。单流加权归约每元素仅读一次 `a[i]`（$M_{\text{load}} = 1$），双加载端口（$R_{\text{load}} = 2$）给出 $c_{\text{load,vec}} = 0.0625$，与双乘加单元恰好平衡。若换成每步需读两路数组的双向量内积 `acc += a[i] * b[i]`（$M_{\text{load}} = 2$），双加载端口每拍至多供给两个向量，仅够支撑一条乘加流水线，极限 CPE 翻倍至 0.1250（封顶 48.0 GFLOP/s）。这正是 5.2.4 距离算子与 7.4.1 矩阵乘微核采用二维寄存器外积分块在寄存器内交叉复用操作数的根本原因。

## 随机分支谓词化与无分支适用边界

实际科学计算与机器学习核函数（如分段激活函数、异常值裁剪、稀疏筛选与快速排序分区）常在最内层循环包含 `if-else` 条件分支。回顾 3.2.4 的动态分支预测机制，深流水乱序核心在取指级遇到条件跳转时必须猜测方向并投机执行。一旦执行级揭晓真实走向与预测相反，核心必须清空重排序缓冲区（reorder buffer，简称 ROB，按程序顺序追踪在途投机指令以保障精确异常与顺序提交的硬件环状队列）内的错误投机微操作并重新取指，单次预测失败需付出 $P_{\text{flush}} = 12$ 至 20 拍的冲刷惩罚[^525-fog-microarch]。

调优循环分支首先应借 5.2.2 的性能计数器（`branch-misses` 事件）区分规律分支与随机数据分支。循环边界 `i < n`、错误守护或已排序数组上的阈值检查属于规律分支，硬件预测准确率超 99.5%（$p_{\text{mis}} \le 0.005$），每元素分摊损耗不足 0.1 拍，保留原生跳转即可。反之，对未排序数组按中位数阈值 `tau` 执行分段变换 `if (x[i] > tau) y[i] = alpha * x[i]; else y[i] = beta * x[i] + gamma;` 属于随机数据分支，预测准确率跌至 50%（$p_{\text{mis}} \approx 0.50$）；按单次惩罚 16.0 拍计，每元素仅冲刷气泡就空耗 8.0 拍，且控制流分叉直接阻断常规自动向量化。

消除随机分支惩罚的核心技术是无分支编程（branchless programming，借助条件选值或掩码运算把改变程序计数器的控制依赖转化为连续算术数据依赖的编码方法）。主流硬件提供两级原语。第一级是标量条件传送（conditional move，按状态标志位在寄存器间有条件复制源操作数而不跳转的指令，如 x86-64 `cmovg` 与 ARMv8 `csel`、`fcsel`），先无条件同算真假两路候选值 `v_fast` 与 `v_slow`，再由标志位驱动 `cmovg` 选出结果，全程零跳转零冲刷；简洁三元表达式或双元素局部表寻址 `cand[x[i] > tau]` 可稳定诱导生成 `cmov`。第二级是 SIMD 向量掩码谓词化执行（masked predication，由向量比较单拍生成多车道布尔掩码并逐车道混合两路向量结果的并行机制），先以 `vcmpgtpd` 产出 8 车道掩码，同算两路向量后经 `vblendvpd` 单拍拼合，兼收零冲刷与八倍数据并行。

无分支化需支付同算两路的白算成本，存在严格盈亏边界。设快慢路径耗时分别为 $C_{\text{fast}}$ 与 $C_{\text{slow}}$ 拍（慢路概率 $p_{\text{slow}}$），分支指令基础开销 0.5 拍；条件跳转期望周期数为 $(1 - p_{\text{slow}}) C_{\text{fast}} + p_{\text{slow}} C_{\text{slow}} + 0.5 + p_{\text{mis}} P_{\text{flush}}$，标量 `cmov` 固定消耗 $C_{\text{fast}} + C_{\text{slow}} + C_{\text{sel}}$，多付出未选中路径白算代价 $W_{\text{waste}} = p_{\text{slow}} C_{\text{fast}} + (1 - p_{\text{slow}}) C_{\text{slow}}$。令两式相等得标量无分支化胜出的临界预测错误率 $p_{\text{mis}}^*$

$$p_{\text{mis}}^* = \frac{p_{\text{slow}} C_{\text{fast}} + (1 - p_{\text{slow}}) C_{\text{slow}} + C_{\text{sel}} - 0.5}{P_{\text{flush}}}$$

该阈值与异常语义划定了三大工程边界。其一是白算代价门槛，仅当两路均为轻量算术且 $p_{\text{mis}} > p_{\text{mis}}^*$ 时标量无分支化才合算；若慢路径含 $C_{\text{slow}} = 25.0$ 拍的超越函数且仅以 $p_{\text{slow}} = 5\%$ 罕见触发（$p_{\text{mis}} = 5\%$），条件跳转期望仅 3.50 拍，强行无分支化让其余 95% 元素陪跑会把 CPE 推高至 26.50 拍，倒退逾 7.5 倍（此类场景应先用向量比较收集命中下标再单独处理稀疏慢元素）。其二是规律数据门槛，有序数组上（$p_{\text{mis}} = 0.5\%$，$p_{\text{mis}}^* = 9.375\%$）原生跳转（2.08 拍）优于标量 `cmov`（3.50 拍），须升级至八路向量掩码谓词化（0.4375 拍）方有正收益。其三是异常安全铁律，无分支代码无条件求值两路，严禁包含空指针解引用（如受 `p != NULL` 守护的 `*p` 读取）、越界读取或分母可能为零的除法，以免失去短路保护触发段错误或除零陷阱。三种流水线时序对比如图所示，评估函数 `evaluate_branch_strategy` 紧随其后。

![随机数据条件跳转承受约 16 周期预测失败冲刷气泡，标量条件传送与八路向量掩码谓词化将其转化为连续数据流使每元素周期数降至 0.4375。](fig/branch_vs_predication.svg){width=92%}

```python
def evaluate_branch_strategy(
    mispredict_rate: float,
    penalty_cycles: float = 16.0,
    fast_cycles: float = 1.0,
    slow_cycles: float = 2.0,
    prob_slow: float = 0.5,
    select_overhead: float = 0.5,
    simd_lanes: int = 8,
) -> dict[str, float | str]:
    """对比条件分支、标量 cmov 与 SIMD 掩码谓词化的 CPE。"""
    pf = 1.0 - prob_slow
    work = pf * fast_cycles + prob_slow * slow_cycles
    br_cpe = (work + 0.5
              + mispredict_rate * penalty_cycles)
    cmov_cpe = (fast_cycles + slow_cycles
                + select_overhead)
    waste = prob_slow * fast_cycles + pf * slow_cycles
    p_star = ((waste + select_overhead - 0.5)
              / penalty_cycles)
    best = "cmov" if cmov_cpe < br_cpe else "branch"
    return {
        "branched_cpe": br_cpe, "cmov_cpe": cmov_cpe,
        "simd_masked_cpe": cmov_cpe / simd_lanes,
        "breakeven_mispredict": p_star,
        "best_scalar": best,
    }
```

## 内层循环反汇编审计与经验式自动调优

完成源码级别名契约标注、多累加器展开与无分支改写之后，绝不能盲目采信编译器一定生成了预期机器码，必须结合编译器优化诊断报告（例如 GCC 的 `-fopt-info-vec-missed` 或 Clang 的 `-Rpass-missed=loop-vectorize` 命令行标志）并直接审阅反汇编最内层循环加以核实。工程上无需通读成百上千行汇编全文，只需调用 `gcc -O3 -mavx2 -mfma -S` 生成汇编源文件（或对目标二进制执行 `objdump -d`），顺着后向条件跳转指令（如 `jne .L3`）定位到对应的十余行最内层循环标号块 `.L3`，依照“三要素核验法”逐条对账即可迅速完成机器码质量审计。

第一要素是核查算术与访存指令的助记符后缀及寄存器位宽前缀，确认满宽打包向量化已真正生效。在 x86-64 指令集中，末尾字母 `pd`（打包双精度）与 `ps`（打包单精度）搭配 256 位 `%ymm` 或 512 位 `%zmm` 寄存器代表宽向量并行运算；一旦看到助记符退化为带 `s`（标量）的 `vfmadd231sd` 或 `vaddss` 且操作 128 位 `%xmm` 寄存器，即表明自动向量化因隐藏别名或控制流障碍而失败，核心仅在最低单元素车道上串行运算。第二要素是核查连续算术指令的目的寄存器集合，确认多路指令级并行已拆开依赖链。高质量内层循环会依次更新 `%ymm0`、`%ymm1` 直至 `%ymm7` 等互不重合的目的累加寄存器（无分支谓词化循环内则应观察到 `cmovg` 或 `vblendvpd` 选值指令）；倘若展开后的多条乘加指令反复以同一个 `%ymm0` 作为目的操作数，关键路径便依然困在单链延迟界内。第三要素是核查循环标号内部是否混入相对栈指针 `%rsp` 的内存读写，排查寄存器溢出退化。只要在 `.L3` 与 `jne .L3` 之间发现诸如 `vmovapd %ymm0, 32(%rsp)` 的栈帧存取指令，就证明并行累加路数加上辅助变量超出了架构逻辑寄存器上限，必须当即缩减累加路数 $k$。

反汇编审计同时暴露出一个棘手的跨平台工程矛盾，即最优微核配置三元组 $(W_{\text{SIMD}}, u, k)$ 与目标处理器特定代际的微结构常数深度耦合。考察两代典型主流核心的参数差异，第一代 256 位 AVX2 核心最高支持 $W_{\text{max}} = 4$ 路双精度向量、乘加延迟 $L = 4$ 拍、双发射 $R = 2.0$，且仅有 16 个逻辑向量寄存器（扣除辅助寄存器后约 10 个可用于累加），其利特尔饱和点为 $k_{\min} = 4 \times 2 = 8$ 路，最优微核配置锁定在 $W = 4, k = 8$（实测 CPE 为 0.1250，跑满一代核 48.0 GFLOP/s 理论峰值）。演进至第二代 512 位深流水 AVX-512 核心后，最大向量宽度翻倍至 $W_{\text{max}} = 8$ 路，逻辑向量寄存器扩充至 32 个（可用累加寄存器放宽至 24 个），与此同时高频深流水线将乘加延迟拉长至 $L = 5$ 拍、保持双发射 $R = 2.0$，利特尔饱和门槛随之抬升至 $k_{\min} = 5 \times 2 = 10$ 路。倘若把针对一代核精调的 $W = 4, k = 8$ 静态代码原封不动搬上二代核，不仅白白损失一半向量车道宽度，8 路累加器在 5 拍深流水上也仅能填满 $8 / 10 = 80\%$ 的发射槽位；反过来，倘若把二代核满吞吐所需的 $k = 12$ 路微核退回一代核编译运行，12 路累加器立即突破一代核 10 个可用寄存器的硬上限，引发严重栈帧溢出倒退。依靠人力为市面上数十种微结构代际逐一手写并维护专属汇编微核，在大型基础软件工程中根本无法持续。

为兼顾贴近硬件屋顶的极致效率与跨代际可移植性，高性能数值计算领域创立了经验式自动调优（empirical autotuning，将核心数学运算逻辑与硬件调度参数解耦，通过参数化代码生成器枚举候选变体并在真实目标芯片上编译实测计时以反馈搜寻最优配置的工程范式）。这一范式的两座奠基里程碑，是由 R. Clint Whaley 与 Jack Dongarra 研制的自动调优线性代数软件（Automatically Tuned Linear Algebra Software，简称 ATLAS）[^525-whaley-atlas]，以及由 Matteo Frigo 与 Steven G. Johnson 研制的西方最快傅里叶变换库（Fastest Fourier Transform in the West，简称 FFTW）[^525-frigo-fftw]。经验式自动调优系统由三个紧密咬合的环节组成闭环。第一环节是参数化代码生成器（FFTW 中称为专用小核编译器 `genfft`），它接收向量车道数 $W$、循环展开度数 $u$、独立累加路数 $k$ 与缓存分块尺寸等调度参数，自动批量产出语法严格合法、展开结构各异的候选 C 或内建函数微核变体。第二环节是目标机原生编译与稳态计时基准器，在软件安装期或首次运行规划期调用宿主编译器编译各个候选微核，利用硬件周期计数器直接实测每个变体在片上缓存工作集内的真实稳态 CPE。第三环节是反馈搜索引擎（涵盖带约束剪枝的网格搜索、进化搜索或统计代价模型引导搜索），它无需预先知晓底层芯片究竟配备 16 个还是 32 个寄存器、流水线延迟究竟是 4 拍还是 5 拍，仅凭实测 CPE 反馈就能自动淘汰触发栈帧溢出或延迟停顿的次优变体，稳健锁定契合当前处理器的最优微核参数。反汇编三要素审计与自动调优跨代闭环如图所示，网格自动寻优器 `autotune_kernel_grid` 紧随其后。

![反汇编内层循环通过核查向量助记符后缀、独立目的寄存器环与零栈帧访存确认生成质量，经验式自动调优闭环实测锁定跨代核心最优微核参数。](fig/asm_and_autotuning.svg){width=92%}

```python
def autotune_kernel_grid(
    arch_profile: dict[str, float],
    unroll_candidates: list[int],
    acc_candidates: list[int],
    simd_options: list[int],
) -> dict[str, int | float]:
    """在目标微结构参数上对展开、累加路数与向量宽度寻优。"""
    best: dict[str, int | float] = {"cpe": float("inf")}
    lat = int(arch_profile["op_latency"])
    regs = int(arch_profile["avail_acc_regs"])
    rate = arch_profile["issue_rate"]
    max_w = int(arch_profile["max_simd_lanes"])
    for w in (w for w in simd_options if w <= max_w):
        for u in unroll_candidates:
            ks = (k for k in acc_candidates
                  if k <= u and u % k == 0)
            for k in ks:
                res = simulate_unroll_ilp_cpe(
                    u, k, w, op_latency=lat,
                    issue_rate=rate,
                    avail_acc_regs=regs,
                )
                if res["cpe"] < float(best["cpe"]):
                    best = {
                        "simd_lanes": w,
                        "unroll_ops": u,
                        "accumulators": k,
                        **res,
                    }
    return best
```

在包含多种向量宽度、展开度数与累加路数的候选空间上运行 `autotune_kernel_grid`，调优器在一代 16 寄存器核心上自动识别并剔除 $k \ge 12$ 的溢出退化配置，精准收敛于 $W = 4, k = 8$（CPE 为 0.1250，达到一代核 48.0 GFLOP/s 理论峰值）；无缝迁移至二代 32 寄存器五级深流水核心后，调优器又根据实测周期差距自动将配置提升至 $W = 8, k = 10$（CPE 降至 0.0625，跑满二代核 96.0 GFLOP/s 峰值）。这种源于 ATLAS 与 FFTW 的“算法定义与调度解耦加目标硬件实测寻优”思想，直接演化为第 7 章 7.3.4 即将深入探讨的现代深度学习张量编译器（如 Halide、TVM 与 Triton 自动调优器）的核心方法论。至此，当数据就绪于片上高速缓存时，单核执行引擎的潜能已从不足 1 GFLOP/s 完整释放至 96.0 GFLOP/s 物理平顶；如何进一步通过空间与时间局部性改造、结构体数组到数组结构体的数据布局转换以及多核缓存一致性伪共享消解，把片外主存数据持续高效地供给多颗核心以冲刺整机算力屋顶，将在下一小节 5.2.6 中系统展开。

## 参考来源

| 来源文献与手册 | 对应章节与核心技术内容 |
| --- | --- |
| Randal E. Bryant, David R. O'Hallaron, *Computer Systems: A Programmer's Perspective* (3rd Edition, Pearson, 2016) | 第 5 章 Optimizing Program Performance，建立编译器保守障碍、每元素周期数 CPE 线性拟合、延迟界与吞吐率界、多路累加器循环展开、重新结合变换、寄存器溢出及条件传送的经典定量体系 |
| John L. Hennessy, David A. Patterson, *Computer Architecture: A Quantitative Approach* (6th Edition, Morgan Kaufmann, 2017) | 第 3 章与第 4 章，系统阐述动态分支预测失败冲刷代价、乱序超标量指令级并行、硬件寄存器重命名及 SIMD 向量掩码谓词化微结构 |
| David Goldberg, *What Every Computer Scientist Should Know About Floating-Point Arithmetic* (*ACM Computing Surveys*, Vol. 23, No. 1, 1991) | IEEE 754 有限精度浮点数舍入误差、阶码对齐截断以及浮点加法与乘法非结合律的严格数学分析 |
| Agner Fog, *Optimizing Subroutines in Assembly Language* & *Instruction Tables* (Technical University of Denmark, 持续更新技术手册) | 现代 x86-64 超标量处理器各级功能单元运算延迟、发射间隔、存储到加载转发延迟与向量指令反汇编调优实测数据基准 |
| R. Clint Whaley, Antoine Petitet, Jack J. Dongarra, *Automated Empirical Optimizations of Software and the ATLAS Project* (*Parallel Computing*, Vol. 27, No. 1-2, 2001) | 稠密线性代数微核参数化代码生成器与目标硬件安装期经验式自动调优闭环的奠基文献 |
| Matteo Frigo, Steven G. Johnson, *The Design and Implementation of FFTW3* (*Proceedings of the IEEE*, Vol. 93, No. 2, 2005) | 专用符号编译器生成无分支寄存器代码段并在运行期实测计时动态组装最优分解方案的自动调优经典论文 |

[^525-csapp-opt]: Randal E. Bryant 与 David R. O'Hallaron 在《Computer Systems: A Programmer's Perspective》（简称 CSAPP）第 5 章中首次用统一的一维归约基准函数系统串联了消除循环低效、解除内存别名、多累加器循环展开、重新结合变换与 SIMD 向量化的完整 CPE 阶梯，成为现代计算机系统课程讲授单核代码优化的通用范式。

[^525-goldberg-fp]: David Goldberg 于 1991 年在《ACM Computing Surveys》发表的综述《What Every Computer Scientist Should Know About Floating-Point Arithmetic》系统证明了有限精度浮点数舍入对结合律与分配律的破坏机理，解释了遵循 IEEE 754 标准的编译器默认禁止擅自重排浮点求和顺序的根源。

[^525-fog-microarch]: 丹麦技术大学 Agner Fog 维护的现代处理器微结构测试手册与指令延迟吞吐表实测表明，当代乱序超标量核心的融合乘加延迟普遍在 4 至 5 个时钟周期、每周期可双发射同宽向量乘加，而一次条件分支预测失败的流水线恢复惩罚通常介于 13 至 19 个时钟周期之间。

[^525-whaley-atlas]: R. Clint Whaley 与 Jack Dongarra 等人在 ATLAS 项目中提出用参数化代码生成器在目标机器安装期自动枚举并实测寄存器微核的展开因子、累加路数、指令调度间隔与缓存分块尺寸，无需手写特定芯片汇编即可在跨代处理器上稳定逼近厂商手工算子库的峰值利用率。

[^525-frigo-fftw]: Matteo Frigo 与 Steven G. Johnson 在 FFTW3 中使用以 OCaml 编写的专用编译器 `genfft` 自动生成经代数化简与寄存器调度的无分支傅里叶变换微核（codelet），再由运行期规划器通过实测计时动态组装最优递归分解方案。
