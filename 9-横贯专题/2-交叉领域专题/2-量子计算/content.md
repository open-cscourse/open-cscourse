# 量子计算

常规跨学科计算加速大多维持底层半导体晶体管与经典布尔代数模型不变，重点在算法过滤、数据搬运与专用流水线之间重新切分职责。量子计算则走向全栈演进的另一极端，直接将最底层的物理器件与计算模型整体替换为受量子力学支配的相干叠加态与多体纠缠态。一旦底层状态表示与演化法则由确定性翻转和导线自由扇出变为可逆复向量旋转，建立在经典逻辑门、编译映射、冗余纠错、公钥密码与反向传播之上的整套计算机系统工程便必须自底向上从头改写。下文沿复数线性代数与概率论主线，依次剖析量子比特与纠缠原语、干涉算法加速边界、硬件拓扑编译与表面码容错、参数化量子线路与参数移位求导，以及贫瘠高原与误差缓解的物理边界。

## 量子比特、纠缠与不可克隆约束

在经典数字电路中，比特（Bit）在任一时刻只能确定地处于低电平 0 或高电平 1 两种状态之一；即便在随机算法里，概率分布也仅反映观察者对单一经典状态的主观不确定性。量子计算的基本单元是量子比特（Quantum Bit，简称 Qubit，指建立在超导谐振电路或原子能级等微观二能级系统上的可控量子载体），它在测量发生前能够真实地处于两个正交基态的复数线性组合之中[^922-1]。

为简洁表达复向量与内积，量子信息领域采用狄拉克右矢左矢记号（Dirac Bra-Ket Notation，指用右矢 $|\psi\rangle$ 表示列向量、左矢 $\langle\psi|$ 表示其共轭转置行向量的线性代数速记法）。单量子比特的两个标准正交计算基态（Computational Basis States，对应经典二进制 0 与 1 的二维复空间标准正交基）写为

$$|0\rangle = \begin{bmatrix} 1 \\ 0 \end{bmatrix}, \qquad |1\rangle = \begin{bmatrix} 0 \\ 1 \end{bmatrix}$$

任意单量子比特纯态均可表示为二者的量子叠加态（Quantum Superposition，指系统同时携带多个基态复数权重的线性组合状态）：

$$|\psi\rangle = \alpha |0\rangle + \beta |1\rangle = \begin{bmatrix} \alpha \\ \beta \end{bmatrix}, \qquad \alpha, \beta \in \mathbb{C}, \qquad |\alpha|^2 + |\beta|^2 = 1$$

系数 $\alpha, \beta$ 称为复概率幅（Complex Probability Amplitudes，指可取正负乃至复数值、仅受模长平方和为 1 约束的权重系数）。与列向量 $|\psi\rangle$ 配对的左矢定义为共轭转置行向量 $\langle\psi| = |\psi\rangle^\dagger = \begin{bmatrix} \alpha^* & \beta^* \end{bmatrix}$，因此 $\langle\phi|\psi\rangle$ 即复空间标准内积标量，而 $|\phi\rangle\langle\psi|$ 为秩 1 外积投影矩阵。

按照玻恩定则（Born's Rule，指量子测量按复概率幅模长平方给出经典观测概率的公设），沿计算基测量 $|\psi\rangle$ 时，仪器以概率 $p(0) = |\alpha|^2$ 输出经典比特 0，或以概率 $p(1) = |\beta|^2$ 输出经典比特 1。测量完成的瞬间，物理状态发生不可逆的测量坍缩（Measurement Collapse），直接落入与观测值一致的基态 $|0\rangle$ 或 $|1\rangle$，原先连续复参数 $\alpha, \beta$ 随即销毁，后续重复测量只会百分百重现同一结果。

将整体状态向量乘以模长为 1 的公共因子 $e^{i\gamma}$（称为全局相位 Global Phase）不会改变任何测量概率，因而 $e^{i\gamma}|\psi\rangle$ 与 $|\psi\rangle$ 描述同一物理态。利用该自由度将 $\alpha$ 旋转为非负实数 $\cos(\theta/2)$（极角 $\theta \in [0, \pi]$），并写 $\beta = e^{i\varphi}\sin(\theta/2)$（方位角 $\varphi \in [0, 2\pi)$），单量子比特纯态便唯一映射到三维单位球面，即布洛赫球面（Bloch Sphere，指以三维球面几何直观表示单比特叠加权重与相位差的工具）：

$$|\psi\rangle = \cos\!\left(\frac{\theta}{2}\right)|0\rangle + e^{i\varphi}\sin\!\left(\frac{\theta}{2}\right)|1\rangle$$

球面北极对应 $|0\rangle$、南极对应 $|1\rangle$，赤道上的 $|+\rangle = \frac{|0\rangle + |1\rangle}{\sqrt{2}}$（$\varphi = 0$）与 $|-\rangle = \frac{|0\rangle - |1\rangle}{\sqrt{2}}$（$\varphi = \pi$）虽然直接测量均各以 50% 概率得到 0 与 1，但携带截然不同的相对相位（Relative Phase，指基态分量间决定后续干涉增强或抵消的相位差因子 $e^{i\varphi}$）。布洛赫球面几何、双比特贝尔纠缠线路与不可克隆约束如下图所示。

![单量子比特布洛赫球面相对相位几何、双比特贝尔最大纠缠态制备线路与不可克隆定理的系统级约束。](fig/bloch_entanglement.svg){width=94%}

当系统扩展至 $n$ 个量子比特时，联合状态空间遵循张量积（Tensor Product，亦称克罗内克积，记作 $\otimes$，指将多个子空间基向量两两组合构成高维联合空间的代数运算）规律，张成维数高达 $N = 2^n$ 的希尔伯特空间（Hilbert Space，指完备复内积向量空间）$\mathbb{C}^{2^n}$。任意 $n$ 比特联合纯态需由覆盖全部 $n$ 位二进制串的 $2^n$ 个复概率幅刻画：

$$|\Psi\rangle = \sum_{x \in \{0, 1\}^n} \alpha_x |x\rangle, \qquad \sum_{x \in \{0, 1\}^n} |\alpha_x|^2 = 1$$

对比经典寄存器仅需 $O(n)$ 空间，精确模拟全纠缠量子系统面临陡峭的内存指数墙。在经典超算上采用双精度复数 `complex128`（单复数占 16 字节）存储 $n$ 比特状态向量，每增加 10 个量子比特内存便乘上 1024 倍：$n = 30$ 时需 16 GiB，单张现代图形处理器（Graphics Processing Unit，简称 GPU）即可容纳；$n = 40$ 时跃升至 16 TiB，需数十台大内存节点组成集群；$n = 50$ 时达到 16 PiB，逼近百亿亿次超算整机主存极限；$n = 60$ 时单份快照便需 16 EiB。正是这道指数墙促使物理学家 Richard Feynman 于 1982 年提出用可控量子装置直接模拟多体物理系统的构想[^922-2]。

在 $2^n$ 维空间中，若联合纯态 $|\Psi\rangle$ 无法分解为任何 $n$ 个单比特纯态的张量积，便称为量子纠缠态（Quantum Entangled State，指子系统间存在不可归约整体关联的多体量子态）。对双比特纯态 $\alpha_{00}|00\rangle + \alpha_{01}|01\rangle + \alpha_{10}|10\rangle + \alpha_{11}|11\rangle$，可分解的充要条件是振幅行列式 $\alpha_{00}\alpha_{11} - \alpha_{01}\alpha_{10} = 0$。最典型的贝尔最大纠缠态（Bell State）

$$|\Phi^+\rangle = \frac{|00\rangle + |11\rangle}{\sqrt{2}}$$

其行列式为 $1/2 \neq 0$（对应 `two_qubit_concurrence` 计算的纠缠并发度 $2|\alpha_{00}\alpha_{11} - \alpha_{01}\alpha_{10}| = 1$）。测量第 0 号比特时以各 50% 概率随机得到 0 或 1，一旦坍缩为 0（或 1），第 1 号比特无论相距多远都会同步确定为 0（或 1）。由于单侧边际分布恒为纯随机的 50% 与 50%，在经由经典信道交换观测结果前接收方无法分辨对端操作，量子纠缠严格遵守相对论，不能超光速通信。

另一项重塑体系结构的铁律是不可克隆定理（No-Cloning Theorem，指不存在任何物理过程可将未知任意量子叠加态原样复制成两份的基本定理）[^922-3]。经典电路只需将金属导线分叉扇出即可零成本复制未知比特，而封闭量子演化必须是线性算子 $U$。假设存在克隆算子满足 $U(|\psi\rangle \otimes |0\rangle) = |\psi\rangle \otimes |\psi\rangle$，将其用于 $|+\rangle = (|0\rangle + |1\rangle)/\sqrt{2}$，按定义应输出 $|+\rangle \otimes |+\rangle = \frac{1}{2}(|00\rangle + |01\rangle + |10\rangle + |11\rangle)$；但由线性性展开却必然输出 $\frac{1}{\sqrt{2}}U(|00\rangle) + \frac{1}{\sqrt{2}}U(|10\rangle) = \frac{1}{\sqrt{2}}(|00\rangle + |11\rangle)$，两式缺少交叉项而矛盾。不可克隆定理直接禁止编译器随意分叉复制量子变量，禁止纠错码简单复制三份做多数表决，也禁止量子神经网络缓存前向中间量子态用于反向传播。

## 量子逻辑门、振幅干涉与算法加速边界

在测量发生前，封闭量子系统的每一步演化都由保持总概率恒为 1 的线性算子描述，即酉矩阵（Unitary Matrix，指共轭转置等于自身逆矩阵 $U^\dagger U = U U^\dagger = I$ 的复方阵）。与经典不可逆门将两路输入压缩为一路不同，所有量子逻辑门（Quantum Gates）均为双射且严格可逆，输入与输出量子比特数恒等。

单量子比特常用酉门包含四类。第一类为泡利门（Pauli Gates），分别对应绕布洛赫球 $X, Y, Z$ 轴旋转 $\pi$ 弧度，其中 $X$ 翻转计算基，$Z$ 保持 $|0\rangle$ 不变并将 $|1\rangle$ 乘以 $-1$：

$$X = \begin{bmatrix} 0 & 1 \\ 1 & 0 \end{bmatrix}, \qquad Y = \begin{bmatrix} 0 & -i \\ i & 0 \end{bmatrix}, \qquad Z = \begin{bmatrix} 1 & 0 \\ 0 & -1 \end{bmatrix}$$

第二类是制备均匀叠加与触发干涉的核心阿达马门（Hadamard Gate，记作 $H$）：

$$H = \frac{1}{\sqrt{2}}\begin{bmatrix} 1 & 1 \\ 1 & -1 \end{bmatrix}$$

将 $H$ 作用于 $|0\rangle$ 生成 $|+\rangle$，再施加一次 $H$ 时，$|0\rangle$ 路径振幅 $\frac{1}{2} + \frac{1}{2} = 1$ 发生相长干涉（Constructive Interference，指同相复振幅叠加增强），$|1\rangle$ 路径振幅 $\frac{1}{2} - \frac{1}{2} = 0$ 发生相消干涉（Destructive Interference，指反相复振幅彼此抵消），系统确定性地回到 $|0\rangle$。第三类是离散相位门 $S = \text{diag}(1, i)$ 与非克利福德门 $T = \text{diag}(1, e^{i\pi/4})$；第四类是连续参数旋转门 $R_x(\theta), R_y(\theta), R_z(\theta)$，例如 $R_y(\theta) = \exp(-i\frac{\theta}{2}Y)$，既是脉冲操控原生动作，也是变分学习可训练权重的载体。

单比特门无法建立跨比特纠缠，完整计算须引入双比特受控非门（Controlled-NOT Gate，简称 CNOT，指控制比特为 $|1\rangle$ 时对目标比特施加 $X$ 翻转、为 $|0\rangle$ 时保持不变的双比特纠缠门）：

$$\text{CNOT} = \begin{bmatrix} 1 & 0 & 0 & 0 \\ 0 & 1 & 0 & 0 \\ 0 & 0 & 0 & 1 \\ 0 & 0 & 1 & 0 \end{bmatrix}$$

先对控制比特施 $H$ 再接一次 CNOT 即从 $|00\rangle$ 制得贝尔态 $|\Phi^+\rangle$。任意单比特连续旋转门加 CNOT（或容错离散门集 $\{H, T, \text{CNOT}\}$）构成通用量子门集（Universal Quantum Gate Set），可按任意精度逼近 $2^n$ 维空间中的任何酉变换。

此处须澄清一则流传甚广的误解。虽然 $n$ 个 $H$ 门可一步制出包含全部 $2^n$ 个候选输入的均匀叠加态 $\frac{1}{\sqrt{2^n}}\sum_x |x\rangle|f(x)\rangle$，但末尾一次玻恩测量会瞬间坍缩，只以微弱概率 $2^{-n}$ 随机吐出其中唯一一条结果，与经典随机抽样毫无加速差异。量子计算的真实加速机制，在于针对问题内在几何或代数对称性编排酉门序列，使通往海量错误答案的振幅反相抵消归零，同时让正确答案的振幅同相汇聚放大。代表这一机制的两大里程碑算法分别是 Grover 搜索与 Shor 周期查找，其干涉机理如下图所示。

![Grover 无结构搜索的相位翻转与均值扩散振幅放大机理，以及 Shor 算法借助量子傅里叶变换在周期倒数倍频点实现同相相长干涉的原理。](fig/interference_grover_qft.svg){width=94%}

Lov Grover 于 1996 年提出的无结构搜索算法（Grover's Algorithm，指在无排序规律的 $N = 2^n$ 候选空间中以平方根次查询定位目标的振幅放大算法）[^922-4]将搜索化为二维子空间旋转。首先对全零初态各施 $H$ 门得均匀叠加态 $|s\rangle$，随后每轮串联两次反射：相位预言机（Phase Oracle，指仅翻转目标态符号而不泄密读出的酉算子）$O_f|x\rangle = (-1)^{f(x)}|x\rangle$ 将唯一目标项振幅变为负值并拉低全局均值 $\overline{\alpha}$；接着扩散算子 $D = 2|s\rangle\langle s| - I$ 将每个振幅关于均值做镜面反射 $2\overline{\alpha} - \alpha_x$，令高于均值的错误项向零收缩、负值目标项跃升放大。每次迭代将状态向量向目标轴旋转固定夹角 $2\theta$（$\sin\theta = 1/\sqrt{N}$），最优迭代轮数为

$$k_{\text{opt}} = \left\lfloor \frac{\pi}{4}\sqrt{N} \right\rfloor \in \Theta(\sqrt{N})$$

超过 $k_{\text{opt}}$ 轮会因转过目标轴而导致成功概率回落。以 $n = 4, N = 16$ 为例，仅 3 轮迭代即可将目标测量概率从 6.25% 放大至 96.13%，对应的 `grover_search_probs` 核心实现如下所示。

```python
def grover_search_probs(
    n_qubits: int, marked_index: int, num_iters: int
) -> list[float]:
    """执行 Grover 相位翻转与均值反射振幅放大，返回各计算基态的玻恩测量概率。"""
    dim = 1 << n_qubits
    state = zero_state(n_qubits)
    for q in range(n_qubits):
        state = apply_single_qubit_gate(state, GATE_H, q, n_qubits)
    for _ in range(num_iters):
        state[marked_index] = -state[marked_index]
        mean_amp = sum(state) / dim
        state = [2.0 * mean_amp - amp for amp in state]
    return [abs(amp) ** 2 for amp in state]
```

信息论已证明 $\Omega(\sqrt{N})$ 是黑盒无结构搜索的严格下界。因此面对暴力穷举对称密钥或哈希原像等缺乏全局周期结构的任务，量子计算机最多提供二次加速，将对称密钥加倍至 AES-256 或采用 256 比特以上 SHA-3 摘要即可守住抗量子安全裕度。

与之形成鲜明对比的是 Peter Shor 于 1994 年提出的大整数质因数分解与离散对数算法（Shor's Algorithm）[^922-5]。数论表明，分解 $b$ 位合数 $M$ 可归约为寻找模幂函数 $f(x) = a^x \bmod M$ 的最小正周期 $r$。经典广义数域筛法复杂度呈次指数级，而 Shor 算法在双寄存器中构造模幂叠加态 $\frac{1}{\sqrt{Q}}\sum_x |x\rangle|a^x \bmod M\rangle$，令间隔为 $r$ 的同余基态纠缠至同一函数值，随后对第一寄存器施加量子傅里叶变换（Quantum Fourier Transform，简称 QFT，指以 $O(b^2)$ 个门将计算基映射至频率相位基的离散傅里叶酉算子）。频率求和时，非周期频点因复单位根绕圆周分布而相消归零，唯独落在 $y \approx k(Q/r)$ 整数倍频点上的振幅同相汇聚成尖峰，测量后在中央处理器（Central Processing Unit，简称 CPU）主机上执行连分数展开即得周期 $r$，总门数仅为三次多项式 $O(b^3)$。正是这种对阿贝尔群隐藏周期结构的精准利用，动摇了 RSA、椭圆曲线密钥交换 ECDHE 与数字签名 ECDSA 的计算假设，推动现代协议全面转向后量子模格密码 ML-KEM 与 ML-DSA。

## 物理硬件路线、拓扑编译与表面码容错

将抽象量子线路落地到实验室芯片面临一对天生矛盾的物理约束：量子比特既须高度隔绝环境噪声以维持脆弱相干性，又须同控制脉冲及邻近比特强耦合以快速执行高保真逻辑门。当前主流的三类物理硬件路线在门速、温区与连接拓扑上各具工程折中，对比如下表所示。

| 硬件技术路线 | 物理信息载体与操控信号 | 工作温区环境 | 单双比特门耗时 | 相干时间 $T_1, T_2$ 量级 | 芯片内物理耦合连接拓扑 |
|---|---|---|---|---|---|
| 超导量子电路（Transmon） | 约瑟夫森结非线性谐振电路，微波脉冲操控 | 约 15 mK 极低温稀释制冷机 | 20 ns 至 80 ns（极快） | 100 us 至 500 us | 二维平面网格或重六角近邻固定连接 |
| 囚禁离子（Trapped-Ion） | 超高真空电磁阱悬浮离子超精细能级，激光操控 | 室温真空腔或 4 K 低温阱 | 10 us 至 200 us（较慢） | 1 s 至 100 s（极长） | 单离子链内借助共享声子模式全连接 |
| 中性原子阵列（Neutral Atom） | 激光光镊阵列捕获冷原子，里德堡阻塞激发纠缠 | 室温超高真空光学腔体 | 0.2 us 至 1 us（重装填达毫秒） | 1 s 至 10 s（长） | 二维平面阵列且支持光镊动态搬移重连 |

超导约瑟夫森结路线依托微纳光刻工艺获得数十纳秒极快门速与最高采样吞吐，但需置入 15 mK 极低温环境且物理连线限于平面近邻；囚禁离子路线具备秒级相干寿命、单链全连接与高于 99.8% 的双比特保真度，但微秒级门速拖长了深线路墙钟耗时；中性原子光镊路线可单阵列容纳数百至数千原子并支持运行期成批搬移重连，当前瓶颈在毫秒级荧光成像读出与原子重装填周期。

芯片原生门集与近邻耦合图的刚性约束催生了量子编译器（Quantum Compiler / Transpiler，指将高层逻辑线路拆解为硬件原生门并映射至物理比特连接图的系统软件）。编译器首先执行原生门分解，将任意酉门改写为芯片校准过的单比特旋转与原生双比特门；随后在物理耦合图上执行比特布局与拓扑路由。当逻辑线路请求对物理上相距超过 1 跳的两个比特执行 CNOT 时，由于不可克隆定理禁止复制量子态，编译器只能在沿途相邻物理比特之间插入双比特交换门（SWAP Gate，指互换相邻两比特量子态的算子）把逻辑态逐步挪至相邻节点。每个 SWAP 门在底层必须展开为 3 个方向交替的物理 CNOT 门，即 $\text{SWAP}_{u,v} = \text{CNOT}_{u\to v} \cdot \text{CNOT}_{v\to u} \cdot \text{CNOT}_{u\to v}$。在一维近邻链路上维护逻辑到物理双向映射并统计插入开销的 `route_cnots_on_linear_chain` 实现如下所示。

```python
def route_cnots_on_linear_chain(
    n_qubits: int, cnot_pairs: list[tuple[int, int]]
) -> dict[str, int]:
    """将逻辑双比特 CNOT 序列编译路由到一维近邻物理链路，统计插入的 SWAP 与物理 CNOT 总数。"""
    log_to_phys = list(range(n_qubits))
    phys_to_log = list(range(n_qubits))
    inserted_swaps = 0
    physical_cnots = 0
    for log_c, log_t in cnot_pairs:
        while abs(log_to_phys[log_c] - log_to_phys[log_t]) > 1:
            p_c = log_to_phys[log_c]
            p_next = p_c + 1 if log_to_phys[log_t] > p_c else p_c - 1
            other_log = phys_to_log[p_next]
            phys_to_log[p_c], phys_to_log[p_next] = other_log, log_c
            log_to_phys[log_c], log_to_phys[other_log] = p_next, p_c
            inserted_swaps += 1
            physical_cnots += 3
        physical_cnots += 1
    return {"inserted_swaps": inserted_swaps, "physical_cnots": physical_cnots}
```

每一个额外插入的 SWAP 都直接吞噬脆弱的物理保真度。真实量子比特持续受两类硬件噪声侵蚀：一类是环境耦合导致的连续退相干（Decoherence，指叠加态相位与能量信息向环境耗散的过程），由能量弛豫时间 $T_1$（激发态 $|1\rangle$ 衰变回 $|0\rangle$ 的寿命）与退相位时间 $T_2$（相对相位随机漂移失真的寿命，满足 $T_2 \le 2 T_1$）表征；另一类是离散门控错误，前沿硬件单比特门错误率 $\epsilon_1$ 约 $10^{-4}$ 至 $5 \times 10^{-4}$，双比特门错误率 $\epsilon_2$ 则高出一个数量级达 $10^{-3}$ 至 $5 \times 10^{-3}$，读出错误率常达 0.5% 至 2%。未纠错物理线路的整体保真度随物理门数与执行时长 $t_{\text{exec}}$ 呈指数衰减：

$$F_{\text{circuit}} \approx (1 - \epsilon_1)^{N_{1\text{Q}}} (1 - \epsilon_2)^{N_{2\text{Q}}} \exp\!\left(-\frac{t_{\text{exec}}}{T_2}\right)$$

以 5 比特一维近邻超导链执行 10 个单比特门（$\epsilon_1 = 2 \times 10^{-4}$）与两次跨距逻辑双比特门 `[(0, 4), (4, 1)]`（$\epsilon_2 = 5 \times 10^{-3}$，$T_2 = 100\ \mu\text{s}$）为例：若芯片全连接（耗时 $1.0\ \mu\text{s}$），保真度高达 97.82%；而在一维链上路由须插入 6 个 SWAP，物理 CNOT 总数骤增 10 倍至 20 个（耗时增至 $4.0\ \mu\text{s}$），保真度随即跌落至 86.74%。受限近邻拓扑路由代价与二维平面表面码纠错晶格如下图所示。

![受限近邻拓扑的 SWAP 路由物理门膨胀代价，以及适配平面近邻芯片的二维表面码奇偶校验晶格与容错阈值边界。](fig/compile_qec_threshold.svg){width=94%}

面对千分之一级双比特门错误，裸物理线路累加数百个 CNOT 后便退化为白噪声。要支撑分解大整数等深层算法，必须引入量子纠错码（Quantum Error Correction，简称 QEC，指通过多体纠缠编码与奇偶校验检测并修复量子比特错误的容错机制）[^922-6]。相较经典内存错误校正码 ECC，量子纠错须同时越过三道难关：不可克隆禁止直接复制备份，误差连续且同时包含位翻转 $X$ 与相位翻转 $Z$，直接观测数据比特又会令叠加态坍缩。

量子纠错的破局机理在于用纠缠展开替代克隆，并借助辅助校验比特（Ancilla Qubits，指专门提取校验信息而不承载逻辑数据的辅助比特）仅执行伴随式测量（Syndrome Measurement，指仅测量多体奇偶算符以定位错误而不泄露逻辑叠加系数的投影操作）。以三比特位翻转码为例，先将 $\alpha|0\rangle + \beta|1\rangle$ 纠缠编码为逻辑态 $\alpha|000\rangle + \beta|111\rangle$；若第 2 号数据比特发生 $X_2$ 翻转变为 $\alpha|001\rangle + \beta|110\rangle$，两枚辅助比特分别提取奇偶算符 $Z_0 Z_1$ 与 $Z_1 Z_2$ 时，两项叠加成分给出完全一致的偶奇特征值 $(+1, -1)$，故测量辅助比特确定输出伴随式 `(0, 1)`，逻辑系数 $\alpha, \beta$ 毫发无损。更关键的是，即便物理噪声是微小连续旋转 $\cos\delta \, I + i\sin\delta \, X_2$，辅助比特投影也会强行将其离散化为概率 $\cos^2\delta$ 无错或概率 $\sin^2\delta$ 整次翻转，补施一次 $X_2$ 即可精确复原。叠加基与计算基两层嵌套便可同时纠正 $X, Z, Y$ 任意单比特错误。

工程上最契合二维平面近邻芯片的是表面码（Surface Code，指在二维棋盘格交错排布数据比特与四体 $X/Z$ 辅助校验比特的拓扑量子纠错码）[^922-7]。码距为奇数 $d$ 的旋转表面码编码 1 个逻辑量子比特共需 $2d^2 - 1$ 个物理比特，仅需上下左右近邻交互，且具备高达 $p_{\text{th}} \approx 1\%$ 的容错阈值。只要物理门、态制备与读出错误率 $p$ 严格低于 $p_{\text{th}}$，单周期逻辑错误率便随码距 $d$ 指数压制：

$$p_L \approx 0.1 \left(\frac{p}{p_{\text{th}}}\right)^{(d+1)/2}$$

若 $p > 1\%$，校验门制造的新错多于纠错收益，增大码距反而越纠越错。定量核算空间账单，设芯片物理门错误率压至 $p = 0.1\%$（阈值十分之一），若深层算法要求 $p_L \le 10^{-12}$，代入 $0.1 \times (0.1)^{(d+1)/2} \le 10^{-12}$ 解得最小码距 $d = 23$，编码单个长寿命逻辑量子比特便需 $2 \times 23^2 - 1 = 1057$ 个物理比特；计入生产非克利福德逻辑 $T$ 门的魔术态蒸馏开销，运行 2048 位 RSA 分解总计需要数百万至两千万个物理量子比特。

## 参数化量子线路与混合变分学习闭环

上述账单勾勒出当代硬件的历史坐标：物理学家 John Preskill 将拥有数十至数千含噪物理比特、已超越经典全状态向量精确模拟极限却远未达数百万比特全容错门槛的阶段定义为含噪中等规模量子（Noisy Intermediate-Scale Quantum，简称 NISQ）时代[^922-8]。在 NISQ 芯片上，任何深度过百层的裸线路均会被噪声摧毁。为此，跨层设计将高精度外环迭代移交经典 CPU 与 GPU 主机，仅让量子处理单元（Quantum Processing Unit，简称 QPU，指承载并操控物理量子比特的芯片或原子阵列）反复执行深度极浅、包含可调连续旋转角 $\boldsymbol{\theta} = (\theta_1, \dots, \theta_P)$ 的参数化量子线路（Parameterized Quantum Circuit，简称 PQC，在学习任务中亦称变分量子线路 VQC 或量子神经网络），构成变分量子算法（Variational Quantum Algorithms，简称 VQA）混合闭环。

无论是求解分子电子基态能量的变分量子本征求解器（Variational Quantum Eigensolver，简称 VQE，指用浅层线路制备试探波函数并最小化分子哈密顿量期望能量的混合算法）、求解图割等离散优化的量子近似优化算法（Quantum Approximate Optimization Algorithm，简称 QAOA，指交替演化问题代价哈密顿量与混合算符逼近组合最优解的变分框架），还是面向监督分类的变分量子分类器 VQC，其运行骨架均为同一条经典-量子混合闭环，数据流如下图所示。

![参数化量子线路（PQC）与 VQE、QAOA、VQC 共享的经典-量子混合变分优化闭环及编码深度权衡。](fig/pqc_vqa_loop.svg){width=94%}

沿前向通路拆解一座参数化量子线路，第一道工序是经典数据编码（Data Encoding，亦称量子特征映射 Quantum Feature Map，指将 $d$ 维经典实数特征向量 $\boldsymbol{x}$ 借受控酉线路 $U_{\text{enc}}(\boldsymbol{x})$ 映射为初始量子态 $|\phi(\boldsymbol{x})\rangle$ 的过程）。编码方案在比特宽度与线路深度之间存在尖锐权衡。第一类是角度编码（Angle Encoding），为 $d$ 维归一化特征分配 $n = d$ 个量子比特，将特征直接写入单比特旋转角 $U_{\text{enc}}(\boldsymbol{x}) = \bigotimes_{q=0}^{n-1} R_y(x_q)$（核方法变体再穿插受控相位门构造高维非线性内积，即量子核方法）。角度编码线路深度仅为常数 $O(1)$，不耗费双比特相干预算，代价是比特宽度随输入维数线性增长，高维数据须先经经典降维再送入 QPU。第二类是振幅编码（Amplitude Encoding），将归一化后的 $2^n$ 维经典长向量直接装入 $n$ 比特复振幅 $|\phi(\boldsymbol{x})\rangle = \sum_i x_i |i\rangle / \|\boldsymbol{x}\|_2$。尽管宽度压缩达指数级，但在缺乏特殊稀疏结构的通用经典数据上，制备任意 $2^n$ 维振幅态所需的通用 CNOT 深度本身就高达 $\Theta(2^n)$。这正是著名的输入加载瓶颈（Input-Loading Bottleneck）：在缺乏实用物理量子随机存取存储器 QRAM 的条件下，若将经典数据加载耗时计入端到端总账，许多理想化量子线性代数加速便荡然无存。

第二道工序是可训练变分拟设层（Variational Ansatz，指含可调参数、在希尔伯特空间中搜索目标态的固定拓扑量子门模板）$U_{\text{var}}(\boldsymbol{\theta})$。虽然量子酉门全为线性变换，模型却借前一步旋转门 $\cos(x_q/2), \sin(x_q/2)$ 的三角非线性与末端玻恩测量取模长平方获得非线性分类边界。为规避前述跨距 SWAP 路由损耗，NISQ 线路普遍采用硬件高效拟设（Hardware-Efficient Ansatz，指仅交替堆叠单比特旋转门与目标芯片原生近邻纠缠门的零 SWAP 模板），每层先并行施加带参数旋转门 $R_y(\theta_{l,q}) R_z(\phi_{l,q})$，再沿芯片原生邻边施加无参数 CNOT 或 CZ 门，堆叠 $L$ 层。

第三道工序是可观测量期望值读出（Observable Readout）。实数物理可观测量由厄米矩阵 $H = H^\dagger$（常见为单比特泡利 $Z_0$ 或多体泡利串加权和）表征，模型对输入 $\boldsymbol{x}$ 的连续预测值定义为终态期望值：

$$f(\boldsymbol{x}; \boldsymbol{\theta}) = \langle H \rangle_{\boldsymbol{x}, \boldsymbol{\theta}} = \langle\psi(\boldsymbol{x}, \boldsymbol{\theta})| H |\psi(\boldsymbol{x}, \boldsymbol{\theta})\rangle$$

例如测量首比特 $Z_0$ 时，$\langle Z_0 \rangle = p(q_0 = 0) - p(q_0 = 1) \in [-1, +1]$ 可直接作为二分类判别分数送入经典均方误差或交叉熵损失函数 $\mathcal{L}(f(\boldsymbol{x}; \boldsymbol{\theta}), y)$。但在真实 QPU 上无法直接读取内存复振幅，单次运行加测量（称为 1 次采样 Shot）仅依玻恩概率吐出一个二值特征值 $z^{(s)} \in \{+1, -1\}$。控制器必须重复执行同一线路 $N_{\text{shots}}$ 次（常取 $10^3$ 至 $10^5$ 次）取样本均值 $\hat{E} = \frac{1}{N_{\text{shots}}}\sum_s z^{(s)}$ 估计期望值，不可避免地带有散粒采样噪声（Shot Noise，指有限次独立伯努利测量引起的统计涨落），其标准差满足

$$\sigma_{\text{shot}} = \sqrt{\frac{1 - \langle Z_0 \rangle^2}{N_{\text{shots}}}} \le \frac{1}{\sqrt{N_{\text{shots}}}}$$

每想将期望值估计精度提高 1 位有效数字（标准差缩减 10 倍），QPU 重复采样次数就须扩大 100 倍。

## 参数移位求导法则与训练开销核算

打通前向预测后，混合训练闭环的核心瓶颈落在如何于真实 QPU 上计算损失关于第 $k$ 个旋转角的偏导数 $\partial \langle H \rangle / \partial \theta_k$。经典深度学习框架之所以能借反向传播自动微分以 $O(1)$ 倍前向算力一次算出全部参数梯度，仰赖前向阶段在显存缓存每层中间激活张量。但在真实量子芯片上，中途测量第 $l$ 层状态会令叠加态当场坍缩而阻断后续演化，不可克隆定理又严禁复制中间量子态留待反向阶段使用，经典反向传播在硬件层面完全不可行（软件模拟器虽可在经典内存用伴随态法加速仿真，却无法移植到实机）。

若改用数值分析的微小步长有限差分 $\frac{\langle H \rangle(\theta_k + \delta) - \langle H \rangle(\theta_k - \delta)}{2\delta}$（如 $\delta = 10^{-3}$），在存在散粒噪声 $\sigma_{\text{shot}} \sim 10^{-2}$ 的实机上会酿成灾难：分子真实差值仅为 $O(\delta) \sim 10^{-3}$，除以分母 $2\delta$ 后会将散粒统计波动与脉冲抖动剧烈放大 $\frac{1}{\sqrt{2}\delta}\sigma_{\text{shot}} \sim 10$ 倍，彻底遮蔽真实梯度方向。

量子旋转门的酉代数性质提供了一条精确解析求导捷径，即参数移位求导法则（Parameter-Shift Rule，指通过宏观平移旋转角 $\pm \pi/2$ 两次前向采样直接获取无截断误差解析梯度的硬件原生求导方法）[^922-9]。标准单比特旋转门可统一写作 $U_k(\theta_k) = \exp(-i \frac{\theta_k}{2} G_k)$，其泡利生成元 $G_k \in \{X, Y, Z\}$ 满足对合性质 $G_k^2 = I$（本征值仅为 $\pm 1$）。按矩阵指数展开得 $U_k(\theta_k) = \cos(\frac{\theta_k}{2}) I - i \sin(\frac{\theta_k}{2}) G_k$。将其余无关门吸收进等效初态与等效厄米算符后，期望值关于单参数 $\theta_k$ 严格表现为一阶正余弦谐波函数：

$$E(\theta_k) = A \cos(\theta_k) + B \sin(\theta_k) + C$$

对其直接求解析导数得 $E'(\theta_k) = -A\sin(\theta_k) + B\cos(\theta_k)$；将自变量向两侧各宏观平移四分之一周期 $\pm \frac{\pi}{2}$ 作差除以 2，利用三角诱导公式立得无任何高阶截断余项的严格恒等式：

$$\frac{\partial \langle H \rangle}{\partial \theta_k} = \frac{1}{2}\left[\langle H \rangle\!\left(\theta_k + \frac{\pi}{2}\right) - \langle H \rangle\!\left(\theta_k - \frac{\pi}{2}\right)\right]$$

参数移位法则与有限差分在单参数谐波曲线上的几何及抗噪对比如下图所示。

![单参数一阶谐波曲线上宏观参数移位割线与真实切线严格平行的几何机理，以及三种求导机制在量子实机上的物理可行性对比。](fig/param_shift_vs_fd.svg){width=94%}

该法则完全复用原浅层线路，无需辅助比特或受控反演门；仅由主机将第 $k$ 个门脉冲相位分别调至 $\theta_k + \frac{\pi}{2}$ 与 $\theta_k - \frac{\pi}{2}$ 各采样一轮取半差，即可得精确解析偏导数。因为分母是宏观常数 2，两次独立散粒采样合成标准差反而收窄至 $\frac{1}{2}\sqrt{\sigma_+^2 + \sigma_-^2} \le \frac{1}{\sqrt{2 N_{\text{shots}}}}$，毫无噪声放大。随后经典主机由链式法则拼出完整梯度，交随机梯度下降（Stochastic Gradient Descent，简称 SGD）或 Adam 优化器更新权重。角度编码硬件高效拟设 `pqc_expectation_z0` 与参数移位求导 `parameter_shift_gradients` 实现如下所示。

```python
def pqc_expectation_z0(
    features: list[float], weights: list[float], n_qubits: int = 2
) -> float:
    """执行角度特征编码与硬件高效变分纠缠拟设，输出首比特泡利 Z_0 期望值。"""
    state = zero_state(n_qubits)
    for q in range(n_qubits):
        state = apply_single_qubit_gate(state, rot_y(features[q]), q, n_qubits)
    n_layers = len(weights) // (2 * n_qubits)
    idx = 0
    for _ in range(n_layers):
        for q in range(n_qubits):
            state = apply_single_qubit_gate(state, rot_y(weights[idx]), q, n_qubits)
            state = apply_single_qubit_gate(state, rot_z(weights[idx + 1]), q, n_qubits)
            idx += 2
        for q in range(n_qubits - 1):
            state = apply_cnot(state, q, q + 1, n_qubits)
    return expectation_z0(state, n_qubits)


def parameter_shift_gradients(
    cost_fn: Callable[[list[float]], float], weights: list[float], shift: float = math.pi / 2.0
) -> list[float]:
    """利用参数移位求导法则通过正负平移 pi/2 两次前向求值计算精确解析梯度。"""
    grads: list[float] = []
    for k in range(len(weights)):
        w_plus, w_minus = list(weights), list(weights)
        w_plus[k] += shift
        w_minus[k] -= shift
        grads.append(0.5 * (cost_fn(w_plus) - cost_fn(w_minus)))
    return grads
```

在 2 比特 2 层（8 权重）非线性异或 XOR 分类数值验证中，上述参数移位梯度与高阶中心有限差分在全部权重上的最大偏差低至 $3.52 \times 10^{-13}$ 双精度舍入极限，60 步迭代即收敛至 100% 分类准确率。然而工程上同样必须核算其采样吞吐代价：参数移位须逐个参数单独移位，单样本单步更新全部 $P$ 个权重共需提交 $2P$ 条线路、累计执行 $2 P N_{\text{shots}}$ 次物理采样。以 $P = 20$ 为例，若要求每个梯度分量标准差控制在 $5 \times 10^{-3}$ 以内，由 $1/\sqrt{2 N_{\text{shots}}} \le 5 \times 10^{-3}$ 解得单线路须采样 $N_{\text{shots}} = 2 \times 10^4$ 次，单步即消耗 $40$ 条线路共 $8 \times 10^5$ 次 QPU 采样。当参数量与样本数扩大至万级，串行采样墙钟延迟将迅速成为吞吐瓶颈。

## 贫瘠高原、硬件噪声缓解与优势边界

在小规模 2 至 6 比特玩具任务上跑通变分训练，容易诱发“只要扩宽比特数、堆深拟设层数即可提升表达力”的盲目外推。近年的理论与实验证明，大规模与含噪参数化量子线路迎面撞上了贫瘠高原与硬件噪声偏移两座结构性障碍。

第一座障碍是 Jarrod McClean 等人于 2018 年发现的贫瘠高原（Barren Plateaus，指大规模变分量子线路损失地形几乎处处平坦、随机初始化梯度方差随比特数指数坍塌的现象）[^922-10]。与经典深网借非饱和激活与残差连接即可克服梯度消失不同，量子贫瘠高原根植于 $2^n$ 维希尔伯特空间的高维测度集中几何。当无结构通用硬件高效拟设堆叠至多项式深度并在 $[0, 2\pi)$ 随机初始化时，其生成酉算子逼近高维酉群均匀分布的二阶矩（即酉 2-设计 Unitary 2-Design），高维球面上随机向量投影高度集中于均值附近，导致任意参数偏导数期望为零而方差随比特数呈指数坍塌：

$$\text{Var}_{\boldsymbol{\theta}}\!\left[\frac{\partial C(\boldsymbol{\theta})}{\partial \theta_k}\right] \in O(2^{-n})$$

按切比雪夫不等式，典型梯度幅值仅为 $O(2^{-n/2})$。要想在实机散粒噪声 $\sigma_{\text{shot}} \approx 1/\sqrt{N_{\text{shots}}}$ 中辨别正负下降方向，单次梯度估计被迫付出指数级采样次数 $N_{\text{shots}} \in \Omega(2^n)$。此外还存在两类常见诱因：其一是采用同时牵涉全部 $n$ 比特的全局代价算符（如全零投影 $I - |0\rangle\langle 0|^{\otimes n}$），即便线路浅至常数层，梯度方差依旧呈 $O(2^{-n})$ 衰减；其二是噪声诱导贫瘠高原（Noise-Induced Barren Plateaus）[^922-11]，真实芯片局部退极化噪声不断把状态拉向最大混合态，令整个参数空间的梯度绝对值上界随物理深度 $L$ 呈 $O(q^L)$（$0 < q < 1$）指数坍塌。贫瘠高原衰减规律与表达力-可训练性权衡如下图所示。

![随机深层、全局损失及硬件噪声引发的 $O(2^{-n})$ 贫瘠高原梯度方差衰减，以及表达力、可训练性与经典可模拟性之间的三难权衡。](fig/barren_plateau_tradeoff.svg){width=94%}

在随机初始化 6 层硬件高效拟设与全局投影损失下统计首参数偏导方差的 `sample_barren_plateau_variance` 实现如下所示。

```python
def sample_barren_plateau_variance(
    n_qubits: int, n_layers: int, num_trials: int = 80, seed: int = 42
) -> float:
    """在随机初始化深层变分线路与全局投影代价函数下统计首参数偏导数的样本方差。"""
    rng = random.Random(seed + n_qubits * 101)
    n_params = 2 * n_qubits * n_layers

    def global_cost(weights: list[float]) -> float:
        state = zero_state(n_qubits)
        for q in range(n_qubits):
            state = apply_single_qubit_gate(state, rot_y(math.pi / 4.0), q, n_qubits)
        idx = 0
        for _ in range(n_layers):
            for q in range(n_qubits):
                state = apply_single_qubit_gate(state, rot_y(weights[idx]), q, n_qubits)
                state = apply_single_qubit_gate(state, rot_z(weights[idx + 1]), q, n_qubits)
                idx += 2
            for q in range(n_qubits - 1):
                state = apply_cnot(state, q, q + 1, n_qubits)
        return 1.0 - abs(state[0]) ** 2

    partials: list[float] = []
    for _ in range(num_trials):
        w = [rng.uniform(0.0, 2.0 * math.pi) for _ in range(n_params)]
        w_plus = list(w)
        w_minus = list(w)
        w_plus[0] += math.pi / 2.0
        w_minus[0] -= math.pi / 2.0
        partials.append(0.5 * (global_cost(w_plus) - global_cost(w_minus)))
    mean_g = sum(partials) / num_trials
    return sum((g - mean_g) ** 2 for g in partials) / num_trials
```

实测数据清晰印证了指数衰减律：$n = 2$ 时样本方差尚有 $3.13 \times 10^{-2}$，$n = 4$ 时骤降 20 倍至 $1.53 \times 10^{-3}$，$n = 6$ 时再降近 10 倍仅剩 $1.6 \times 10^{-4}$；按 $O(2^{-n})$ 外推至 $n = 30$，方差跌至约 $10^{-10}$ 量级，单电路所需采样次数飙升至 $10^{10}$ 次以上。结构性缓解依赖三条准则：强制采用单双比特局部可观测量并将深度限于 $O(\log n)$（如逐层测量池化减半活跃比特的量子卷积神经网络 QCNN，可保持 $\Omega(1/\text{poly}(n))$ 梯度下界）；引入粒子数守恒或图置换对称性的几何等变拟设；以及采用近恒等小角度初始化。但需清醒看到表达力与可训练性的深层张力：凡是完全免于贫瘠高原的过度受限子空间拟设，往往也更容易被经典张量网络或泡利路径截断算法高效模拟，兼具可训练性与经典难模拟性的有效航道非常狭窄。

第二座障碍则是 NISQ 硬件噪声引起的期望值系统偏差。刻画与环境耦合的开放含噪量子系统须将纯态向量推广为密度矩阵（Density Matrix，指以纯态外积凸组合 $\rho = \sum_j p_j |\psi_j\rangle\langle\psi_j|$ 表示经典概率混合与量子相干共存状态的 $2^n \times 2^n$ 半正定厄米矩阵），满足 $\text{Tr}(\rho) = 1$、酉演化 $\rho \to U\rho U^\dagger$ 及期望值 $\langle H \rangle = \text{Tr}(H\rho)$。一般物理噪声由克劳斯算符（Kraus Operators，满足 $\sum_m K_m^\dagger K_m = I$）刻画为 $\mathcal{E}(\rho) = \sum_m K_m \rho K_m^\dagger$。常见三类信道包括：令布洛赫矢量每层按 $(1 - p)$ 向球心收缩的退极化噪声信道（Depolarizing Channel）

$$\mathcal{E}_{\text{dep}}(\rho) = (1 - p)\rho + p \frac{I}{2}$$

描述 $T_1$ 能量弛豫单向跌回 $|0\rangle$ 的振幅阻尼信道，以及终端由转移混淆矩阵 $A$ 将真概率分布扭曲为 $\boldsymbol{p}_{\text{meas}} = A \boldsymbol{p}_{\text{true}}$ 的读出分配错误。

在物理比特不足以启动表面码纠错的 NISQ 阶段，研究者发展出量子误差缓解（Quantum Error Mitigation，简称 QEM，指不增加物理比特、不插中途反馈，仅借多组受控变形浅层电路采样与经典后处理抵消期望值偏差的技术）[^922-12]。终端读出错误可通过标定混淆矩阵并带约束求逆 $A^{-1}\hat{\boldsymbol{p}}_{\text{meas}}$ 剥离；门级退极化噪声最常用的缓解手段是零噪声外推（Zero-Noise Extrapolation，简称 ZNE，指人为阶梯放大门噪声并多项式外推回零噪声极限的偏差消除方法）[^922-12]。具体而言，采用硬件无关的酉门折叠（Unitary Gate Folding），将每个门 $U$ 替换为数学上恒等于 $U$ 的奇数倍物理门序列：

$$U \longrightarrow U \big(U^\dagger U\big)^m, \qquad \lambda = 2m + 1 \in \{1, 3, 5, \dots\}$$

编译器关闭冗余对消后，每增一对 $U^\dagger U$ 便让量子态多穿过两道物理噪声信道，使有效噪声强度近似放大 $\lambda$ 倍。采集各 $\lambda_i$ 处的含噪期望值 $\hat{E}(\lambda_i)$ 后，主机端运用理查森外推（Richardson Extrapolation，指以拉格朗日插值多项式在 $\lambda = 0$ 处求截距消去低阶泰勒偏差的数值外推法）给出估计值：

$$\hat{E}_{\text{ZNE}} = \sum_{i=1}^{r} w_i \hat{E}(\lambda_i), \qquad w_i = \prod_{j \neq i} \frac{0 - \lambda_j}{\lambda_i - \lambda_j}$$

酉门折叠放大噪声与理查森零噪声外推的偏差-方差权衡如下图所示。

![通过奇数次酉门折叠将退极化门噪声受控放大 1、3、5 倍，并经拉格朗日理查森外推回零噪声极限消除低阶偏差及对应的方差放大代价。](fig/nisq_noise_zne.svg){width=94%}

与之互补的概率误差消除（Probabilistic Error Cancellation，简称 PEC，指将噪声信道数学逆映射拆解为准概率组合并蒙特卡洛抽样修正的无偏方法）可完全消除高阶偏差，但采样方差开销按 $\gamma^{2M} = e^{O(p M)}$ 随总门数 $M$ 指数爆炸。实现任意折叠节点的拉格朗日理查森零噪声外推与方差放大因子核算的 `zne_richardson_extrapolate` 代码如下所示。

```python
def zne_richardson_extrapolate(
    noisy_eval_fn: Callable[[int], float], fold_factors: tuple[int, ...] = (1, 3, 5)
) -> tuple[float, float]:
    """按门折叠倍数采集含噪期望值，用拉格朗日理查森多项式外推零噪声极限及方差放大倍数。"""
    est, var_amp = 0.0, 0.0
    for i, lam_i in enumerate(fold_factors):
        weight = 1.0
        for j, lam_j in enumerate(fold_factors):
            if i != j:
                weight *= (0.0 - lam_j) / (lam_i - lam_j)
        est += weight * noisy_eval_fn(lam_i)
        var_amp += weight * weight
    return est, var_amp
```

以单门退极化率 $p = 0.02$ 的 4 门单比特旋转序列 `[0.35, -0.50, 0.45, 0.25]` 为例：无噪理想值 $\langle Z \rangle = \cos(0.55) = 0.85252$，未缓解的 1 倍含噪期望值跌至 0.78634（绝对偏差 0.06618）。启用 `(1, 3, 5)` 三节点理查森外推，拉格朗日权重为 $w_1 = 1.875, w_3 = -1.25, w_5 = 0.375$，外推值精确回升至 0.85158，将系统偏差压缩 70 倍至 0.00094。然而外推点位于实测区间左侧外部，正负交替权重令统计方差放大了 $\sum w_i^2 = 5.21875$ 倍；计入 3 个节点分别采样，维持同等统计精度须将总采样预算乘上约 10 至 15 倍。量子信息论已证明，通用误差缓解恢复无噪期望值的采样次数下界随线路深度与噪声率呈指数增长，因而 QEM 仅适用于总噪声积 $pM \sim O(1)$ 的浅层线路，无法取代深层算法中的表面码容错纠错。

审视全栈版图，面对存储在磁盘中的常规经典表格、文本与自然图像，当前 NISQ 变分模型同时受制于特征编码加载瓶颈、深层贫瘠高原与 $2 P N_{\text{shots}}$ 串行采样吞吐，与运行于现代 GPU 矩阵单元上的经典深度网络公平对照时尚未展现可复现的实用端到端加速。反之，量子机器学习与量子计算最具坚实潜力的两大方向正日益清晰：其一是量子原生数据学习（Quantum-Native Data Processing），直接对量子传感器、冷原子模拟器或量子信道输出的多体量子态 $\rho_{\text{in}}$ 在坍缩前执行相干量子特征提取，绕开经典编码瓶颈且已被实验证实相比逐次破坏性经典测量具备指数级样本复杂度优势[^922-13]；其二是随表面码容错逻辑比特走向成熟，在强关联分子电子哈密顿量模拟、新材料催化与具备明确量子多项式代数结构的核映射上释放指数维相干干涉的不可替代能力。

[^922-1]: Michael A. Nielsen 与 Isaac L. Chuang，《Quantum Computation and Quantum Information》（10 周年纪念版，Cambridge University Press，2010 年），系统奠定了量子比特布洛赫球面表示、酉门完备集、量子线路模型、稳定子量子纠错与密度矩阵噪声信道的标准理论体系。

[^922-2]: Richard P. Feynman，《Simulating Physics with Computers》，《International Journal of Theoretical Physics》，1982 年，首次指出经典计算机精确模拟多体量子系统面临状态空间随粒子数指数增长的障碍，提出构造可控量子装置模拟物理系统的构想。

[^922-3]: William K. Wootters 与 Wojciech H. Zurek，《A Single Quantum Cannot Be Cloned》，《Nature》，1982 年，仅凭量子演化算子的线性性质严格证明了未知任意量子叠加态不可被精确复制的不可克隆定理。

[^922-4]: Lov K. Grover，《A Fast Quantum Mechanical Algorithm for Database Search》，第 28 届 ACM STOC，1996 年，提出利用相位翻转预言机与均值扩散反射在 $O(\sqrt{N})$ 次查询内完成无结构搜索的振幅放大算法。

[^922-5]: Peter W. Shor，《Algorithms for Quantum Computation, Discrete Logarithms and Factoring》，第 35 届 IEEE FOCS（1994 年，期刊完整版载于《SIAM Journal on Computing》，1997 年），提出基于量子傅里叶变换的多项式时间周期查找、大整数分解与离散对数算法。

[^922-6]: Peter W. Shor，《Scheme for Reducing Decoherence in Quantum Computer Memory》，《Physical Review A》，1995 年，提出九比特量子纠错码，证明在不可克隆与测量坍缩约束下可通过多体纠缠编码与奇偶伴随式测量将连续量子噪声离散化并加以纠正。

[^922-7]: Austin G. Fowler、Matteo Mariantoni、John M. Martinis 与 Andrew N. Cleland，《Surface Codes, Towards Practical Large-Scale Quantum Computation》，《Physical Review A》第 86 卷 032324，2012 年，系统核算了二维平面近邻表面码约 1% 容错阈值、逻辑门操作与大整数分解物理比特空间开销。

[^922-8]: John Preskill，《Quantum Computing in the NISQ Era and Beyond》，《Quantum》第 2 卷第 79 页，2018 年，正式界定了含噪中等规模量子（NISQ）时代的物理特征、门保真度限制与混合算法探索方向。

[^922-9]: Kosuke Mitarai、Makoto Negoro、Masahiro Kitagawa 与 Keisuke Fujii，《Quantum Circuit Learning》，《Physical Review A》第 98 卷 032309，2018 年（Maria Schuld 等人随后于 2019 年推广），确立了参数化量子线路学习架构与通过 $\pm \pi/2$ 宏观移位前向采样获取精确解析梯度的参数移位求导法则。

[^922-10]: Jarrod R. McClean、Sergio Boixo、Vadim N. Smelyanskiy、Ryan Babbush 与 Hartmut Neven，《Barren Plateaus in Quantum Neural Network Training Landscapes》，《Nature Communications》第 9 卷 4812，2018 年，首次证明随机初始化深层参数化量子线路的代价梯度方差随比特数 $n$ 呈 $O(2^{-n})$ 指数衰减。

[^922-11]: Samson Wang、Enrico Fontana、Marco Cerezo 等，《Noise-Induced Barren Plateaus in Variational Quantum Algorithms》，《Nature Communications》第 12 卷 6961，2021 年，证明局部硬件退极化噪声会令变分量子线路梯度幅值随物理线路深度呈指数衰减。

[^922-12]: Kristan Temme、Sergey Bravyi 与 Jay M. Gambetta，《Error Mitigation for Short-Depth Quantum Circuits》，《Physical Review Letters》第 119 卷 180509，2017 年（同期 Ying Li 与 Simon C. Benjamin 载于《Physical Review X》），开创了无需额外物理冗余比特的理查森零噪声外推（ZNE）与概率误差消除（PEC）方法。

[^922-13]: Hsin-Yuan Huang、Michael Broughton、Jordan Cotler 等，《Quantum Advantage in Learning from Experiments》，《Science》第 376 卷第 6598 期，2022 年，理论证明并在超导量子处理器上实验演示了直接对物理量子态做相干量子学习相比逐次破坏性经典测量具有指数级样本复杂度优势。

## 参考来源

| 来源类型 | 文献、标准或公开课程 | 核心技术内容与核实要点 |
| --- | --- | --- |
| 经典教材 | Michael A. Nielsen, Isaac L. Chuang，《Quantum Computation and Quantum Information》（10th Anniversary Edition），Cambridge University Press，2010 年；John Preskill，《Physics 219 / CS 219 Quantum Computation》加州理工学院公开讲义 | 量子比特复希尔伯特空间、布洛赫球面、酉门完备集、量子线路模型、稳定子量子纠错与密度矩阵噪声信道理论体系 |
| 奠基论文 | Richard P. Feynman，《Simulating Physics with Computers》，IJTP，1982 年；William K. Wootters, Wojciech H. Zurek，《A Single Quantum Cannot Be Cloned》，Nature，1982 年 | 经典模拟多体量子态的指数内存墙与量子模拟器构想、由演化算子线性性推出的不可克隆定理 |
| 算法里程碑 | Peter W. Shor，《Polynomial-Time Algorithms for Prime Factorization and Discrete Logarithms on a Quantum Computer》，SIAM J. Comput.，1997 年（FOCS 1994）；Lov K. Grover，《A Fast Quantum Mechanical Algorithm for Database Search》，ACM STOC，1996 年 | 量子傅里叶变换周期查找的 $O(b^3)$ 多项式复杂度与对数论公钥的冲击、无结构搜索 $\Theta(\sqrt{N})$ 振幅放大与二次加速下界 |
| 纠错与硬件 | Peter W. Shor，《Scheme for Reducing Decoherence in Quantum Computer Memory》，Phys. Rev. A，1995 年；Austin G. Fowler 等，《Surface Codes, Towards Practical Large-Scale Quantum Computation》，Phys. Rev. A 86, 032324，2012 年；John Preskill，《Quantum Computing in the NISQ Era and Beyond》，Quantum 2, 79，2018 年 | 多体纠缠编码与奇偶伴随式离散化纠错、二维平面表面码约 1% 容错阈值与千比特级单逻辑比特开销核算、NISQ 硬件阶段界定 |
| 变分学习 | Kosuke Mitarai 等，《Quantum Circuit Learning》，Phys. Rev. A 98, 032309，2018 年；Marco Cerezo 等，《Variational Quantum Algorithms》，Nature Reviews Physics 3，2021 年 | 参数化量子线路数据编码瓶颈、硬件高效拟设、VQE/QAOA/VQC 混合框架、局部与全局代价函数及参数移位精确解析求导法则 |
| 贫瘠高原 | Jarrod R. McClean 等，《Barren Plateaus in Quantum Neural Network Training Landscapes》，Nature Communications 9, 4812，2018 年；Samson Wang 等，《Noise-Induced Barren Plateaus in Variational Quantum Algorithms》，Nature Communications 12, 6961，2021 年 | 酉 2-设计高维测度集中导致的 $O(2^{-n})$ 梯度方差指数衰减、局部退极化噪声诱导的随深度指数平坦化及局部可观测量缓解准则 |
| 误差缓解与优势边界 | Kristan Temme, Sergey Bravyi, Jay M. Gambetta，《Error Mitigation for Short-Depth Quantum Circuits》，Phys. Rev. Lett. 119, 180509，2017 年；Hsin-Yuan Huang 等，《Quantum Advantage in Learning from Experiments》，Science 376, 6598，2022 年 | 酉门折叠理查森零噪声外推（ZNE）与概率误差消除（PEC）的偏差-方差权衡、以及量子原生数据相干学习的指数级样本复杂度优势 |
