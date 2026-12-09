# 集合通信

## 本小节讲什么

- 分布式训练的每一步都在搬数据
- 梯度求平均、激活拼接、专家 token 重路由
- 这些都不是「甲发给乙」，而是**一组进程的集体动作**
- 三个问题：
    - 有哪些原语？
    - 一次要多少时间？
    - 算法为什么长成那样？

## 与其他小节的分工

- 本节：通信的**语义与代价**
- 用到这些原语的并行策略 → 数据并行 / 张量并行 / 流水线并行 / 专家并行各小节
- 承载通信的硬件（NVLink、NVSwitch、GPUDirect）→「GPU 架构与多卡系统」
- 排队与有效带宽 →「性能分析与优化」

## 点对点通信：两种接口

- **双边**（two-sided）：两边都要调用
    - `MPI_Send` / `MPI_Recv`
    - `ncclSend` / `ncclRecv`
    - `dist.send` / `dist.recv`
- **单边**（one-sided）：只有发起方调用
    - `Put` 写进对端内存、`Get` 从对端取
    - 硬件基础是 RDMA 的 `WRITE` / `READ`

## 阻塞与非阻塞

- 阻塞：搬完才返回，直观但让计算核停下来等
- 非阻塞：立刻返回句柄，需要时再 `wait()`

```python
if rank == 0:
    req = dist.isend(x, dst=1)   # 立刻返回
    ...                          # 继续计算
    req.wait()
elif rank == 1:
    dist.irecv(x, src=0).wait()
```

- 分布式训练几乎只用非阻塞：重叠是性能命门

## 集合通信

- 一组进程共同参与、有固定语义的操作
- 原则上能用点对点拼出来（MPI 标准就这么定义）
- 但真正的库不那样实现：
    - 按拓扑挑算法
    - 按链路带宽切块
    - 把归约塞进搬运流水线
- 手写版本可能慢一个数量级

## 两个必须记住的坑

- **全员参与、调用顺序必须一致**
    - 否则不同进程配对到不同操作上，互相死等
- **不容错**
    - 任何一个进程挂掉或迟到，整组卡住
- 容错与弹性训练见「训练框架、容错与运维」

## 进程组（process group）

- MPI 里叫 communicator，通信子
- 定义「这一组是谁」与组内局部编号 rank
- 初始化拿到 `rank` 与 `world_size`，默认有一个全局组
- 子组才是重点：
    - `MPI_Comm_split`（按 color 切）
    - `dist.new_group(ranks=[...])`

## 为什么需要子组

8 卡，$N_{tp}=2$、$N_{pp}=2$、$N_{dp}=2$，按「张量并行最内层」铺：

$$r = d\cdot(N_{pp}N_{tp}) + p\cdot N_{tp} + t$$

| 组 | 判据 | 结果 |
|---|---|---|
| 张量并行 | 固定 $d,p$ | {0,1} {2,3} {4,5} {6,7} |
| 流水线并行 | 固定 $d,t$ | {0,2} {1,3} {4,6} {5,7} |
| 数据并行 | 固定 $p,t$ | {0,4} {1,5} {2,6} {3,7} |

## 编号到设备的映射为什么关键

- 张量并行组：每层都通信 → 最热，要关在同一机的 NVLink 域
- 数据并行组：每步一次、可重叠 → 可以跨机
- 框架一般封装成「进程组管理器」
    - 保存三维坐标 ↔ 全局编号的双向查询
- 第一条设计原则：**把热通信关在尽可能小的组里**

## 原语清单（一）

| 原语 | 语义 | 参与方 |
|---|---|---|
| Broadcast | 根的缓冲区复制到所有进程 | 一对多 |
| Scatter | 根的缓冲区切 $p$ 段，第 $i$ 段给进程 $i$ | 一对多 |
| Gather | Scatter 的逆，各进程数据汇到根 | 多对一 |
| Reduce | 逐元素归约，结果只在根 | 多对一 |

## 原语清单（二）

| 原语 | 语义 | 参与方 |
|---|---|---|
| AllGather | Gather 后分发给所有进程 | 多对多 |
| ReduceScatter | 归约后按编号切块分给各进程 | 多对多 |
| AllReduce | 归约，结果在每个进程 | 多对多 |
| AllToAll | $i$ 的第 $j$ 块发给 $j$ | 多对多 |
| Barrier | 到齐才放行，不传数据 | 同步 |

## 两种分类

- 按参与方：一对多 / 多对一 / 多对多
- 按语义（更贴近实现）：
    - **归约类**：Reduce、AllReduce、ReduceScatter — 搬运路径上要插计算
    - **搬运类**：Broadcast、Scatter、Gather、AllGather、AllToAll
    - **同步类**：Barrier、signal/wait
- 只有归约类的代价模型里有「每元素归约开销」

## 归约运算符

- `SUM`、`PROD`、`MIN`、`MAX`
- 逻辑 `LAND` / `LOR` / `LXOR`
- NCCL 还有 `AVG`（求和除以 $p$，求梯度均值最常用）
- 注意**浮点不可结合**：
    - 加法顺序随算法、进程数、分块策略变
    - 结果在末位比特上波动
    - 「换个后端就复现不出来」的常见原因

## 三条实用细节

- **接收端要预先分配容器**：Gather/AllGather 输出大 $p$ 倍，库不替你分配
- **输出按 rank 编号排序**：AllGather 第 $i$ 块必来自 rank $i$ → 对设备映射敏感
- **Barrier 的代价是最慢的那个**：睡 0/1/2 秒，三个都在约 2 秒后通过
    - 整组被拖到落后者（straggler）速度
    - 随手加 barrier 是常见的性能自残

## 分解关系

$$\text{AllGather} = \text{Gather} + \text{Broadcast}$$

$$\text{ReduceScatter} = \text{Reduce} + \text{Scatter}$$

$$\text{AllReduce} = \text{Reduce} + \text{Broadcast}$$

$$\text{AllReduce} = \text{ReduceScatter} + \text{AllGather}$$

反向也成立：$\text{Broadcast} = \text{Scatter} + \text{AllGather}$

## 最重要的那一个

$$\text{AllReduce} = \text{ReduceScatter} + \text{AllGather}$$

- 完全避开「根进程」
- 每个进程只负责归约 $1/p$ 的数据，再互相补全
- 没有带宽瓶颈点，每进程收发量只有朴素做法的零头
- 也解释了 ZeRO/FSDP 为什么「不额外花通信」
    - AllGather（前向）+ ReduceScatter（反向）各约 $n$
    - 正好等于一次 AllReduce 的 $2n$

## 数值例子：4 进程

rank $i$ 的第 $j$ 个元素是 $10i+j$：

| | 槽0 | 槽1 | 槽2 | 槽3 |
|---|---|---|---|---|
| rank 0 | 0 | 1 | 2 | 3 |
| rank 1 | 10 | 11 | 12 | 13 |
| rank 2 | 20 | 21 | 22 | 23 |
| rank 3 | 30 | 31 | 32 | 33 |

- `ReduceScatter(SUM)` → rank 0 得 `[60]`、1 得 `[64]`、2 得 `[68]`、3 得 `[72]`
- 再 `AllGather` → 人人 `[60,64,68,72]` = `AllReduce(SUM)`

## AllToAll 是例外

- 不能由其他原语便宜地拼出来
- 本质是一次分布式**转置**
- 总传输量 $p(p-1)n$，而且这些流同时在网络里跑
- 极易打满交换机
- MoE 的 token 分发 / 回收正是两次 AllToAll
    - 这是专家并行对网络最苛刻的原因

## 代价模型：$\alpha$ 加 $\beta$

$$T(n) = \alpha + n\beta$$

- $\alpha$：启动开销（核启动、驱动、路由建立、同步握手），与大小无关
- $\beta = 1/B$：每字节传输时间，由路径上**最慢那一段**决定
- 归约类再加 $n\gamma$（每字节归约计算）
    - GPU 上 $\gamma \ll \beta$，多数分析省掉
    - 但在 NVLink 域内开始可见

## 两个区间

- **小消息** $n \ll \alpha/\beta$：$\alpha$ 主导，时间几乎与数据量无关
    - 对策：减少**消息个数**（融合、打包、换步数少的算法）
- **大消息** $n \gg \alpha/\beta$：$n\beta$ 主导
    - 对策：减少每进程**搬运字节数**，摊到所有链路

## 分界点值得算一次

- 机内 NVLink：$\alpha\approx5\,\mu s$、$B\approx450$ GB/s → $n^{*}\approx 2.25$ MB
- 跨机 400 Gbps：$\alpha\approx10\,\mu s$、$B=50$ GB/s → $n^{*}\approx 0.5$ MB
- 几 MB 以下的集合通信基本都在 $\alpha$ 区间里
- 解码时张量并行 All-Reduce：隐藏维 8192、BF16、1 个 token → $n=16$ KB
    - 比分界点小两个数量级
    - 「通信时间不随模型变大，却怎么都压不下去」

## 各原语代价（生成树族，小消息）

| 原语 | 代价 |
|---|---|
| Broadcast | $\lceil\log_2 p\rceil(\alpha+n\beta)$ |
| Reduce | $\lceil\log_2 p\rceil(\alpha+n\beta+n\gamma)$ |
| Scatter / Gather | $\lceil\log_2 p\rceil\alpha + \frac{p-1}{p}n\beta$ |
| AllGather | $2\lceil\log_2 p\rceil\alpha+\lceil\log_2 p\rceil n\beta+\frac{p-1}{p}n\beta$ |
| AllReduce | $2\lceil\log_2 p\rceil\alpha+\lceil\log_2 p\rceil n(2\beta+\gamma)$ |

## 各原语代价（环族，大消息）

| 原语 | 代价 |
|---|---|
| AllGather | $(p-1)\alpha + \frac{p-1}{p}n\beta$ |
| ReduceScatter | $(p-1)\alpha + \frac{p-1}{p}n(\beta+\gamma)$ |
| AllReduce | $2(p-1)\alpha + \frac{p-1}{p}n(2\beta+\gamma)$ |

- $\frac{p-1}{p}n$ 是 AllGather 的**下界**：每进程至少要收到别人那 $\frac{p-1}{p}$ 份
- 环族达到下界 → 带宽最优

## 怎么读这两张表

- 看 **$\alpha$ 项系数** = 步数
- 看 **$\beta$ 项系数** = 每进程搬运量
- 生成树族：$O(\log p)$ 步，但每步搬全量 → $\beta$ 项带 $\log_2 p$ 因子
- 环族：$O(p)$ 步，但每步只搬 $n/p$ → $\beta$ 项收敛到常数 $2n$
- 注意约定：有的资料写 $n\beta$，有的写 $n/\beta$，看 $\beta$ 在分子还是分母

## 估算例子：情形一（单机 8 卡）

70 亿参数、BF16 → $n = 14$ GB；$B=450$ GB/s、$\alpha=5\,\mu s$

$$T = 2\cdot7\cdot5\,\mu s + \tfrac{7}{8}\cdot14\,\text{GB}\cdot2\cdot2.2\,\text{ps/B}$$

$$\approx 70\,\mu s + 54.4\ \text{ms} \approx 54.5\ \text{ms}$$

- $\alpha$ 项占 0.13%，完全是带宽问题
- 每卡实际收发 $2\cdot\frac78\cdot14 \approx 24.5$ GB

## 估算例子：情形二（64 卡，扁平环）

- 8 机 × 8 卡，机间每 GPU 400 Gbps（50 GB/s）
- 不管拓扑直接拉一个 64 rank 的大环 → 8 次跨机
- 环上每跳流量相同，所以机间链路要承担

$$2\cdot\tfrac{63}{64}\cdot 14\ \text{GB} \approx 27.6\ \text{GB}$$

- 在 50 GB/s 上约 **552 ms**
- 比单机 8 卡慢十倍，而卡多了八倍

## 估算例子：情形二（64 卡，分层）

机内 ReduceScatter → 机间 All-Reduce($n/8$) → 机内 AllGather

- 机内 RS：$\frac78\cdot14$ GB × 2.2 ps/B ≈ 27 ms；AG 同样 27 ms
- 机间 AR（8 节点 × 1.75 GB）：$2\cdot\frac78\cdot1.75$ GB × 20 ps/B ≈ 61 ms
- 合计约 **115 ms**，扁平环的五分之一
- 机间字节从 27.6 GB 降到 3.1 GB

## 给估算打三个折扣

- 真实 NCCL 跑**多通道**，能用上一台机的全部网卡 → 扁平环被夸大了
    - 但分层仍赢：它减少的是跨机**总字节数**
- 模型假设带宽独享；共享集群里要按**有效带宽**算
- $\alpha$ 在大消息下可忽略，但 FSDP「每层一次」时消息数乘上去，$\alpha$ 重新当主角

## 算法带宽 vs 总线带宽

- **算法带宽** $= n/T$
- **总线带宽**：按链路上实际搬的量折算
    - AllReduce：$\frac{n}{T}\cdot\frac{2(p-1)}{p}$
    - AllGather / ReduceScatter：$\frac{n}{T}\cdot\frac{p-1}{p}$
- 总线带宽应随 $p$ 基本不变并逼近硬件带宽 → 判断「跑满没」用它
- 算法带宽随 $p$ 下降，拿它比硬件峰值只会得出错误结论
- `nccl-tests` 同时报这两个数

## 分桶（bucketization）

- 一个 transformer 有成百上千个参数张量
- 每个梯度单独 All-Reduce → 付成百上千次 $\alpha$，还跑不满链路
- DDP：按反向到达顺序塞进固定大小的桶（典型 25 MB），桶满即发
- 桶大小是取舍：
    - 太小 → $\alpha$ 摊不开
    - 太大 → 第一个桶等太久，可重叠的时间变短

## 重叠（overlap）

- 反向传播天然给出流水线：最后一层梯度先出来，可立刻归约

$$T_{\text{step}} \approx T_{\text{fwd}} + \max(T_{\text{bwd}}, T_{\text{AR}}) + T_{\text{opt}}$$

- $T_{\text{AR}} \ll T_{\text{bwd}}$ → 通信「免费」，扩展接近线性
- $T_{\text{AR}}$ 追上 $T_{\text{bwd}}$ → 加速比立刻塌
- 解码是严格串行的，通信无处可藏

## 诊断法则与冷热路径

- 训练里看到通信时间：先问「为什么没重叠」
- 解码里看到通信时间：先问「能不能去掉」
- **热路径**（每层一次、在关键路径）：TP 集合通信、EP 的 AllToAll、CP 的注意力交换 → 留在 NVLink 域
- **冷路径**（每步一次或更少、可重叠）：DP 梯度同步、检查点 I/O → 跨机即可

## 各并行维度的通信落点

| 维度 | 主要通信 | 频率 | 建议放置 |
|---|---|---|---|
| DP / ZeRO / FSDP | AllReduce 或 RS+AG | 每步（FSDP 每层） | 可跨机 |
| TP | AllReduce 或 RS+AG | 每层数次 | 机内 |
| PP | SendRecv | 每微批每边界 | 可跨机 |
| CP / SP | AllGather / 环形 SendRecv | 每层一次 | 优先机内 |
| EP | AllToAll ×2 | 每 MoE 层 | 机内 |

## 朴素实现为什么不行

所有进程发给 rank 0，累加后发回：

- 总传输量 $2(p-1)n$，全压在 rank 0 的链路上
- rank 0 的带宽和算力是瓶颈，时间随 $p$ **线性**增长
- rank 1..$p-1$ 的链路和计算单元大部分时间闲着
- 完全不考虑拓扑
- 参数服务器就是它的工程化版本 → 被 All-Reduce 取代的直接原因

## 修正方向只有一个

**把传输量和归约计算摊到所有进程、所有链路上**

- 树形
- 环形
- 递归二分倍增
- 以及把它们组合起来的分层算法

## 环形全归约：构造

- $p$ 个进程排成逻辑环，只和前驱 / 后继通信
- 每进程的 $n$ 字节切成 $p$ 片，每片 $n/p$
- **阶段一 ReduceScatter，$p-1$ 步**
    - 每步每进程同时：发一片、收一片、累加一片
    - 所有链路、所有归约单元始终满载
- **阶段二 AllGather，$p-1$ 步**
    - 不再加法，只把完整分片沿环传一圈

## 环形第一阶段走一遍（4 进程）

格子写「该槽累加了哪些 rank 的贡献」：

| 步 | rank 0 | rank 1 | rank 2 | rank 3 |
|---|---|---|---|---|
| 初始 | 各槽{0} | 各槽{1} | 各槽{2} | 各槽{3} |
| 1 | 槽3:{3,0} | 槽0:{0,1} | 槽1:{1,2} | 槽2:{2,3} |
| 2 | 槽2:{2,3,0} | 槽3:{3,0,1} | 槽0:{0,1,2} | 槽1:{1,2,3} |
| 3 | 槽1:{全} | 槽2:{全} | 槽3:{全} | 槽0:{全} |

三步后每进程各持一个完整归约的槽 = ReduceScatter

## 环形代价

$$T_{\text{ring-AR}} = 2(p-1)\alpha + \frac{p-1}{p}n(2\beta+\gamma)$$

- 每进程收发 $2\frac{p-1}{p}n \to 2n$，**与 $p$ 无关**
    - 加卡不增加每卡通信量 → 被广泛采用的根本原因
- 达到 All-Reduce 带宽下界
- 代价：$\alpha$ 项随 $p$ 线性增长
    - $p=256$ → 510 次串行握手，小消息下这就是全部耗时

## 一个术语陷阱

- 有的课件写「环形 All-Reduce 延迟最优」
- 那里的「延迟」= 忽略 $\alpha$ 后的**总耗时**
    - 环每步搬 $n/p$ → 总耗时 $\propto 2n$
    - 树每步搬 $n$ → 总耗时 $\propto 2n\log_2 p$
- 在 $\alpha$-$\beta$ 的标准术语里，「延迟项」指 $\alpha$ 的系数，环**最差**
- 两种说法不矛盾，看清上下文

## 环怎么嵌到真实拓扑上

- 逻辑环要映射到物理链路，**每一跳都得是直连高速链路**
- 环上所有跳流量相同 → 一跳慢则全环慢
- 8 卡 V100 混合立方网格（每卡 6 条 NVLink）：
    - 按编号排的 1-2-3-4-5-6-7-8-1 有若干相邻对无直连 NVLink
    - 那些跳退回 PCIe，聚合带宽被拉到 PCIe 量级
    - 换成 1-4-6-3-5-8-2-7-1 这样的哈密顿回路，每跳都走 NVLink
- 真实库自动做：NCCL 探测拓扑并搜环，还同时建多个通道

## 自己写一遍（MPI `Sendrecv`）

```python
left, right = (rank-1) % p, (rank+1) % p
chunks = numpy.array_split(buf, p)
for k in range(p - 1):                     # reduce-scatter
    si, ri = (rank-k) % p, (rank-k-1) % p
    recv = numpy.empty_like(chunks[ri])
    comm.Sendrecv(chunks[si], dest=right,
                  recvbuf=recv, source=left)
    chunks[ri] += recv
for k in range(p - 1):                     # all-gather
    si, ri = (rank-k+1) % p, (rank-k) % p
    comm.Sendrecv(chunks[si], dest=right,
                  recvbuf=chunks[ri], source=left)
```

## 和库版本比一比

- 小消息：库明显快（它换了算法）
- 大消息：差距缩小（都受 $\beta$ 限制）
- 剩下的差距来自分块粒度、流水化与多通道
- CMU 15-442 与 UCSD CSE 234 的作业都以此为起点

## 树形全归约

- 以某 rank 为根建树
- 阶段一自底向上归约 $\lceil\log_2 p\rceil$ 轮
    - 8 进程：0←1、2←3、4←5、6←7 → 0←2、4←6 → 0←4
- 阶段二自顶向下广播，同样 $\lceil\log_2 p\rceil$ 轮

$$T_{\text{tree-AR}} = 2\lceil\log_2 p\rceil(\alpha+n\beta) + \lceil\log_2 p\rceil n\gamma$$

## 树形的优缺点

- 优点
    - 步数只有 $O(\log p)$，$\alpha$ 项极小
    - 传输与归约可在树的不同层上并行
    - **小消息下明显胜过环形**
- 缺点
    - 每轮只有约一半节点在发、一半在收
    - 链路利用率上不去，$\beta$ 项带 $\log_2 p$ 因子

## 双二叉树（NCCL 2.4）

- 观察：二叉树里内部节点约一半、叶子约一半，叶子浪费带宽
- 构造**两棵**二叉树，使没有任何 rank 在两棵里都是内部节点
    - 在一棵里当内部节点的，在另一棵里当叶子
- 数据对半分，一半走一棵树
- 除根外每个 rank 都有两个父亲、两个孩子 → 收发同时
- **满带宽 + 对数延迟**，适合中小消息

## 蝶形 / 递归倍增

- $\log_2 p$ 轮；第 $j$ 轮与「编号第 $j$ 位取反」的伙伴交换**全量** $n$ 并归约
- 不需要单独的广播阶段

$$T_{\text{rd-AR}} = \lceil\log_2 p\rceil(\alpha + n\beta + n\gamma)$$

- 步数最少（树形的一半）→ **极小消息下最优**
- 每进程搬 $n\log_2 p$、全组 $pn\log_2 p$ → 大消息浪费严重

## 递归二分倍增（Rabenseifner）

- 把上面改成「每轮交换的数据减半」
- 第 $j$ 轮与距离 $2^j$ 的伙伴交换 $n/2^{j+1}$ 字节
    - 我只发你负责的那一半，你只发我负责的那一半
- 累计发送 $\sum_j n/2^{j+1} = \frac{p-1}{p}n$ → 得到 ReduceScatter
- 第二阶段反序递归倍增，完成 AllGather

$$T_{\text{rhd-AR}} = 2\lceil\log_2 p\rceil\alpha + \frac{p-1}{p}n(2\beta+\gamma)$$

## 纸面最优，为什么环形还在用

对照环形 $2(p-1)\alpha + \frac{p-1}{p}n(2\beta+\gamma)$：

- $\beta$ 项**完全相同**（同样带宽最优）
- $\alpha$ 项从 $O(p)$ 降到 $O(\log p)$

但是：

- 要求 $p$ 是 2 的幂，否则逻辑复杂且不均衡
- 第 $j$ 轮伙伴距离 $2^j$ → 分层网络上大块数据走最远链路
- 对带宽非均匀的拓扑很敏感

## 存疑：两个「倍增」别混

- 有课件把「二分倍增」列为「带宽效率适中、仅适合 1 MB 以下」
- 按推导，Rabenseifner 的 $\beta$ 项与环形相同
- 那个评级更像在描述**递归倍增（蝶形）**——才是只换全量的那个
- 两者图示都画成「与距离 1、2、4 的邻居交换」，极易混
- 读这类表格建议直接看它给的**通信量公式**

## 四类算法对照

$M$ 每进程数据量、$N$ 进程数：

| 算法 | 步数 | 每进程量 | $\alpha$ | $\beta$ | 适合 |
|---|---|---|---|---|---|
| 朴素根 / 参数服务器 | — | 根 $2(N{-}1)M$ | 小 | 根瓶颈 | 不建议 |
| 全互发 | 1 | $(N{-}1)M$ | 最小 | 最差 | 不建议 |
| 树 / 双二叉树 | $2\log_2 N$ | $\sim M\log_2 N$ | 低 | 中 | 中小 |
| 蝶形 | $\log_2 N$ | $M\log_2 N$ | 最低 | 中 | 极小 |
| 环 | $2(N{-}1)$ | $\approx 2M$ | 高 | 最优 | 大 |
| 二分倍增 | $2\log_2 N$ | $\approx 2M$ | 低 | 最优 | 大，$N=2^k$ |

## 经验阈值与自己验证

- 库里常见的切换点：环 > 64 MB、树 < 16 MB、蝶形 < 1 MB
- 这些是**经验调优值**，不是理论值
- 真实切换点由 $\alpha$、$\beta$ 与拓扑决定，库在初始化时用自己的模型算
- 用模型验证量级（$\alpha=5\,\mu s$、$B=450$ GB/s、$p=8$）：

$$14\alpha + 1.75n\beta = 6\alpha + 6n\beta \ \Rightarrow\ n \approx 1.9\,\alpha/\beta \approx 4\ \text{MB}$$

## 分层全归约

真实集群的 $(\alpha,\beta)$ 极不均匀，单一算法无法兼顾：

1. 机内 ReduceScatter（NVLink）→ 每卡得 $1/g$ 的结果
2. 机间对 $n/g$ 字节做 All-Reduce（RDMA）
3. 机内 AllGather（NVLink）

- 关键收益：**跨机字节数降为 $1/g$**
- 代价：多两次机内通信和两次同步点 → 小消息未必划算

## 再往下一层：网内归约

- 若交换机支持归约（NVSwitch 的 SHARP）
- 第 1 步可以不在 GPU 上做：交换机转发时直接把多份数据加起来
- 省掉一轮 GPU 收发
- NCCL 里对应 `CollNet` / `NVLS` 系列算法
- 硬件机制见「GPU 架构与多卡系统」

## 广播：为什么单独拿出来分析

- 看起来最简单的原语
- 但它把「生成树」与「流水化」这两个一般性手法讲得最透
- 这两个手法几乎决定了所有集合通信算法的形状

## 广播的模型假设

- 同质、全连接网络
- 每节点**单端口**：任一时刻最多参与一次通信操作
    - 单向发或收 / 双向发且收 / 同时向两个不同节点发和收
- 两节点间传 $n$ 字节耗时 $\alpha + n\beta$
- 一「轮」= 每节点最多发一条、收一条消息的时段
- 换成网格、环面、超立方，下面所有结论都会变

## 两个下界

- $\alpha$ 项：$\lceil\log_2 p\rceil\alpha$
    - 每轮知道消息的节点数**最多翻倍**
    - 所以至少 $\lceil\log_2 p\rceil$ 轮，每轮至少 $\alpha$
- $\beta$ 项：$n\beta$
    - 只要 $p>1$，消息必须至少离开根节点一次

## 最小生成树（MST）算法

- 节点集合二分
- 根把 $x$ 发给不含根的那半中的某节点（它成为局部根）
- 在两半里递归 → 展开是一棵**二项生成树**

$$T_{\text{MST}} = \lceil\log_2 p\rceil(\alpha + n\beta)$$

- **达到 $\alpha$ 下界**
- 但 $\beta$ 项比下界高一个 $\log_2 p$ 因子（同份数据被完整转发 $\log_2 p$ 次）
- 名字是误称：同质介质下所有广播树都是生成树

## 流水化：以链为例

- 消息切 $k$ 块、每块 $n/k$，各块错开一拍流动
- 链上：第一块要 $p-1$ 轮，其余 $k-1$ 块各占一轮

$$T = (k+p-2)\left(\alpha + \beta\tfrac{n}{k}\right)$$

$$k^{*}=\sqrt{(p-2)\beta n/\alpha} \ \Rightarrow\ T \ge (p-2)\alpha + 2\sqrt{(p-2)n\alpha\beta} + \beta n$$

- $\beta$ 项降到下界 $\beta n$，代价是 $\alpha$ 项退化成 $O(p)$
- 这正是环形与树形差别的另一种表述

## 第三个下界

切成 $k$ 块后，轮数下界不再是 $\lceil\log_2 p\rceil$ 而是 $k-1+\lceil\log_2 p\rceil$：

$$T \ge (k-1+\lceil\log_2 p\rceil)\left(\alpha+\beta\tfrac{n}{k}\right)$$

$$\ge (\log_2 p - 1)\alpha + 2\sqrt{(\log_2 p -1)\alpha\beta n} + \beta n$$

- 最优块数 $k^{*}=\sqrt{(\log_2 p -1)\beta n/\alpha}$
- 两头最优都拿到：$\alpha$ 项 $O(\log p)$、$\beta$ 项 $\beta n$

## 哪些树能流水化

- 只在**固定出度**的树上有效
- 二叉树：$2(\log_2 p -1)\alpha + 4\sqrt{(\log_2 p -1)n\alpha\beta} + 2\beta n$
    - $\beta$ 项是下界两倍：父节点要依次给两个孩子发
- 斐波那契树：$(\log_\Theta p -1)\alpha + 2\sqrt{2(\log_\Theta p -1)n\alpha\beta} + 2\beta n$，$\Theta=(\sqrt5+1)/2$
- 二项树、星形图（出度不固定）上流水化**没有帮助**
    - 根的出度是 $\log_2 p$ 或 $p-1$，成为串行瓶颈

## 同时多树（ESBT）

- 要真正达到 $k-1+\log_2 p$ 轮，得同时用多棵互不冲突的树
- $p=2^d$ 的 $d$ 维超立方上，存在 $d$ 棵**边不相交的生成二项树**
    - 全部以节点 0 为根
    - 第 $j$ 棵负责广播第 $j, j+d, j+2d, \dots$ 块
- 边两两不相交 → $d$ 棵树完全并行、不争链路
- 所有节点每轮都在收发 → 同时达到轮数下界与带宽下界
- NCCL 的双二叉树与多通道环是同一招的工程化简化

## 把这些放回全局

- **生成树压 $\alpha$，流水化与多树压 $\beta$**
- 环形 = 一条链上的流水化
- 双二叉树 = 两棵边尽量不相交的树
- 分层算法 = 按链路代价分段选树
- $\beta$ 下界 $n\beta$ 与 $\alpha$ 下界 $\lceil\log_2 p\rceil\alpha$ 划出所有算法的可达区域
- 任意给定图上求最小广播时间是 NP 难 → 真实库只做启发式搜索

## 集合通信库有哪些

- **MPI**：HPC 通用标准，集合语义建立在点对点之上（Open MPI / MVAPICH2 / Intel MPI）
- **Gloo**（Meta）：barrier / broadcast / allreduce，面向 CPU 与 CPU-GPU
- **NCCL** 与各家 xCCL：HCCL（昇腾）、RCCL（AMD）、CNCL（寒武纪）、oneCCL（Intel）、MSCCL、BCCL、ACCL、TCCL
    - API 从 CPU 发起、核函数在加速器上执行，直接在设备显存间搬
    - 能聚合多张高速网卡的带宽
- 实践默认：**GPU 用 NCCL，纯 CPU 用 Gloo**
- 横向比较看五个维度：开源、算法、传输协议、拓扑感知、可观测性

## NCCL 工作流（看日志按这个顺序读）

1. **UniqueId 与带外引导**：根进程生成 `UniqueId`，经 TCP / 文件系统散给各进程
2. **拓扑探测**：按 PCI 总线号与 sysfs 路径向上遍历 PCI 树，构建 XML 拓扑，再挂入网卡
3. **图搜索**：机内搜多路径最大化聚合带宽；机间连图；用延迟/带宽模型选算法与协议
    - 区分物理路径与通道，两轮递归搜索（先严后宽）
4. **图连接与算子执行**：中间 FIFO 串起 GPU；机间由 CPU 发起 TCP/IB/RoCE 传输并尽量用 GDR

## 算法与协议是一张二维选择

- 算法：Ring、Tree、CollNetChain、CollNetDirect（SHARP）、NVLS、NVLSTree、PAT
- 协议：Simple、LL（low-latency）、LL128
- 不是所有组合都支持：
    - AllReduce：Ring / Tree / CollNetChain / CollNetDirect / NVLS / NVLSTree
    - AllGather、ReduceScatter：Ring / CollNetDirect / NVLS / PAT
    - Broadcast、Reduce、SendRecv 可选项少得多
- `NCCL_DEBUG=INFO` 打印拓扑、通道数与每个算子选中的「算法 + 协议」
- 选择与拓扑强相关：GPU 的 CLOS、昇腾的全互联、TPU 的环面、Dragonfly 各有最优形态

## 跨芯片通信

- 问题：各厂商加速器各有通信库与运行时，NCCL 只认 NVIDIA
- FlagCX 把三件事分别抽象成适配器：
    - `CCLAdaptor`（NCCL / HCCL / CNCL / MCCL…）
    - `DeviceAdaptor`（CUDA / CANN / MACA…，含流、事件、内存、GDR）
    - `TransportAdaptor`（IB/RoCE、TCP/IP）
- 一套接口一键编译出 8+ 种芯片支持，同构场景几乎零额外开销
- 难点：异构两端显存互不可见 → **设备缓冲区 RDMA**（分块 + 注册内存 + RDMA）
- 算法拆成「簇内同构操作 + 簇间收发」，三阶段流水重叠、均衡网卡流量
- 用 $\alpha$-$\beta$ 模型结合拓扑与厂商实测时延自动选策略

## 本小节要记住的

- 集合通信是**一组进程**的操作；进程组决定了谁和谁通信、代价有多大
- $\text{AllReduce} = \text{ReduceScatter} + \text{AllGather}$ 是最重要的恒等式
- $T = \alpha + n\beta$：小消息减**消息数**，大消息减**字节数**
- 树压 $\alpha$、环压 $\beta$、分层按链路代价分段
- 热通信关进最小的域；训练靠重叠，解码只能靠消掉
