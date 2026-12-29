# 图级算子融合与内存规划

经过 7.3.1 的多层中间表示（intermediate representation，简称 IR，即编译器用于承载和变换程序的内部结构化表示）构建与 7.3.2 的常量折叠、公共子表达式消除及代数子图替换，原始模型已被精简为一幅算术紧凑的有向无环图（directed acyclic graph，简称 DAG，即节点沿单向依赖连接且无任何闭合回路的计算图）。然而，数学运算次数的精简并不直接等同于物理加速器上的高吞吐与低显存占用。若编译器直接为每个算子节点独立发射一个设备端并行程序单元即核函数（kernel），系统会立即撞上带宽墙与显存墙两重物理瓶颈。在带宽一侧，图中密集穿插的一连串逐元素与归约小算子各自将刚在片上寄存器算出的中间张量写回片外高带宽显存（high-bandwidth memory，简称 HBM，即封装在加速芯片旁的大容量主显存），紧接着又由下游核函数从片外重读回片上静态随机存取存储器（static random-access memory，简称 SRAM，即计算核心内部的高速共享暂存器）与寄存器，造成数倍于真实输入输出的冗余流量，并叠加高频的中央处理器（central processing unit，简称 CPU）主机下发延迟。在容量一侧，静态整图或 7.3.2 捕获的分段子图内存在大量跨核传递的中间激活张量，倘若缺少拓扑执行序调整、张量生命周期区间复用以及与重计算换显存的协同，峰值显存将随网络深度线性累加并突破单卡容量上限。沿用 7.2.1 的系统模型，图中的高层数学节点称为算子，发射到图形处理器（graphics processing unit，简称 GPU）或专用智能计算加速器上的底层并行例程称为核函数；在下降为 7.3.4 的单算子循环程序之前，编译器必须在图级 IR 上完成算子融合与全局静态内存规划这两项全局决策。

## 逐算子访存开销与四类基本融合模式

在现代 GPU 与专用加速器（见 7.1.1 至 7.1.5）中，片上矩阵单元算力增速远快于片外 HBM 带宽增速。主流数据中心加速卡在半精度浮点数（half-precision floating-point，简称 FP16，每元素占 2 字节）下的峰值矩阵算力可达数百每秒万亿次浮点运算（tera floating-point operations per second，简称 TFLOPS，即每秒 $10^{12}$ 次浮点运算），而 HBM 带宽仅为数 TB/s，搬运 1 字节片外数据的时间足以支撑片上执行上百次乘加运算。计算图内除矩阵乘法与卷积外，还密集分布着偏置相加、非线性激活、残差连接、类型转换与层归一化等轻量算子。这类算子算术强度不足 1 FLOP/Byte，独立启动核函数时执行耗时完全受制于片外访存通路。

为定量核算这笔片外流量，考察高频出现的带激活残差线性块 $Y = \text{GELU}(A B + b) + R$。设矩阵 $A, B, R, Y$ 的形状均为 $4096 \times 4096$，偏置向量 $b$ 长度为 $4096$，均采用 2 字节 FP16 存储，单张矩阵体积恰好为 32 MiB，偏置 $b$ 占 8 KiB。未融合逐算子执行时，CPU 主机须按序下发四个核函数，`MatMul` 读 $A, B$（64 MiB）并写回 $Z_0 = A B$（32 MiB）产生 96 MiB 流量；`BiasAdd` 重读 $Z_0$ 与 $b$ 并写回 $Z_1 = Z_0 + b$ 产生约 64 MiB 流量；高斯误差线性单元（Gaussian error linear unit，简称 GELU，一种平滑非线性激活函数）核函数 `GELU` 重读 $Z_1$ 并写回 $Z_2 = \text{GELU}(Z_1)$ 产生 64 MiB 流量；`ResidualAdd` 读取 $Z_2, R$ 并写出 $Y$ 产生 96 MiB 流量。四步累计片外流量高达 320 MiB 加 8 KiB，后三个逐元素算子耗费约 224 MiB，占总流量的七成。下方的 `estimate_epilogue_chain_bytes` 函数核算了融合前后的片外读写字节数。

```python
def estimate_epilogue_chain_bytes(M, N, K, elem_bytes=2, fused=False):
    """计算 Y = GELU(A @ B + bias) + residual 在融合前后的片外显存总读写字节数。"""
    # 矩阵乘基础读取 A(M*K) 与 B(K*N)
    matmul_read = (M * K + K * N) * elem_bytes
    bias_bytes = N * elem_bytes
    res_bytes = M * N * elem_bytes
    if fused:
        # 尾声融合在同一核函数内读取偏置与残差，最终仅写出一次结果 Y(M*N)
        return matmul_read + bias_bytes + res_bytes + (M * N * elem_bytes)
    # 未融合依次发射 MatMul、BiasAdd、GELU、ResidualAdd 四个独立核函数
    t_matmul = matmul_read + (M * N * elem_bytes)
    t_bias = (M * N * elem_bytes) + bias_bytes + (M * N * elem_bytes)
    t_gelu = 2 * (M * N * elem_bytes)
    t_res = 2 * (M * N * elem_bytes) + res_bytes
    return t_matmul + t_bias + t_gelu + t_res
```

除了冗余的 HBM 往返读写，逐算子执行还会引入不容忽视的核函数启动开销（kernel launch overhead，即 CPU 主机完成参数打包、驱动校验并向硬件命令队列提交描述符的固定调度耗时）[^733-launch-cost]。单次核函数下发在主流软件栈上通常耗费 3 $\mu\text{s}$ 至 8 $\mu\text{s}$。在大语言模型单请求自回归逐词元解码等小批量场景下，单个轻量逐元素核函数在设备端的实际算术执行时间往往不足 1 $\mu\text{s}$，连续四次独立启动累积的数十微秒主机分派延迟甚至会超过设备端真实运算耗时。

[^733-launch-cost]: 整图硬件录制与重放机制（如 CUDA Graphs）能够把整段子图的驱动提交流程固化为单次主机触发，从而摊薄 CPU 侧分派延迟，但硬件队列中的相邻独立核函数之间依然存在设备端全局同步屏障，且上游核函数写回 HBM、下游核函数重读 HBM 的物理数据搬运丝毫没有减少，因此编译期算子融合与整图录制在系统中承担完全不同的优化职责。

围绕计算图的数据流拓扑与算子迭代特征，AI 编译器在图级形成了四类基础算子融合模式，分别是逐元素融合、归约融合、横向同源输入合并以及生产者消费者流水融合。第一类逐元素融合面向连续串联或呈树状组合的逐元素算子（如 `BiasAdd` 接 `GELU` 再接 `ResidualAdd`），由于每个输出坐标只依赖相同坐标或广播坐标处的输入值，编译器可将整段算子链直接合并进同一个线程网格的同一重循环内，中间标量全程驻留在线程私有寄存器中。第二类归约融合面向求和、求最大值、均值方差统计等沿特定维度聚合元素的归约算子（如 Softmax 或层归一化中的均值归约），编译器把归约前后的逐元素缩放、偏移和指数变换并入归约核函数的同一个线程块循环中，依靠片上寄存器与块内共享 SRAM 完成局部聚合，避免把归一化前的中间张量反复落回 HBM。

![未融合逐算子发射与纵向生产者消费者尾声融合在 4096 阶半精度残差线性块上的片外显存流量对比。](fig/vertical_epilogue.svg){width=90%}

第三类与第四类模式分别从横向并列分支与纵向密集核心流水两个方向进一步压缩访存，其中纵向生产者消费者尾声融合的流量收益如上图所示，横向同源输入合并与编译期参数折叠如下图所示。横向同源输入合并面向无先后数据依赖、却读取同一张输入张量的兄弟算子分支。典型代表是注意力层入口处对同一隐状态张量 $X$ 并列执行的查询投影 $X W_Q$、键投影 $X W_K$ 与值投影 $X W_V$，以及门控前馈网络中的门控投影与上投影。若分三次独立启动矩阵乘核函数，输入 $X$ 必须从 HBM 重复读取三遍；编译器实施横向融合时，将三组同源权重在列方向拼接为宽矩阵 $W_{QKV} = [W_Q, W_K, W_V]$ 并发射单次宽矩阵乘核函数（或在同一启动网格的不同线程块组内并列调度同迭代空间分支），使读入片上缓存的输入分块 $X$ 同时供三路乘加复用，将启动次数由 3 次压至 1 次并消除了两次冗余输入读取。

![横向同源输入并行合并与推理期批归一化参数编译期代数折叠的数据流变换机理。](fig/horizontal_bn_fold.svg){width=90%}

第四类生产者消费者流水融合将上游密集核心算子（矩阵乘或卷积）与下游后处理算子串联在片上就地交接，按发生时机又分为编译期静态代数折叠与运行期尾声融合（epilogue fusion，即在矩阵乘或卷积主累加循环结束、寄存器累加器写出至片外显存的出口阶段内联执行下游逐元素运算）。编译期静态代数折叠的经典范例是推理期卷积层（`Conv2d`）或线性层（`Linear`）对批归一化（batch normalization，简称 BatchNorm，一种按通道对特征做均值方差标准化再仿射缩放的归一化算子）的完全吸收。无论线性层还是滑窗展开后的二维卷积层，第 $c$ 个输出通道在任意位置的输出 $z_c$ 都可表示为输入特征向量 $x = (x_1, \dots, x_K)$ 的仿射组合

$$z_c = \sum_{k=1}^{K} w_{c, k} x_k + b_c$$

其中 $w_{c, k}$ 为第 $c$ 通道权重，$b_c$ 为原始偏置（无偏置层取 $0$）。训练期批归一化需要统计当前小批量激活的实时均值与方差，统计量随每批输入动态变化，故只能采用运行期核函数融合；进入推理期后，批归一化改为使用训练阶段滑动平均冻结的通道全局均值常量 $\mu_c$、全局方差常量 $\sigma_c^2$，配合通道缩放常量 $\gamma_c$、偏移常量 $\beta_c$ 与防除零正常数 $\epsilon$，变换退化为系数在编译期完全已知的固定仿射映射

$$y_c = \gamma_c \frac{z_c - \mu_c}{\sqrt{\sigma_c^2 + \epsilon}} + \beta_c$$

令通道复合缩放因子为 $s_c = \gamma_c / \sqrt{\sigma_c^2 + \epsilon}$，将 $z_c$ 的表达式代入并按输入分量 $x_k$ 重新归并一次项与常数项，立得

$$y_c = s_c \left(\sum_{k=1}^{K} w_{c, k} x_k + b_c - \mu_c\right) + \beta_c = \sum_{k=1}^{K} \underbrace{(s_c w_{c, k})}_{\tilde{w}_{c, k}} x_k + \underbrace{\bigl(s_c (b_c - \mu_c) + \beta_c\bigr)}_{\tilde{b}_c}$$

编译器在编译期预先算出折叠权重 $\tilde{w}_{c, k} = s_c w_{c, k}$ 与折叠偏置 $\tilde{b}_c = s_c (b_c - \mu_c) + \beta_c$ 替换原参数后，即可从计算图中直接移除 `BatchNorm` 节点，令运行期批归一化的访存流量与启动延迟彻底归零。下方的 `fold_linear_bn_params` 函数给出了这一编译期参数折叠的实现。

```python
def fold_linear_bn_params(weight, bias, gamma, beta, mean, var, eps=1e-5):
    """将推理期冻结的批归一化参数代数折叠进前驱线性层或展平卷积层的权重与偏置。"""
    folded_w = []
    folded_b = []
    for c in range(len(weight)):
        scale = gamma[c] / math.sqrt(var[c] + eps)
        folded_w.append([w_ck * scale for w_ck in weight[c]])
        folded_b.append((bias[c] - mean[c]) * scale + beta[c])
    return folded_w, folded_b
```

当矩阵乘法后接线性整流单元（rectified linear unit，简称 ReLU，取 $\max(0, x)$ 的分段线性激活函数）、GELU 等非线性激活或动态残差张量相加时，非线性映射无法静态折入权重矩阵，编译器便启用运行期尾声融合。分块矩阵乘法 $C = A B$ 在硬件线程块内的执行分为两段（循环分块细节见 7.4.2），前一段为主累加循环，线程块沿收缩维 $K$ 分块流式加载 $A$ 与 $B$ 送入张量核心，将部分和持续累加在线程块私有的单精度片上寄存器累加器 `acc` 中；在 $K$ 维尚未遍历完毕时完整内积还未成型，任何非线性函数都不能提前作用。一旦 $K$ 维循环结束，输出分块的完整内积恰好驻留在各线程寄存器内，核函数随即进入写回尾声阶段。编译器把读取偏置 $b$、计算 GELU 激活以及读取对应分块残差 $R$ 求和的代码内联进这段写回尾声，中间矩阵 $Z_0, Z_1, Z_2$ 全程不落地，如前图（b）所示将片外总流量从约 320 MiB 压降至约 128 MiB，单步省去 192 MiB 片外读写。

## 下层循环兼容判据与后支配树无环融合

算子融合显著压缩了片外流量，但通用编译器绝不能不加甄别地把整张计算图塞进单一巨型核函数。任意一组相邻算子节点能否合法合并，同时受下层线程块循环迭代空间兼容性与全局商图无环依赖两条刚性边界约束。

虽然融合分组在图级 IR 上决策，两个算子能否共处同一核函数却取决于它们在 7.3.4 下降为循环程序之后，各自的迭代空间能否在同一套线程块划分下无冲突地对齐。在标准加速器执行模型下，同一个核函数启动的成百上千个线程块在流式多处理器上的驻留与完成顺序并无硬件先后保证；单个线程块内部虽拥有低延迟共享内存屏障，跨全体线程块的全芯片全局同步却代价高昂且在常规启动方式下极易死锁。倘若下游算子计算某一个输出元素时，必须读取上游算子由其他任意线程块产出的跨块结果，两个算子就必须拆分为前后两次核函数启动，借助核函数边界充当隐式全局同步点。按照底层循环映射与同步需求，主流编译器（如 TVM Relay 与 OpenXLA）将图算子归纳为三类循环形态标签，据此划定四类结构组合的合法边界，如下图所示。

![算子下层循环三类形态标签与四类典型融合组合的线程块迭代空间合法性边界。](fig/loop_fusion_taxonomy.svg){width=90%}

第一类标签是单射逐元素类（`injective`，涵盖逐元素算术、广播与纯坐标重排算子，如 `Add`、`Mul`、`ReLU`、`GELU`、类型转换与转置读取）。其输出元素坐标到输入读取坐标呈单射或广播关系，每条线程只需独立读取对应位置的输入即可算出结果，因此任意长度的单射链或单射有向树都可以无阻碍地内联合并为同一重循环。第二类标签是归约类（`reduction`，如 `Sum`、`Max` 与均值方差聚合），其内层循环沿一个或多个归约轴遍历并折叠输入元素。当上游单射算子流入归约算子时，归约线程在读取每个输入元素的同时即可在寄存器内顺带完成上游单射变换；归约算出低维聚合值之后的轻量单射后处理同样可留在同块尾部完成，但若强行合并两个归约轴正交的归约算子，或在归约之后紧接需要跨线程块交叉读取结果的复杂扩张算子，就会触发跨线程块同步冲突而必须切分。第三类标签是复杂出度与密集核心类（常标为 `opaque`，以 `MatMul` 与 `Conv2d` 为代表），包含多维分块收缩循环与定制共享内存流水线。常规线程块的寄存器与片上 SRAM 容量无法装下完整的千维中间结果矩阵，且次层矩阵乘需要跨块读取首层矩阵乘的整行输出，因此通用图编译器禁止将两个 `opaque` 密集核心算子并入同一常规核函数[^733-fused-attention]，仅允许在单个密集核心算子的入口衔接轻量逐元素前奏、并在其累加器出口接纳单射链或单射菱形执行尾声融合。下方的 `can_merge_groups` 函数编码了这一基于循环形态标签的子图合并合法性判据。

[^733-fused-attention]: 在输出特征维度较窄的特定结构中，手工设计的领域定制核函数可以突破通用图编译器的单 `opaque` 限制，典型代表是 7.4.4 与 7.4.6 将深入剖析的分块融合注意力核函数（如 FlashAttention），它利用指数最大值在线递推恒等式，在片上 SRAM 内连续流式完成查询乘键转置与概率乘值矩阵两次小块矩阵乘而不向 HBM 落地注意力矩阵；通用图编译器在隐状态达数千维的常规线性层与卷积层上仍严格遵守单核至多容纳一个密集核心算子的同步边界。

```python
def can_merge_groups(src_nodes, mid_nodes, dst_id, op_kinds):
    """依据下层循环形态检查候选子图合并为单一核函数是否满足迭代空间与同步约束。"""
    union_nodes = set(src_nodes) | set(mid_nodes) | {dst_id}
    opaque_cnt = sum(1 for x in union_nodes if op_kinds[x] == "opaque")
    red_cnt = sum(1 for x in union_nodes if op_kinds[x] == "reduction")
    if opaque_cnt > 1 or red_cnt > 1 or (opaque_cnt == 1 and red_cnt == 1):
        return False
    if any(op_kinds[m] != "injective" for m in mid_nodes) or op_kinds[dst_id] == "opaque":
        return False
    return not (op_kinds[dst_id] == "reduction" and mid_nodes)
```

满足下层循环标签兼容仍只是算子融合的必要条件，图级划分器还必须保证合并之后的商图（quotient graph，即把每个融合子图收缩成单一超节点、保留跨组数据依赖边后所得的宏观调度图）严格维持有向无环特性。每个融合子图编译为单一原子核函数后，必须等组外所有输入张量全部就绪方能启动，并在核函数结束时一次性交出全部输出。一旦错误的融合决策在商图中制造出有向环，任何拓扑调度器都会陷入循环互等的死锁状态。

观察下图（a）的三节点多分支子图反例。节点 0（`ReLU`，单射类）产出的特征分两路流出，一路送入节点 1（`Conv2d`，密集核心类），另一路作为残差捷径直接送入节点 2（`Add`，单射类），而节点 2 同时消费节点 0 与节点 1 的输出。假如编译器只做局部边检查，看到边 $0 \to 2$ 两端都是单射算子便草率地把节点 0 与节点 2 合并为融合核 $\{0, 2\}$，同时因节点 1 是密集核心无法并入单射组而把节点 1 留在外部，收缩后的商图就会立刻出现死锁有向环，外部核节点 1 必须等待融合核 $\{0, 2\}$ 执行完交出节点 0 的输出才能启动，而融合核 $\{0, 2\}$ 内部的节点 2 又必须等待外部核节点 1 执行完交出卷积结果才能启动，两个核函数彼此等待对方先完成而永远无法下发。

![多分支计算图中跨外部密集核心误融引发的商图死锁环与基于后支配树放行的合法菱形尾声融合。](fig/dominator_fusion.svg){width=92%}

真实神经网络中大量存在门控激活菱形（如一路经激活函数后与另一路逐元素相乘）与残差汇合分支。如果为了防环而一刀切地禁止所有出度大于 1 的分叉节点参与融合，上图（b）中原本完全可以在矩阵乘尾声寄存器内闭合算完的菱形子图 $\{0, 1, 2, 3, 4\}$ 就会被迫拆成多个碎核函数；反之，如果每尝试合并一对节点都在整张大图上跑一遍暴力环检测，面对数千节点的模型图时编译耗时又会急剧膨胀。为此，工业级 AI 编译器（以 TVM `FuseOps` 为代表）引入图论中的后支配树（post-dominator tree，刻画有向图中各分叉节点所有下游路径首次必然重新汇合位置的树结构），在统一框架下高效判定单链与多分支菱形的无环融合。

构建后支配树时，编译器先在 DAG 末端接入一个虚拟汇点 `exit`，令所有没有下游消费者的图输出节点连向 `exit`。对于图内节点 $u$ 与节点 $v$，如果从 $u$ 前往 `exit` 的每一条有向路径都必然经过 $v$，就称 $v$ 后支配 $u$。在所有严格后支配 $u$（即 $v \neq u$）的节点中，距离 $u$ 最近的那唯一一个首次必经汇合点，其自身的后支配节点集合恰好等于 $u$ 的全体严格后支配节点集合，称为 $u$ 的直接后支配节点（immediate post-dominator，记作 $\text{ipdom}(u)$）。将每个节点指向其直接后支配节点，便得到整张计算图的后支配树。下方的 `compute_post_dominators` 函数在拓扑有序 DAG 上通过逆序不动点迭代求取各节点的后支配集合与 `ipdom` 数组。

```python
def compute_post_dominators(num_nodes, users):
    """在拓扑有序的有向无环图上逆序迭代求解各节点的后支配集合与直接后支配节点。"""
    exit_id = num_nodes
    succs = [list(users[u]) if users[u] else [exit_id] for u in range(num_nodes)]
    all_set = set(range(num_nodes + 1))
    pdom = [set(all_set) for _ in range(num_nodes)] + [{exit_id}]
    changed = True
    while changed:
        changed = False
        for u in range(num_nodes - 1, -1, -1):
            common = set.intersection(*(pdom[s] for s in succs[u]))
            new_set = {u} | common
            if new_set != pdom[u]:
                pdom[u] = new_set
                changed = True
    ipdom = [exit_id] * num_nodes
    for u in range(num_nodes):
        strict = pdom[u] - {u}
        # 直接后支配节点的后支配集合恰好等于 u 的全体严格后支配节点集合
        for cand in strict:
            if pdom[cand] == strict:
                ipdom[u] = cand
                break
    return pdom, ipdom
```

直接后支配节点 $\text{ipdom}(u)$ 精准定位了从 $u$ 分出的所有数据流分支重新收拢的闭合点。当 $u$ 只有唯一消费者 $v$ 时，$\text{ipdom}(u) = v$，中间节点集为空；当 $u$ 分叉出多条支路且 $\text{ipdom}(u) = v \neq \text{exit}$ 时，从 $u$ 发出的全部支路最终都会在真实节点 $v$ 处完全汇合。此时编译器只需依次核验三项条件，第一是从 $u$ 到 $v$ 之间的所有中间节点各自的直接后支配节点都落在中间节点集或 $v$ 之内，没有任何旁路外逃到 $v$ 之外；第二是源组、中间分支与汇合点合并后满足 `can_merge_groups` 的循环形态约束（中间分支必须全为单射算子，全组至多在入口含一个密集核心算子）；第三是合并候选子图后，从组内节点出发经组外节点无法再绕回组内，确保商图无外部间接回环。对照前图（a），虽然 $\text{ipdom}(0) = 2$，但 0 到 2 的中间节点包含密集核心节点 1（`Conv2d`），在第二项循环形态检验处即被精准拦截，算法保留 $\{0\}$ 独立并仅将尾声 $\{1, 2\}$ 合并为合法无环分组；而在前图（b）中，$\text{ipdom}(0) = 1$ 且 $\text{ipdom}(1) = 4$，1 到 4 的中间节点 $\{2, 3\}$ 全为单射算子且无外逃旁路，整块 $\{0, 1, 2, 3, 4\}$ 遂安全收拢为单一尾声融合核函数，如下方 `fuse_dag_operators` 所示。

```python
def fuse_dag_operators(op_kinds, inputs):
    """结合后支配树汇合检查与算子循环分类，对拓扑有序计算图执行合法无环融合分组。"""
    n = len(op_kinds)
    users = [[] for _ in range(n)]
    for v in range(n):
        for u in inputs[v]:
            users[u].append(v)
    _, ipdom = compute_post_dominators(n, users)
    parent = list(range(n))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    for u in range(n):
        dst = ipdom[u]
        if dst >= n:
            continue
        mids = collect_paths_between(u, dst, users)
        # 确保中间节点的所有出边均不逃逸到汇合点 dst 之外的旁路
        if any(ipdom[m] not in (mids | {dst}) for m in mids):
            continue
        involved_roots = {find(x) for x in ({u, dst} | mids)}
        group_members = [i for i in range(n) if find(i) in involved_roots]
        if not can_merge_groups(group_members, mids, dst, op_kinds):
            continue
        # 检查合并后商图是否会产生经过外部节点的有向环
        merged_set = set(group_members)
        ext_reach = set()
        stack = [nxt for x in merged_set for nxt in users[x] if nxt not in merged_set]
        while stack:
            cur = stack.pop()
            if cur in ext_reach:
                continue
            ext_reach.add(cur)
            stack.extend(users[cur])
        if ext_reach & merged_set:
            continue
        root_dst = find(dst)
        for r in involved_roots:
            parent[r] = root_dst

    groups = {}
    for i in range(n):
        groups.setdefault(find(i), []).append(i)
    return list(groups.values())
```

## 过度融合退化边界与低比特图算融合

通过了循环迭代空间检验与后支配树无环检验的候选子图，在数学语义上固然可以合成为单一核函数，但在真实硬件上无节制地扩大融合边界，往往会触发过度融合（over-fusion）性能退化。制约融合规模的首要硬件边界是流式多处理器有限的物理寄存器文件预算。加速器每个流式多处理器拥有的 32 位寄存器总数固定（如 65536 个），且单条硬件线程可寻址的物理寄存器存在硬上限（如 255 个）。若编译器把十余路横向并列分支或极深长的超越函数算术链强行塞入同一个巨型核函数，单线程在同一时刻必须保活的临时变量数就会急剧攀升。其初步后果是单线程占用的寄存器配额倍增，迫使同一流式多处理器上能够并发驻留的活跃线程束占用率（occupancy）大幅滑落，硬件再也无法靠快速切换就绪线程束来掩盖片外访存延迟；一旦活跃变量数越过单线程寄存器硬上限，后端编译器便会触发寄存器溢出（register spilling，即把寄存器装不下的活跃变量被迫换出到线程私有局部内存的退化现象）。硬件上的线程局部内存物理介质同样位于慢速片外 HBM，溢出生成的隐式存取指令反而会在最内层热点循环里制造额外的片外往返流量。

过度融合的另一重退化来自跨异构消费者的公共前驱重复计算。当某个上游算子 $u$ 的输出同时供给两个因网格划分或归约轴冲突而无法合并的下游核函数 $K_1$ 与 $K_2$ 时，倘若编译器为了省去 $u$ 的一次落地写出而将 $u$ 复制两份分别内联进 $K_1$ 与 $K_2$，只有当 $u$ 是标量常量广播或零开销坐标视图变换时才能获益；一旦 $u$ 自身需要从 HBM 读取大体积输入或包含密集算术，复制内联就会使 $u$ 的输入读取流量与算力消耗直接翻倍，端到端耗时反而不如让 $u$ 单独写出 HBM 一次供下游共享。因此，生产级编译器都会在融合划分器中引入寄存器压力估算与重算流量代价模型，在预期收益转负之前主动截断融合子图。

![未融合独立反量化核的流量倒挂及过度融合寄存器溢出陷阱与图算融合低比特片上即时解包的对比。](fig/w4a16_graph_kernel.svg){width=94%}

早期深度学习推理引擎采用图优化层与静态手写算子库分离的刚性架构，图级 Pass 只能按白名单匹配预先写死的少量融合算子模板（如固定的 `Conv2d + BiasAdd + ReLU`），只要模型作者在激活后多添一步自定义门控缩放，模式匹配便宣告失配并退回逐算子发射。现代 AI 编译栈（如 TVM、OpenXLA、MindSpore AKG 与 PyTorch 2 TorchInductor）普遍演进为图算融合（graph-kernel fusion，即由图级划分器依据片上资源代价模型动态圈定任意合法复合子图、再交由下层张量程序代码生成器即时编译出定制融合核函数的跨层协同架构），打通了图级全局流量视野与 7.3.4、7.3.5 的底层指令生成。

图算融合在大语言模型部署中极具代表性的应用，是低比特权重量化（如 4 比特整型权重配 16 比特浮点激活的 W4A16 方案，量化表示见 6.3.1）的片上即时反量化前奏融合。自回归解码每步仅处理极少数词元，延迟受制于从 HBM 读取权重的带宽。把 2 字节 FP16 权重离线压缩为每参数 0.5 字节的 4 比特整数 $q \in \{0, \dots, 15\}$（每 `group_size` 个元素共享缩放因子 $s$ 与零点 $z$），本可削减四分之三权重带宽；但 FP16 张量核心无法直接计算 INT4 权重，须先按 $\tilde{w} = s \cdot (q - z)$ 还原。若缺乏图算融合而按上图（a）分两步发射核函数，独立反量化核读入 0.5 B/参数的 INT4 权重并写出 2.0 B/参数的 FP16 权重至 HBM，`MatMul` 核再重读 2.0 B/参数，每参数片外流量反增至 4.5 字节。借助图算融合，编译器如上图（b）将位解包与反量化作为循环前奏（prologue）嵌入矩阵乘 $K$ 维分块加载循环内，流式读入 INT4 分块后在寄存器内即时还原出 FP16 片段直送累加器 `acc`，并在出口衔接尾声融合，全精度权重全程不落地，每参数片外读取流量压至约 0.5 字节，如下方 `fused_w4a16_matmul_epilogue` 所示。

```python
def fused_w4a16_matmul_epilogue(x_mat, q4_weight, scales, zeros, bias, residual, group_size):
    """在累加循环内即时反量化 4 比特权重并在写回尾声完成偏置、ReLU 激活与残差相加。"""
    M, K, N = len(x_mat), len(x_mat[0]), len(q4_weight[0])
    out = [[0.0] * N for _ in range(M)]
    for m in range(M):
        for n in range(N):
            acc = 0.0
            for k in range(K):
                # 仅在片上寄存器内将 4 比特整数还原为浮点数，不向片外写出反量化权重矩阵
                w_fp = scales[k // group_size][n] * (q4_weight[k][n] - zeros[k // group_size][n])
                acc += x_mat[m][k] * w_fp
            out[m][n] = max(0.0, acc + bias[n]) + residual[m][n]
    return out
```

## 拓扑执行序、生命周期区间与原地覆盖

算子融合将计算图收缩为无环商图后，跨越不同融合核边界传递的中间特征张量仍须驻留在片外 HBM 中。若为每个跨核中间张量分配专属显存直至整图结束才回收，深层网络的激活总和将迅速突破单卡显存容量上限。编译器因此在图级 IR 上紧接着执行全局生命周期分析与静态显存规划。

编译器首先按跨调用存续特征将全部张量划分为两类物理区域。静态常驻内存（static persistent memory）在推理期存放权重、折叠偏置与量化常量，在训练期还存放梯度与优化器状态，跨多次图执行长期保留。瞬态工作内存（transient workspace memory，又称临时激活缓冲区）则承载单次推演内各融合核动态产出的中间激活；一旦某张瞬态张量的最后一个消费者核函数读取完毕，其占用的物理地址即可在后续步安全转交新张量覆写复用。

为精确界定复用边界，编译器先将商图排定为线性拓扑执行序列（topological execution schedule），把各融合核启动时刻编号为离散步 $t = 0, 1, \dots, N - 1$。多分支 DAG 存在多种合法拓扑序，调度顺序会直接改变瞬态显存的峰值下界[^733-activation-ckpt]。对并列分支采用广度优先交替执行会令各分支大张量同时处于待消费状态而推高峰值；优先采用深度优先或最小峰值导向的拓扑排序，先集中算完一条分支使其大张量尽早完成末次消费释放，即可在不增加计算量的前提下压低并发存活峰值。

[^733-activation-ckpt]: 在训练期前反向联合计算图中，前向激活须保留至反向传播对应梯度核读取，生命周期横跨大半张图，单靠局部拓扑重排难以消减；训练系统常结合激活重计算（activation checkpointing，又称激活检查点，主动丢弃部分前向激活并在反向需要时从最近检查点重算恢复，详见 7.2.2 与 8.1.4）截断超长存活区间。

在给定拓扑序列下，设第 $i$ 步产出的瞬态张量 $T_i$（体积 $s_i$）被消费者步集合 $U(T_i)$ 读取，则 $T_i$ 在步 $t_{\text{born}}(T_i) = i$ 创建写入，并在最晚消费者步 $t_{\text{die}}(T_i) = \max_{u \in U(T_i)} u$（图最终输出保守存活至 $N - 1$）执行完毕后失效，其活跃生命周期区间（liveness interval）为闭区间

$$I(T_i) = \bigl[t_{\text{born}}(T_i),\, t_{\text{die}}(T_i)\bigr]$$

两个闭区间有交集（$I(T_i) \cap I(T_j) \neq \varnothing$）的张量存在生命周期干涉，常规分配下不可共享重叠物理地址。下方的 `compute_liveness_intervals` 实现了闭区间推导。

```python
def compute_liveness_intervals(sizes, inputs, output_ids):
    """在给定拓扑执行序下推导每个瞬态张量从创建步到最后消费步的闭区间生命周期。"""
    n, output_set = len(sizes), set(output_ids)
    users = [[] for _ in range(n)]
    for step, in_list in enumerate(inputs):
        for src in in_list:
            users[src].append(step)
    return [
        (f"T{i}", i, (n - 1 if i in output_set else max(users[i], default=i)), sizes[i])
        for i in range(n)
    ]
```

相邻上下游张量在消费步单点重叠时，还可进一步评估原地覆盖替换（in-place update，即令算子输出直接复用输入张量的起始物理地址就地覆写）。按闭区间规则，第 $v$ 步读取 $T_u$ 产出 $T_v$ 时，即便 $v$ 已是 $T_u$ 的末次消费者（$t_{\text{die}}(T_u) = v$），$[b_u, v]$ 与 $[v, d_v]$ 仍在单点 $\{v\}$ 相交；对转置、卷积等跨坐标读取算子，若共用地址会导致先写出的线程污染其他线程尚未读取的旧值。但当第 $v$ 步属于单射逐元素运算（每条线程读偏移 `idx` 后仅覆写同偏移 `idx`），且同时满足输入输出字节体积与步长完全相等、当前步 $v$ 确系 $T_u$ 最末次消费步（无未执行的残差旁路等待读取旧值）两项严格前提时，编译器即可安全令 $T_v$ 原地复用 $T_u$ 的物理偏移，如下方 `can_inplace_overwrite` 所示。

```python
def can_inplace_overwrite(src_id, consumer_step, intervals, op_is_elementwise=True):
    """判断单射逐元素算子在 consumer_step 是否可安全原地覆盖输入张量 src_id 的显存。"""
    _, _, src_die, src_bytes = intervals[src_id]
    _, _, _, dst_bytes = intervals[consumer_step]
    return op_is_elementwise and (src_bytes == dst_bytes) and (src_die == consumer_step)
```

考察下图所示的 6 步残差扩展块瞬态张量序列，步 0 产出的特征 $T_0$（8 MiB）同时供给步 1 主干变换与步 4 残差汇合，存活区间横跨 $[0, 4]$；主干依次在步 1 产出 $T_1$（12 MiB，存活于 $[1, 2]$）、在步 2 单射变换产出 $T_2$（12 MiB，存活于 $[2, 3]$）、在步 3 通道扩展产出 $T_3$（16 MiB，存活于 $[3, 4]$），步 4 汇合 $T_0$ 与 $T_3$ 产出 $T_4$（8 MiB，存活于 $[4, 5]$），最后在步 5 产出图输出 $T_5$（8 MiB，存活于 $[5, 5]$）。如右栏所示，在步 1 处虽然算子读取 $T_0$，但 $T_0$ 还要留给步 4 残差相加使用且体积与 $T_1$ 不等，原地覆盖被安全拦截；而在步 2 处，单射核消费 $T_1$ 产出等体积 12 MiB 的 $T_2$ 且 $T_1$ 在步 2 后立即死亡，完全满足原地覆盖条件。

![六步残差扩展子图各瞬态张量的闭区间活跃生命周期与单射算子原地覆盖安全判定的正反对照。](fig/liveness_inplace.svg){width=92%}

## 静态工作区偏移装箱与动静态显存协同

对于无法通过原地覆盖消去的各尺寸瞬态张量，编译器采用统一静态工作区（static workspace arena）规划机制，在运行前仅向设备申请一块连续字节数组，并在编译期为每个瞬态张量 $T_i$ 静态指派一个相对于工作区基址的起始字节偏移 $\text{offset}_i \ge 0$，令其占用半开地址段 $[\text{offset}_i, \text{offset}_i + s_i)$。合法偏移方案必须保证任意两个生命周期闭区间有交集的张量在物理地址段上互不相交，同时使整块工作区的峰值水位线 $M_{\text{peak}} = \max_i (\text{offset}_i + s_i)$ 尽可能逼近理论最低下界 $M_{\text{lower}} = \max_t \sum_{i:\, t \in I(T_i)} s_i$。从几何视角看，每个瞬态张量都对应“时间步—字节偏移”二维平面上一块水平位置已固定为 $[b_i, d_i]$、垂直高度已固定为 $s_i$、仅允许上下平移决定底边纵坐标 $\text{offset}_i$ 的刚性矩形，静态内存规划由此转化为经典的二维条带动态存储分配（dynamic storage allocation）NP 难组合优化问题。围绕求解精度与编译耗时的权衡，主流 AI 编译器（如 TVM `GraphPlanMemory`、OpenXLA `BufferAssignment`、TFLite Micro 与 TorchInductor）形成了四类核心偏移分配算法。

第一类算法是等尺寸或二次幂分桶对象池复用。编译器将生命周期已结束的张量槽位按精确字节数或向上取整的二次幂桶归入空闲池，新张量创建时优先认领同桶空闲槽；该策略具有线性编译复杂度，但不同尺寸桶之间的空闲地址无法跨桶拼接成大块连续空间，面对通道数频繁缩放的模型容易残留内部与外部碎片。第二类算法是按时间步顺序扫描的最佳适配分配（chronological best-fit）。规划器沿拓扑时间步 $t = 0, \dots, N - 1$ 模拟推演，每一步合并当前已死亡张量留下的相邻空闲地址段，将新诞生的张量塞入容量足以容纳它的最窄空闲洞中，若所有现存空洞都偏窄则在工作区顶端向上追加新地址；由于时间序贪心缺乏后续时间步大张量到达的全局预判，早期中等张量夹在长寿命张量之间释放出的窄空洞极易卡住后续抵达的大体积张量。

第三类算法是按张量字节体积降序的贪心偏移装箱（greedy-by-size，OpenXLA `HeapSimulator` 与 TFLite 等工业编译器的主力默认算法）。该算法充分利用编译期已知全图所有瞬态张量精确尺寸与存活区间的全局视野，先将全体瞬态张量按字节体积 $s_i$ 从大到小排序，依次为每个张量检索已经安放好的、且在时间闭区间上与它存在交集的所有张量占用的地址段，把当前张量紧贴工作区底部塞入最低的合法空闲地址间隙。让体积最大的一批高矩形率先贴底对齐共享基址，从源头上消除了小尺寸长寿命张量横亘在地址空间中部把连续区域切碎的隐患，随后处理的小体积张量则像细沙一样自然填入大块周围的零星缝隙。第四类算法是按冲突区间带宽峰值加权的启发式排序与混合整数线性规划（mixed-integer linear programming，简称 MILP，通过引入二元相对上下位置决策变量求取全局数学精确最优解的规划方法）。前者优先安放处在全图最拥挤时间步上的张量，后者则在内存仅有数百千字节的端侧微控制器小规模模型图上离线求取零碎片的全局精确下界解。下方的 `plan_static_memory_by_size` 函数实现了按体积降序贪心偏移装箱算法。

```python
def plan_static_memory_by_size(intervals):
    """按张量字节体积降序扫描，为生命周期互不重叠的张量复用最低可用字节偏移。"""
    # 每个元素为 (name, born, die, size_bytes)
    ordered = sorted(intervals, key=lambda item: (-item[3], item[1], item[0]))
    placed = []
    offsets = {}
    for name, born, die, size_bytes in ordered:
        occupied = []
        for p_born, p_die, p_off, p_size in placed:
            # 两个闭区间 [born, die] 与 [p_born, p_die] 存在时间交集时不可共享物理地址
            if not (p_die < born or die < p_born):
                occupied.append((p_off, p_off + p_size))
        occupied.sort()
        cand_offset = 0
        for seg_start, seg_end in occupied:
            if cand_offset + size_bytes <= seg_start:
                break
            if cand_offset < seg_end:
                cand_offset = seg_end
        offsets[name] = cand_offset
        placed.append((born, die, cand_offset, size_bytes))
    peak_bytes = max((off + sz for (_, _, off, sz) in placed), default=0)
    return offsets, peak_bytes
```

将上述算法作用在前文 6 步残差扩展块（暂不启用步 2 原地覆盖以公平对比纯偏移装箱能力）上，三种策略的显存水位差距一目了然，如下图所示。若不做任何复用独立分配六个张量，累加总容量高达 $8 + 12 + 12 + 16 + 8 + 8 = 64$ MiB。若采用按时间序最佳适配，步 0 至步 2 依次将 $T_0, T_1, T_2$ 紧挨着安放在 0 至 8 MiB、8 至 20 MiB 与 20 至 32 MiB；推进到步 3 时，$T_1$ 虽然已经死亡腾出了中间 8 至 20 MiB 这段 12 MiB 空洞，但空洞下方的 $T_0$（存活至步 4）与上方的 $T_2$（存活至步 3）此时全都在活跃期内，新创建的 16 MiB 大张量 $T_3$ 根本塞不进 12 MiB 的窄洞，只能被迫架到工作区顶部 32 至 48 MiB 区间，使峰值水位推高至 48 MiB。改用按体积降序贪心装箱后，全场最大的 $T_3$（16 MiB，$[3, 4]$）第一个进场贴底占据 0 至 16 MiB；紧接着安放两个 12 MiB 张量，其中 $T_1$（$[1, 2]$）与 $T_3$ 时间完全不相交，直接复用底部 0 至 12 MiB，$T_2$（$[2, 3]$）与 $T_1, T_3$ 时间重叠，便紧贴 $T_3$ 上沿置于 16 至 28 MiB；随后长寿命残差 $T_0$（8 MiB，$[0, 4]$）与前三者时间均有交集，平稳落座于 28 至 36 MiB；最后 $T_4$（8 MiB，$[4, 5]$）在步 4 时仅与 $T_0, T_3$ 交集而 $T_2$ 已死，恰好嵌入已释放的 16 至 24 MiB 空隙，$T_5$（8 MiB，$[5, 5]$）在步 5 时仅与 $T_4$ 交集，贴底填入 0 至 8 MiB。整块统一静态工作区的峰值精准定格在 36 MiB，相比无复用 64 MiB 压缩了 43.75%，且丝毫不差地命中了步 3 并发活跃总量（$8 + 12 + 16 = 36$ MiB）所决定的数学物理下界。

![按体积降序贪心算法在 36 MiB 统一静态工作区内生成的二维时间与字节偏移零冲突装箱布局。](fig/static_arena_packing.svg){width=92%}

将编译期静态工作区装箱与 7.2.1 的运行时缓存式内存池（runtime caching allocator）对照，可以厘清二者的协同边界。编译期静态规划具备三项工程优势，一是运行期分配开销为零，张量地址直接编译为 `workspace_base + offset_i` 常量偏移，省去每次推演检索与拆分合并空闲链表的主机开销；二是凭全图体积全局视野消除了在线因果分配的窄洞外部碎片，能在端侧芯片部署前给出容量不溢出的静态保证；三是设备虚拟地址跨调用恒定不变，可直接接入硬件整图录制重放引擎。相应地，静态偏移表要求子图拓扑与张量体积上界在编译期可知。面对稀疏专家混合模型的动态词元路由、未设桶上限的变长输入，或在线大模型推理中随并发请求随机到达、逐词元动态增长与释放的键值缓存（key-value cache，简称 KV Cache，用于缓存历史词元注意力键值向量以省去重算的常驻状态，其页式动态块管理将在 8.2.2 展开），单一静态偏移表无法预知跨请求存活周期。现代系统因此采用分层混合架构，外层跨图与变长持久状态交由 7.2.1 运行时内存池及页式块管理器弹性伸缩，而在 7.3.2 按形状分桶捕获的各编译子图内部，则通过算子融合与按体积降序静态装箱把局部瞬态激活压至物理下界。

至此，计算图在图级中间表示上的代数改写、合法算子融合划分与全局静态显存偏移绑定已经全部收官，整张模型图被切分为一组输入输出物理地址均已就绪的独立融合子图。在接下来的 7.3.4 中，编译流水线将深入单个融合子图内部，下降至显式暴露多重嵌套循环的张量程序中间表示，探讨计算与调度分离原语、多面体数据依赖合法性分析以及代价模型驱动的自动循环调优。

## 参考来源

| 来源文献或课程 | 核心对应内容 |
|---|---|
| Tianqi Chen 等，*TVM: An Automated End-to-End Optimizing Compiler for Deep Learning*（USENIX OSDI，2018 年）及 Apache TVM Relay `FuseOps` 与 `GraphPlanMemory` 设计文档 | 算子底层循环形态分类（`injective`、`reduction`、`opaque`）与基于后支配树的有向无环图无环融合分组算法 |
| Amit Sabne，*XLA: Compiling Machine Learning for Peak Performance*（Google Technical Report，2020 年）及 OpenXLA `BufferAssignment` 与 `HeapSimulator` 设计说明 | 图算融合边界判据、寄存器压力切分约束以及按张量字节体积降序的编译期静态工作区偏移分配算法 |
| Byung Hoon Ahn 等，*Ordering Chaos: Memory-Aware Scheduling of Irregularly Wired Neural Networks for Edge Devices*（MLSys，2020 年） | 多分支有向无环图的拓扑执行序选择对瞬态张量活跃生命周期与峰值显存理论下界的定量影响 |
| Yury Pisarchyk 与 Juhyun Lee，*Efficient Memory Management for Deep Neural Net Inference*（arXiv:2001.03288，2020 年） | 深度学习推理图中按时间序最佳适配与按张量大小降序二维条带偏移装箱的省存效率对比 |
| Ji Lin 等，*AWQ: Activation-Aware Weight Quantization for On-Device LLM Compression and Acceleration*（MLSys，2024 年） | 大语言模型 W4A16 低比特权重量化推理的片外带宽瓶颈与片上寄存器即时反量化融合核函数实践 |
| 陈天奇等公开课程 *Machine Learning Compilation*（MLC.ai）及开源教材《机器学习系统：设计和实现》AI 编译器章节 | 多层中间表示下降脉络、图算融合协同架构以及编译期静态内存规划与运行时内存池的系统分工 |
