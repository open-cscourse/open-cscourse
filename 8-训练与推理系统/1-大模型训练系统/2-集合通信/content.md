# 集合通信

分布式训练的每一步都在搬数据：梯度要在数据并行的副本之间求平均，激活要在张量并行的切分之间拼接，专家层的 token 要在设备之间重新路由。这些搬运几乎全都不是「某甲发给某乙」的孤立传输，而是**一组进程共同参与的、有固定语义的集体动作**——这就是集合通信（collective communication）。本节讲三件事：有哪些原语、它们各要多少时间、以及实现这些原语的算法为什么长成那样。

这一节处理的是通信的**语义与代价**。用到这些原语的并行策略（数据并行、张量并行、流水线并行、专家并行）各有独立小节；承载这些通信的硬件（NVLink、NVSwitch、GPUDirect、PCIe）见「GPU 体系结构与编程」一节的「GPU 架构与多卡系统」，那里已经讲过链路带宽、交换机拓扑以及 NVSwitch 内置的网内归约（SHARP），本节不重复，只在需要时引用。

## 集合通信原语与代价模型

### 从点对点通信到集合通信

最底层的通信只有两种形态。**点对点通信**（point-to-point communication）里有明确的发送方和接收方：双边（two-sided）接口要求两边都调用，发送方 `Send`、接收方 `Recv` 配对完成，MPI 的 `MPI_Send`/`MPI_Recv`、NCCL 的 `ncclSend`/`ncclRecv`、PyTorch 的 `dist.send`/`dist.recv` 都是这一类；单边（one-sided）接口只要求一边调用，发起方用 `Put` 把数据写进对端内存、用 `Get` 从对端内存取数据，对端不必执行任何通信语句，RDMA 的 `WRITE`/`READ` 是其硬件基础（远程内存访问的机制见「计算机网络」一节的「RDMA」）。

点对点接口还要区分**阻塞**（blocking）与**非阻塞**（non-blocking）。阻塞版本在数据搬完（或至少搬进本地缓冲区）之前不返回，写起来直观但容易让计算核停下来等；非阻塞版本（`MPI_Isend`、`dist.isend`）立刻返回一个请求句柄，调用方继续算，等真正需要数据时再 `wait()`。分布式训练之所以几乎只用非阻塞形式，是因为通信与计算的重叠是性能的命门——这一点在代价模型一节会反复出现。

```python
# PyTorch 点对点：rank 0 发，rank 1 收
import torch, torch.distributed as dist
dist.init_process_group(backend="nccl")        # 建立进程组
rank = dist.get_rank()
x = torch.zeros(1024, device="cuda")
if rank == 0:
    x.fill_(1.0)
    req = dist.isend(x, dst=1)                 # 非阻塞，立刻返回
    ...                                        # 这里可以继续做计算
    req.wait()
elif rank == 1:
    req = dist.irecv(x, src=0)
    req.wait()
```

**集合通信**（collective communication）指一组进程共同参与的通信操作，语义上不是两两之间的传输，而是「这一组的数据按某个规则重排或归约」。原则上每个集合操作都能用点对点通信拼出来——MPI 的集合通信在标准里正是定义在点对点之上的——但真正的通信库不会那样实现：它们会根据拓扑挑算法、按链路带宽切块、把归约计算放进搬运流水线。这就是为什么同一个 All-Reduce，手写的点对点版本可能比库版本慢一个数量级。

两点容易踩的坑要先说清楚。第一，集合通信是**全员参与**的：组内每个进程都必须调用，且**调用顺序必须一致**，否则不同进程会配对到不同的操作上而互相死等。第二，集合通信**不容错**：任何一个进程挂掉或迟迟不到，整个组就卡住（容错与弹性训练见本节「训练框架、容错与运维」小节）。

### 进程组：把全局编号切成通信域

集合通信作用在**进程组**（process group，MPI 里叫 communicator，通信子）上。进程组定义了「这一组是谁」以及组内的**局部编号**（rank）。初始化时每个进程拿到全局编号 `rank` 与总数 `world_size`，默认存在一个包含所有进程的全局组；真正有用的是子组——MPI 用 `MPI_Comm_split` 按颜色（color）切分，PyTorch 用 `dist.new_group(ranks=[...])`。

为什么需要子组？因为混合并行里不同维度的通信对象完全不同。设想 8 张卡，张量并行度 $N_{tp}=2$、流水线并行度 $N_{pp}=2$、数据并行度 $N_{dp}=2$。把全局编号按「张量并行最内层、数据并行最外层」铺成三维网格：

$$r = d \cdot (N_{pp} N_{tp}) + p \cdot N_{tp} + t$$

于是编号 $r$ 的三维坐标是 $t = r \bmod N_{tp}$、$p = \lfloor r / N_{tp}\rfloor \bmod N_{pp}$、$d = \lfloor r / (N_{pp}N_{tp})\rfloor$。三个子组分别是「另外两维坐标相同、本维遍历」的那些 rank：

| 组 | 判据 | 得到的组 |
|---|---|---|
| 张量并行组 | 固定 $d, p$ | {0,1} {2,3} {4,5} {6,7} |
| 流水线并行组 | 固定 $d, t$ | {0,2} {1,3} {4,6} {5,7} |
| 数据并行组 | 固定 $p, t$ | {0,4} {1,5} {2,6} {3,7} |

这张表同时解释了**编号到设备的映射为什么关键**：张量并行组里的卡每层都要通信（最热的路径），所以要让它们落在同一台机器的 NVLink 域内；数据并行组每步只通信一次且能与反向传播重叠，可以跨机。参照 nanotron 的做法，框架一般会把这套映射封装成一个「进程组管理器」，同时保存 `world_rank_matrix`（三维坐标到全局编号）与反向查询，避免每处都手写取模除法。按上面的公式，张量并行组落在连续编号上，这正是「张量并行最内层」这个约定的意义；CMU 15-442 的分布式训练作业用的是同一思路的「模型并行优先」编号。

进程组的另一个作用是限定代价。后面会看到，几乎所有集合通信的代价都随组的大小 $p$ 增长，所以**把热通信关在尽可能小的组里**是分布式性能的第一条设计原则。

### 原语清单

设组内有 $p$ 个进程，约定每个进程的输入/输出缓冲区大小用元素数描述。

| 原语 | 语义 | 参与方 | 输入 → 输出（每进程） |
|---|---|---|---|
| Broadcast | 把根进程的缓冲区复制到所有进程 | 一对多 | 根 $n$ → 各 $n$ |
| Scatter | 把根进程的缓冲区切成 $p$ 段，第 $i$ 段给进程 $i$ | 一对多 | 根 $p\cdot n$ → 各 $n$ |
| Gather | Scatter 的逆：各进程的数据汇到根 | 多对一 | 各 $n$ → 根 $p\cdot n$ |
| Reduce | 对各进程的同形数据逐元素归约，结果只放在根 | 多对一 | 各 $n$ → 根 $n$ |
| AllGather | Gather 之后把结果分发给所有进程 | 多对多 | 各 $n$ → 各 $p\cdot n$ |
| ReduceScatter | 先逐元素归约，再把结果按编号切块分给各进程 | 多对多 | 各 $p\cdot n$ → 各 $n$ |
| AllReduce | 逐元素归约，结果放在每个进程 | 多对多 | 各 $n$ → 各 $n$ |
| AllToAll | 进程 $i$ 把第 $j$ 块发给进程 $j$；进程 $j$ 把来自 $i$ 的块放在第 $i$ 位 | 多对多 | 各 $p\cdot n$ → 各 $p\cdot n$ |
| Barrier | 所有进程到齐后才一起放行，不传数据 | 同步 | — |

按参与方分成一对多、多对一、多对多三类（这是 NCCL 与多数教材的组织方式）；也可以按**语义**分成三类：**归约类**（Reduce、AllReduce、ReduceScatter，带算术运算）、**数据搬运类**（Broadcast、Scatter、Gather、AllGather、AllToAll，只搬不算）、**同步类**（Barrier、以及 signal/wait 这类更细的同步原语）。后一种分类更贴近实现：只有归约类需要在搬运路径上插入计算单元，因此只有它们的代价模型里会出现「每元素归约开销」这一项。

归约运算符本身是一个小集合：`SUM`、`PROD`、`MIN`、`MAX`，以及逻辑运算 `LAND`/`LOR`/`LXOR` 等；NCCL 还提供 `AVG`（求和后除以 $p$，训练里求梯度均值最常用）。注意归约的**浮点不可结合性**：不同算法的加法顺序不同，AllReduce 的结果会随进程数、算法甚至同一次运行的分块策略而在末位比特上波动。这不是 bug，但会让「换一个通信后端就复现不出来」变成常见现象。

几条实用的细节：

- **接收端要预先分配容器**。Gather/AllGather 的输出是 $p$ 倍大的缓冲区，调用方必须先准备好（PyTorch 里就是那个 `gather_list`），库不会替你分配。输入输出同形的 AllReduce 才可以原地（in-place）做。
- **输出按 rank 编号排序**。AllGather 的第 $i$ 块一定来自 rank $i$，ReduceScatter 的第 $i$ 块一定给 rank $i$。所以这两个原语（以及由它们组成的 All-Reduce 的分片版本）对「rank 到设备的映射」敏感：换一种映射，语义不变但数据落点变了，性能也会变。
- **Barrier 的代价是最慢的那个**。让三个进程分别睡 0、1、2 秒再进 barrier，三个都会在约 2 秒后才通过。整组被拖到最慢进程（straggler，落后者）的速度上，这是同步并行的根本代价；把 barrier 随手加在循环里是常见的性能自残。

### 分解关系：为什么只需要记住两个原语

原语之间有一组恒等式，它们既是实现手段，也是分析工具：

$$\text{AllGather} = \text{Gather} + \text{Broadcast}, \qquad \text{ReduceScatter} = \text{Reduce} + \text{Scatter}$$

$$\text{AllReduce} = \text{Reduce} + \text{Broadcast} = \text{ReduceScatter} + \text{AllGather}$$

反向也成立：$\text{Broadcast} = \text{Scatter} + \text{AllGather}$，$\text{Reduce} = \text{ReduceScatter} + \text{Gather}$。

第二个 AllReduce 分解是整节最重要的一个式子。它说明 All-Reduce 可以完全避开「根进程」：先让每个进程负责归约 $1/p$ 的数据（ReduceScatter），再让它们互相补全（AllGather）。这样既没有带宽瓶颈点，每个进程的收发量还只有朴素做法的一个零头。它同时解释了 ZeRO/FSDP 为什么「不额外花通信」：既然权重本来就是分片存的，前向时的 AllGather 和反向时的 ReduceScatter 加起来正好等于一次 AllReduce 的量（这两个方向各约 $n$ 字节，而 AllReduce 约 $2n$）。细节见本节「显存优化」与「数据并行」小节。

一个 4 进程的数值例子。每个进程持有长度 4 的向量，rank $i$ 的第 $j$ 个元素是 $10i + j$：

| | 槽 0 | 槽 1 | 槽 2 | 槽 3 |
|---|---|---|---|---|
| rank 0 | 0 | 1 | 2 | 3 |
| rank 1 | 10 | 11 | 12 | 13 |
| rank 2 | 20 | 21 | 22 | 23 |
| rank 3 | 30 | 31 | 32 | 33 |

`ReduceScatter(SUM)` 之后，rank $i$ 只拿到第 $i$ 个槽的全局和：rank 0 得 `[60]`，rank 1 得 `[64]`，rank 2 得 `[68]`，rank 3 得 `[72]`。再做一次 `AllGather`，四个进程都得到 `[60, 64, 68, 72]`——正是 `AllReduce(SUM)` 的结果。把中间那一步的输出打印出来，是检查自己有没有理解这个分解的最快办法。

AllToAll 是唯一不能由上面这些原语便宜地拼出来的：它是一次分布式**转置**。每个进程都要给其他每个进程发一块不同的数据，总传输量是 $p(p-1)n$，并且这些流同时在网络里跑，极易打满交换机。混合专家模型的 token 分发/回收（dispatch/combine）正是两次 AllToAll，这也是专家并行对网络最苛刻的原因（见「混合并行与自动并行」及专家并行相关小节）。

### 代价模型：$\alpha$ 加 $\beta$

要估算一次集合通信要多久，先要一个单次消息的模型。最常用的一阶模型是：

$$T(n) = \alpha + n\beta$$

其中 $n$ 是消息字节数，$\alpha$ 是**启动开销**（startup cost / latency，单位秒），$\beta$ 是**每字节传输时间**（$\beta = 1/B$，$B$ 为带宽，单位秒每字节）。$\alpha$ 里装的是核函数启动、驱动开销、路由建立、同步握手这些与消息大小无关的固定成本；$\beta$ 由路径上**最慢的那一段链路**决定。归约类原语还要加一项 $n\gamma$，$\gamma$ 是每字节的归约计算时间；在 GPU 上 $\gamma$ 通常远小于 $\beta$（归约是访存受限的逐元素运算，而数据本来就要过一遍显存），所以多数教学分析里把它省掉，但在高带宽的 NVLink 域内它开始可见。

模型的全部价值在于它把问题分成两个区间：

- **小消息**（$n \ll \alpha/\beta$）：$\alpha$ 主导，时间几乎与数据量无关。优化手段是**减少消息个数**——融合、打包、换成步数更少的算法。
- **大消息**（$n \gg \alpha/\beta$）：$n\beta$ 主导。优化手段是**减少每个进程实际搬运的字节数**，以及把流量摊到所有链路上。

分界点 $n^{*} = \alpha/\beta$ 值得算一次。机内 NVLink 上取 $\alpha \approx 5\ \mu\text{s}$、单向可用带宽 $B \approx 450\ \text{GB/s}$，则 $n^{*} \approx 2.25\ \text{MB}$；跨机 400 Gbps（50 GB/s）InfiniBand 上取 $\alpha \approx 10\ \mu\text{s}$，$n^{*} \approx 0.5\ \text{MB}$。也就是说，几 MB 以下的集合通信基本都在 $\alpha$ 区间里。推理解码阶段每步只有一个 token 的激活要做张量并行 All-Reduce，隐藏维 8192、BF16 的话 $n = 16\ \text{KB}$，比分界点小两个数量级——这解释了为什么解码时「通信时间几乎不随模型变大而变化，却怎么都压不下去」。

把 $\alpha$-$\beta$ 模型套到各原语上，就得到两套代价公式，对应两大类算法（下一个主题会推导它们）。记 $p$ 为进程数、$n$ 为**每进程的数据量**（对 Scatter/Gather/AllGather/ReduceScatter 取聚合缓冲区大小）：

| 原语 | 最小生成树族（小消息） | 环族（大消息） |
|---|---|---|
| Broadcast | $\lceil \log_2 p\rceil(\alpha + n\beta)$ | $(p-1+\lceil\log_2 p\rceil)\alpha + 2\frac{p-1}{p}n\beta$ |
| Reduce | $\lceil \log_2 p\rceil(\alpha + n\beta + n\gamma)$ | $(p-1+\lceil\log_2 p\rceil)\alpha + \frac{p-1}{p}n(2\beta+\gamma)$ |
| Scatter / Gather | $\lceil \log_2 p\rceil\alpha + \frac{p-1}{p}n\beta$ | 同左（本身已达下界） |
| AllGather | $2\lceil \log_2 p\rceil\alpha + \lceil\log_2 p\rceil n\beta + \frac{p-1}{p}n\beta$ | $(p-1)\alpha + \frac{p-1}{p}n\beta$ |
| ReduceScatter | $2\lceil \log_2 p\rceil\alpha + \lceil\log_2 p\rceil n(\beta+\gamma) + \frac{p-1}{p}n\beta$ | $(p-1)\alpha + \frac{p-1}{p}n(\beta+\gamma)$ |
| AllReduce | $2\lceil \log_2 p\rceil\alpha + \lceil\log_2 p\rceil n(2\beta+\gamma)$ | $2(p-1)\alpha + \frac{p-1}{p}n(2\beta+\gamma)$ |

读这张表要看两件事：**$\alpha$ 项的系数**（步数）和**$\beta$ 项的系数**（每进程搬运量）。生成树族的步数是 $O(\log p)$ 但每步搬全量，所以 $\beta$ 项带一个 $\log_2 p$ 因子；环族的步数是 $O(p)$ 但每步只搬 $n/p$，$\beta$ 项收敛到常数 $2n$（AllReduce）或 $n$（AllGather / ReduceScatter）。注意 $\frac{p-1}{p}n$ 这个量：它是任何 AllGather 实现的**下界**——每个进程至少要收到别人那 $\frac{p-1}{p}$ 份数据。环族达到了这个下界，所以叫带宽最优。

不同资料里 $\beta$ 的约定不一致：有的写 $n\beta$（$\beta$ 是每字节时间），有的写 $n/\beta$（$\beta$ 是带宽）。两种写法都见得到，看式子里 $\beta$ 在分子还是分母即可判断；本节统一用前者。

### 一个完整的估算例子

估算一个 70 亿参数模型在 BF16 下做一次数据并行梯度 All-Reduce 的时间。梯度量 $n = 7\times10^9 \times 2\ \text{B} = 14\ \text{GB}$。

**情形一：单机 8 卡，NVLink 全互联。** 取每 GPU 单向可用带宽 $450\ \text{GB/s}$（$\beta = 2.2\ \text{ps/B}$），$\alpha = 5\ \mu\text{s}$，忽略 $\gamma$。环形 All-Reduce：

$$T = 2(8-1)\times 5\,\mu\text{s} + \frac{7}{8}\times 14\ \text{GB} \times 2 \times 2.2\ \text{ps/B} \approx 70\,\mu\text{s} + 54.4\ \text{ms} \approx 54.5\ \text{ms}$$

$\alpha$ 项占比约 0.13%，完全是带宽问题。每张卡实际收发 $2\times\frac{7}{8}\times 14 \approx 24.5\ \text{GB}$。

**情形二：8 台机、每机 8 卡，共 64 卡，机间每 GPU 配 400 Gbps 网卡（50 GB/s，$\beta = 20\ \text{ps/B}$）。** 如果不管拓扑、直接在 64 个 rank 上拉一个大环，这个环会 8 次跨越机器边界，而每条机间链路要承担

$$2 \times \frac{63}{64} \times 14\ \text{GB} \approx 27.6\ \text{GB}$$

（环上每一跳的流量相同，所以边界那一跳的量就是每进程收发量）。在 50 GB/s 上这是约 $552\ \text{ms}$——比单机 8 卡慢十倍，而参与的卡多了八倍。

改成**分层**做法：机内 ReduceScatter → 机间对 $14/8 = 1.75\ \text{GB}$ 的分片做 All-Reduce → 机内 AllGather。

- 机内 ReduceScatter：$\frac{7}{8}\times 14\ \text{GB} \times 2.2\ \text{ps/B} \approx 27\ \text{ms}$，AllGather 同样 $27\ \text{ms}$；
- 机间 All-Reduce（8 个节点、每节点 1.75 GB）：$2\times\frac{7}{8}\times 1.75\ \text{GB}\times 20\ \text{ps/B}\approx 61\ \text{ms}$。

合计约 $115\ \text{ms}$，是扁平环的五分之一。机间传输量从 27.6 GB 降到 3.1 GB——因为机内先把 8 份数据归约成 1 份了。这就是分层算法的全部道理，也是真实通信库默认的做法。

需要立刻给这个估算打几个折扣。其一，真实 NCCL 会同时跑**多个通道**（channel，即多条并行的环），从而用上一台机器的全部网卡，扁平环的情形被夸大了；但分层仍然赢，因为它减少的是跨机的**总字节数**而不只是并发度。其二，模型假设带宽是独享的；共享数据中心网络里多个作业的集合通信会互相挤占，实际 $\beta$ 要按有效带宽算（排队与有效带宽的分析见「性能分析与优化」一节，网络侧的调度与服务质量见「互连与输入输出」一节的「片上网络的调度与服务质量」）。其三，$\alpha$ 在大消息下可以忽略，但在 FSDP 这种「每层都通信一次」的模式下，消息数乘上去之后 $\alpha$ 会重新变成主角。

### 把模型用起来：三个常见结论

**算法带宽与总线带宽。** 实测时常用两个指标：**算法带宽**（algorithm bandwidth）$= n / T$，直接用数据量除耗时；**总线带宽**（bus bandwidth）则按算法实际在链路上搬的量折算，对环形 All-Reduce 是 $\frac{n}{T}\cdot\frac{2(p-1)}{p}$，对 AllGather/ReduceScatter 是 $\frac{n}{T}\cdot\frac{p-1}{p}$。总线带宽的好处是它应当随 $p$ 基本不变并逼近硬件带宽，因此是判断「是不是跑满了链路」的正确指标；算法带宽会随 $p$ 下降，拿它和硬件峰值比较只会得出错误结论。`nccl-tests` 同时报这两个数就是这个原因。

**分桶（bucketization）。** 一个 transformer 有成百上千个参数张量。若每个梯度张量一到就单独发起一次 All-Reduce，就要付成百上千次 $\alpha$，而且小消息根本跑不满链路。DDP 的做法是把梯度按反向传播到达的顺序塞进固定大小的**桶**（典型 25 MB 量级），桶满即触发一次 All-Reduce。桶大小是个取舍：太小则 $\alpha$ 摊不开、带宽利用率低；太大则第一个桶要等很久才满，能与反向计算重叠的时间变短。

**重叠（overlap）。** 反向传播天然给出流水线：最后一层的梯度先算出来，可以立刻开始归约，同时继续算前面层。于是单步时间近似为

$$T_{\text{step}} \approx T_{\text{fwd}} + \max(T_{\text{bwd}}, T_{\text{AR}}) + T_{\text{opt}}$$

只要 $T_{\text{AR}} \ll T_{\text{bwd}}$，通信就「免费」，扩展接近线性；一旦 $T_{\text{AR}}$ 追上 $T_{\text{bwd}}$，加速比立刻塌掉。反过来，推理解码是严格串行的——第 $t$ 步的输出是第 $t+1$ 步的输入——所以解码路径上的集合通信无处可藏，只能想办法**消掉**或**关进更小的域**。这给出一条诊断法则：训练里看到通信时间，先问「为什么没重叠」；解码里看到通信时间，先问「能不能去掉」。

还可以按「冷热」给通信分类，决定它该落在哪种链路上：张量并行的层内集合通信、专家并行的 AllToAll、上下文并行的注意力交换属于**热路径**（每层一次、在关键路径上），要留在 NVLink/NVSwitch 域内；数据并行的梯度同步、检查点读写属于**冷路径**（每步一次或更少、可重叠），跨机即可。流水线并行只有点对点 SendRecv，字节少但引入串行依赖。

| 并行维度 | 主要通信 | 频率 | 建议放置 |
|---|---|---|---|
| 数据并行（DP / ZeRO / FSDP） | AllReduce，或 ReduceScatter + AllGather | 每步一次（FSDP 每层一次） | 可跨机 |
| 张量并行（TP） | AllReduce，或与序列并行配对的 ReduceScatter + AllGather | 每层数次 | 机内 |
| 流水线并行（PP） | SendRecv | 每微批每边界一次 | 可跨机 |
| 上下文/序列并行（CP/SP） | AllGather / 环形注意力的 SendRecv | 每层一次 | 优先机内 |
| 专家并行（EP） | AllToAll（分发 + 回收） | 每 MoE 层两次 | 机内 |

这张表只给对应关系，各策略本身见其所属小节。

## 集合通信算法

### 朴素实现为什么不行

先看一个只用一个根进程的 All-Reduce：所有进程把 $n$ 字节发给 rank 0，rank 0 累加后再把结果发回去。总传输量 $2(p-1)n$，而且全部压在 rank 0 的链路上：

- rank 0 的带宽和算力是瓶颈，时间随 $p$ **线性**增长；
- rank 1 到 $p-1$ 的链路和计算单元在大部分时间里闲着；
- 完全不考虑拓扑。

参数服务器（parameter server）架构就是这个结构的工程化版本，中心节点的带宽需求随工作节点数线性增长，这是它在大规模训练中被 All-Reduce 取代的直接原因（PyTorch 早期的 `DataParallel` 在 0 号卡上做归约，`DistributedDataParallel` 改成基于环的 All-Reduce，也是同一处改动）。

修正方向只有一个：**把传输量和归约计算摊到所有进程、摊到所有链路上**。由此分出三类算法——树形、环形、递归二分倍增——以及把它们组合起来的分层算法。

### 环形全归约

**构造。** 把 $p$ 个进程排成一个逻辑环，每个进程只和前驱、后继通信。把每进程的 $n$ 字节数据切成 $p$ 个分片，每片 $n/p$。

**阶段一：ReduceScatter，$p-1$ 步。** 第 $k$ 步（$k = 0,\dots,p-2$），进程 $i$ 把自己手上编号为 $(i-k) \bmod p$ 的分片发给进程 $i+1$，同时从进程 $i-1$ 收到编号 $(i-1-k)\bmod p$ 的分片，并把它累加到本地同号分片上。每个进程在每一步都同时发一片、收一片、算一片——这是关键：所有链路、所有归约单元始终满载。$p-1$ 步之后，进程 $i$ 手上编号 $(i+1) \bmod p$ 的分片（约定不同实现下编号偏移会不同）已经是全局和。

**阶段二：AllGather，$p-1$ 步。** 不再做加法，只把已经完整的分片沿环传一圈：每步每个进程把刚拿到的完整分片转发给后继。$p-1$ 步之后每个进程都有全部 $p$ 个完整分片。

用 4 个进程走一遍第一阶段，每格写「该槽当前累加了哪些 rank 的贡献」：

| 步 | rank 0 | rank 1 | rank 2 | rank 3 |
|---|---|---|---|---|
| 初始 | 槽0:{0} 槽1:{0} 槽2:{0} 槽3:{0} | 各槽:{1} | 各槽:{2} | 各槽:{3} |
| 第 1 步后 | 槽3:{3,0} | 槽0:{0,1} | 槽1:{1,2} | 槽2:{2,3} |
| 第 2 步后 | 槽2:{2,3,0} | 槽3:{3,0,1} | 槽0:{0,1,2} | 槽1:{1,2,3} |
| 第 3 步后 | 槽1:{1,2,3,0} | 槽2:{2,3,0,1} | 槽3:{3,0,1,2} | 槽0:{0,1,2,3} |

三步之后，每个进程各持有一个完整归约的槽（rank 0 持槽 1，rank 1 持槽 2，……），正好是 ReduceScatter 的结果。表里只列了每步新完成累加的那个槽，其他槽的部分和也在同时推进。

**代价。** 每步每进程发 $n/p$ 字节，共 $2(p-1)$ 步：

$$T_{\text{ring-AR}} = 2(p-1)\alpha + \frac{p-1}{p}n(2\beta + \gamma)$$

每进程收发量 $2\frac{p-1}{p}n \to 2n$（$p$ 大时），**与 $p$ 无关**。这是环形算法被广泛采用的根本原因：加卡不增加每卡的通信量。它也达到了 All-Reduce 的带宽下界（归约结果必须离开每个进程、也必须到达每个进程，各至少 $\frac{p-1}{p}n$）。代价是 $\alpha$ 项随 $p$ 线性增长：$p = 256$ 时是 510 次串行握手，小消息下这就是全部耗时。

有一处术语陷阱要注意。有的课件写「环形 All-Reduce 延迟最优」，那里的「延迟」指忽略 $\alpha$ 后的**总耗时**：环每步只搬 $n/p$，总耗时正比于 $2n$；树每步搬全量 $n$，总耗时正比于 $2n\log_2 p$。在这个记法下环确实最小。但在 $\alpha$-$\beta$ 模型的标准术语里，「延迟项」指 $\alpha$ 的系数，环是最差的。两种说法不矛盾，看清上下文即可。

**环怎么嵌到真实拓扑上。** 逻辑环必须映射到物理链路，而且**每一跳都要是直连的高速链路**，否则那一跳成为整环的瓶颈——环上所有跳的流量相同，一跳慢则全环慢。这件事在没有交换机的拓扑上尤其棘手。以 8 卡 V100 的混合立方网格（每卡 6 条 NVLink，两组四卡组内全连接、组间立方连接）为例，按编号顺序排的环 1-2-3-4-5-6-7-8-1 里有若干相邻对之间并没有直连 NVLink，这些跳要退回 PCIe，于是聚合带宽被拉到 PCIe 的量级（NVLink 聚合带宽远高于 PCIe，见「GPU 架构与多卡系统」）；而换成 1-4-6-3-5-8-2-7-1 这样按物理连接找出的哈密顿回路，每一跳都走 NVLink。真实通信库不会让用户手动做这件事：NCCL 在初始化时探测拓扑并搜索环（见下一主题），而且会同时建立多个环（通道）以用尽所有链路方向。有来源报告，在约 3 亿参数的语言模型上，Ring All-Reduce 让每秒处理样本数与参与同步的 GPU 数近似成线性关系——这正是「每卡通信量与 $p$ 无关」的实验体现。

**自己实现一遍。** 用 MPI 的 `Sendrecv`（同时发收，避免死锁）就能写出来，是理解这套机制最有效的练习：

```python
# 环形 AllReduce 的核心：send_idx/recv_idx 每步左移一位
left, right = (rank - 1) % p, (rank + 1) % p
chunks = numpy.array_split(buf, p)          # p 个分片
# 阶段一：reduce-scatter
for k in range(p - 1):
    send_idx = (rank - k) % p
    recv_idx = (rank - k - 1) % p
    recv = numpy.empty_like(chunks[recv_idx])
    comm.Sendrecv(chunks[send_idx], dest=right,
                  recvbuf=recv,          source=left)
    chunks[recv_idx] += recv            # 归约
# 阶段二：all-gather（只搬不算）
for k in range(p - 1):
    send_idx = (rank - k + 1) % p
    recv_idx = (rank - k) % p
    comm.Sendrecv(chunks[send_idx], dest=right,
                  recvbuf=chunks[recv_idx], source=left)
```

写完之后和 `comm.Allreduce` 对比正确性与耗时：小消息上库版本会赢很多（它换了算法），大消息上差距缩小（都受 $\beta$ 限制），差的那部分就是分块粒度、流水化与多通道的功劳。CMU 15-442 与 UCSD CSE 234 的分布式训练作业都以此为起点，再要求把 All-Reduce / AllToAll 用进数据并行与张量并行。

### 树形全归约与双二叉树

**构造。** 以某个 rank 为根建一棵（通常是二项或二叉）树。阶段一自底向上归约：每一轮子节点把数据发给父节点、父节点累加，$\lceil\log_2 p\rceil$ 轮后根持有全局和。阶段二自顶向下广播，同样 $\lceil\log_2 p\rceil$ 轮。8 个进程的典型过程是：第一轮 0←1、2←3、4←5、6←7；第二轮 0←2、4←6；第三轮 0←4；然后反向广播三轮。

**代价。** 每步搬全量 $n$：

$$T_{\text{tree-AR}} = 2\lceil\log_2 p\rceil(\alpha + n\beta) + \lceil\log_2 p\rceil n\gamma$$

**优点**是步数只有 $O(\log p)$，$\alpha$ 项极小，且数据传输与归约计算可以在树的不同层上并行；因此**小消息下树形明显胜过环形**。**缺点**是每一轮只有一半左右的节点在发送、另一半在收，链路利用率上不去，$\beta$ 项带一个 $\log_2 p$ 因子。

**双二叉树**（double binary tree，NCCL 2.4 引入）修补了这个缺点。观察：一棵二叉树里内部节点约占一半、叶子约占一半，叶子只收不发（或只发不收），带宽被浪费。于是构造**两棵**二叉树，使得没有任何 rank 在两棵树里都是内部节点——换句话说在一棵树里当内部节点的，在另一棵树里当叶子。把数据对半分，一半走第一棵树、一半走第二棵树，于是除根之外每个 rank 都有两个父亲和两个孩子，收发同时进行，**既拿到满带宽，又保留对数延迟**，适合中小消息。这也是 NCCL 在中等规模、中等消息下的默认选择。

### 蝶形与递归二分倍增

这两个名字常被混用，但对应的其实是两个代价完全不同的算法，务必分清。

**递归倍增 / 蝶形（recursive doubling, butterfly）。** 共 $\log_2 p$ 轮；第 $j$ 轮每个 rank 与「编号第 $j$ 位取反」的那个伙伴交换**全量** $n$ 字节并本地归约。$\log_2 p$ 轮后所有 rank 都有全局和——不需要单独的广播阶段。代价：

$$T_{\text{rd-AR}} = \lceil\log_2 p\rceil(\alpha + n\beta + n\gamma)$$

步数与 $\alpha$ 项是三类算法里最小的（只有树形的一半），因此**极小消息下最优**；但每进程搬运 $n\log_2 p$ 字节、全组总量 $pn\log_2 p$，大消息下浪费严重。

**递归二分倍增（recursive halving-doubling，Rabenseifner 算法）。** 把上面那个算法改成「每轮交换的数据减半」：第 $j$ 轮（$j=0,\dots,\log_2 p -1$）与距离 $2^j$ 的伙伴交换 $n/2^{j+1}$ 字节——我只发你负责的那一半，你只发我负责的那一半——归约后各自的责任范围缩半。$\log_2 p$ 轮后得到 ReduceScatter 的结果，累计发送量 $\sum_j n/2^{j+1} = \frac{p-1}{p}n$。第二阶段按相反顺序递归倍增（每轮交换量翻倍），完成 AllGather。总代价：

$$T_{\text{rhd-AR}} = 2\lceil\log_2 p\rceil\alpha + \frac{p-1}{p}n(2\beta+\gamma)$$

对照环形的 $2(p-1)\alpha + \frac{p-1}{p}n(2\beta+\gamma)$：**$\beta$ 项完全相同（同样带宽最优），$\alpha$ 项从 $O(p)$ 降到 $O(\log p)$**。纸面上它全面优于环形。实践中环形仍然常用，原因有三：它要求 $p$ 是 2 的幂（否则要先把多余的 rank 归并进去，逻辑复杂且不均衡）；第 $j$ 轮的通信伙伴距离 $2^j$，在分层网络上意味着后面几轮要让**大块数据走最远的链路**，而环形每一跳都是最近邻；以及它对带宽非均匀的拓扑很敏感。

**存疑**：有课件把「二分倍增」列为「带宽效率适中、仅适合 1 MB 以下」。按上面的推导，Rabenseifner 的二分倍增与环形的 $\beta$ 项是一样的；那个评级更像是在描述**递归倍增（蝶形）**——它才是只换全量、只适合极小消息的那个。两个算法的图示也容易混淆（都画成「与距离 1、2、4 的邻居交换」），区别在于每步交换的是全量还是减半的量。读这类表格时建议直接看它给的通信量公式。

### 四类算法对照

记 $M$ 为每进程的数据量（元素数），$N$ 为进程数：

| 算法 | 步数 | 全组总通信量 | 每进程通信量 | $\alpha$ 项 | $\beta$ 项 | 适合 |
|---|---|---|---|---|---|---|
| 参数服务器 / 朴素根 | $O(1)$ 轮逻辑、$O(N)$ 带宽 | $2NM$ | 根 $2(N-1)M$，其余 $2M$ | 小 | 根上瓶颈 | 不建议 |
| 全互发（naive AllReduce） | 1 | $N(N-1)M$ | $(N-1)M$ | 最小 | 最差 | 不建议 |
| 树形（含双二叉树） | $2\log_2 N$ | $2NM$ | $2M\log_2 N$ 量级 | 低 | 中 | 小到中（经验上 16 MB 以下） |
| 蝶形 / 递归倍增 | $\log_2 N$ | $NM\log_2 N$ | $M\log_2 N$ | 最低 | 中 | 极小（经验上 1 MB 以下） |
| 环形 | $2(N-1)$ | $2NM$ | $2\frac{N-1}{N}M \approx 2M$ | 高 | 最优 | 大（经验上 64 MB 以上） |
| 递归二分倍增 | $2\log_2 N$ | $2NM$ | $2\frac{N-1}{N}M \approx 2M$ | 低 | 最优 | 大，且 $N$ 为 2 的幂 |

表中的消息大小阈值来自通信库的经验调优，不是理论值；真实的切换点由具体的 $\alpha$、$\beta$ 与拓扑决定，通信库在初始化时用自己的延迟/带宽模型算出来。可以用模型自己验证一下量级：在前面 $\alpha = 5\,\mu\text{s}$、$B = 450\ \text{GB/s}$、$p=8$ 的参数下，令环形与树形代价相等，$14\alpha + 1.75n\beta = 6\alpha + 6n\beta$，解得 $n \approx 1.9\,\alpha/\beta \approx 4\ \text{MB}$，与「十几 MB 以下用树」的经验阈值同量级。

### 分层全归约

真实集群的 $(\alpha, \beta)$ 极不均匀：机内 NVLink/NVSwitch 域的带宽可能是机间网络的十倍以上，延迟低一个量级。单一算法无法同时适配两种链路，于是把 All-Reduce 按层级拆开：

1. 机内 ReduceScatter（走 NVLink），每卡得到 $1/g$ 的归约结果（$g$ 为每机卡数）；
2. 机间对这 $n/g$ 字节做 All-Reduce（走 RDMA），只有 $m$ 个节点参与；
3. 机内 AllGather（走 NVLink），补全结果。

关键收益是**跨机字节数降为 $1/g$**：第 1 步已经把一台机器内 $g$ 份数据归约成 1 份。前面的算例里这把跨机传输从 27.6 GB 压到 3.1 GB。代价是多了两次机内集合通信和两次同步点，所以在小消息上分层未必划算——又回到 $\alpha$ 与 $\beta$ 的取舍。

同样的思路可以继续往下推：若交换机支持网内归约（NVSwitch 的 SHARP），第 1 步甚至可以不在 GPU 上做，而是让交换机在转发时直接把多份数据加起来，省掉一轮 GPU 收发（硬件机制见「GPU 架构与多卡系统」）。NCCL 里对应 `CollNet`/`NVLS` 系列算法。

### 生成树与流水化广播

广播（one-to-all broadcast）看起来是最简单的原语，但它的最优算法分析恰好把「生成树」和「流水化」这两个一般性手法讲得最透，而这两个手法几乎决定了所有集合通信算法的形状。

**模型假设。** 下面的分析假定：所有节点通过一个同质、全连接的网络通信；每个节点**单端口**（single-port），即任一时刻最多参与一次通信操作（取决于模型，可以是单向的发或收、双向的发且收、或同时向两个不同节点发和收）；两节点间传输 $n$ 字节的时间是 $\alpha + n\beta$。一「轮」（round）指每个节点最多发一条、收一条消息的时段。改变这些假设（例如换成网格、环面、超立方）会改变下面所有结论。

**两个下界。** $\alpha$ 项的下界是 $\lceil\log_2 p\rceil\alpha$：每一轮里，知道消息的节点数**最多翻倍**，所以至少要 $\lceil\log_2 p\rceil$ 轮，每轮至少 $\alpha$。$\beta$ 项的下界是 $n\beta$：只要 $p > 1$，消息必须至少离开根节点一次。

**最小生成树（MST）算法。** 把节点集合二分，根把 $x$ 发给不含根的那一半中的某个节点（它成为那一半的局部根），然后在两半里递归。展开后得到的是一棵**二项生成树**（binomial spanning tree）。总代价

$$T_{\text{MST}} = \lceil\log_2 p\rceil(\alpha + n\beta)$$

它**达到了 $\alpha$ 项的下界**，但 $\beta$ 项比下界高出一个 $\log_2 p$ 因子——因为同一份数据被完整转发了 $\log_2 p$ 次。（「最小生成树」这个名字其实是误称：在同质介质下所有广播树都是生成树且都「最小」。）

**流水化（pipelining）。** 大 $n$ 时要修的是 $\beta$ 项。把消息切成 $k$ 块、每块 $n/k$，让各块在树上**错开一拍地流动**。最简单的树是一条链（path）：第一块要 $p-1$ 轮才到最后一个节点，其余 $k-1$ 块紧随其后各占一轮，共 $k+p-2$ 轮，每轮 $\alpha + \beta n/k$：

$$T_{\text{pipe-path}} = (k+p-2)\left(\alpha + \beta\frac{n}{k}\right)$$

对 $k$ 求极值，$k^{*} = \sqrt{(p-2)\beta n/\alpha}$，代回得

$$T_{\text{pipe-path}} \ge (p-2)\alpha + 2\sqrt{(p-2)n\alpha\beta} + \beta n$$

注意最后一项：$\beta$ 项已经降到下界 $\beta n$，代价是 $\alpha$ 项退化成 $O(p)$，中间多了一个几何平均的交叉项。这是流水化的普遍形态——$\beta$ 最优、$\alpha$ 变差——也正是环形算法与树形算法差别的另一种表述。

**第三个下界与最优流水树。** 既然切成 $k$ 块，轮数的下界就不再是 $\lceil\log_2 p\rceil$，而是 $k - 1 + \lceil\log_2 p\rceil$：第一块至少要 $\lceil\log_2 p\rceil$ 轮才铺满，其余 $k-1$ 块至少各加一轮。于是

$$T \ge (k-1+\lceil\log_2 p\rceil)\left(\alpha + \beta\frac{n}{k}\right) \ \ge\ (\log_2 p - 1)\alpha + 2\sqrt{(\log_2 p -1)\alpha\beta n} + \beta n$$

最优块数 $k^{*} = \sqrt{(\log_2 p - 1)\beta n/\alpha}$。这个下界把两头的最优都拿到了：$\alpha$ 项 $O(\log p)$、$\beta$ 项 $\beta n$。

**哪些树能流水化。** 流水化只在**固定出度**的树上有效：

- 二叉树：代价约 $2(\log_2 p - 1)\alpha + 4\sqrt{(\log_2 p -1)n\alpha\beta} + 2\beta n$（$\beta$ 项是下界的两倍，因为父节点要依次给两个孩子发）；
- 斐波那契树（出度随深度按斐波那契数列安排）：约 $(\log_\Theta p - 1)\alpha + 2\sqrt{2(\log_\Theta p -1)n\alpha\beta} + 2\beta n$，其中 $\Theta = (\sqrt5+1)/2$ 是黄金比；
- 二项树、星形图这类**出度不固定**的树上流水化没有帮助：根的出度是 $\log_2 p$ 或 $p-1$，它会成为串行瓶颈，块再多也排不开。

**同时多树（simultaneous trees）。** 要真正达到 $k-1+\log_2 p$ 轮的下界，办法是同时用多棵互不冲突的树。在 $p = 2^d$ 个节点的 $d$ 维超立方上，存在 $d$ 棵**边不相交的生成二项树**（edge-disjoint spanning binomial trees, ESBT），全部以节点 0 为根；第 $j$ 棵树负责广播第 $j, j+d, j+2d, \dots$ 块。因为树的边两两不相交，$d$ 棵树可以完全并行而不争用链路，于是所有节点在每一轮都同时收发，既达到轮数下界又达到带宽下界。这个构造（Johnsson 与 Ho, 1989）是「用多棵树摊平带宽」这一思想的源头，NCCL 的双二叉树与多通道环本质上是同一招的工程化简化版。

把这些放回集合通信的全局：**生成树负责压 $\alpha$，流水化与多树负责压 $\beta$**；环形算法可以看成「一条链上的流水化」，双二叉树可以看成「两棵边尽量不相交的树」，分层算法可以看成「按链路代价分段选树」。$\beta$ 下界 $n\beta$ 与 $\alpha$ 下界 $\lceil\log_2 p\rceil\alpha$ 这两条线，划出了所有算法能达到的区域。顺便一提，在任意给定的图上求最小广播时间是 NP 难问题——所以真实通信库并不求最优解，而是在探测到的拓扑上做启发式搜索。

## 集合通信库与 NCCL

集合通信库（collective communication library）把上面这些算法封装成稳定接口，并负责探测硬件、选择算法与协议。**MPI** 是 HPC 领域的通用标准，定义了点对点与集合通信的完整接口（实现有 Open MPI、MVAPICH2、Intel MPI 等），集合语义在标准里建立在点对点之上，CPU 侧最成熟；**Gloo**（Meta）提供 barrier、broadcast、allreduce 等集合算法，面向 CPU 与 CPU-GPU 场景；**NCCL**（NVIDIA）与各家对口的 HCCL（昇腾）、RCCL（AMD）、CNCL（寒武纪）、oneCCL（Intel）、MSCCL、BCCL、ACCL、TCCL 等（合称 xCCL）面向加速器间通信，靠拓扑探测、路径搜索和针对特定架构调优的算法取胜：API 从 CPU 发起、核函数在加速器上执行，直接在设备显存之间搬运，并能聚合多张高速网卡的带宽。实践中的默认选择很简单——**GPU 训练用 NCCL，纯 CPU 用 Gloo**，PyTorch 的后端文档给出了完整决策树；点对点消息传递编程本身见「并发与并行编程」一节的「消息传递编程」。横向比较这些库时通常看五个维度：是否开源、是否基于其他库（多数 xCCL 直接复用 NCCL 的 API 甚至实现）、支持的算法（Ring、Tree、Mesh、Hybrid、PairWise、RHD 等）、支持的传输协议（PCIe、NVLink、HCCS、SHM、IB/RoCE、TCP/IP）、拓扑感知能力（仅机内 / 机内加机间 / 可模拟任意拓扑）与可观测性（`nccl-tests` 一类的性能测试、带宽统计、tracing 与 debug 开关）。

NCCL 的工作流分四段，看日志时按这个顺序读即可。**唯一标识与带外引导**：根进程生成一个 `UniqueId` 并通过带外（out-of-band，通常是 TCP 或文件系统）通道散给所有进程，各进程据此建立 bootstrap 连接，这是通信子初始化的起点。**拓扑探测与图搜索**：NCCL 先把 GPU、网卡、CPU（NUMA 节点）、PCI 交换机、NVLink/NVSwitch 的连接关系构建成一棵 XML 拓扑树——具体做法是按设备的 PCI 总线号（如 `0000:03:00.0`）和 sysfs 路径（`/sys/devices/pci0000:00/...`）逐层向上遍历 PCI 树，遇到 CPU 节点停止，然后把网卡挂进同一棵树；FlagCX 用更抽象的方式描述同一件事：五类设备（APU 加速器、CPU/NUMA 节点、PCI 交换机、NET 网卡、HBD 高带宽域即 NVSwitch）加五类链路（LINK_LOC 本地、LINK_PCI、LINK_SYS 跨 NUMA、LINK_CCI 缓存一致互连即 NVLink、LINK_NET 网络），用「设备 + 链路」双层抽象统一描述服务器，再拼成集群拓扑。有了拓扑就做**图搜索**：机内搜多条路径以最大化聚合带宽，机间把各节点的图连起来，并用延迟/带宽模型挑最佳算法与协议。搜索实现上区分**物理路径**与**通道**（channel），并采用两轮递归搜索：先用严格条件（例如要求全部走 NVLink、带宽不低于某值）搜一遍，搜不到就放宽条件再搜（「先降后升」），从而在保证可用的前提下尽量找到好解。**图连接与算子执行**：把搜到的路径通过中间 FIFO 缓冲区把 GPU 串起来，机内算子在 GPU 上运行、从对端与远端缓冲区收发并就地完成归约与拷贝，机间算子由 CPU 发起网络传输、走 TCP socket 或 IB/RoCE 并尽量启用 GDR（GPUDirect RDMA）。最终的**算法与协议**是一张二维选择：算法有 Ring、Tree、CollNetChain、CollNetDirect（交换机内归约 SHARP）、NVLS、NVLSTree（NVLink SHARP）、PAT 等，协议有 Simple、LL、LL128 三种（LL 即 low-latency，用更小的包和更轻的同步换低延迟，LL128 是 128 字节粒度的折中）；不是所有组合都支持——例如 AllReduce 可用 Ring/Tree/CollNetChain/CollNetDirect/NVLS/NVLSTree，AllGather 与 ReduceScatter 可用 Ring/CollNetDirect/NVLS/PAT，而 Broadcast、Reduce 与 SendRecv 的可选项少得多。`NCCL_DEBUG=INFO` 的日志会把探测到的拓扑、建立的通道数以及每个算子最终选中的「算法 + 协议」打印出来，这是定位通信性能问题的第一手材料。算法选择与拓扑强相关：NVIDIA GPU 常见的 CLOS（交换式）拓扑上环与树都容易构造，昇腾 NPU 的全互联（full-mesh）拓扑上则可以直接用 Mesh 类算法而不必绕环；TPU 的环面（torus）与 Dragonfly 又各有各的最优形态。共享数据中心网络里如何为多个并发作业选算法、避免互相挤占，是当前的研究方向（如 MCCS、Nixie 等工作）。

**跨芯片通信**是国产多元算力带来的新问题：不同厂商的加速器各有自己的通信库与运行时，NCCL 的世界里只有 NVIDIA GPU。FlagCX 的做法是把三件事分别抽象成适配器——`CCLAdaptor`（厂商原生通信库：NCCL、HCCL、IXCCL、CNCL、MCCL……）、`DeviceAdaptor`（厂商原生设备运行时：CUDA、CANN、MACA、CNRT……，含流/事件/内存/GDR 管理）、`TransportAdaptor`（网络传输：IB/RoCE、TCP/IP）——于是一套统一接口可以一键编译出支持八种以上芯片的版本，同构场景下因为直接转调原生库而几乎零额外开销。真正跨芯的难点在异构两端的显存互不可见：解决办法是**设备缓冲区 RDMA**，把数据在设备缓冲区里分块，经注册过的内存用 RDMA 连接两种芯片（已在 A800 与 MC550 之间实测）。算法层面则把跨芯集合通信拆成「簇内同构操作 + 簇间收发」：簇内用各自厂商的原生库做 ReduceScatter/AllGather 之类的同构操作，簇间走 RDMA 发送接收，并按单网卡、多网卡等情形选择不同的组合方式（FlagCX 列出了十一种异构算法）；工程上再让「前（簇内）—中（簇间）—后（簇内）」三个阶段流水重叠并均衡各网卡流量，以及用 $\alpha$-$\beta$ 模型结合拓扑和厂商实测时延预估耗时、自动选策略。

## 参考来源

- 智源 / FlagOS 开源课程《智能计算系统软硬件基础》：课时 31「通信原语」、课时 32「通信拓扑优化」、作业 10「通信优化与显存管理」；国际版 Module 04a/04b「Distributed Parallel Training and Communication」
- 智源 FlagOS 最佳实践（FlagCX）：《集合通信库》《拓扑感知通信优化》《FlagCX 跨芯通信技术原理》《FlagCX 跨芯通信案例讲解》
- 《AI 系统：原理与架构》（ZOMI 开源教程）第五部分「AI 框架核心技术」之 AI 集群章节：AI 集群架构、集群通信软硬件、分布式通信原语、分布式训练系统；以及「AI 芯片基础」中的并行计算原语概述、分布式并行框架介绍
- UC Berkeley *Scalable AI: Bridging Theory, Understanding, and Practice*（2026 春 Lecture 4 / 2026 秋 Lecture 5）「Parallelism Strategies: Scaling Transformers Across Many GPUs, Nodes, and Clusters」
- UC San Diego CSE 234 *Data Systems for Machine Learning*（2025 冬 2 月 13 日讲次、2026 春 6.2 与 5.12 讲次）集合通信回顾、$\alpha\beta$ 模型、最小生成树族与环族算法；以及编程作业 PA2（张量并行与数据并行通信）
- CMU 15-442 *Machine Learning Systems*（2026 春）Lecture 08「ML Parallelization, Part 1」、Lecture 11「Memory Optimization」，以及分布式训练作业（MPI + NumPy 实现数据并行与张量并行通信）
- MIT 6.5940 *TinyML and Efficient AI Computing*（2026 秋）Lecture 19「Distributed Training I」
- Stanford CS149 / CMU 15-418 *Parallel Computing*：Lecture 21/24「Parallel Deep Learning: Data Parallel Training」、Stanford CS149（2025 秋）Lecture 12「AI Datacenter Mapping」
- Hugging Face *The Ultra-Scale Playbook: Training LLMs on GPU Clusters*（附录 A0「Parallel Programming Crash Course」与数据并行章节）、Picotron 教程第一部分、nanotron 开发者文档
- 《智能计算系统》（AICS，2024 第二版）第五章「编程框架机理」；大模型研讨课第 9 讲「大模型系统软件」
- Thakur, Rabenseifner, Gropp, *Optimization of Collective Communication Operations in MPICH*；Rabenseifner, *Optimization of Collective Reduction Operations*；van de Geijn 与 Träff 在 *Encyclopedia of Parallel Computing* 中的 Collective Communication / Broadcast / Allgather / All-to-All 条目；Johnsson 与 Ho, *Optimum Broadcasting and Personalized Communication in Hypercubes*（以上均由上述课程指定为延伸阅读）
