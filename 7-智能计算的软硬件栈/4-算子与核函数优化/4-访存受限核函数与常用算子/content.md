# 访存受限核函数与常用算子

在现代大语言模型与深度神经网络的执行时间线上，7.4.2 与 7.4.3 剖析的矩阵乘法与卷积占据了超过 98% 的浮点乘加运算量，输入分块读入片上高速存储后可参与成百上千次复用。然而计算图中还密集穿插着门控激活、残差相加、层归一化、指数归一化、前 K 大采样筛选以及大词表交叉熵损失等非矩阵算子。这类算子每次从片外高带宽内存（high-bandwidth memory，简称 HBM，即与计算裸片封装在同一中介层上以提供每秒数太字节吞吐的主显存）读入一个标量元素，仅执行数次四则运算或初等函数求值，算术强度（arithmetic intensity，即每搬运一字节片外内存数据所执行的浮点运算次数）普遍不足 $1\text{ FLOP/Byte}$。尽管它们的浮点运算总量微乎其微，未经优化的逐算子调用却会让计算阵列长时间空等片外数据往返与主机驱动下发，往往吞噬整网 30% 至 50% 的墙钟时间与显存带宽。面向加速器上并发执行的底层设备程序，即核函数（kernel），本小节立足屋顶线模型左侧的带宽斜坡区，从合并访存与并行归约出发，逐步推演持久化调度流水、高频归一化与流式损失融合，直至逐点自动代码生成与子字节权重的即时反量化融合。

## 带宽斜坡区的合并访存、向量化读写与片上驻留

回顾 5.2.3 与 7.4.1 建立的屋顶线模型，一款半精度峰值算力为 $312\text{ TFLOP/s}$、片外 HBM 峰值带宽为 $2.0\text{ TB/s}$ 的数据中心加速卡，平衡拐点高达 $156\text{ FLOP/Byte}$。对比之下，单精度（FP32，每元素 4 字节）向量线性组合 $z_i = \alpha x_i + \beta y_i$ 处理每个元素需读入 $x_i, y_i$ 并写出 $z_i$ 共 12 字节，仅执行 2 次乘法与 1 次加法共 $3\text{ FLOP}$，算术强度仅为 $0.25\text{ FLOP/Byte}$（改用 2 字节半精度 FP16 或脑浮点 BF16 时也仅为 $0.5\text{ FLOP/Byte}$）；行级归一化与指数归一化每元素约含 5 至 10 次浮点运算，算术强度同样处在 $1\text{ FLOP/Byte}$ 附近的左斜坡区。

处在左斜坡区的核函数，理论最短耗时由片外读写总字节数 $Q$ 与硬件峰值带宽 $B_{\text{peak}}$ 之比 $Q / B_{\text{peak}}$ 决定。图形处理器内的流式多处理器（streaming multiprocessor，简称 SM，即独立集成寄存器堆、片上共享存储与指令调度器的核心计算阵列）在大部分周期拥有充裕的空闲算力。缩短访存受限核函数耗时的核心在于两条路径，一是依靠合并访存与宽向量化读写令实测有效带宽贴近 $B_{\text{peak}}$，二是依靠寄存器与片上静态随机存取存储器（static random-access memory，简称 SRAM，即流式多处理器内低延迟软件可控共享内存与一级缓存）跨算子驻留数据，将片外读写总量 $Q$ 压至数学下界，两者的数据通路对比如图所示。

![跨步非合并标量访存与连续对齐 128 位向量化合并突发传输及片上寄存器融合的数据通路对比。](fig/coalesced_vec_access.svg){width=90%}

令有效带宽逼近物理峰值的第一项基石是合并访存（memory coalescing，硬件访存单元将同一指令周期内相邻线程的连续对齐地址请求折叠为最少次数宽突发显存事务的机制，事务合并规则见 5.3.2）。图形处理器采用单指令多线程（single instruction, multiple threads，简称 SIMT，由单条指令驱动成组标量线程锁步执行并各自维护私有寄存器的微架构模式），硬件锁步调度的最小编组是含 32 条连续线程的线程束（warp），而显存控制器与二级缓存以 32 字节扇区与 128 字节缓存行为突发传输粒度。当同一线程束的 32 条通道（编号 `lane` 取 0 至 31）访问连续对齐的 4 字节元素 `base + lane` 时，整束 128 字节请求恰好落入单条缓存行，一次显存突发事务即可交付全部载荷，字节利用率达 100%。反之，若沿跨行方向按大步长访问 `base + lane * stride`（上图顶栏，`stride >= 32`），32 个请求散落至 32 条独立缓存行，迫使总线搬运 4096 字节却仅提取 128 字节有效数据，有效带宽跌至峰值的三十二分之一。

第二项基石是向量化内存访问（vectorized memory access，单条线程借助单指令多数据宽加载存储指令一次性打包读写多个相邻标量元素的访存方式）。依据利特尔法则（Little's law，稳态在途并发数据量等于吞吐率乘以往返延迟），在 $2.0\text{ TB/s}$ 峰值带宽与约 $400\text{ ns}$ 显存往返延迟下，芯片每时刻须维持至少 $800\text{ KiB}$ 在途访存字节。若每线程仅发 16 位或 32 位窄标量加载指令，流式多处理器需多发射 4 至 8 倍访存指令，极易先受阻于加载存储队列与发射带宽上限。在张量首地址满足 16 字节对齐的前提下，工程核函数普遍将指针重解释为 128 位向量类型（如 `float4` 或 `uint4`，单指令搬运 4 个 FP32 或 8 个 FP16/BF16 元素），在不增加指令条数的条件下将在途字节数扩大 4 至 8 倍，常能把逐点核函数的带宽利用率从六七成推升至 90% 以上。在此基础上，将多个串联细粒度核函数并入同一核函数（上图右下），令数据读入寄存器后连续完成多步算术再单趟写出，即可省去中间张量的全部 HBM 往返。

## 无发散树形归约、线程束洗牌与布伦特线程粗化

除逐点映射外，求和、求最大值与求方差等统计聚合均建立在并行归约（parallel reduction，利用二元运算结合律将长度为 $N$ 的序列按树形层级折半汇总为单个标量的并行计算模式）之上。顺序累加受制于 $N - 1$ 步串行依赖，并行树形归约每层将活跃元素两两配对折半，把关键路径步数压至 $\lceil \log_2 N \rceil$。要在 SIMT 硬件上将对数深度兑现为极限带宽吞吐，必须依次跨越分支发散、末端同步开销与驻留槽位膨胀三道障碍。

第一道障碍是线程束分支发散（warp divergence，同一线程束内不同线程走向互斥条件分支、迫使硬件串行执行并屏蔽非活跃通道的性能退化现象）与共享内存存储体冲突。朴素交错折半在步长 $s = 1, 2, 4, \dots$ 各轮令满足 `tid % (2 * s) == 0` 的偶线程执行 `smem[tid] += smem[tid + s]`（下图左栏）。由于 32 通道线程束锁步调度，首轮半数奇通道被屏蔽空转，第五轮每束仅剩 1 条活跃通道却仍占着整束执行槽位，且翻倍跨步极易撞上同一共享内存存储体的不同字地址而串行排队。

![交错取模折半引发的束内分支发散对比连续下标无发散折半与末端线程束寄存器洗牌归约。](fig/warp_shuffle_tree.svg){width=90%}

改用从大跨度向小跨度收缩的连续下标折半（sequential addressing，上图右栏）即可根治发散。令 `stride` 从 `blockDim / 2` 起逐轮减半，每轮仅由前半区连续线程 `tid < stride` 累加 `smem[tid + stride]`。以 256 线程块为例，首轮 `stride` 为 128 时前 4 个线程束满载工作，后 4 个线程束整束跳过指令而零束内发散；同时相邻 `tid` 访问连续 4 字节共享内存单元，一对一覆盖 32 路存储体而零冲突。

第二道障碍是末端的块级屏障与共享内存开销。当 `stride` 降至 32 以内的最后 5 轮（偏移依次为 16、8、4、2、1）时，全块仅剩第 0 号线程束仍在工作，若继续读写 `smem` 并调用 `__syncthreads()`，其余线程束仍须陪跑同步。利用硬件提供的线程束寄存器洗牌（warp shuffle，允许同束通道经片上交叉开关单拍直读邻居通道私有寄存器而免除共享内存与块屏障的指令原语，如 `__shfl_down_sync`），第 0 号线程束可在寄存器内连做 5 次下移相加，直接在通道 0 产出全块归约结果。

第三道障碍关乎驻留资源效率。树形归约虽只做 $W = N - 1$ 次加法，但同块参与屏障的所有 $P$ 条线程在全部 $T_P = \lceil \log_2 N \rceil$ 步内始终占据流式多处理器的寄存器与线程束槽位。若按 $P = N$ 分配线程，整场归约占用的驻留线程步槽位乘积高达

$$C_{\text{slots}}(P = N) = P \times T_P = N \lceil \log_2 N \rceil = \Theta(N \log N)$$

对比串行累加 $\Theta(N)$ 的基准，后半程大批驻留线程空等屏障造成了 $\log_2 N$ 倍的资源膨胀。

![朴素全线程树形归约的槽位膨胀对比布伦特定理算法级联与线程粗化两级归约架构。](fig/brent_coarsening.svg){width=90%}

并行计算中的布伦特定理（Brent's theorem，给出有限处理器模拟有向无环并行计算图所需执行步数上界的定量定理）揭示了消除膨胀的途径[^744-brent-1974]。设总运算工作量为 $W$，无限处理器下的关键路径深度为 $T_\infty$，则 $P$ 个处理单元上的执行步数 $T_P$ 满足

$$T_P \le T_\infty + \frac{W - T_\infty}{P}$$

代入 $W = N - 1$ 与 $T_\infty = \lceil \log_2 N \rceil$ 可得槽位乘积上界 $P \cdot T_P \le P \lceil \log_2 N \rceil + N$。要在维持 $T_P = \Theta(\log N)$ 的同时令 $P \cdot T_P$ 收敛回渐近最优的 $\Theta(N)$，并发线程数应缩减至 $P = \Theta(N / \log N)$，即令每条线程预先分担 $c = N / P = \Theta(\log N)$ 个元素。

[^744-brent-1974]: Richard P. Brent 于 1974 年在《Journal of the ACM》发表《The Parallel Evaluation of General Arithmetic Expressions》给出该并行步数上界；把工作量最优的串行扫描与低深度的对数归约树上下拼接的方法称为算法级联（algorithm cascading）。

这一算法级联思想落实在核函数中即为线程粗化（thread coarsening，通过扩大单条线程串行处理的数据粒度来摊薄调度、共享内存与同步开销的技术，如上图右栏）。第一阶段仅启动 $P = \lceil N / c \rceil$ 条线程，每条线程按块宽跨步合并读取 $c$ 个全局元素串行累加进私有寄存器 `reg_sum`（耗时 $c - 1$ 步，零共享内存与屏障开销）；第二阶段再把 $P$ 个局部和送入共享内存做 $\lceil \log_2 P \rceil$ 步连续折半与洗牌。取 $c = \lceil \log_2 N \rceil$ 时总步数保持在约 $2 \log_2 N = \Theta(\log N)$，驻留槽位则从 $\Theta(N \log N)$ 压回约 $2N = \Theta(N)$。当总长 $N$ 超出单块容量时，由第一级多块核函数并发写出块级局部和，再由单块第二级核函数完成汇总。以下代码核算了粗化前后的资源乘积并模拟了完整单块归约流程。

```python
def brent_reduction_metrics(n_elements, coarsen_factor):
    """核算线程粗化归约的并发线程数、串行加并行总步数及线程步乘积开销。"""
    num_threads = math.ceil(n_elements / coarsen_factor)
    serial_steps = coarsen_factor - 1
    tree_steps = math.ceil(math.log2(num_threads)) if num_threads > 1 else 0
    total_steps = serial_steps + tree_steps
    thread_step_slots = num_threads * total_steps
    return {
        "num_threads": num_threads,
        "total_steps": total_steps,
        "thread_step_slots": thread_step_slots,
    }


def coarsened_block_reduce(data, block_offset, block_threads, coarsen_c, n_total):
    """模拟单线程块先跨步串行累加、再连续折半共享内存归约与末端线程束洗牌。"""
    smem = [0.0] * block_threads
    for tid in range(block_threads):
        reg_sum = 0.0
        for s in range(coarsen_c):
            idx = block_offset + s * block_threads + tid
            if idx < n_total:
                reg_sum += data[idx]
        smem[tid] = reg_sum
    stride = block_threads // 2
    while stride >= 32:
        for tid in range(stride):
            smem[tid] += smem[tid + stride]
        stride //= 2
    warp_regs = smem[: min(32, block_threads)]
    offset = len(warp_regs) // 2
    while offset >= 1:
        for lane in range(offset):
            warp_regs[lane] += warp_regs[lane + offset]
        offset //= 2
    return warp_regs[0]
```

以单块归约规模 $N = 1024$ 为例，不粗化（`coarsen_factor=1`）需驻留 1024 条线程运行 10 步，消耗 10240 个线程步槽位；取 `coarsen_factor=10` 后仅需 103 条线程运行 16 步，槽位乘积降至 1648，缩减逾 83%，且内层下标 `block_offset + s * block_threads + tid` 严格保持相邻 `tid` 合并访存。工程上结合 `float4` 加载常取标量粗化因子 $c = 16$ 至 $64$，还能同步提升单线程指令级并行度。

## 微核启动开销、持久化网格与寄存器预取流水

将视角拉远至大模型单步自回归解码的时间线，小算子连续执行还会遭遇核函数启动开销（kernel launch overhead，从主机框架发起算子调用、穿过绑定与驱动栈并将命令包经 PCIe 投递至设备硬件队列的固定延迟）。单次核函数下发在主机侧通常耗时 $3$ 至 $10\ \mu\text{s}$；而单步解码中隐藏维 4096 的 BF16 归一化或激活仅搬运几十千字节，在 $2.0\text{ TB/s}$ 带宽下设备执行不足 $1$ 至 $2\ \mu\text{s}$。成百上千个微秒级小核函数逐一发射时，主机发令速率落后于设备消费速率，设备时间线上便充满断续的等待空泡（下图顶栏）。

![逐核独立下发的驱动启动空泡对比持久化网格跨步循环、CUDA 图单次提交与循环内寄存器预取流水。](fig/persistent_grid.svg){width=92%}

在核函数结构层，解耦网格尺寸与数据长度并省去块波次装卸载的标准范式是持久化网格（persistent grid，仅按硬件物理流式多处理器驻留容量一次性启动固定数量常驻线程块直至任务耗尽才退出的调度模式）配合网格跨步循环（grid-stride loop，每条常驻线程从自身全局编号起步、按整网总线程宽度循环跨步消费任意长度数组的迭代结构，如上图中栏）。设芯片含 $S_{\text{SM}}$ 个流式多处理器、单核满载驻留 $B_{\text{per\_sm}}$ 个块，程序固定发射 $G = S_{\text{SM}} \times B_{\text{per\_sm}}$ 个线程块，各线程按步长 `grid_stride = G * block_threads` 推进直至越过数组上界 $N$。

```python
def persistent_grid_stride_axpby(alpha, x_buf, beta, y_buf, out_buf, num_sms, blocks_per_sm, block_threads):
    """固定发射常驻线程块，各线程按网格总宽度跨步循环消费任意长度向量。"""
    n_elements = len(x_buf)
    grid_stride = num_sms * blocks_per_sm * block_threads
    for global_tid in range(grid_stride):
        idx = global_tid
        while idx < n_elements:
            out_buf[idx] = alpha * x_buf[idx] + beta * y_buf[idx]
            idx += grid_stride
```

固定跨步网格既能无缝覆盖非整除任意长度数组并维持合并访存，又让跨步复用的缩放参数与小查找表全程常驻寄存器，将其拓展至跨层任务队列拉取即演化为 7.4.6 的持久化巨型核函数。在系统运行时层，压平整串异构核函数间气泡的互补手段是 CUDA 图（CUDA Graph，预热期一次性捕获整段核函数序列的参数与依赖边并在运行期凭单次驱动提交触发硬件命令处理器背靠背自主派发的执行图机制）。由于静态图绑定固定显存地址与张量形状，在线推理面对动态批量时普遍采用运行时分段 CUDA 图捕获与档位填充，具体调度架构留待 8.2.2 详述。

在网格跨步循环内部，访存受限核函数还借助寄存器预取软件流水（register prefetch software pipelining，在当前迭代提前为下一跨步地址发出非阻塞加载指令、以片上算术窗口隐藏片外显存长延迟的调度技术，如上图底栏）提升吞吐。每条线程仅用私有寄存器维护 `reg_curr` 与 `reg_next`，循环首拍先向 `idx + grid_stride` 发起指向 `reg_next` 的向量加载，随即对已就绪的 `reg_curr` 求值写出，零共享内存开销即可折叠访存延迟。系统化调优遵循四步闭环，即先由最小理论字节数 $Q_{\min}$ 比实测耗时核算出有效带宽 $B_{\text{eff}}$，再排查扇区利用率修复非合并跨步，接着借助 `float4` 与加深预取削减长记分牌显存停顿，最后严控单线程寄存器用量以防越过硬件配额引发寄存器溢出退回片外显存。

## 门控激活融合、在线安全指数归一化与残差归一化

综合合并向量化与洗牌归约，便可高效实现大语言模型主干层调用最密集的门控激活、安全指数归一化（Softmax）与残差层归一化。

首先是前馈层的门控激活 SwiGLU（Swish-gated linear unit，将自门控激活 $\operatorname{SiLU}(g) = g / (1 + \exp(-g))$ 施加于门控投影分支再与上投影分支逐元素相乘的双分支单元）。设两路输入张量为 $G$ 与 $U$，未融合时独立 $\operatorname{SiLU}$ 核函数读 $G$ 写中间张量 $M$（2 份流量），独立乘法核函数再读 $M, U$ 写 $Y$（3 份流量），共耗费 5 份大张量带宽与两次启动；单趟融合 SwiGLU 核函数同步向量化读入 $g_i, u_i$ 并在寄存器内直接算出 $y_i$ 写出，总流量压至 3 份张量下界，立省 40% 显存带宽。

其次是行级在线安全指数归一化（online safe softmax，在单遍扫描中同步递推局部最大值与指数重缩放分母、无需预先多趟扫描即可防止指数溢出的递推算法）。为防 $\exp(x_j)$ 在 FP16（$x_j > 11.09$ 即上溢）或 FP32 下溢出，安全实现必须减去行最大值 $m = \max_k x_k$ 计算 $p_j = \exp(x_j - m) / \sum_{k=0}^{D-1} \exp(x_k - m)$。朴素三遍扫描需先求 $m$、再求平移指数和 $d$、最后求商写出，当行宽 $D$ 超出片上存储容量时会引发三次 HBM 重读。Maxim Milakov 与 Natalia Gimelshein 利用指数可乘性导出单遍在线递推[^744-milakov-2018]，每读入新元素 $x_j$ 即同步更新

$$m_j = \max(m_{j-1}, x_j), \qquad d_j = d_{j-1} \cdot \exp(m_{j-1} - m_j) + \exp(x_j - m_j)$$

因 $m_{j-1} \le m_j$，重缩放因子 $\exp(m_{j-1} - m_j) \in (0, 1]$ 恒不溢出，且分段统计二元组 $(m_A, d_A)$ 与 $(m_B, d_B)$ 可取 $m_{AB} = \max(m_A, m_B)$ 按同一重缩放法则在线程束洗牌树中并行归并，构成了后文流式交叉熵与 7.4.6 FlashAttention 的共同代数基石。

[^744-milakov-2018]: Maxim Milakov 与 Natalia Gimelshein 于 2018 年发表《Online normalizer calculation for softmax》（arXiv:1805.02867），给出平移指数和的单遍在线递推与并行树形归并规则。

第三类核心算子是层归一化（layer normalization，简称 LayerNorm，沿隐藏维求均值与方差做标准化并施加仿射变换的算子）、均方根归一化（root mean square layer normalization，简称 RMSNorm，省去均值中心化、仅按均方根倒数重标定幅值的轻量归一化算子）与残差连接的单遍融合，数据流对比如图所示。

![未融合三核串联反复读写片外 HBM 与残差加法原位融合归一化单趟读写的显存流量对比。](fig/fused_norm.svg){width=90%}

对需要求均值 $\mu$ 与方差 $\sigma^2$ 的标准 LayerNorm，若为单遍扫描而直接套用 $\sigma^2 = \frac{1}{D} \sum x_j^2 - \mu^2$，在有限精度浮点下会触发灾难性相消（catastrophic cancellation，两个数值极接近的大浮点数直接相减导致高位有效尾数抵消殆尽而仅余舍入噪声的失真现象）。例如特征围绕 $10^9$ 小幅波动（真实方差约 $8.5$）时，平方均值与均值平方均达 $10^{18}$，相减结果会严重失真甚至跌为负数，导致后续开方除零产出非数（NaN）。B. P. Welford 提出的 Welford 在线方差算法（Welford's online variance algorithm，单遍递推样本数 $n$、运行均值 $\mu_n$ 与离差平方和 $M_{2, n} = \sum_{k=1}^n (x_k - \mu_n)^2$，全程仅在原始尺度上做邻近差值运算的稳定算法）彻底消除了相消[^744-welford-1962]。新样本 $x_n$ 到达时先算旧差 $\delta = x_n - \mu_{n-1}$，更新 $\mu_n = \mu_{n-1} + \delta / n$，再乘新差 $\delta_2 = x_n - \mu_n$ 得 $M_{2, n} = M_{2, n-1} + \delta \cdot \delta_2$。Tony F. Chan 等人给出的并行合并公式进一步支持线程束各通道独立统计后再经洗牌树归并，令 $n = n_A + n_B$、$\Delta = \mu_B - \mu_A$，则

$$\mu_{AB} = \mu_A + \Delta \cdot \frac{n_B}{n}, \qquad M_{2, AB} = M_{2, A} + M_{2, B} + \Delta^2 \cdot \frac{n_A n_B}{n}$$

[^744-welford-1962]: B. P. Welford 于 1962 年在《Technometrics》提出单遍稳定方差递推；Tony F. Chan、Gene H. Golub 与 Randall J. LeVeque 于 1979 年给出支持并行树形归约的三元组合并公式。

主流大模型广泛采用 RMSNorm $y_j = h_j (\frac{1}{D} \sum_{k=0}^{D-1} h_k^2 + \epsilon)^{-1/2} w_j$（片上平方和累加统一用 FP32 防上溢）。在 Transformer 每层连接处，子层输出 $x$ 总是先与旧残差 $r$ 相加得新残差流 $h = x + r$，既要向后层传递 $h$，又要立即对 $h$ 施加 RMSNorm。未融合路径会让激活张量在 HBM 上往返 7 至 9 趟（上图左栏）；而单行隐藏维（如 $D = 4096$，BF16 仅 $8\text{ KiB}$）完全装得进单个线程块的寄存器堆，残差原位融合核函数（上图右栏）单趟合并读入 $x, r, w$，在寄存器内求得 $h$ 后经线程束洗牌算出均方根倒数 `inv_rms`，再单趟合并写出 $h$ 与 $y$，把片外流量一步压至两读两写下界。

```python
def welford_online_stats(row):
    """使用 Welford 单遍在线递推同时更新样本计数、运行均值与离差平方和。"""
    count = 0
    mean = 0.0
    m2 = 0.0
    for val in row:
        count += 1
        delta = val - mean
        mean += delta / count
        delta2 = val - mean
        m2 += delta * delta2
    return count, mean, m2 / count


def merge_welford_states(count_a, mean_a, m2_a, count_b, mean_b, m2_b):
    """并行合并两个子序列的 Welford 统计三元组 (count, mean, m2)。"""
    total = count_a + count_b
    if total == 0:
        return 0, 0.0, 0.0
    delta = mean_b - mean_a
    mean = mean_a + delta * (count_b / total)
    m2 = m2_a + m2_b + delta * delta * (count_a * count_b / total)
    return total, mean, m2


def fused_residual_rmsnorm(x_row, res_row, weight, eps=1e-6):
    """片上一次融合残差相加与均方根归一化，同时输出更新后的残差流与归一化激活。"""
    hidden = [x + r for x, r in zip(x_row, res_row)]
    mean_sq = sum(h * h for h in hidden) / len(hidden)
    inv_rms = 1.0 / math.sqrt(mean_sq + eps)
    normed = [h * inv_rms * w for h, w in zip(hidden, weight)]
    return normed, hidden
```

在围绕 $10^9$ 波动的 101 点序列上（真实方差约 $8.5$），平方差公式误差逾 $8.0$，而 `welford_online_stats` 与分段 `merge_welford_states` 合并的误差均低于 $10^{-5}$。

## 分桶双调前 K 筛选、大词表流式交叉熵与反向重算

在采样路由与训练损失端，前 K 大筛选（top-k selection，简称 TopK，从无序序列中检索最大前 $k$ 项及下标的选择归约算子）与大词表交叉熵损失是另外两处关键访存瓶颈。

TopK 归约兼顾 7.4.7 混合专家路由（从 $64$ 至 $256$ 个专家取前 $k = 2$ 至 $8$ 项）与大词表解码采样（从 $V = 128256$ 词元取前 $k = 50$ 项）。若执行 $O(V \log^2 V)$ 全排序再截断，逾九成工作量都浪费在被丢弃元素上。高性能 GPU TopK 采用分级策略，当维度较小或候选集已浓缩至单块以内时，采用双调排序网络（bitonic sorting network，比较交换接线拓扑完全固定、独立于数据取值的无分支并行排序网络），直接映射为固定偏移的线程束洗牌比较交换指令而零分支发散；面对十万级大词表（$k \ll V$）时，先执行基数直方图分桶过滤（radix bucket filtering，利用浮点数符号位翻转单调映射为无符号整数后按高位比特统计直方图、单遍框定第 $k$ 大临界窄桶的线性过滤技术），仅收集数十至数百个存活候选送入片上双调排序，以接近单遍扫描的带宽代价完成筛选。

在训练一侧，大词表输出头的交叉熵损失极易引发显存溢出，全词表实例化与分块流式融合的对比如图所示。

![朴素全词表对数几率张量落地片外 HBM 引发显存峰值激增对比词表分块流式在线交叉熵核函数。](fig/streaming_xent.svg){width=90%}

在词表 $V = 128256$、微批次总词元数 $B \times S = 32768$ 的典型长序列训练配置下，若先算出完整单精度未归一化打分，即对数几率（logits）矩阵 $Z = H W^\top \in \mathbb{R}^{32768 \times 128256}$ 落地 HBM（上图左栏），单张矩阵即占用 $32768 \times 128256 \times 4\text{ Byte} \approx 15.66\text{ GiB}$，若同时缓存同尺寸概率矩阵 $P$ 给反向使用更超过 $31.3\text{ GiB}$。考察单词元隐状态 $h \in \mathbb{R}^D$、词表权重行 $W_v \in \mathbb{R}^D$ 与标签 $y$ 的损失及隐状态梯度

$$\mathcal{L}(h, y) = \log \sum_{v=0}^{V-1} \exp(W_v \cdot h - m) + m - W_y \cdot h, \qquad \nabla_h \mathcal{L} = \frac{\sum_{v=0}^{V-1} \exp(W_v \cdot h - m) W_v}{\sum_{v=0}^{V-1} \exp(W_v \cdot h - m)} - W_y$$

可见对数配分函数 $\operatorname{lse} = m + \log d$ 与期望权重向量均为沿词表维的平移指数加权归约。以 Liger-Kernel 与 Flash-Cross-Entropy 为代表的分块流式交叉熵（chunked streaming cross-entropy，沿词表维切片流式求局部对数几率、借在线指数重缩放原位递推配分函数与梯度的零巨型张量损失算法，如上图右栏）将词表切分为宽度 $B_V$（如 4096）的子块[^744-hsu-2024]。每遍历一个子块仅算出局部 $z^{(c)} = W^{(c)} h$，更新上界 $m' = \max(m, \max z^{(c)})$，按重缩放因子 $\exp(m - m')$ 同步修正分母 $d'$ 与加权权重和向量（需同步求权重梯度 $\nabla_W \mathcal{L}$ 时，也可在词元微块上先流式锁定标量 $\operatorname{lse}$ 再流式重算小块概率原位累加两路梯度），局部 $z^{(c)}$ 用毕即弃，把峰值缓冲从逾三十吉字节压至几十兆字节。

[^744-hsu-2024]: Pin-Lun Hsu 等人于 2024 年发表《Liger Kernel: Efficient Triton Kernels for LLM Training》（arXiv:2410.10989），系统实现了大词表分块流式交叉熵、残差融合 RMSNorm 与 SwiGLU 反向重算核函数。

```python
def streaming_chunked_cross_entropy(hidden, vocab_weights, target_id, chunk_size):
    """分块流式扫描大词表投影权重，不实例化全量对数几率即可精确求出交叉熵损失与隐状态梯度。"""
    vocab_size = len(vocab_weights)
    dim = len(hidden)
    run_max = -float("inf")
    run_denom = 0.0
    weighted_w = [0.0] * dim
    target_logit = 0.0
    for start in range(0, vocab_size, chunk_size):
        end = min(start + chunk_size, vocab_size)
        logits = [
            sum(vocab_weights[v][d] * hidden[d] for d in range(dim))
            for v in range(start, end)
        ]
        chunk_max = max(logits)
        new_max = max(run_max, chunk_max)
        rescale = math.exp(run_max - new_max) if run_max > -float("inf") else 0.0
        exps = [math.exp(z - new_max) for z in logits]
        run_denom = run_denom * rescale + sum(exps)
        for d in range(dim):
            chunk_acc = sum(exps[i] * vocab_weights[start + i][d] for i in range(end - start))
            weighted_w[d] = weighted_w[d] * rescale + chunk_acc
        if start <= target_id < end:
            target_logit = logits[target_id - start]
        run_max = new_max
    loss = run_max + math.log(run_denom) - target_logit
    grad_hidden = [
        (weighted_w[d] / run_denom) - vocab_weights[target_id][d]
        for d in range(dim)
    ]
    return loss, grad_hidden
```

贯穿 SwiGLU、归一化与流式损失反向核函数的共同设计铁律是在寄存器内实施轻量激活重计算（activation recomputation，前向故意不写出计算廉价而体积庞大的中间张量、待反向核函数读回原始输入后在寄存器内即时重新求值的显存与带宽优化策略）。结合 5.3.2 对存储层次带宽差距的分析可知，访存受限反向核函数拥有充裕空闲算力，前向每多落盘一份同尺寸中间激活都会增加前向写与反向读两趟 HBM 传输。因此 SwiGLU 前向仅保留原始输入 $G, U$ 而不在 HBM 存门控中间值，RMSNorm 每行仅多存 1 个 4 字节标量 `inv_rms`（体积仅为激活的 $1 / D$）而在反向寄存器即时重建标准化项，既省显存又加速反向执行，与 7.2.2 计算图编译层及 8.1.4 分布式训练层的模块级激活检查点机制在微观寄存器层形成互补。

## 逐点自动代码生成与即时反量化逐点融合

面对模型中形态各异的琐碎逐点（pointwise）表达式组合（如掩码偏置缩放、残差丢弃叠加精度转换与优化器状态更新），逐一手写多精度 C++ 核函数会引发维护成本组合爆炸。衔接 7.3.5 并引出 7.4.5，现代框架与编译器（如 TensorIterator 与 TorchInductor）将外层 128 位向量化网格跨步访存骨架与内层算式解耦（下图左栏），按拓扑序对逐点有向无环子图做表达式内联（expression inlining），即时编译为零中间显存落地的单趟融合核函数。

![逐点算术子图外层向量化骨架与内层寄存器表达式内联代码生成（左）及 W4A16 字节解包配半精度魔数即时反量化流水（右）。](fig/w4a16_dequant.svg){width=90%}

另一类关键跨精度融合是大模型自回归解码中的即时反量化（on-the-fly dequantization，计算核函数将紧凑低比特权重从 HBM 读入寄存器后立即原地还原为半精度浮点送入乘累加器、绝不将展开权重写回 HBM 的融合机制，如上图右栏）。小批量解码（并发词元数 $M = 1$ 至 $16$）算术强度仅 $1$ 至 $16\text{ FLOP/Byte}$，延迟完全受限于权重读取带宽。工业界普遍采用仅权重量化（weight-only quantization，静态权重存为 4 或 8 比特整数而动态激活保持 16 比特半精度的压缩方案，如 W4A16 与 W8A16）。以分组大小 $G = 128$ 的 W4A16 为例，每 128 个权重共享 1 个 FP16 步长 $s$ 与零点 $z = 8$，权重存为无符号 4 比特整数 $q \in \{0, \dots, 15\}$，将权重读取流量压至四分之一。

兑现这四倍带宽红利须跨越两道硬件障碍。其一，严禁先跑独立反量化核函数把 FP16 权重写回 HBM 再调矩阵乘，否则每参数读 $0.5$ 字节写 $2$ 字节再读 $2$ 字节共产生 $4.5$ 字节流量，反而比未量化 FP16（仅读 $2$ 字节）慢一倍以上，解包还原必须内联在矩阵核函数的寄存器加载序言中。其二，因内存按字节寻址，离线须做紧凑位打包（bit-packing，单字节装高低两枚 4 比特权重）；宽向量读入寄存器后权重到达速率提高四倍，若逐个调用硬件标量整数转浮点指令（`I2F`），数量稀少的转换单元会迅速饱和并阻塞流水线。

以 FasterTransformer 与 Marlin 为代表的 W4A16 核函数利用 IEEE-754 半精度浮点（FP16，指数偏置 15，10 位尾数）编码构造了无分支位运算魔数转换[^744-frantar-2024]。半精度常数 `0x6400` 符号为 0、指数字段为 25（对应 $2^{25 - 15} = 1024$）、尾数全零；对移位掩码提取的 $q \in \{0, \dots, 15\}$ 执行按位或 `0x6400 | q`（GPU 上可由单条三输入逻辑指令 `LOP3` 融合完成），所得 16 比特位模式直接精确表示半精度浮点数

$$\operatorname{FP16}(\texttt{0x6400} \mid q) = 2^{10} \times \left(1 + \frac{q}{2^{10}}\right) = 1024.0 + q$$

随后仅需在高吞吐原生半精度算术单元上减去折叠零点后的常量 $1024.0 + 8.0 = 1032.0$ 并乘分组步长 $s$，即可零 `I2F` 指令还原有符号权重并直入乘累加器。

[^744-frantar-2024]: 基于 IEEE-754 半精度魔数 `0x6400` 与 `LOP3` 位逻辑指令的寄存器快速反量化由 FasterTransformer 提出，并由 Elias Frantar 等人在《Marlin: Mixed-Precision Auto-Regressive Parallel Inference on Large Language Models》（arXiv:2408.11743，2024 年）中结合异步预取推近硬件物理带宽上限。

```python
def pack_uint4_pairs(q_weights):
    """将偶数个 4 比特无符号量化整数两两紧凑打包进单字节数组。"""
    assert len(q_weights) % 2 == 0
    packed = []
    for i in range(0, len(q_weights), 2):
        low = q_weights[i] & 0x0F
        high = (q_weights[i + 1] & 0x0F) << 4
        packed.append(low | high)
    return packed


def fast_fp16_magic_dequant(q4, zero_point=8):
    """利用 IEEE-754 半精度指数偏置魔数 0x6400 在寄存器内无分支还原有符号浮点整数。"""
    fp16_bits = 0x6400 | (q4 & 0x0F)
    val_plus_1024 = struct.unpack("<e", struct.pack("<H", fp16_bits))[0]
    return val_plus_1024 - (1024.0 + zero_point)


def fused_w4a16_matvec_row(packed_row, group_scales, group_size, act_vec, zero_point=8):
    """在矩阵向量乘内层循环中无分支移位解包字节并即时反量化乘累加。"""
    acc = 0.0
    for byte_idx, byte_val in enumerate(packed_row):
        k0 = 2 * byte_idx
        q0 = byte_val & 0x0F
        q1 = (byte_val >> 4) & 0x0F
        s0 = group_scales[k0 // group_size]
        s1 = group_scales[(k0 + 1) // group_size]
        w0 = fast_fp16_magic_dequant(q0, zero_point) * s0
        w1 = fast_fp16_magic_dequant(q1, zero_point) * s1
        acc += w0 * act_vec[k0] + w1 * act_vec[k0 + 1]
    return acc
```

遍历 $q \in \{0, \dots, 15\}$ 全部 16 个档位，`fast_fp16_magic_dequant` 均零误差还原出整数 $q - 8$，使压缩字节流在寄存器内即时完成高吞吐内积。

回顾全节，无论是合并向量加载、洗牌与布伦特线程粗化，还是持久化跨步网格、在线重缩放归约、残差原位融合、分块流式交叉熵与魔数即时反量化，核心都归结于用充裕的片上寄存器算术消解片外 HBM 往返与驱动发射气泡。手写底层 CUDA 虽能精细掌控每条洗牌与位运算指令，跨代移植成本却颇高；下一小节 7.4.5 将探讨 Triton 等块级核函数编程语言如何自动完成此类片上归约融合映射，7.4.6 则将综合 7.4.2 的矩阵分块与本小节的在线重缩放归约深入拆解 FlashAttention 注意力核函数。

## 参考来源

| 来源文献、技术报告与公开课程 | 作者与年份 | 核心贡献与对应知识点 |
|---|---|---|
| Optimizing Parallel Reduction in CUDA（NVIDIA Developer Technology 技术报告） | Mark Harris（2007） | 建立 GPU 并行树形归约从交错取模发散、连续下标折半、加载即累加粗化到末端线程束展开的演进基准 |
| *Programming Massively Parallel Processors: A Hands-on Approach*（第 4 版，Morgan Kaufmann） | David B. Kirk, Wen-mei W. Hwu, Izzat El Hajj（2022） | 系统阐述合并访存、线程束寄存器洗牌原语以及结合布伦特定理与算法级联的线程粗化复杂度分析 |
| The Parallel Evaluation of General Arithmetic Expressions（*Journal of the ACM*） | Richard P. Brent（1974） | 导出有限并发处理器执行并行表达式的步数上界（布伦特定理），奠定工作量最优算法级联理论 |
| Note on a Method for Calculating Corrected Sums of Squares and Products（*Technometrics*）；Updating Formulae and a Pairwise Algorithm for Computing Sample Variances | B. P. Welford（1962）；Tony F. Chan, Gene H. Golub, Randall J. LeVeque（1979） | 分别提出消除大偏移灾难性相消的单遍稳定在线均值方差递推，以及支持并行树形归约的成对三元组合并公式 |
| Online normalizer calculation for softmax（arXiv:1805.02867） | Maxim Milakov, Natalia Gimelshein（2018） | 导出单遍流式在线安全 Softmax 的局部最大值与平移指数分母重缩放递推及并行合并规则 |
| Liger Kernel: Efficient Triton Kernels for LLM Training（arXiv:2410.10989） | Pin-Lun Hsu 等（2024） | 给出残差原位融合 RMSNorm、SwiGLU 反向寄存器重算以及避免巨型对数几率落地的大词表分块流式交叉熵核函数 |
| Marlin: Mixed-Precision Auto-Regressive Parallel Inference on Large Language Models（arXiv:2408.11743）及 GPU Mode 开源课程讲座 | Elias Frantar 等（2024） | 系统展示 W4A16 紧凑字节位打包及基于 IEEE-754 半精度魔数 `0x6400` 绕开慢速整转浮单元的寄存器无分支即时反量化融合核函数 |
