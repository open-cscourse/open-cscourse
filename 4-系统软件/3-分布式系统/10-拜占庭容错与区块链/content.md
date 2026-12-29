# 拜占庭容错与区块链

Raft 与 Paxos 建立在崩溃容错（crash fault tolerance，简称 CFT，假设故障节点只会沉默停机或丢包延迟而绝不伪造报文）的前提之上。只要集群满足 $N \ge 2f + 1$，任意两个规模为 $f + 1$ 的多数派必在至少一台存活节点上相交，而该节点永远如实汇报历史提案。一旦系统跨越单一机构的受控机房边界，或者节点发生未检出的内存静默位翻转、内核状态错乱乃至遭恶意劫持，故障节点只会沉默停机的假设便不复存在。受损或被控节点可能向不同对端发送签名完好却内容截然相反的伪造消息。在这类两面派行为面前，仅靠 $2f + 1$ 多数派维系的状态机复制会立即分裂失效。以三节点容忍一故障的最小多数派集群为例，只要居中潜伏的恶意节点向左侧诚实节点投票赞成提案甲，同时向右侧诚实节点投票赞成冲突提案乙，两侧诚实节点便会各自凑满两票多数派并提交截然相反的状态分支。

要在存在蓄意欺骗的跨机构联盟集群乃至任何主机皆可自由进出的开放公网中维系全局一致的状态机，分布式系统必须依次解决三项核心矛盾。在节点身份受控的封闭集群中，需要确立抵御两面派欺骗的副本数量下界，设计跨任期安全的三阶段广播与线性聚合协议；在缺乏准入审批的开放对等网络中，需要阻断攻击者零成本伪造海量虚拟身份稀释选票的威胁，依托稀缺物理算力或链上质押构建防篡改区块链账本；在开放可编程状态机上，则需要为图灵完备的通用程序划定确定性停机计费边界，防范跨程序重入漏洞，并通过链下执行与链上验证分离突破单层全复制吞吐瓶颈。

## 两面派欺骗与拜占庭法定人数下界

分布式系统将节点偏离协议规范的一切任意错误统称为拜占庭故障（Byzantine fault，涵盖硬件静默算错、软件输出非法状态以及被攻击者控制后的蓄意欺骗与合谋）。在各类恶意行为中，威胁最大的是双面发包（equivocation，又称两面派欺骗，指同一恶意节点针对同一日志槽位向不同同伴发送彼此冲突的合法签名投票）。双面发包直接摧毁了多数派交集节点的诚实见证属性。

1982 年，Leslie Lamport、Robert Shostak 与 Marshall Pease 将存在叛徒干扰的多方协同抽象为拜占庭将军问题（Byzantine Generals Problem）[^4310-lamport-1982]，证明在口头消息三节点含一叛徒（$N = 3, f = 1$）时，忠诚副将一旦收到主帅发来的“进攻”指令和另一名副将转述的“主帅命我撤退”消息，便永远无法分辨究竟是主帅叛变向两人下达了相反命令，还是另一名副将叛变蓄意栽赃忠诚主帅，确定性一致在数学上无解。即便引入抗伪造的公钥数字签名阻止副将篡改主帅原文，在允许无界网络延迟抖动的异步或部分同步网络中，状态机复制若要容忍至多 $f$ 台拜占庭副本并同时兼顾安全性与活性，总副本数仍须满足严格下界 $N \ge 3f + 1$。

[^4310-lamport-1982]: 拜占庭将军问题的形式化模型与三节点一叛徒不可解定理由 Leslie Lamport、Robert Shostak 与 Marshall Pease 在《The Byzantine Generals Problem》（ACM Transactions on Programming Languages and Systems，第 4 卷第 3 期，1982 年，第 382 至 401 页）中确立。

这一下界由法定人数（quorum，推进单步决策必须集齐的最小投票集合）的活性与安全性双重约束决定。先看活性上限，集群中至多 $f$ 台拜占庭节点可能故意永久静默，而协调者在异步延迟下无法区分恶意拒答与诚实节点链路拥塞，因此单轮最多只能等待 $Q \le N - f$ 台节点响应就必须推进，否则 $f$ 台恶意节点装死即可永久冻结集群。再看安全性下限，设两轮决策分别收齐规模为 $Q = N - f$ 的法定人数 $Q_1$ 与 $Q_2$，由容斥原理可知两者交集规模至少为

$$|Q_1 \cap Q_2| \ge (N - f) + (N - f) - N = N - 2f$$

崩溃容错中节点绝不撒谎，$N - 2f \ge 1$（即 $N \ge 2f + 1$）即可传递历史。但在拜占庭模型下，全部 $f$ 台恶意节点可能恰好都潜伏在交集 $Q_1 \cap Q_2$ 内实施双面发包。要保证交集在扣除至多 $f$ 台潜在叛徒后仍至少留有 1 台诚实见证节点，必须满足

$$(N - 2f) - f \ge 1 \implies N \ge 3f + 1$$

取最小规模 $N = 3f + 1$ 时，法定人数门槛恰好为 $Q = N - f = 2f + 1$。如下图所示，左栏 $N = 3, f = 1$ 时 $Q = 2$，两集合仅交于叛徒 $R_2$，双向投出冲突选票即引发状态分裂；右栏 $N = 4, f = 1$ 时 $Q = 3$，任意两法定人数至少交于 2 台节点，扣除叛徒 $R_3$ 后仍必含诚实见证者 $R_1$ 拒绝二次冲突投票。

![三节点集群中单名叛徒双向伪造选票即可分裂两套二票多数派，而四节点三票法定人数确保任意两法定人数交集扣除叛徒后仍留有诚实见证节点。](fig/byzantine_quorum.svg){width=94%}

下面的函数计算给定总节点数与故障上限时的最大活性法定人数、最小交集规模以及保底诚实见证节点数。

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

代入 $f = 1$ 核验，$N = 3$ 时 `quorum_size` 为 2、`min_intersection` 为 1，保底诚实节点 `guaranteed_honest` 为 0；增至 $N = 4$ 后，`quorum_size` 为 3、`min_intersection` 为 2，`guaranteed_honest` 升至 1，满足异步拜占庭容错门槛。

## 实用拜占庭容错三阶段广播与星型线性化

在成员名册固定且持有公钥基础设施身份证书的许可制（permissioned，节点准入受控且身份经密码学认证）集群中，Miguel Castro 与 Barbara Liskov 于 1999 年提出的实用拜占庭容错（Practical Byzantine Fault Tolerance，简称 PBFT，在纯异步网络下保证绝对安全性并依靠弱同步超时恢复活性的状态机复制协议）[^4310-castro-1999]奠定了联盟共识的工程范式。

[^4310-castro-1999]: 实用拜占庭容错的三阶段正常态广播、跨视图安全不变式与检查点机制由 Miguel Castro 与 Barbara Liskov 在《Practical Byzantine Fault Tolerance》（USENIX OSDI，1999 年，第 173 至 186 页）中提出。

PBFT 集群含 $N = 3f + 1$ 台副本，沿递增的视图（view，类似任期，记为 $v$）演进。视图 $v$ 由主节点 $p = v \bmod N$ 定序，其余作为备份节点监督，往返报文均带消息认证码（message authentication code，简称 MAC，对称密钥完整性标签）或数字签名。由于主节点自身可能实施双面发包，正常态下请求 $m$（摘要 $d = H(m)$）须经预准备、准备与提交三阶段落定，如下图所示。

![PBFT 通过预准备定序、准备全网广播确立同视图唯一顺序，再借提交全网广播确保至少 f + 1 台诚实节点持证跨越视图切换。](fig/pbft_phases.svg){width=94%}

第一阶段是预准备（Pre-Prepare）。主节点为客户端请求分配递增序号 $n$，向全体备份扇出 `PRE-PREPARE` $\langle v, n, d \rangle$ 与请求 $m$，消息开销为 $O(N)$。备份节点核验签名摘要、当前视图号 $v$、防止日志内存溢出的高低水位 $[h, H]$，并确认本地在 $(v, n)$ 处从未接受过异于 $d$ 的其他摘要。

第二阶段是准备（Prepare）。校验通过的备份 $i$ 向全网广播 `PREPARE` $\langle v, n, d, i \rangle$，产生 $O(N^2)$ 条交叉核验消息。副本集齐原始请求 $m$、对应 `PRE-PREPARE` 以及来自 $2f$ 台不同备份的匹配 `PREPARE`（共 $2f + 1$ 台副本背书）后，进入已准备（`prepared`）状态并生成准备证书。因任意两个 $2f + 1$ 集合至少交于 1 台诚实副本，而诚实副本在同一 $(v, n)$ 只投一票，准备阶段严格保证了同视图内的全序唯一性，阻断恶意主节点在同视图同序号构造双准备证书的企图。

第三阶段是提交（Commit）。单靠 `prepared` 仍不能直接执行状态机，根源在于跨视图切换（view change，主节点超时失联或作恶时轮换新主节点的恢复流程）的异步时序差。当某台诚实副本率先进入 `prepared` 时，其余诚实副本可能因链路延迟尚未收齐选票；若此时触发视图切换进入 $v + 1$，新主节点仅收集任意 $2f + 1$ 份 `VIEW-CHANGE` 汇报即可重排日志，可能恰好漏掉那台孤立知情的诚实副本并在序号 $n$ 指派新请求，造成已提前执行的状态分叉。为此，达成 `prepared` 的副本 $i$ 必须再次全网广播 `COMMIT` $\langle v, n, d, i \rangle$（消息量 $O(N^2)$）。当副本收齐 $2f + 1$ 份匹配 `COMMIT` 时达成提交条件，此时扣除至多 $f$ 名可能伪造提交票的拜占庭节点，全网必有至少 $f + 1$ 台诚实副本已确凿持久化了准备证书。此后无论经历多少次换主，新主节点征集的任意 $2f + 1$ 份 `VIEW-CHANGE` 集合同这 $f + 1$ 台诚实已准备副本必有至少 $(2f + 1) + (f + 1) - (3f + 1) = 1$ 台诚实节点重叠，将序号 $n$ 最高视图的准备证书带入 `NEW-VIEW` 广播中沿用原摘要 $d$。

提交后各副本按序号递增顺序执行确定性状态机并向客户端回包；客户端收齐 $f + 1$ 份一致签名回包即确认全局落定。长周期运行中，备份须攒够 $2f + 1$ 张换主票才停用旧视图定时器以防恶意谎报超时，并按固定步长（如每 100 个序号）集齐 $2f + 1$ 份一致状态摘要 `CHECKPOINT` 结成稳定检查点，安全裁剪历史日志并滑动水位窗口 $[h, H]$。下面的代码展示了准备与提交两轮门限拦截双面发包的核心演进。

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

在 $N = 4, f = 1$（`quorum` 为 3 票）集群中，若 3 号备份作恶搅局，其余 3 台诚实副本仍顺利凑满 3 票一致提交 `"pay_bob_10"`；若 0 号主节点双面发包，向 1 号发 `"fork_A"`、向 2 号发 `"fork_B"`，两支在诚实副本处至多凑得 2 票，均无法越过 3 票门槛，杜绝了分叉提交并在超时后触发视图切换。

PBFT 的扩展性瓶颈在于两轮全员广播产生 $O(N^2)$ 单轮报文，节点破百时网卡带宽与验签算力迅速饱和。2019 年，Maofan Yin 等人提出 HotStuff 协议[^4310-yin-2019]，利用门限星型聚合与链式区块流水线将单轮通信压降至线性 $O(N)$，如下图所示。

[^4310-yin-2019]: 门限签名星型拓扑聚合与链式三阶段流水线线性拜占庭共识由 Maofan Yin、Dahlia Malkhi、Michael K. Reiter、Guy Golan Gueta 与 Ittai Abraham 在《HotStuff, BFT Consensus with Linearity and Responsiveness》（ACM PODC，2019 年，第 347 至 356 页）中确立。

![HotStuff 用主节点星型收集门限部分签名合成定长法定人数证书，配合链式三阶段区块流水线将单轮通信开销由平方级降至线性级。](fig/hotstuff_star.svg){width=94%}

HotStuff 引入门限签名（threshold signature，将私钥分片分发给各副本，集齐任意 $2f + 1$ 份部分签名即可在数学上合成为单一定长聚合签名的密码学原语），备份节点仅向当前主节点单播发回一份部分签名（上行 $O(N)$），由主节点合成为定长的法定人数证书（quorum certificate，简称 QC，证明至少 $2f + 1$ 台副本批准某提案的紧凑密码学凭证）再星型扇出下发（下行 $O(N)$）。更关键的是，HotStuff 增设预提交阶段统一了跨视图锁定判定规则，使新主节点无需收集复杂的 $O(N^2)$ 准备证明矩阵，仅凭各备份上报自身见过的最高视图单份 QC 即可在 $O(N)$ 通信内安全接管；进而把准备、预提交与提交三轮确认均匀搭载于连续产出的链式区块 $B$、$B + 1$、$B + 2$ 之上构成流水线。每当轮换的新主节点广播区块 $B + 1$ 并携带前块证书 $\text{QC}_B$ 时，该证书顺带推动前序区块迈入下一锁定阶段，使常态出块与主节点轮换的单轮消息复杂度双双降至线性 $O(N)$，并具备按实际网络往返时延全速推进的乐观响应性（optimistic responsiveness），成为现代高性能联盟链与公链终局投票层的核心基石。

## 开放网络女巫威胁、哈希链与轻节点验证

PBFT 与 HotStuff 的安全性依赖受控准入的封闭成员名册。一旦系统跨入无许可制（permissionless，全球任何主机无需审批注册即可自由进出）的开放对等网络，按节点身份计票的法定人数机制立刻遭遇女巫攻击（Sybil attack，单一物理攻击者以近乎零成本批量生成数万套公私钥与虚拟身份以窃取超三分之一投票席位的攻击）。

2008 年，Satoshi Nakamoto（中本聪）发表比特币（Bitcoin）白皮书[^4310-nakamoto-2008]，提出中本聪共识（Nakamoto consensus），依托工作量证明（proof of work，简称 PoW，要求出块者消耗物理算力求解密码学哈希搜索谜题的准入凭证）将记账表决权从虚拟身份转移到不可伪造的物理算力之上。矿工打包待确认交易组装候选区块，不断变更块头随机数 `Nonce`，反复计算双重 SHA-256 直至输出小于难度目标阈值 $T_{\text{target}}$：

$$\text{SHA256}\big(\text{SHA256}(\text{BlockHeader})\big) < T_{\text{target}}$$

因密码学哈希输出均匀伪随机，求解唯有暴力枚举，单次命中率 $T_{\text{target}} / 2^{256}$ 严格正比于真实物理哈希算力，伪造再多女巫身份也毫无增益。为适应全球算力涨落，比特币每产出 2016 个区块（约两周）按实际总耗时自动等比缩放一次 $T_{\text{target}}$，将长期平均出块间隔锚定在 10 分钟。

[^4310-nakamoto-2008]: 比特币工作量证明区块链、轻节点默克尔包含证明、未花费交易输出模型与泊松追赶概率由 Satoshi Nakamoto 在《Bitcoin, A Peer-to-Peer Electronic Cash System》（2008 年）中提出；自私挖矿收益阈值参见 Ittay Eyal 与 Emin Gün Sirer《Majority is not Enough, Bitcoin Mining is Vulnerable》（Financial Cryptography，2014 年）；权益证明检查点终局与罚没参见 Vitalik Buterin 与 Virgil Griffith《Casper the Friendly Finality Gadget》（2017 年）。

为在互不信任的对等网中高效审计历史账本，比特币将数据结构拆分为定长区块头哈希链、默克尔交易树与原子消费账本三部分，如下图所示。

![比特币利用嵌入前驱哈希的 80 字节块头链防历史篡改，借助默克尔树对数级兄弟路径支撑轻节点验真并用 UTXO 整笔销毁拦截同链双花。](fig/merkle_spv.svg){width=94%}

每个比特币区块头固定为 80 字节，内含版本号、前块头哈希 `PrevHash`、本块交易树根 `MerkleRoot`、时间戳、难度目标与 `Nonce`。篡改历史第 $k - 1$ 块的任何交易都会改变其 `MerkleRoot` 与块头哈希，导致第 $k$ 块的 `PrevHash` 断裂，迫使篡改者重解后续整条链的哈希谜题。块内 $M$ 笔交易按二叉树两两递归哈希收敛为默克尔树（Merkle tree，以叶节点成对哈希汇聚为唯一树根 `MerkleRoot` 的认证结构），支撑简化支付验证（simplified payment verification，简称 SPV，移动轻节点无需下载数百吉字节区块体即可独立核验单笔交易在链真伪的协议）。轻节点全年仅需同步约 4.2 MiB 的块头链，核验某笔交易时只索取通往树根路径上的 $\lceil \log_2 M \rceil$ 个兄弟哈希逐层拼接重算并比对块头 `MerkleRoot`（1024 笔交易仅需 10 个哈希共 320 字节）。下面的函数给出了轻节点沿兄弟路径逐层重算校验的实现。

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

在账本层，比特币舍弃了传统账户余额表，采用未花费交易输出（unspent transaction output，简称 UTXO，将每笔尚未被消费的资金面额连同其接收方公钥锁定脚本视作一张独立不可分割的数字支票）模型。全局有效账本状态由全体存活 UTXO 条目的集合构成，每条记录均由铸造它的交易哈希与输出槽位下标唯一索引。一笔合法转账交易必须出示与输入 UTXO 锁定公钥匹配的私钥数字签名，在执行瞬间将该输入 UTXO 从全局存活集合中整笔原子销毁，同时在输出端铸造总额不超输入总额的新 UTXO（例如整笔销毁 Alice 名下面额 50 的旧支票，铸造付给 Bob 的 32 单位新支票与退回 Alice 自己的 17 单位找零支票，输入与输出之间的 1 单位差额作为交易手续费，连同区块首笔无输入的创币交易奖励一并归出块矿工所有）。任何企图在同一条链后续交易中重复引用已销毁条目的二次花费（double spending，简称双花，即将同一笔数字资金重复支付给不同收款方的欺诈行为），都会因目标条目已不在存活集合内而被全体全节点确定性拦截，同时互不相交的不同 UTXO 交易还可在全节点验签阶段天然并行核验。

## 工作量证明概率终局与权益证明罚没机制

广域流言传播延迟会令不同矿工偶尔同时在同一父块 $B_0$ 后挖出合法块 $B_{1a}$ 与 $B_{1b}$ 形成短暂分叉。中本聪共识遵循最大累计工作量主链原则（等难度下即最长链），矿工始终在所见累计工作量最大的分支后继续挖矿；一旦某侧率先延伸出 $B_{2a}$，全网诚实算力立即切向胜出主链，落败孤块 $B_{1b}$ 及其内部冲突双花交易被自动废弃。

这种追加巩固机制提供的是概率终局性（probabilistic finality，交易被分叉逆转的概率随确认深度呈指数衰减，但在有限步内非零）。设攻击者算力占比 $q < 0.5$、诚实算力占比 $p = 1 - q$，商户等待交易后追加 $z$ 个确认块期间，攻击者暗链出块数服从均值 $\lambda = z q / p$ 的泊松分布，最终追平反超主链实施双花的概率为

$$P(z) = 1 - \sum_{k=0}^{z} \frac{\lambda^k e^{-\lambda}}{k!}\left(1 - \left(\frac{q}{1 - q}\right)^{z - k}\right)$$

下面的函数实现了中本聪泊松追赶概率计算，用以评估不同算力威胁下的安全确认深度。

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

定量评估表明，$q = 10\%$ 时等待惯例 $z = 6$ 个确认块（约 60 分钟），双花逆转率仅 $0.0243\%$；当敌手算力升至 $q = 30\%$ 时，$z = 6$ 仍有 $13.21\%$ 逆转风险，须拉长至 $z = 24$ 块才压低到 $0.0811\%$。若攻击者集结过半算力（$q \ge 0.5$，即 51% 算力攻击），则可改写近期历史实施双花或审查交易，但仍无法伪造他人私钥签名盗取静态资产；自私挖矿（selfish mining，故意扣块诱使诚实算力空转的博弈策略）研究进一步指出，攻击者掌握 25% 至 33.3% 算力即可获取超额收益。

对比可见，许可制 BFT 具备亚秒级确定终局、数千至上万每秒交易吞吐与极低能耗，却受限于封闭名册；比特币 PoW 实现了万级节点无许可自由出入，但为压低广域孤块率限制了块容量与 10 分钟间隔，主网吞吐仅每秒约 7 笔且能耗高昂。为此，现代公链转向权益证明（proof of stake，简称 PoS，将原生代币锁定于链上合约充当保证金，按质押资本权重抽签分配出块与投票权的抗女巫机制），如下图所示。

![面对开放网络零成本伪造身份的女巫攻击，工作量证明以算力最长链提供概率终局，权益证明则靠质押抽签、检查点投票与双签罚没实现确定终局。](fig/pow_pos_consensus.svg){width=94%}

在以太坊 Gasper 等混合 PoS 架构中，验证者锁定规定质押金（如 32 枚 ETH）无许可准入，伪造虚拟身份无法放大质押权重，同时免除哈希竞赛使能耗降低逾 99.9%。协议在区块树之上叠加三分之二质押权重的拜占庭检查点投票（Casper FFG），并引入密码学罚没（slashing，一旦检出某验证者在同一高度或交错检查点为冲突分叉双签，直接在链上销毁其大额质押本金并驱逐出局的惩罚机制），根治了早期权益证明在多条分叉链上零成本同时下注的无利害关系顽疾，恢复了分钟级经济确定性终局。

## 确定性智能合约沙箱、燃气边界与分层扩容

比特币脚本刻意去除了循环与复杂共享状态。2014 年，Vitalik Buterin 与 Gavin Wood 提出以太坊（Ethereum）[^4310-wood-2014]，将区块链升级为内置图灵完备虚拟机的通用确定性复制状态机，支持部署不可篡改的智能合约（smart contract，驻留链上固定地址并按公开字节码驱动状态演进的确定性程序）以构建借贷、自动做市商等去中心化应用（decentralized application，简称 DApp）。

[^4310-wood-2014]: 以太坊账户世界状态默克尔帕特里夏前缀树、以太坊虚拟机确定性字节码语义与燃气预扣回滚规范由 Gavin Wood 在《Ethereum, A Secure Decentralised Generalised Transaction Ledger》（Ethereum Yellow Paper，2014 年）中定义；公开内存池抢跑与最大可提取价值研究参见 Philip Daian 等人《Flash Boys 2.0》（IEEE Symposium on Security and Privacy，2020 年）。

以太坊采用 20 字节地址索引的账户模型，分为私钥控制的外部拥有账户（externally owned account，简称 EOA，含余额 `balance` 与防重放计数器 `nonce`）和代码驱动的合约账户（增设不可变字节码哈希 `codeHash` 与键值存储根 `storageRoot`）。全网账户与合约存储统一编码进默克尔帕特里夏前缀树（Merkle Patricia trie，简称 MPT，融合公共前缀路径压缩与默克尔哈希认证的持久化键值树），块内局部状态变更仅需沿修改路径写时复制即可在 $O(\log |S|)$ 内算出新全局状态根 `stateRoot`。

合约运行在 256 位栈式以太坊虚拟机（Ethereum Virtual Machine，简称 EVM，隔离底层宿主机差异的确定性字节码沙箱）内。为确保全球异构节点重放得出逐位一致的 `stateRoot`，EVM 严禁浮点数、宿主机本地墙上时钟、本地文件与外部网络套接字调用，仅允许读取区块头固化的全网常量。针对开放网络上图灵完备循环的不可判定停机问题与死循环拒绝服务威胁，EVM 引入燃气（Gas，度量每条字节码指令消耗全网计算与持久化存储负担的计费单位），其执行边界如下图所示。

![确定性虚拟机按字节码扣减预付燃气并在耗尽时原子回滚业务状态，合约内部则须遵循先清零账本再发起外部转账的检查生效交互顺序防范重入。](fig/evm_gas_cei.svg){width=94%}

每条指令按物理开销明码标价（普通算术跳转 `STEP` 仅耗 3 燃气，持久化写状态树 `SSTORE` 达 5000 至 20000 燃气）。交易启动前按 `gas_limit * gas_price` 预扣最高手续费，执行中逐指令扣减并在正常停机时退还余量。一旦累计消耗触及上限触发燃气耗尽（`Out-of-Gas`），虚拟机当场停机，利用交易前快照将所有余额转账与合约存储修改全量原子回滚，但预付手续费全额划归区块提议者以补偿验证算力，迫使死循环攻击者自付代价后停机。

在工程实践中，合约开发须严防三类系统边界陷阱。第一类是跨合约重入（reentrancy，合约甲未清零内部账本前便向外部合约乙转账触发其收款回调，被乙递归重入提款接口抽干资金池，如 2016 年 The DAO 被盗事件）；防御铁律是遵循检查生效交互模式（checks-effects-interactions，简称 CEI，严格按先校验条件、再先行清零修改内部状态变量、最后才发起外部调用转移控制流的顺序编码）。第二类是预言机（oracle，将链下现实世界行情或事件经多方签名喂入封闭链上沙箱的桥接服务）的数据源诚实性边界。第三类是公开内存池引发的最大可提取价值（maximal extractable value，简称 MEV，出块者或套利者窥探待打包明文交易并通过重排顺序实施抢跑或夹击套利），说明共识全序并不自动保证定序公平，催生了加密内存池与提议者组装者分离架构。下面两段代码分别展示了燃气耗尽时的非对称原子回滚与 CEI 防重入逻辑。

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

定量追踪可见，合法程序耗费 5003 燃气将 `counter` 写为 1；随后首步改写 `counter` 为 999 并跳入死循环的交易在耗尽 6000 燃气上限时被强制回滚，`counter` 保持为 1 且全额扣除 6000 手续费；在存有诚实储户 200 单位与攻击者 100 单位的金库中，脆弱顺序被递归钩子抽干全部 300 单位，而 CEI 顺序在回调前已将攻击者存款归零，严格限提 100 单位。

受制于全网节点全复制串行重放字节码，一层主网（Layer-1）吞吐仅每秒数十笔；若盲目放大单块燃气上限，MPT 状态树随机磁盘读写带宽与内存门槛将急剧膨胀并挤出普通验证者，损害去中心化抗审查性（即去中心化、安全性与吞吐难以在单层同时兼得的不可能三角）。主流破局方案是分层解耦的二层汇总（Layer-2 Rollup，将高频批量执行移至链下二层集群，仅将高倍率压缩的交易批次与状态根发回一层主网结算的分层扩容架构），如下图所示。

![二层汇总架构将链下高频批量执行同一层数据可用性锚定分离，并分化出七天挑战期欺诈证明的乐观汇总与密码学有效性证明即时终局的零知识汇总。](fig/layer2_rollup.svg){width=94%}

二层定序器在链下高速批量接收并执行数千笔交易推进状态根 $R_{\text{old}} \to R_{\text{new}}$，随后仅将高倍率无损压缩并聚合签名后的交易批次原始字节流连同前后状态根写入一层主网锚定数据可用性（data availability，简称 DA，保证即便二层定序器集群全体恶意停摆或拒绝服务，世界上任何第三方仍可仅凭一层公开托管的历史批次字节流完整重算出二层所有账户的最新合法状态并自助撤回资产）。由于一层全节点无需逐笔重跑昂贵字节码，单笔二层交易分摊的一层结算燃气直接下降数十倍，并围绕一层合约如何确信上报的新状态根 $R_{\text{new}}$ 绝无伪造分化为两条技术路线。

乐观汇总（Optimistic Rollup，代表系统包括 Arbitrum 与 Optimism）采取乐观采信加事后博弈纠错机制，定序器提交批次与 $R_{\text{new}}$ 时锁定高额保证金，一层合约开启约 7 天挑战期；一旦链下诚实观察者重放发现状态根造假，立即发起交互式二分查找协议，经对数轮链上问答将数亿步执行轨迹的分歧精确锁定至唯一一条虚拟机指令，最终仅让一层合约重放那单步指令完成欺诈证明（fraud proof，凭单步确定性重放证伪整批非法状态转移的裁决机制），当场回滚非法批次并罚没造假者保证金，链下计算负担极轻但跨层提现须等待 7 天挑战窗口届满。零知识汇总（ZK-Rollup，代表系统包括 StarkNet 与 zkSync）采取事前密码学自证路线，由链下并行证明集群采用简洁非交互式知识论证（succinct non-interactive argument of knowledge，简称 SNARK）或可扩展透明知识论证（scalable transparent argument of knowledge，简称 STARK），将整批数千笔交易的完整虚拟机执行轨迹编码为算术电路约束并生成仅数百至数千字节的零知识有效性证明（validity proof，使验证者无需重跑交易即可在数学上确信 $R_{\text{new}}$ 是合法演化的唯一正确结果）；一层验证合约仅耗常数或对数级燃气完成数学验算，验算通过的当个区块内 $R_{\text{new}}$ 即刻获得不可推翻的密码学确定性终局，彻底免除 7 天提现等待，其工程代价则是链下生成零知识证明需投入可观的专用并行算力。下表将四类典型分布式状态机范式置于统一坐标系下对照。

| 共识与状态机范式 | 准入边界与容错假设 | 正常态通信与终局延迟 | 吞吐量级与核心系统权衡 |
|---|---|---|---|
| 机房崩溃容错（Paxos 与 Raft） | 受控机房许可制，$N \ge 2f + 1$ 容停机 | 主从单轮线性 $O(N)$，毫秒级确定终局 | 每秒数万笔，延迟极低但无法抵御恶意双面发包 |
| 联盟拜占庭容错（PBFT 与 HotStuff） | 跨机构认证许可制，$N \ge 3f + 1$ 容双面恶意 | 三阶段 $O(N^2)$ 至门限星型 $O(N)$，亚秒至秒级确定终局 | 每秒数千至上万笔，抗双面欺骗但受限于封闭名册 |
| 工作量证明公链（Bitcoin PoW） | 开放无许可对等网，诚实物理算力过半 | 流言广播配 10 分钟哈希出块，约 60 分钟概率终局 | 每秒约 7 笔，免审批抗女巫自由进出但能耗高昂 |
| 权益证明配二层汇总（PoS 加 Rollup） | 链上质押开放准入，诚实质押权重超三分之二 | 委员会投票配双签罚没，分钟级检查点确定终局 | 一层每秒数十笔、二层每秒数千笔，兼顾低能耗与高吞吐 |

从单一受控机房内假定节点诚实停机的崩溃容错协调，到跨机构联盟抵御两面派欺骗的拜占庭法定人数协议，再到开放公网融合稀缺资源博弈、哈希认证树与确定性计量沙箱的分层可验证状态机，分布式系统软件在信任假设逐级放宽的演进中构筑起了严密自洽的可信计算基石。

## 参考来源

| 来源类型 | 课程、论文或技术规范 | 核心对应内容 |
|---|---|---|
| 大学课程 | 麻省理工学院 6.5840（原 6.824）《Distributed Systems》（2024 年春季）第 19 至 20 讲 | 许可制拜占庭容错状态机复制、比特币工作量证明分叉收敛与区块链系统权衡 |
| 奠基论文 | Leslie Lamport, Robert Shostak, Marshall Pease,《The Byzantine Generals Problem》, ACM TOPLAS, 1982 | 拜占庭将军问题形式化建模、口头消息三节点一叛徒不可解反例与 $3f + 1$ 容错下界 |
| 经典论文 | Miguel Castro, Barbara Liskov,《Practical Byzantine Fault Tolerance》, USENIX OSDI, 1999 | 异步网络安全性下 PBFT 预准备、准备、提交三阶段广播、视图切换与检查点回收 |
| 前沿论文 | Maofan Yin 等,《HotStuff: BFT Consensus with Linearity and Responsiveness》, ACM PODC, 2019 | 门限签名星型拓扑聚合、法定人数证书 QC 与链式三阶段区块流水线线性通信共识 |
| 奠基白皮书与论文 | Satoshi Nakamoto,《Bitcoin: A Peer-to-Peer Electronic Cash System》, 2008；Ittay Eyal, Emin Gün Sirer,《Majority is not Enough》, FC, 2014 | 工作量证明抗女巫机制、默克尔树 SPV 轻节点验证、UTXO 账本、泊松追赶概率与自私挖矿阈值 |
| 共识协议论文 | Vitalik Buterin, Virgil Griffith,《Casper the Friendly Finality Gadget》, arXiv:1710.09437, 2017 | 权益证明质押准入、三分之二质押权重混合拜占庭检查点终局与密码学双签罚没机制 |
| 技术黄皮书与安全论文 | Gavin Wood,《Ethereum: A Secure Decentralised Generalised Transaction Ledger》, 2014；Philip Daian 等,《Flash Boys 2.0》, IEEE S&P, 2020 | 账户世界状态默克尔帕特里夏树、确定性 EVM 沙箱燃气耗尽原子回滚与公开内存池最大可提取价值 |
