# 拜占庭容错与区块链

在第 4.3.3 节与第 4.3.4 节中，我们在单一机构受控机房的信任边界内建立了确定性状态机复制理论，依托 $N \ge 2f + 1$ 多数派交集使 Paxos 与 Raft 容忍至多 $f$ 台服务器停机或网络分区；在第 4.3.9 节中，我们将视野拓展至跨越不同管理域的开放对等网络，分析了流言传播与攻击者伪造海量虚拟身份实施的女巫攻击（Sybil Attack）。一旦分布式系统跨越单一机构的行政信任边界，无论是多家金融机构联合维护的清算账本，还是公网之上任何主机皆可自由出入的去中心化货币与计算平台，崩溃恢复假设便不再成立。硬件静默位翻转、软件内核缺陷乃至被入侵或怀有恶意的参与方，都可能故意违背协议，向不同同伴发送彼此矛盾的提案与选票。如何在存在任意恶意篡改与双面欺骗的封闭许可集群中维持确定性状态机安全收敛，又如何在缺乏中心化准入审批的开放对等网中抵御女巫攻击并运行通用可编程状态机，构成了本小节探讨的核心问题。

本小节预先确立三点讨论约定。第一，参与共识投票或区块核验的服务器统称为副本节点或验证节点，抗碰撞密码学哈希（如 `SHA-256`）、消息认证码（MAC）、公钥数字签名与零知识证明均衔接第 9.1.4 节，崩溃容错状态机复制与开放对等流言网络分别衔接第 4.3.3 节、第 4.3.4 节与第 4.3.9 节；第二，成员集合预先固定且身份经公钥基础设施认证的系统称为许可制（Permissioned）系统，允许任意节点无需审批自由进出的系统称为无许可制（Permissionless）系统；第三，配套仓库 `code/bft_blockchain.py` 用纯 Python 标准库提供了拜占庭法定人数交集核验、PBFT 三阶段双面发包防御、默克尔树轻节点验证、UTXO 分叉收敛与追赶概率以及智能合约燃气回滚与重入防护的教学示意实现，均可经 `code/test.py` 直接运行核验。全节沿信任假设逐级放宽的线索分三部分推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。承接第 4.3.3 至 4.3.4 节崩溃容错状态机复制、第 4.3.9 节开放对等网络与第 9.1.4 节密码学哈希签名，依次剖析许可域内的拜占庭容错下界与 PBFT 三阶段共识、无许可对等网中的比特币工作量证明与区块链账本，以及图灵完备智能合约确定性执行、燃气计量防护与二层 Rollup 扩容架构。](fig/roadmap.svg){width=94%}

第一部分将界定任意恶意行为下的拜占庭故障模型与双面发包攻击，基于异步活性与法定人数交集推导 $N \ge 3f + 1$ 副本数下界，剖析实用拜占庭容错算法（PBFT）正常态三阶段广播、视图切换跨任期安全不变式与检查点回收机制，并介绍用门限签名星型聚合将单轮通信降至线性 $O(N)$ 的 HotStuff 流水线演进。

第二部分将跨越至开放无许可对等网络，说明女巫攻击令按节点计票机制失效的根源，解析比特币中本聪共识如何借工作量证明将表决权锚定于稀缺物理算力，拆解哈希链区块头、支撑轻节点对数级核验的默克尔树与防二次花费的未花费交易输出（UTXO）模型，计算最大累计工作量分叉收敛的概率终局边界，并阐述混合拜占庭检查点终局的权益证明演进。

第三部分将升级至通用可编程复制状态机，阐述以太坊账户模型、默克尔帕特里夏状态树与剥离本地非确定性的虚拟机沙箱，说明如何用预付燃气（Gas）计量与耗尽原子回滚化解停机问题拒绝服务风险，剖析跨合约重入漏洞、预言机边界与公开内存池交易排序抢跑三类陷阱，最后解析将链下高频执行同链上数据可用性验证解耦的二层汇总（Rollup）扩容体系。

读完本小节，读者应当能够区分崩溃故障与拜占庭故障，证明部分同步网络下 $N \ge 3f + 1$ 容错下界，推演 PBFT 预准备、准备与提交三阶段职责及 HotStuff 线性化原理；能够阐明工作量证明防女巫攻击机制，追踪默克尔树轻节点验证与 UTXO 防双花流程，对比中本聪概率终局同 PBFT 确定性终局的权衡及权益证明罚没机理；能够解释智能合约确定性沙箱与燃气耗尽回滚语义，运用检查生效交互准则防范重入漏洞，并对比乐观汇总与零知识汇总两类二层扩容路线（正文末尾附有简明参考解答，供学完对照自检）。

## 拜占庭容错与 PBFT

在崩溃恢复模型中，故障节点至多停机失联，绝不会编造虚假报文。与之相对，拜占庭故障（Byzantine Fault）涵盖节点一切偏离协议规范的任意行为，包括内存静默损坏、软件缺陷吐出非法状态，以及被攻击者控制后实施蓄意欺骗与合谋。其中对一致性威胁最大的是双面发包（Equivocation），即同一恶意节点针对同一日志槽位，向副本 `A` 发送签名完好的“批准提案甲”，同时向副本 `B` 发送签名同样完好的“批准提案乙”，企图诱使诚实节点分裂为提交冲突指令的两个阵营。

1982 年，Leslie Lamport、Robert Shostak 与 Marshall Pease 将存在叛徒干扰的协同抽象为拜占庭将军问题（Byzantine Generals Problem）[^byz-generals]，证明在三节点含一叛徒（$N = 3, f = 1$）时无法达成确定性一致。即便引入第 9.1.4 节数字签名阻止叛徒伪造他人报文，在允许无界网络延迟的异步或部分同步网络中，状态机复制要容忍至多 $f$ 台拜占庭副本，总副本数仍须满足严格下界 $N \ge 3f + 1$。

[^byz-generals]: 拜占庭将军问题形式化定义与三节点容一叛徒不可能性定理由 Leslie Lamport、Robert Shostak 与 Marshall Pease 在《The Byzantine Generals Problem》（ACM Transactions on Programming Languages and Systems，第 4 卷第 3 期，1982 年，第 382 至 401 页）中确立。

这一下界可直接由法定人数交集原理推出，并与崩溃容错 $N \ge 2f + 1$ 对照，如下图所示。首先看活性约束，由于至多 $f$ 台拜占庭节点可能故意永久静默，而协调者无法区分恶意拒答与诚实节点瞬态网络延迟，任何阶段最多只能等待 $Q \le N - f$ 台副本响应就必须推进，否则恶意节点装死即可永久阻塞集群。其次看安全性约束，设两轮决策各自收齐规模为 $Q = N - f$ 的法定人数 $Q_1$ 与 $Q_2$，由容斥原理知两者交集规模至少为

$$|Q_1 \cap Q_2| \ge (N - f) + (N - f) - N = N - 2f$$

崩溃容错中节点从不说谎，只要 $N - 2f \ge 1$（即 $N \ge 2f + 1$）即可靠交集内的唯一诚实存活节点传递历史。但在拜占庭模型下，交集内部可能潜伏着全部 $f$ 台恶意节点！若 $|Q_1 \cap Q_2| \le f$，潜伏其中的恶意节点便可向 $Q_1$ 投 `A`、向 $Q_2$ 投 `B`（见下图左栏上方 $N = 3, f = 1$ 反例，$Q = 2$ 时交集仅 `1` 台节点 $R_2$，恰充当双面间谍引发脑裂）。因此交集剔除至多 $f$ 台恶意节点后必须至少还剩 `1` 台诚实见证者，即 $(N - 2f) - f \ge 1 \implies N \ge 3f + 1$。取最小规模 $N = 3f + 1$ 时，法定人数恰好为 $Q = N - f = 2f + 1$（如 $f = 1$ 至少需 $N = 4$ 台副本，每次集齐 `3` 票，任意两个三节点集合至少交于 `2` 台节点，必含至少 `1` 台诚实副本）。

![拜占庭容错法定人数交集下界、PBFT 正常态三阶段协议与 HotStuff 线性通信演进机制图。左栏对比三节点容一恶意的双面发包脑裂反例与四节点三票法定人数确保交集必含诚实见证者的正解，并总结崩溃容错与拜占庭容错的副本下界差异；右栏上方展示 PBFT 四节点集群在三号备份节点作恶时的预准备、准备与提交三阶段全互连投票时序，右栏下方展示 HotStuff 利用门限签名将全员互发降为线性星型聚合的改进。](fig/bft_pbft.svg){width=94%}

1999 年，Miguel Castro 与 Barbara Liskov 提出实用拜占庭容错算法（Practical Byzantine Fault Tolerance，简称 PBFT）[^pbft-osdi]，在纯异步网络下保证绝对安全性，仅靠弱同步超时恢复活性。集群由 $N = 3f + 1$ 台副本组成，沿递增视图（View，记为 $v$）演进，视图 $v$ 由主节点 $p = v \bmod N$ 定序，其余作为备份节点监督，所有报文均带消息认证码或数字签名。如上图右栏上方所示，请求 $m$（摘要 $d = H(m)$）在正常态下经三阶段提交。

[^pbft-osdi]: 实用拜占庭容错三阶段正常态协议、视图切换与检查点机制由 Miguel Castro 与 Barbara Liskov 在《Practical Byzantine Fault Tolerance》（USENIX OSDI，1999 年，第 173 至 186 页）中提出。

第一阶段是预准备（Pre-Prepare）。主节点为客户端请求分配递增序号 $n$，向各备份单播扇出 `PRE-PREPARE` $\langle v, n, d \rangle$ 与请求 $m$（消息量 $O(N)$）。备份节点核验签名摘要、当前视图 $v$、防内存溢出的高低水位 $[h, H]$，并确认本节点在 `(v, n)` 处从未接受过异于 $d$ 的其他摘要。

第二阶段是准备（Prepare）。校验通过的备份节点 $i$ 向全网广播 `PREPARE` $\langle v, n, d, i \rangle$（消息量 $O(N^2)$）。当副本集齐原始请求 $m$、该 `PRE-PREPARE` 以及来自 $2f$ 台不同备份的匹配 `PREPARE`（合计 $2f + 1$ 台副本背书）时，达成 `prepared` 状态。因任意两个 $2f + 1$ 集合必交于至少 `1` 台诚实节点，而诚实节点在同一 `(v, n)` 只投一次票，`prepared` 严格锁定了单一视图内的全序唯一性，彻底封死恶意主节点在同视图同序号双面发包制造双准备证书的可能。

第三阶段是提交（Commit）。单靠 `prepared` 尚不足以直接执行状态机，因为单台诚实副本刚达成 `prepared` 时其余诚实副本可能因异步链路抖动尚未收齐选票；倘若此刻主节点超时触发视图切换切入视图 $v + 1$，新主节点仅收集 $2f + 1$ 份视图切换汇报便开始重排日志，未必能覆盖那台孤立知情的诚实副本，从而在序号 $n$ 处赋予另一笔请求导致已执行状态分叉。为此，达成 `prepared` 谓词的副本 $i$ 必须再次全网广播 `COMMIT` $\langle v, n, d, i \rangle$（全网产生 $(N - 1)$ 或 $N$ 个发送源共约 $N(N - 1) = O(N^2)$ 条报文）。当副本收齐来自 $2f + 1$ 台不同副本（含自身）的匹配 `COMMIT` 报文时，达成 `committed-local` 谓词。此时，这 $2f + 1$ 名提交投票者中剔除至多 $f$ 名可能凭空伪造提交票的拜占庭节点，必然至少有 $f + 1$ 台诚实副本已确凿进入 `prepared` 状态并持久化了准备证书！后续无论经历多少次视图更迭，新主节点 $p' = (v + 1) \bmod N$ 征集的任意 $2f + 1$ 份 `VIEW-CHANGE` 报文集合，同这 $f + 1$ 台诚实已准备副本之间，必有至少 $(2f + 1) + (f + 1) - (3f + 1) = 1$ 台诚实重叠副本将序号 $n$ 最高视图的准备证书如实上报并写入新主签发的 `NEW-VIEW` 广播中，迫使新视图在序号 $n$ 沿用原摘要 $d$ 重新跑完三阶段。随后副本严格按序号递增顺序执行确定性状态机并向客户端单播回包；客户端无需信任任何单台服务器，只要收齐 $f + 1$ 份结果完全一致的签名回复即可确认请求已在全局不可逆落定（因至多 $f$ 台恶意副本无法凭空凑足第 $f + 1$ 份虚假确认）。在长周期运行中，备份节点只有在攒够 $2f + 1$ 张 `VIEW-CHANGE` 选票后才正式停用旧视图定时器，防止个别恶意副本谎报超时频繁打断正常出块；同时每执行固定步数（如每 `100` 个序号）各副本广播状态机摘要，集齐 $2f + 1$ 份一致 `CHECKPOINT` 签名即结成稳定检查点，安全物理裁除旧投票日志并向前滑动水位窗口 $[h, H]$。

此处选取三节点与四节点容忍单台拜占庭节点的交集核验，以及四节点 PBFT 遭遇恶意备份搅局与恶意主节点双面发包的三阶段投票作为示例。之所以选择 $f = 1$ 下的 $N = 3$ 与 $N = 4$ 临界点，是因为它能用最小规模直观展现 $2f + 1 = 3$ 票门槛如何封死分叉提交。以下核心代码取自 `code/bft_blockchain.py`。

```python
def bft_quorum_intersection(n_nodes, f_faulty):
    """计算最多容忍 f_faulty 个拜占庭节点时的最大活性法定人数、最小交集与诚实交集下界。"""
    quorum_size = n_nodes - f_faulty
    min_intersection = 2 * quorum_size - n_nodes
    guaranteed_honest = min_intersection - f_faulty
    return {
        "quorum_size": quorum_size,
        "min_intersection": min_intersection,
        "guaranteed_honest": guaranteed_honest,
        "is_safe": n_nodes >= 3 * f_faulty + 1 and guaranteed_honest >= 1,
    }
```

```python
    # 第二阶段 PREPARE，诚实副本仅为自身首次接受的唯一摘要广播选票，拜占庭副本可同时为所有候选摘要投票
    candidate_digests = sorted({d for d in pre_prepare_plan.values() if d is not None} | {"evil_digest"})
    prepared_at = {}
    for r in honest_ids:
        my_digest = accepted_pre.get(r)
        if my_digest is None:
            continue
        votes = sum(1 for h in honest_ids if accepted_pre.get(h) == my_digest) + len(byz_set)
        if votes >= quorum:
            prepared_at[r] = my_digest

    # 第三阶段 COMMIT，仅进入 prepared 状态的诚实副本广播提交票，收满 2f + 1 票方可执行提交
    committed_at = {}
    for r in honest_ids:
        p_digest = prepared_at.get(r)
        if p_digest is None:
            continue
        commit_votes = sum(1 for h in honest_ids if prepared_at.get(h) == p_digest) + len(byz_set)
        if commit_votes >= quorum:
            committed_at[r] = p_digest
```

经 `code/test.py` 核验，$N = 3, f = 1$ 交集诚实节点下界为 `0`，而 $N = 4, f = 1$ 升至 `1`；`3` 号备份作恶时其余 `3` 台诚实节点一致提交 `"pay_bob_10"`；`0` 号主节点双面发包向 `1` 号发 `"fork_A"`、向 `2` 号发 `"fork_B"` 时，两支均卡在 `2` 票以下无法提交，安全触发视图切换。

PBFT 的瓶颈在于两轮全员广播带来 $O(N^2)$ 单轮消息开销，节点过百时带宽与验签迅速饱和。2019 年，Maofan Yin 等提出 HotStuff 协议[^hotstuff-podc]（见前图右栏下方），改由备份节点单发部分门限签名给主节点合成为定长法定人数证书（Quorum Certificate，简称 QC）再星型下发，并将准备、预提交与提交三轮 QC 均匀流水化搭载于连续区块提案上，使常态与换主的单轮通信开销双双降至线性 $O(N)$，成为联盟链与权益证明终局层的核心基石。

[^hotstuff-podc]: 线性通信复杂度星型门限聚合与链式流水线拜占庭共识由 Maofan Yin、Dahlia Malkhi、Michael K. Reiter、Guy Golan Gueta 与 Ittai Abraham 在《HotStuff, BFT Consensus with Linearity and Responsiveness》（ACM PODC，2019 年，第 347 至 356 页）中确立。

## 比特币与区块链

PBFT 与 HotStuff 的 $f < N / 3$ 安全性依赖受控准入的封闭成员名册。若直接将其部署到第 4.3.9 节无需注册审批的开放对等网上，单一攻击者只需在几秒内伪造数万个公私钥虚拟身份发起女巫攻击，即可攫取远超三分之一的投票席位击穿协议。2008 年，化名 Satoshi Nakamoto（中本聪）的作者发表比特币（Bitcoin）白皮书[^bitcoin-nakamoto]，提出中本聪共识（Nakamoto Consensus），依托工作量证明（Proof-of-Work，简称 PoW）将记账表决权从虚拟网络身份转移到无法伪造的稀缺物理算力能耗之上。

[^bitcoin-nakamoto]: 比特币工作量证明区块链、SPV 轻节点验证与泊松追赶概率模型由 Satoshi Nakamoto 在《Bitcoin, A Peer-to-Peer Electronic Cash System》（2008 年）中提出；自私挖矿博弈阈值参见 Ittay Eyal 与 Emin Gün Sirer《Majority is not Enough, Bitcoin Mining is Vulnerable》（Financial Cryptography，2014 年）；权益证明混合拜占庭终局检查点参见 Vitalik Buterin 与 Virgil Griffith《Casper the Friendly Finality Gadget》（2017 年）。

矿工节点收集待确认交易打包为候选区块，不断变更区块头随机数 `Nonce`，反复计算双重 `SHA-256` 哈希直至满足难度不等式

$$\text{SHA256}\big(\text{SHA256}(\text{BlockHeader})\big) < T_{\text{target}}$$

受密码学哈希均匀随机性约束，求解别无捷径唯有暴力枚举，单次尝试命中率 $T_{\text{target}} / 2^{256}$ 与物理算力严格成正比，伪造女巫身份毫无增益。为适应全球算力涨落，比特币每 `2016` 个区块（约两周）按实际出块耗时自动缩放一次 $T_{\text{target}}$，将平均出块间隔长期锚定在 `10` 分钟。其哈希链结构、默克尔树轻节点验证与分叉收敛机制如下图所示。

![比特币哈希链区块头、默克尔树 SPV 轻节点核验、UTXO 原子消费模型以及最长链分叉收敛与权益证明终局演进机制图。左栏自顶向下展示嵌入前驱哈希的 80 字节防篡改区块头链、仅凭对数级兄弟路径验证交易包含性的默克尔树以及整笔销毁旧输出防止二次花费的 UTXO 转移规则；右栏上方展示广域流言并发出块引发短暂分叉后按最大累计工作量收敛并淘汰双花孤块的过程，右栏下方展示以质押代币和双签罚没实现确定性检查点终局的权益证明演进。](fig/blockchain_utxo.svg){width=94%}

如上图左栏所示，每个比特币区块头仅占 `80` 字节，内含版本、前块哈希 `PrevHash`、本块交易生成的默克尔树根 `MerkleRoot`、时间戳、难度目标 `Bits` 与 `Nonce`。篡改历史第 $k - 1$ 块的任何交易都会改变其 `MerkleRoot` 与块头哈希，导致第 $k$ 块的 `PrevHash` 断裂，迫使篡改者重解后续整条链的哈希谜题。块内 $M$ 笔交易按二叉树逐层两两哈希汇聚为 `MerkleRoot`（默克尔树 Merkle Tree）。采用简化支付验证（Simplified Payment Verification，简称 SPV）的手机轻节点无需存储数百吉字节区块体，仅需同步每年约 `4.2 MiB` 的区块头链，再索取目标交易通往树根路径上的 $\lceil \log_2 M \rceil$ 个兄弟哈希逐层重算比对，即可确信交易在链（`1024` 笔交易仅需 `10` 个哈希共 `320` 字节）。

比特币采用未花费交易输出（Unspent Transaction Output，简称 UTXO）模型记账。全局状态由尚未消费的面额单元 `(txid, out_idx)` 集合构成。合法交易必须用私钥数字签名解锁并整笔原子销毁输入 `UTXO`，同时铸造总额不超输入的新 `UTXO`（含找零输出，差额与首笔 `Coinbase` 创币奖励归矿工），任何二次引用已销毁 `UTXO` 的二次花费（双花）均被全节点直接拒绝。

广域流言传播延迟会令不同矿工偶尔同时在父块 `B0` 后挖出合法块 `B1a` 与 `B1b` 产生短暂分叉（见前图右栏上方）。各节点遵循最大累计工作量原则（等难度下即最长链），一旦某侧率先延伸出 `B2a`，全网算力即切向胜出主链，落败孤块 `B1b` 被废弃。这赋予系统概率终局性，设攻击者算力占比 $q < 0.5$、诚实算力 $p = 1 - q$，在商户等待交易后追加 $z$ 个确认块期间，攻击者暗链进展服从均值 $\lambda = z q / p$ 的泊松分布，最终逆转主链的双花概率为

$$P(z) = 1 - \sum_{k=0}^{z} \frac{\lambda^k e^{-\lambda}}{k!}\left(1 - \left(\frac{q}{1 - q}\right)^{z - k}\right)$$

$P(z)$ 随确认深度 $z$ 指数衰减（大额支付惯例取 $z = 6$，约 `60` 分钟）。若攻击者集结过半算力（$q > 0.5$，即 `51%` 算力攻击），则可改写近期历史实施双花或审查交易（但仍无法伪造签名盗取他人未动用资产）；自私挖矿（Selfish Mining）研究进一步指出，合谋扣块策略在超过 `25%` 至 `33.3%` 算力时即可攫取超额收益。

此处选取 `1024` 笔交易的轻节点默克尔路径核验、跨分叉 UTXO 双花最长链裁决，以及算力占比 `10%` 与 `30%` 下的中本聪逆转概率作为示例。之所以选择该参数组，是因为它能定量展现对数级审计压缩率与确认深度随对手算力威胁的变化规律。以下核心代码取自 `code/bft_blockchain.py`。

```python
def verify_spv_merkle_proof(tx_id, proof, expected_root):
    """轻节点仅凭区块头中的默克尔根与对数长度兄弟路径核验交易包含性。"""
    cur = sha256_hex("leaf:" + tx_id)
    for side, sibling in proof:
        if side == "R":
            cur = sha256_hex("node:" + cur + sibling)
        else:
            cur = sha256_hex("node:" + sibling + cur)
    return cur == expected_root
```

```python
def nakamoto_catchup_prob(attacker_share_q, confirmations_z):
    """按中本聪论文泊松追赶模型计算算力占比 q 的攻击者在 z 个确认后逆转主链的概率。"""
    if attacker_share_q >= 0.5:
        return 1.0
    honest_p = 1.0 - attacker_share_q
    ratio = attacker_share_q / honest_p
    lam = confirmations_z * ratio
    prob = 1.0
    for k in range(confirmations_z + 1):
        poisson = (lam ** k) * math.exp(-lam) / math.factorial(k)
        prob -= poisson * (1.0 - (ratio ** (confirmations_z - k)))
    return prob
```

经 `code/test.py` 核验，`1024` 笔交易仅需 `10` 个兄弟哈希即完成 SPV 验真；延伸至高度 `2` 的 `Bob` 主链自动淘汰同高双花分支；$q = 0.10, z = 6$ 时逆转率仅 `0.0243%`，而 $q = 0.30$ 时 $z = 6$ 风险达 `13.21%`，需等 $z = 24$ 块才压至 `0.0811%`。

横向比较，许可制 BFT 拥有亚秒至秒级确定性终局、数千至数万每秒交易吞吐与极低能耗，却受限于封闭名册；比特币 PoW 兑现了万级节点自由进出，但为控制广域孤块率限制了块大小与 `10` 分钟间隔，主网吞吐仅每秒约 `7` 笔、终局长达数十分钟且能耗高昂。为此，现代公链演进出权益证明（Proof-of-Stake，简称 PoS）与混合 BFT 终局架构（如以太坊 Gasper，见前图右栏下方），用链上锁定质押代币（如 `32 ETH`）取代算力抵御女巫攻击，按质押权重随机抽签委员会并叠加三分之二质押权重 BFT 检查点投票（Casper FFG），配合对同高度双签验证者直接销毁本金的密码学罚没（Slashing）消除无利害关系多链双签，在极低能耗下恢复分钟级确定性终局。

## 智能合约与去中心化应用

比特币脚本刻意去除了循环与复杂状态。2014 年，Vitalik Buterin 与 Gavin Wood 提出以太坊（Ethereum）[^ethereum-yellow]，将区块链扩展为内置图灵完备虚拟机的通用确定性复制状态机，支持部署不可篡改的智能合约（Smart Contract）以运行借贷、自动做市商等去中心化应用（Decentralized Application，简称 DApp）。

[^ethereum-yellow]: 以太坊账户世界状态默克尔帕特里夏树、EVM 字节码确定性语义与燃气计量规范由 Gavin Wood 在《Ethereum, A Secure Decentralised Generalised Transaction Ledger》（Ethereum Yellow Paper，2014 年）中定义（白皮书参见 Vitalik Buterin，2014 年）；公开内存池抢跑与最大可提取价值分析参见 Philip Daian 等《Flash Boys 2.0, Frontrunning in Decentralized Exchanges, Miner Extractable Value, and Consensus Instability》（IEEE S&P，2020 年）。

以太坊采用账户模型，以 `20` 字节地址索引私钥控制的外部拥有账户（EOA，含余额 `balance` 与防重放单调计数器 `nonce`）以及代码驱动的合约账户（增设不可变字节码哈希 `codeHash` 与持久键值存储根 `storageRoot`）。全网账户与合约存储统一组织进默克尔帕特里夏前缀树（Merkle Patricia Trie，简称 MPT，见下图左栏上方），融合前缀压缩与哈希认证，块内状态变更后仅需沿修改路径拷贝即可在 $O(\log |S|)$ 内算出新全局状态根 `stateRoot`。

![确定性智能合约燃气计量原子回滚、重入防护与二层 Rollup 扩容架构图。左栏自顶向下展示基于默克尔帕特里夏前缀树的确定性虚拟机沙箱、化解图灵完备停机问题的字节码燃气扣减与耗尽快照回滚机制，以及阻断外部恶意回调反复提款的检查生效交互准则；右栏展示二层 Rollup 将链下高频批量执行同链上数据可用性分离后，乐观汇总七天欺诈证明挑战期与零知识汇总密码学有效性证明即时终局的两条扩容路径。](fig/evm_rollup.svg){width=94%}

合约运行在 `256` 位栈式以太坊虚拟机（Ethereum Virtual Machine，简称 EVM）沙箱内。恪守第 4.3.3 节确定性公理，EVM 严禁浮点数、本地墙上时钟、本地文件与外部网络套接字调用，仅允许读取区块头固化的确定性常量，保障全球异构节点重放得出逐位一致的 `stateRoot`。针对开放网络上图灵完备循环的不可判定停机问题（Halting Problem）与死循环拒绝服务威胁，EVM 引入燃气（Gas）计量（见前图左栏中部）。每条指令按资源消耗明码标价（算术步仅 `3` 燃气，持久写存储树 `SSTORE` 达 `5000` 至 `20000` 燃气），执行前按 `gas_limit * gas_price` 预扣最高手续费，运行中逐指令扣减并在正常结束时退还余量。一旦剩余燃气不足（`Out-of-Gas`），虚拟机立即停机，按交易前快照将所有余额转账与合约存储修改全量原子回滚，同时照常扣除 `gas_limit * gas_price` 划归区块提议者，迫使死循环攻击者为消耗验证算力买单。

在工程实践中，DApp 面临三类独特的系统边界陷阱。第一是跨合约重入（Reentrancy，如 2016 年 The DAO 资金被盗事件，见前图左栏下方）。若金库合约在向外部合约转账触发对方收款回调之后才清零内部存款账本，恶意合约便可在回调中趁账本未更新递归重入 `withdraw()` 抽干全库资金；防御铁律是遵循检查生效交互模式（Checks-Effects-Interactions，简称 CEI），必须在发起任何外部调用让渡控制流之前先行完成内部状态扣减。第二是预言机（Oracle）边界，封闭沙箱无法直连外部 HTTP 接口，现实世界汇率或事件须由去中心化预言机签名注入链上，引入了数据源诚实多数假设。第三是公开内存池引发的最大可提取价值（Maximal Extractable Value，简称 MEV），明文排队的交易可被出块者或套利者重排抢跑或夹击套利，说明全序一致性并不自动保证定序公平性，催生了加密内存池与提议者组装者分离机制。

此处选取正常写入同恶意死循环触发 `Out-of-Gas` 原子状态回滚的对照，以及脆弱金库遭递归重入抽干 `300` 单位资金同启用检查生效交互准则守护储户 `200` 单位资金的对照作为示例。之所以选择这两组对照，是因为它们精确复现了燃气耗尽“回滚业务状态但照扣手续费”的非对称语义与跨合约控制流重入危害。以下核心代码取自 `code/bft_blockchain.py`。

```python
        while pc < len(program):
            inst = program[pc]
            op = inst[0]
            cost = OPCODE_GAS[op]
            if gas_used + cost > gas_limit:
                # 燃气耗尽时恢复业务状态快照，但全额扣除 gas_limit 费用补偿验证节点算力开销
                self.balances = snap_balances
                self.storage = snap_storage
                self.balances[sender] -= max_fee
                self.balances[proposer] = self.balances.get(proposer, 0) + max_fee
                return "OUT_OF_GAS_ROLLED_BACK", gas_limit
            gas_used += cost
```

```python
        if self.safe_mode:
            # 检查生效交互模式，在发起外部调用转移控制流之前先行完成内部账本清零
            self.deposits[caller] = 0
            self.vault_cash -= credit
            self.payouts[caller] += credit
            if attacker_hook is not None:
                attacker_hook(self)
            return True
```

经 `code/test.py` 核验，正常交易耗 `5003` 燃气写入 `counter=1`；后续死循环首步虽改写 `counter=999`，但在耗尽 `6000` 燃气上限时原子回滚回 `1` 且全额扣费补偿验证者；脆弱金库被仅存 `100` 的攻击者提走全部 `300`，而 CEI 安全金库严格限提 `100`。

受制于全网验证节点全复制串行重放字节码，一层主网（Layer-1，简称 L1）吞吐仅每秒数十笔，盲目放大单块燃气上限又会推高全节点固态硬盘状态树随机读写带宽与内存门槛，迫使普通验证者退出而损害去中心化抗审查根基。主流破局方案是如前图右栏所示的二层汇总扩容（Layer-2 Rollup），将链下高频批量执行同一层共识及数据可用性（Data Availability）解耦。二层定序器在链下高速批量执行数千笔合约交易，仅把高倍率压缩后的原始交易批次字节流连同执行前后的状态根 $(R_{\text{old}}, R_{\text{new}})$ 作为单笔数据交易写入一层主网锚定数据可用性（保证即便二层定序器彻底停摆，任何第三方仍可从一层公开历史数据中完整重算出最新二层账户状态），使单笔交易分摊的一层结算燃气成本下降数十倍，并按状态有效性核验机制分化出两条技术路线。乐观汇总（Optimistic Rollup，如 Arbitrum 与 Optimism）默认乐观采信新状态根并设立约 `7` 天的挑战窗口，一旦定序器提交伪造状态根，任何链下观察节点均可在窗口期内经交互式二分查找锁定单条分歧指令，在一层合约上仅重放该单步指令完成欺诈证明（Fraud Proof），当场回滚非法批次并罚没作恶者质押金，链下计算负担极轻但跨层撤回资金须等待七天挑战期届满；零知识汇总（ZK-Rollup，如 StarkNet 与 zkSync）则由链下证明集群利用第 9.1.4 节 `SNARK` 或 `STARK` 算法为整批状态转移生成简短的零知识有效性证明（Validity Proof），一层验证合约仅耗费常数或对数级燃气完成数学验算，证明通过的瞬间新状态根即刻获得密码学确定性终局，彻底消除七天提现等待，代价是链下生成零知识证明需消耗可观的并行算力。下表将第 4.3.3 节以来演进的四类典型分布式共识与可验证状态机架构放在同一坐标系下予以总结。

| 共识与状态机范式 | 准入边界与容错假设 | 正常态通信与终局延迟 | 吞吐量级与核心系统权衡 |
|---|---|---|---|
| 崩溃容错状态机（`Paxos/Raft`） | 单一信任域许可制，$N \ge 2f + 1$ 容崩溃 | 主从单轮线性 $O(N)$，毫秒级确定终局 | 数万 TPS，性能极高但无法抵御单点恶意篡改 |
| 许可制拜占庭共识（`PBFT/HotStuff`） | 跨机构联盟许可制，$N \ge 3f + 1$ 容双面恶意 | 三阶段 $O(N^2)$ 至门限星型 $O(N)$，亚秒至秒级确定终局 | 数千至上万 TPS，受限于封闭认证名册防女巫 |
| 工作量证明账本（`Bitcoin PoW`） | 开放无许可对等网，诚实物理算力过半 | 流言广播与 `10` 分钟哈希出块，小时级概率终局 | 约 `7` TPS，彻底抗女巫自由进出但算力电力消耗大 |
| 权益证明配二层汇总（`PoS + Rollup`） | 质押金开放准入，诚实质押权重超三分之二 | 委员会投票配双签罚没，分钟级检查点确定终局 | 一层数十 TPS、二层数千 TPS，兼顾低能耗与高吞吐 |

至此，从受控数据中心内的崩溃容错协调直至开放广域网上的拜占庭共识与可验证状态机复制，第 4.3 节分布式系统的核心软件机制全部贯通。

## 本节核心问题参考解答

对应开篇学习目标中的三组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于拜占庭故障、$N \ge 3f + 1$ 下界与 PBFT 及 HotStuff，拜占庭节点可任意篡改报文并向不同同伴双面发包。异步网络中为防 $f$ 台恶意节点静默阻塞活性，单轮至多等待 $N - f$ 台响应；两法定人数交集至少含 $2(N - f) - N = N - 2f$ 台节点，剔除至多 $f$ 台双面节点后须至少剩 `1` 台诚实见证者，故 $N - 3f \ge 1 \implies N \ge 3f + 1$。PBFT 经 `PRE-PREPARE` 定序、`PREPARE` 集齐 $2f + 1$ 票锁定同视图唯一序、`COMMIT` 集齐 $2f + 1$ 票保证至少 $f + 1$ 台诚实节点已准备以守护跨视图切换安全，客户端收 $f + 1$ 份一致回复确认。HotStuff 用主节点星型门限签名合成定长 QC 并配三阶段区块流水线，将单轮通信从 $O(N^2)$ 降至线性 $O(N)$。

关于女巫攻击、工作量证明、默克尔 SPV、UTXO 分叉收敛与权益证明，开放对等网中伪造虚拟身份成本极低，工作量证明要求枚举 `Nonce` 使块头双重 `SHA-256` 低于每 `2016` 块动态校准的阈值（维持 `10` 分钟出块），将表决权绑定于物理算力。区块头借 `PrevHash` 构成防篡改哈希链，SPV 轻节点仅存 `80` 字节块头并凭 $O(\log_2 M)$ 默克尔兄弟路径验真。UTXO 整笔原子销毁输入防同链双花；并发分叉按最大累计工作量收敛，攻击算力 $q < 50\%$ 时逆转 $z$ 确认概率指数衰减（$q = 10\%, z = 6$ 时仅 `0.0243%`），代价是低吞吐、小时级概率终局与高能耗。权益证明以链上锁定质押金防女巫，叠加三分之二质押权重 BFT 检查点与双签罚没（Slashing）实现低能耗确定性终局。

关于确定性 EVM、燃气回滚、三类陷阱与二层 Rollup，以太坊用默克尔帕特里夏前缀树管理账户与存储，EVM 剥离浮点、本地时钟与网络调用确保全网逐位收敛。针对停机问题，字节码实时扣减预付燃气，触发 `Out-of-Gas` 时停机并按快照原子回滚业务状态，但照扣已耗燃气费抵御死循环攻击。合约须遵循先校验条件、再清零内部账本、最后外部调用的检查生效交互（CEI）准则防重入，并留意预言机信任边界与公开内存池重排抢跑（MEV）。二层 Rollup 在链下批量执行并将压缩批次与状态根发往一层保数据可用性，乐观汇总靠 `7` 天挑战期与欺诈证明纠错，零知识汇总靠 `SNARK/STARK` 有效性证明在一层验算后即时终局。

## 参考来源

- 麻省理工学院 6.5840（原 6.824）《Distributed Systems》（2024 年春）第 19 至 20 讲，拜占庭容错状态机复制、比特币工作量证明与区块链系统分析
- Leslie Lamport、Robert Shostak 与 Marshall Pease，The Byzantine Generals Problem，《ACM Transactions on Programming Languages and Systems》第 4 卷第 3 期，1982 年，拜占庭将军问题形式化模型与容错下界定理
- Miguel Castro 与 Barbara Liskov，Practical Byzantine Fault Tolerance，《USENIX OSDI 1999》，异步安全性下 PBFT 三阶段协议、视图切换与检查点设计
- Maofan Yin、Dahlia Malkhi、Michael K. Reiter、Guy Golan Gueta 与 Ittai Abraham，HotStuff, BFT Consensus with Linearity and Responsiveness，《ACM PODC 2019》，门限签名星型聚合与链式流水线线性拜占庭共识
- Satoshi Nakamoto，Bitcoin, A Peer-to-Peer Electronic Cash System，2008 年（及 Ittay Eyal 与 Emin Gün Sirer《Majority is not Enough, Bitcoin Mining is Vulnerable》，《Financial Cryptography 2014》），中本聪工作量证明共识、SPV 默克尔验证、UTXO 模型与追赶概率边界
- Vitalik Buterin 与 Virgil Griffith，Casper the Friendly Finality Gadget，arXiv 1710.09437，2017 年，权益证明混合拜占庭终局检查点与双签罚没机制
- Gavin Wood，Ethereum, A Secure Decentralised Generalised Transaction Ledger（Ethereum Yellow Paper），2014 年（及 Philip Daian 等《Flash Boys 2.0》，《IEEE S&P 2020》），以太坊账户状态树、确定性 EVM 燃气计量语义与公开内存池最大可提取价值
