# 安全存储与匿名通信

在 9.1.4 中，关联数据认证加密（Authenticated Encryption with Associated Data，简称 AEAD，指单次封装同时保护密文机密性、密文完整性及明文关联包头完整性的密码学原语）、密码学哈希、临时密钥交换与数字签名共同构筑了传输层安全协议（TLS 1.3）。然而点对点加密信道仍留有两道深层信任难题。在持久化存储一侧，数太字节数据托管于不受物理控制的远端云存储服务器后，服务器本身可能被入侵或主动篡改、回滚历史状态，本地仅存数十字节可信状态的轻量级客户端必须能够按需核验单块数据完整性与新鲜性。在网络传输一侧，TLS 保护了报文载荷，却把外层 IP 源宿地址、端口、连接起止时刻、字节数与到达间隔等通信元数据暴露给沿途路由器与主干网窃听者，在新闻调查、商业并购与隐私联络场景下足以直接泄露核心关系网。

延续 9.1.1 的最小可信计算基（Trusted Computing Base，简称 TCB，指一旦失效便危及全局安全目标的最小软硬件与固件集合）标尺，并衔接 9.1.4 的密码原语、4.3.3 与 4.3.4 的分布式一致性、9.1.6 的硬件单调计数器及 9.1.8 的纠删码容错，本节沿“将对远端存储与沿途路由的信任收缩至极限”的主线，依次展开可验证哈希树、多用户分叉一致性存储，以及权衡匿名强度、延迟与带宽的匿名抗审查通信架构。

## 默克尔哈希树与按需块级核验

设客户端将数太字节的虚拟磁盘镜像托管至不可信云存储服务器，并按需随机读取任意 4 KiB 数据块。客户端本地受保护存储仅容得下数十字节校验状态，却要求读回的任意块一旦发生单比特篡改即被检出。

直接套用扁平哈希会陷入两难。对整卷文件算唯一一枚 32 B 的 SHA-256 摘要存于本地，每次随机读 4 KiB 却需拉回整卷数太字节数据重算全局摘要；若将大卷切分为 $N$ 块并把全部 $N$ 枚块哈希常驻本地可信内存，校验表又随容量呈 $O(N)$ 线性膨胀，十亿（$2^{30}$）数据块的校验表便高达 32 GiB，违背轻客户端最小可信计算基约束。

为同时兼顾本地常数级 32 B 可信状态与远端 $O(\log N)$ 按需校验开销，Ralph Merkle 提出了默克尔哈希树（Merkle Hash Tree，指将全部底层数据块作为平衡二叉树叶节点自底向上逐层归并哈希、最终收敛为唯一顶层树根摘要的分层校验结构）[^915-1]。底层数据块 $B_0, \dots, B_{N-1}$ 逐层归并至唯一 32 B 树根 $R$。由于密码学哈希兼具抗碰撞性与抗第二原像性（9.1.4），底层任意块翻转 1 比特都会沿父路径连锁改变树根 $R$；客户端只要在本地可信内存守住这枚 32 B 树根，整棵树下辖十亿块的内容与位置即被唯一锚定。

工程实现默克尔树时，必须对叶节点与内部节点实施域分离（Domain Separation，指为不同语义角色的哈希输入前置互斥标签字节以防攻击者跨角色伪装原像的设计原则）。若叶哈希与内部父哈希共用裸函数 $H(X)$，则内部节点 $h_{01} = H(h_0 \parallel h_1)$ 会暴露跨层第二原像伪装漏洞：恶意服务器无需攻破 SHA-256，只需将 32 B 的 $h_0$ 与 $h_1$ 拼成 64 B 伪造数据块 $B_{\text{fake}} = h_0 \parallel h_1$ 返回并截短一层路径，客户端求叶哈希恰得 $h_{01}$，在块长与树深未固定时便会误认伪造数据为合法叶块。IETF 证书透明度标准 RFC 6962 为此规定叶哈希前置单字节 `0x00`、内部节点前置单字节 `0x01`[^915-2]：

$$h_{\text{leaf}}(B_i) = H(\texttt{0x00} \parallel B_i), \qquad h_{\text{node}}(L, R) = H(\texttt{0x01} \parallel L \parallel R)$$

两类原像首字节严格互斥，跨层伪装等价于正面攻破 SHA-256 抗第二原像性。当总块数 $N$ 非 2 的整数次幂时，RFC 6962 取严格小于区间长度 $n$ 的最大 2 的整数次幂 $k = 2^{\lfloor \log_2(n-1) \rfloor}$，将前 $k$ 块划归左满子树、后 $n - k$ 块递归划归右子树，无需补齐空块即可映射出唯一树根。

读取第 $i$ 块 $B_i$ 时，服务器一并附带从叶节点 $h_i$ 通往树根 $R$ 路径上的全部旁侧兄弟哈希，构成包含性证明（Inclusion Proof，亦称默克尔审计路径，指用于配合目标块自底向上重构树根的对数级兄弟哈希序列）。域分离规则与单块包含性证明核验如下图所示。

![默克尔哈希树的 0x00/0x01 域分离规则、对数级兄弟节点包含性证明核验流程以及阻断 64 B 内部节点冒充叶块攻击的原理。](fig/merkle_domain_inclusion.svg){width=92%}

如图所示，读取 4 块树中的 $B_2$ 时，服务器返回 $B_2$ 及兄弟哈希 $h_3$ 与 $h_{01}$。客户端依次计算 $h_2 = H(\texttt{0x00} \parallel B_2)$、$h_{23} = H(\texttt{0x01} \parallel h_2 \parallel h_3)$ 与候选根 $R' = H(\texttt{0x01} \parallel h_{01} \parallel h_{23})$，最后以常数时间比对 `hmac.compare_digest` 核验 $R' = R_4$。带域分离的默克尔树构造与包含性证明实现如下所示。

```python
def merkle_leaf_hash(block: bytes) -> bytes:
    """对叶节点数据块前置 0x00 域分离字节后计算 SHA-256 摘要。"""
    return hashlib.sha256(b"\x00" + block).digest()


def merkle_node_hash(left: bytes, right: bytes) -> bytes:
    """对左右子哈希前置 0x01 域分离字节后计算内部节点 SHA-256 摘要。"""
    return hashlib.sha256(b"\x01" + left + right).digest()


def merkle_tree_hash(blocks: list[bytes]) -> bytes:
    """按 RFC 6962 二分拆分规则递归计算任意非空块序列的默克尔树根。"""
    n = len(blocks)
    if n == 0:
        return hashlib.sha256(b"").digest()
    if n == 1:
        return merkle_leaf_hash(blocks[0])
    k = 1 << ((n - 1).bit_length() - 1)
    return merkle_node_hash(merkle_tree_hash(blocks[:k]), merkle_tree_hash(blocks[k:]))


def merkle_inclusion_proof(blocks: list[bytes], index: int) -> list[tuple[str, bytes]]:
    """为第 index 个数据块生成自底向上的 O(log N) 兄弟节点包含性证明路径。"""
    n = len(blocks)
    if n <= 1:
        return []
    k = 1 << ((n - 1).bit_length() - 1)
    if index < k:
        return merkle_inclusion_proof(blocks[:k], index) + [("R", merkle_tree_hash(blocks[k:]))]
    return merkle_inclusion_proof(blocks[k:], index - k) + [("L", merkle_tree_hash(blocks[:k]))]


def merkle_verify_inclusion(block: bytes, proof: list[tuple[str, bytes]], root: bytes) -> bool:
    """客户端仅凭本地 32 B 可信树根与兄弟哈希路径核验单块数据完整性。"""
    cur = merkle_leaf_hash(block)
    for side, sibling in proof:
        cur = merkle_node_hash(cur, sibling) if side == "R" else merkle_node_hash(sibling, cur)
    return hmac.compare_digest(cur, root)
```

定量核算 4 TiB（$2^{42}$ B）云盘按 4 KiB（$2^{12}$ B）切分时的开销：底层共含 $N = 2^{30} \approx 1.07 \times 10^9$ 个叶块，树高 $\log_2(2^{30}) = 30$。相比扁平哈希表的 32 GiB 本地状态与整卷单哈希的 $2^{30}$ 倍读放大，默克尔树仅需本地保存 32 B 树根，每次随机读附带的包含性证明仅重

$$S_{\text{proof}} = \lceil \log_2 N \rceil \times 32\text{ B} = 30 \times 32\text{ B} = 960\text{ B}$$

相对 4096 B 数据块的带宽附加率为 $23.4\%$；若对象存储采用 64 KiB 块，树高降至 26 层、证明仅 832 B，附加率跌至 $1.27\%$，客户端仅需微秒级短哈希重算即可确证块完整性。

## 只读追加透明日志与前缀一致性证明

将默克尔树推广至持续增长的事件流，便构成只读追加透明日志（Append-Only Verifiable Transparency Log，指仅允许末尾顺序追加记录并周期发布签名树根、供外部低成本核查历史完整性的防篡改日志）[^915-2]。在 9.1.4 的证书透明度（Certificate Transparency，简称 CT，指要求证书颁发机构将每张已签发证书写入公开透明日志以暴露冒签的审计机制）、防范 9.1.1 供应链投毒的开源签名审计（如 Sigstore Rekor）以及 Git 默克尔有向无环图与区块链轻节点简单支付核验（SPV）中，透明日志均承担着公开监督中枢的角色。

日志运营服务器本身同样不受无条件信任。若某证书机构昨日违规签发冒牌证书写入 4 条记录的日志（对外广播树头 $(4, R_4)$），今日日志扩至 6 条并公布新树头 $(6, R_6)$ 时服务器暗中删改了昨日记录，单点包含性证明无法察觉历史缺损。为此系统引入一致性证明（Consistency Proof，指仅用至多 $2\lceil \log_2 n \rceil$ 枚中间子树根同时重构旧树根与新树根、从数学上证明旧历史原封未动构成新树前缀的凭证），其核验机理如下图所示。

![只读追加透明日志由 4 条记录增长至 6 条记录时的前缀一致性证明机理，审计员凭本地旧根与单枚增量子树根即可阻断历史篡改。](fig/merkle_consistency_log.svg){width=92%}

审计员本地留存旧树头 $(4, R_4)$ 后，面对新树头 $(6, R_6)$ 仅需接收增量子树根 $h_{45}$ 这唯一一枚 32 B 哈希，本地核验 $H(\texttt{0x01} \parallel R_4 \parallel h_{45}) = R_6$ 即可确证前 4 条历史记录毫发无损；一旦服务器暗改历史记录 $B_1$，重构出的旧根必与 $R_4$ 失配。支持任意非 2 的幂增长的一致性证明实现如下所示。

```python
def merkle_consistency_proof(old_size: int, blocks: list[bytes]) -> list[bytes]:
    """生成只读追加透明日志的前缀一致性证明节点序列。"""
    if not (1 <= old_size <= len(blocks)):
        raise ValueError("old_size out of range")
    return _subproof(old_size, blocks, True)


def merkle_verify_consistency(
    old_size: int, new_size: int, old_root: bytes, new_root: bytes, proof: list[bytes]
) -> bool:
    """用 O(log N) 个节点核验新树是旧树的严格只读追加扩展且历史未遭篡改。"""
    if not (1 <= old_size <= new_size):
        return False
    it = iter(proof)

    def walk(m: int, n: int, complete: bool) -> tuple[bytes, bytes]:
        if m == n:
            h = old_root if complete else next(it)
            return h, h
        k = 1 << ((n - 1).bit_length() - 1)
        if m <= k:
            lo, ln = walk(m, k, complete)
            rn = next(it)
            return lo, merkle_node_hash(ln, rn)
        ro, rn = walk(m - k, n - k, False)
        lb = next(it)
        return merkle_node_hash(lb, ro), merkle_node_hash(lb, rn)

    try:
        ro, rn = walk(old_size, new_size, True)
    except StopIteration:
        return False
    return next(it, None) is None and hmac.compare_digest(ro, old_root) and hmac.compare_digest(rn, new_root)
```

静态大卷与只读追加日志四类校验机制的开销对比汇总如下表所示。

| 校验方案 | 客户端本地可信状态 | 单次核验传输开销 | 核心核验能力与工程适用场景 |
| --- | --- | --- | --- |
| 整卷单一哈希 | 32 B（常数级） | $O(N)$ 全卷下载 | 仅适合整文件一次性校验，无法支持随机按需单块读 |
| 扁平分块哈希表 | $32 N$ B（线性膨胀） | 0 B 附加证明 | 仅适合小对象；4 TiB 按 4 KiB 分块需 32 GiB 可信内存 |
| 默克尔包含性证明 | 32 B（常数级） | $32\lceil \log_2 N \rceil$ B | 超大规模云盘随机块防篡改；4 TiB 单块证明仅 960 B |
| 默克尔一致性证明 | 32 B 旧根与旧长度 | 至多 $64\lceil \log_2 N \rceil$ B | 证书透明度与供应链日志审计，严防历史静默删改或回滚 |

## 不可信云存储中的机密保护与状态历史攻击

将场景扩展至支持多用户并发覆写与权限变更的通用云盘，且把远端存储服务器彻底划出 9.1.1 的可信计算基之外时，系统须依次化解机密窃取、数据伪造与状态历史欺骗三层威胁。

抵御服务器后台窥探明文，须实施客户端端到端加密（Client-Side End-to-End Encryption，指明文与对称加密密钥永不离开受控客户端、服务器仅保存密文与密钥封装体的架构）。客户端新建每个文件或分段时，本地独立随机抽取文件加密密钥（File Encryption Key，简称 FEK，指专用于加密单个文件块的对称密钥），调用 9.1.4 的 AES-GCM 或 XChaCha20-Poly1305 加密数据块，并将逻辑路径与块偏移纳入关联数据（AAD）以防跨文件调包密文块。多用户共享目录再以目录级对称群组密钥封装各文件 FEK，并用每位协作者公钥分别封装群组密钥。当某成员离职需撤销权限时，由于不可信服务器可能已留存旧密文与旧封装密钥，客户端须采用惰性重加密（Lazy Revocation，指权限撤销后立即轮换目录群组密钥、仅在新写入数据时启用新密钥以阻断被撤销成员解密后续更新的策略），避免重写海量历史密文。

抵御服务器凭空捏造或篡改数据块，系统将目录元数据与密文块组织为整卷默克尔哈希树，由写入客户端用自身私钥签署最新 32 B 树根（9.1.4）后上传。服务器无用户私钥，既无法伪造新树根，也无法篡改树下任意字节。

然而即便同时具备端到端认证加密、域分离默克尔树与数字签名，恶意服务器无需破解任何密码算法，仍能发动两类状态历史攻击击穿静态验签，其机理如下图所示。

![恶意存储服务器绕过静态数字签名的两类状态历史攻击：左侧单用户回滚重放合法旧根，右侧多用户分叉视图欺骗制造两条各自验签自洽的平行历史。](fig/storage_history_attacks.svg){width=92%}

第一类是回滚与陈旧重放攻击（Rollback and Replay Attack，指恶意服务器隐藏最新合法提交、原样返回用户此前亲手签名的旧树根以迫使客户端倒退至旧状态的攻击）。设用户先签署上传含旧漏洞配置或失效权限表的 $\text{Sig}_U(R_{\text{old}})$，随后修补并签署 $\text{Sig}_U(R_{\text{new}})$；当用户更换终端拉取最新状态时，服务器隐瞒 $R_{\text{new}}$ 并重放旧真迹 $\text{Sig}_U(R_{\text{old}})$ 与匹配旧块。静态验签与默克尔路径均合法，客户端便静默回退至带漏洞旧版。单用户多设备尚可在本地随身存储记录递增版本号拦截回滚，但无实时直连的多用户异步协作中，乙从未见过甲数分钟前是否提交新版，单凭静态验签无从判别服务器是否谎报陈旧状态。

第二类正是利用多用户异步盲区实施的分叉视图攻击（Forking Attack，亦称两面派欺骗 Equivocation，指恶意服务器向不同用户隐瞒彼此更新、令各方分别在各自验签自洽的平行历史分支上长期隔离演进的攻击）。如图右侧所示，甲与乙自共同基线 $R_0$ 起被服务器暗中隔离：服务器向甲展示含甲更新的分支 A 而隐瞒乙的补丁，同时向乙展示含乙补丁的分支 B 而隐瞒甲的提交。双方客户端核验的每枚签名均真实有效，却在不知情下长期分裂于平行历史中。

## 版本向量交叉签名与分叉一致性防线

在无额外可信硬件的不可信服务器上，分布式理论先确立了一道下界：只要用户间无直接实时通信、一切同步经由恶意服务器中转，任何纯软件协议都无法阻止服务器在某一瞬间开始向乙隐瞒甲刚完成的最新写入（服务器总可假装甲此刻恰好断网）。既然无法阻挡分叉的第一步，David Mazières 与 Dennis Shasha 提出了反制安全规约分叉一致性（Fork-Linearizability，亦称分叉线性一致性，指服务器诚实时保证强线性一致性、一旦制造任何分叉便迫使涉事分支永久不可合并并在带外对账时必露罪证的规约）[^915-3]，并由 Jinyuan Li 等人实现为安全网络文件系统 SUNDR（Secure Untrusted Data Repository）[^915-4]。

分叉一致性呼应 4.3.3 的线性一致性（Linearizability，指并发读写按单一全局时间线原子生效的强一致性标尺），给出严格二选一保证：服务器诚实时全体读写满足线性一致性；一旦服务器在任一时刻向甲乙隐瞒彼此更新造成分叉，此后直至终结，服务器便永远无法再让甲看见乙的任何后续写入、或让乙看见甲的任何后续写入，任何缝合分支的企图都会当场触发密码学冲突报警。

SUNDR 的核心机制是每用户单调递增的版本向量（Version Vector，指为每位用户分配独立序号槽位并仅允许本人递增以刻画全局因果进度的键值映射）交叉签名。全体用户的版本槽组成版本向量 $V = [\text{甲}\mapsto c_{\text{甲}}, \text{乙}\mapsto c_{\text{乙}}, \dots]$。每次读写前，客户端甲须向服务器拉取全员最新签名版本结构声明，在本地依次执行三步审计：首先核验甲自身槽位不低于本地持久记忆（防自身回滚）；其次按偏序定义 $V_1 \le V_2 \iff \forall u,\, V_1[u] \le V_2[u]$ 逐对校验全部用户的最新签名版本向量能否排成无分叉的严格全序链；仅当前两步通过，甲才递增自身槽位、原样继承其余用户最新槽位，并用私钥签署新向量与新树根后上传。其反制机理如下图所示。

![SUNDR 每用户单调版本向量交叉签名迫使分叉操作立即产生偏序不可比向量，从而阻止分支合并并在带外对账时捕获服务器作恶铁证。](fig/sundr_fork_linearizability.svg){width=92%}

如图所示，基线 $V_0 = [\text{甲}1, \text{乙}1]$ 之后，甲提交更新签出 $V_{\text{甲}} = [\text{甲}2, \text{乙}1]$；服务器为向乙隐瞒甲的更新，喂给乙旧基线 $V_0$，诱使乙签出 $V_{\text{乙}} = [\text{甲}1, \text{乙}2]$。这两枚签名向量立即陷入偏序不可比（甲分量 $2 > 1$ 而乙分量 $1 < 2$，既无 $V_{\text{甲}} \le V_{\text{乙}}$ 亦无 $V_{\text{乙}} \le V_{\text{甲}}$）。此后服务器若试图把乙的任意后续更新交给甲，甲核对本地 $V_{\text{甲}}$ 立刻发现偏序冲突并当场抓获作恶铁证。因此恶意服务器只能将甲乙永久隔绝，而两人只需偶尔在即时通讯群或邮件签名中带外互换一次 32 B 最新摘要（Gossip 对账），分叉欺骗便百分百暴露。版本向量偏序比较与分叉审计实现如下所示。

```python
def compare_version_vectors(va: dict[str, int], vb: dict[str, int]) -> str:
    """比较两份多用户单调版本向量的偏序关系，检出互不支配的分叉视图。"""
    users = set(va) | set(vb)
    a_le_b = all(va.get(u, 0) <= vb.get(u, 0) for u in users)
    b_le_a = all(vb.get(u, 0) <= va.get(u, 0) for u in users)
    if a_le_b and b_le_a:
        return "equal"
    if a_le_b:
        return "before"
    if b_le_a:
        return "after"
    return "fork"


def audit_sundr_views(
    local_vv: dict[str, int], server_views: list[dict[str, int]]
) -> dict[str, bool]:
    """核验不可信存储服务器返回的视图集合是否存在旧版本回滚或跨用户分叉欺骗。"""
    rollback = any(compare_version_vectors(local_vv, v) in ("after", "fork") for v in server_views)
    fork = any(
        compare_version_vectors(server_views[i], server_views[j]) == "fork"
        for i in range(len(server_views))
        for j in range(i + 1, len(server_views))
    )
    return {"rollback_detected": rollback, "fork_detected": fork, "linearizable": not (rollback or fork)}
```

对于金融账本等连短暂分叉都不容忍的场景，可补入极小独立信任锚点将分叉一致性升级为无分叉强线性一致性。路径一衔接 9.1.6 的硬件可信单调计数器（Hardware Trusted Monotonic Counter，指封装在安全芯片内部、只增不减且断电不丢失的防回滚计数器）与可信执行环境（Trusted Execution Environment，简称 TEE，指由处理器硬件隔离并支持远程证明的安全飞地），强制每次树根更替绑定飞地递增序号，物理剥夺同序号双签能力。路径二衔接 4.3.4 的拜占庭容错共识（Byzantine Fault Tolerance，简称 BFT，指在部分节点任意作恶下仍维持全局一致的协议族），提交新版本摘要时向分属不同机构的 $3f + 1$ 台轻量见证节点（仅存数十字节摘要）征集至少 $2f + 1$ 票法定人数联署；只要作恶见证人不超过 $f$ 台，任意两份合法联署必在至少一台诚实见证节点相交，从而在写入当场消灭分叉。

## 洋葱路由、定长信元与双向匿名隐藏服务

收缩完存储侧信任边界后，第二条战线转向通信链路。TLS 1.3 加密了载荷，但外层包头的源宿 IP 地址、端口、起止时刻、总字节数与分组到达间隔等通信元数据（Metadata，指不涉及正文却完整记录通信双方身份、时段与流量轮廓的外围属性）仍完全暴露在光纤与无线信道上。观察者无需破密，仅凭某高管住宅地址深夜连续向特定并购律所邮件网关发送高流量，或某内网终端向调查记者服务器突发上传 50 MB 数据，即可还原核心关系网。单跳虚拟专用网（Virtual Private Network，简称 VPN，指借单一加密代理服务器转发流量的架构）虽能向目标站隐藏客户端地址，代理商本身仍同时握有源地址与目标站映射，存在单点泄密隐患。

为消除任何单点同时知晓源与宿的隐患，Paul Syverson 等人提出洋葱路由（Onion Routing，指将报文嵌套多层加密壳并经多跳中继逐层剥离转发以切断单点源宿关联的匿名模型），Roger Dingledine、Nick Mathewson 与 Paul Syverson 于 2004 年将其演进为第二代低延迟匿名网络 Tor（The Onion Router）[^915-5]。在 Tor 中，志愿者中继向半可信目录权威上报公钥与带宽，权威多数派联署发布统一的目录共识（Directory Consensus，指防止恶意目录向特定目标单独投喂恶意中继清单的全网一致签名节点表）。客户端校验共识后选取分属不同自治域的三跳中继构建虚拟链路：入口守卫（Entry Guard，指客户端长期固定复用的少数高信誉首跳中继）、中间中继与出口中继。长期固定高信誉入口守卫是为了压低首尾同陷风险：若对手控制全网比例 $c$（如 $10\%$）的恶意中继，每次随机重抽首尾两跳时单次撞中概率虽为 $c^2 = 1\%$，建链数百次却几乎必然沦陷，固定清白入口守卫则将客户端长期留在安全域内。

选定三跳后，客户端执行逐跳渐进式密钥协商（Telescoping Circuit Construction，指借已建好的前序匿名跳隔空向下一跳完成临时密钥交换的建链流程）。客户端先与入口守卫经 TLS 与临时椭圆曲线握手 `ntor`（9.1.4）派生前向保密密钥 $K_1$；再将发往中间中继的握手消息用 $K_1$ 封装，经入口守卫代转隔空派生 $K_2$；随后将第三跳握手先后套上 $K_2$ 与 $K_1$ 经前两跳抵达出口中继派生 $K_3$。链路关闭即擦除三把临时密钥，保障前向保密。

数据传输时，Tor 强制全网中继统一封装定长信元（Fixed-Size Cell，指长度严格恒定为 514 B 的标准化协议单元，用于防止被动观察者凭分组逐跳缩小推断跳数并关联出入口报文）。客户端将短报文补齐填充并附上 16 B 端到端完整性标签，再由内向外依次叠加 $K_3$、$K_2$、$K_1$ 三层等长流式加密：

$$C_{\text{wire}} = E_{K_1}\!\bigl(E_{K_2}\!\bigl(E_{K_3}(\text{Tag} \parallel \text{Len} \parallel \text{Payload} \parallel \text{Pad})\bigr)\bigr)$$

三跳洋葱路由的定长信元封装与逐跳等长剥壳流程如下图所示。

![三跳洋葱路由通过渐进密钥协商与 514 B 定长信元逐跳原地剥壳切断单点源宿关联，并在出口跳核验端到端认证标签防御按位篡改追踪。](fig/tor_onion_peeling.svg){width=92%}

514 B 信元依次经入口守卫剥 $K_1$、中间中继剥 $K_2$、出口中继剥 $K_3$，每跳原地流式解密后仍严格维持 514 B；出口跳常数时间核验 16 B 端到端标签（阻断恶作剧中间跳按位翻转密文实施标记追踪）后转发目标站（出口至目标站仍须叠加 HTTPS 防出口窃听）。反向回包由三跳逆序套壳、客户端连剥三层还原。全程入口仅知源地址、出口仅知目标站、中间对两端皆无所知，单点失陷无法关联源宿。三跳定长信元封装与逐跳剥壳实现如下所示。

```python
def onion_wrap_cell(
    payload: bytes, hop_keys: list[bytes], hop_nonces: list[bytes], cell_size: int = 514
) -> bytes:
    """封装固定 514 B 定长洋葱信元，由内向外依次叠加出口、中间与入口三层流式加密。"""
    body_cap = cell_size - 18
    if len(payload) > body_cap:
        raise ValueError("payload exceeds fixed cell capacity")
    framed = len(payload).to_bytes(2, "big") + payload + bytes(body_cap - len(payload))
    tag = hmac.new(hop_keys[-1], hop_nonces[-1] + framed, hashlib.sha256).digest()[:16]
    cell = tag + framed
    for key, nonce in reversed(list(zip(hop_keys, hop_nonces))):
        ks = _keystream(key, nonce, cell_size)
        cell = bytes(a ^ b for a, b in zip(cell, ks))
    return cell


def onion_peel_hop(cell: bytes, hop_key: bytes, hop_nonce: bytes, is_exit: bool = False) -> bytes | None:
    """中继跳在定长信元上原地剥离一层洋葱密钥流，出口跳核验端到端完整性并还原明文。"""
    ks = _keystream(hop_key, hop_nonce, len(cell))
    peeled = bytes(a ^ b for a, b in zip(cell, ks))
    if not is_exit:
        return peeled
    tag, framed = peeled[:16], peeled[16:]
    exp = hmac.new(hop_key, hop_nonce + framed, hashlib.sha256).digest()[:16]
    if not hmac.compare_digest(tag, exp):
        return None
    plen = int.from_bytes(framed[:2], "big")
    return framed[2 : 2 + plen] if plen <= len(framed) - 2 else None
```

Tor 还借洋葱隐藏服务（Onion Service，指服务端以 `.onion` 自认证公钥域名经引荐点与随机会合点建立六跳双向匿名通道的机制）同步隐藏服务端位置。服务端先主动建三跳链路连接引荐点并将签名坐标发布至分布式哈希表（Distributed Hash Table，简称 DHT，指无中心服务器按键值哈希分散存储检索路由信息的点对点结构）；客户端在网内随机选定会合点建三跳链路并交付一次性口令，再经引荐点通知服务端携口令赴会合点完成端到端密钥交换。会合点桥接双方各三跳隧道后，六跳端到端通道上的客户、服务端与会合点彼此均不知对方真实物理地址。

## 流量关联分析、混淆网络与抗审查发布

低延迟洋葱路由在威胁模型上存在根本软肋：它明确无法抵御全域被动流量观察者（Global Passive Adversary，指能同时监听入口链路与出口链路乃至跨国主干光纤的被动窃听对手）发动的端到端时序流量关联攻击（End-to-End Timing Correlation Attack，指比对入口与出口时间窗内突发包计数序列统计相关性以配对匿名会话的去匿名化方法）。为保障网页交互体验，低延迟中继收到信元后在毫秒级立即转发而不攒批或发空包，用户固有的突发时间指纹便带着百余毫秒平移复现于出口链路。同时抄录首尾时间窗包计数序列 $X, Y$ 并计算皮尔逊相关系数（Pearson Correlation Coefficient，指衡量两条等长序列线性同步程度的归一化统计量，范围 $[-1, 1]$），数秒内即可高置信度锁定通信双方。仅监听本地接入侧的对手也可凭加密流上下行轮廓实施网站指纹识别攻击（Website Fingerprinting，指分析单侧包长与往返序列特征推断所访问网页的侧信道分析）。

若威胁模型要求硬抗全域被动观察者，系统须放弃毫秒级延迟，转向 David Chaum 奠基的混淆网络（Mixnet，指利用中继攒批洗牌、随机延迟注入与恒定掩护流量消除端到端时间与容量相关性的高延迟匿名网络）[^915-6]及其现代连续时间演进 Loopix[^915-7]（以及小群组信息论匿名方案密码学家就餐网络 DC-Net）。混淆网络依托三项手段抹除时序特征：其一是批次蓄水与洗牌乱序，节点扣留密文信元至批次阈值，剥壳更新比特形态后真随机打乱顺序发出；其二是每跳独立指数随机延迟注入（Loopix），借泊松过程无记忆性打散到达间隔；其三是恒定速率掩护流量（Cover Traffic，指客户端空闲期持续注入、外观与加密形态同真实信元不可区分的填充空包流），令接入侧观测曲线恒为方差为零的直线，出入口相关性归零。两类架构的对比如图所示。

![低延迟洋葱路由保留入口突发时间指纹（相关系数近 0.998）与高延迟混淆网络借助掩护空包和批次洗牌将出口整形为恒定流（相关系数归零）的机制对比。](fig/timing_correlation_vs_mixnet.svg){width=92%}

度量低延迟时序相关性与混淆网络恒定掩护速率整形的实现如下所示。

```python
def pearson_timing_correlation(ingress: list[int], egress: list[int]) -> float:
    """计算入口与出口时间窗包计数序列的皮尔逊相关系数，度量时序关联去匿名化风险。"""
    n = len(ingress)
    if n == 0 or n != len(egress):
        return 0.0
    mx, my = sum(ingress) / n, sum(egress) / n
    num = sum((x - mx) * (y - my) for x, y in zip(ingress, egress))
    den = math.sqrt(sum((x - mx) * (x - mx) for x in ingress) * sum((y - my) * (y - my) for y in egress))
    return 0.0 if den == 0.0 else num / den


def mixnet_constant_cover_schedule(ingress: list[int], target_rate: int) -> tuple[list[int], float]:
    """注入掩护空包并经批次缓冲将出口整形为恒定速率流，返回整形序列与带宽放大倍数。"""
    real_total = sum(ingress)
    shaped = [target_rate for _ in ingress]
    amp = (sum(shaped) / real_total) if real_total > 0 else float("inf")
    return shaped, amp
```

下面以定量算例刻画匿名三难困境（Anonymity Trilemma，指抗全域流量分析的强匿名性、低端到端延迟与低带宽开销三者无法同时兼得的基本权衡）。设定长信元总长 514 B，扣除 2 B 长度与 16 B 标签后有效载荷上限 496 B（封装效率 $96.5\%$）。在 $T = 10$ 个百毫秒窗口内，用户突发发包序列为 `[2, 18, 0, 25, 1, 0, 19, 3, 22, 10]`（共 100 枚真实信元，峰值 25 枚/窗）。不同工作点对比如下表所示。

| 匿名传输架构 | 10 窗总传输信元与字节数 | 带宽放大倍数 | 附加端到端延迟 | 出入口相关系数 | 抗全域观察能力与适用场景 |
| --- | --- | --- | --- | --- | --- |
| 低延迟三跳洋葱路由（Tor） | 100 枚（51,400 B） | 1.0 倍 | 约 180 ms | 0.9983 | 抗单点失陷，难防全域时序关联；适合交互浏览 |
| 高延迟混淆网络（活跃期，30 枚/窗） | 300 枚（154,200 B） | 3.0 倍 | 约 1.5 s | 0.0000 | 洗牌加掩护空包彻底消相关性；适合异步密电 |
| 高延迟混淆网络（静默期，均值 1 枚/窗） | 300 枚（154,200 B） | 30.0 倍 | 约 1.5 s | 0.0000 | 逾 $96\%$ 带宽搬运掩护噪声以保零方差 |

低延迟出口序列 `[2, 17, 1, 24, 2, 0, 19, 3, 21, 11]` 与入口的皮尔逊相关系数高达 $r_{\text{low-latency}} \approx 0.9983$；切入恒定 30 枚/窗、每跳均延迟 500 ms 的三跳混淆网后，相关性严格归零，却须承担 1.5 s 附加延迟与 3.0 倍（静默期 30.0 倍）带宽放大。

真实对抗中还须突破审查网关的 IP 拉黑与深度包检测（Deep Packet Inspection，简称 DPI，指审查网关解析应用层握手载荷与字节统计特征以识别阻断特定协议的技术）。由于公开目录列出了标准入口中继，审查网关可直接拉黑或注入伪造 TCP `RST` 复位连接。抗审查传输体系由三层防线构成：其一是未公开列出的秘密网桥（Bridges），按需小批量分发防全集封锁；其二是抵御 DPI 与主动探测回连的可插拔传输层混淆（Pluggable Transports，指把代理流伪装为无指纹均匀随机字节流或常规协议的传输插件），如 `obfs4` 借带外分发的节点公钥把握手与数据映射为随机字节流，未知公钥的主动探测包只会遭遇静默超时；其三是借大型 CDN 泛播节点掩护的域前置与 TLS 1.3 加密客户端问候（Encrypted Client Hello，简称 ECH，指用 CDN 公钥加密真实目标域名以防明文握手暴露访问意图的扩展），大幅抬高全域封锁的附带商业代价。

当威胁升级为物理查封源站服务器与吊销域名时，防御须延伸至分布式抗删除发布（如永恒服务、Free Haven 与星际文件系统 IPFS），以基于内容的寻址（Content-Based Addressing，指以数据默克尔树 32 B 根哈希作为全球唯一内容标识符 CID、允许读者从任意节点拉取并本地自验证真伪的寻址范式）取代易被查封的位置域名寻址，并结合客户端加密与 9.1.8 的 $(k, m)$ 纠删码（Erasure Coding，指将密文编码为 $m$ 份带代数冗余的等长分片、允许从任意存活的 $k$ 份零误差重构原件的容错编码）实现抗删除分发。完整抗封锁与抗删除架构如下图所示。

![入口侧经网桥、obfs4 协议混淆与 ECH 绕过深度包检测，发布侧结合默克尔根内容标识（CID）与跨国 $(k, m)$ 纠删码分片实现抗删除自验证重构。](fig/censorship_content_erasure.svg){width=92%}

发布者在本地加密文档并构树生成 CID，再按 $(k, m)$ 里德-所罗门编码（如 $k = 8, m = 20$）拆分为 20 份外观与随机噪声无异的密文分片，经 DHT 分散托管至二十个不同司法辖区的节点。单个节点既无从解密也无法辨识碎片归属；只要对手未能跨国查封超过 $m - k = 12$ 个辖区，读者按 CID 拉取任意 8 份存活分片即可零误差重构并在本地重算树根自证真伪，由此完成从密码原语、可验证数据结构到全球抗毁匿名基础设施的信任收缩闭环。

[^915-1]: Ralph C. Merkle 于 1987 年在国际密码学会议 CRYPTO 发表奠基论文《A Digital Signature Based on a Conventional Encryption Function》（思想源自其 1979 年斯坦福大学博士论文），首次系统阐述了以平衡二叉树组织单向哈希、凭对数级路径证明单块完整性的默克尔哈希树。

[^915-2]: Scott A. Crosby 与 Dan S. Wallach 于 2009 年在 USENIX Security 发表论文《Efficient Data Structures for Tamper-Evident Logging》，连同 Ben Laurie、Adam Langley 与 Emilia Kasper 主编的 IETF RFC 6962《Certificate Transparency》（2013 年），确立了 `0x00`/`0x01` 域分离的只读追加透明日志与一致性证明标准。

[^915-3]: David Mazières 与 Dennis Shasha 于 2002 年在 ACM PODC 发表论文《Building Secure File Systems Out of Byzantine Storage》，形式化定义了“分叉一致性”（Fork-Linearizability），证明无额外可信硬件时可借版本结构交叉签名令分叉分支永久不可合并。

[^915-4]: Jinyuan Li、Maxwell Krohn、David Mazières 与 Dennis Shasha 于 2004 年在 USENIX OSDI 发表论文《Secure Untrusted Data Repository (SUNDR)》，实现了首个在不可信服务器上防御篡改、回滚与分叉欺骗的实用网络文件系统。

[^915-5]: Roger Dingledine、Nick Mathewson 与 Paul Syverson 于 2004 年在 USENIX Security 发表论文《Tor, The Second-Generation Onion Router》，确立了目录共识、渐进前向保密密钥协商、定长信元三跳剥壳与会合点隐藏服务的低延迟洋葱路由架构。

[^915-6]: David L. Chaum 于 1981 年在《Communications of the ACM》第 24 卷第 2 期发表《Untraceable Electronic Mail, Return Addresses, and Digital Pseudonyms》，提出依托层叠加密、批次蓄水与洗牌乱序抵御全域观察者的混淆网络模型。

[^915-7]: Ania M. Piotrowska、Jamie Hayes、Tariq Elahi、Sebastian Meiser 与 George Danezis 于 2017 年在 USENIX Security 发表《The Loopix Anonymity System》，提出结合泊松独立指数随机延迟与恒定掩护流量的现代连续时间混淆网络架构。

## 参考来源

| 来源类型 | 文献、标准或课程章节 | 核心技术内容与核实要点 |
| --- | --- | --- |
| 奠基论文 | Ralph C. Merkle，《A Digital Signature Based on a Conventional Encryption Function》，CRYPTO '87（Springer LNCS 293），1987 年 | 默克尔分层哈希树结构、常数级树根锚定与对数级兄弟节点审计路径核验 |
| 透明日志标准 | Scott A. Crosby, Dan S. Wallach，《Efficient Data Structures for Tamper-Evident Logging》，USENIX Security，2009 年；Ben Laurie 等，IETF RFC 6962《Certificate Transparency》，2013 年 | `0x00`/`0x01` 域分离防第二原像攻击、非 2 的幂规范拆分及只读追加日志一致性证明 |
| 不可信存储 | David Mazières, Dennis Shasha，《Building Secure File Systems Out of Byzantine Storage》，ACM PODC，2002 年；Jinyuan Li 等，《Secure Untrusted Data Repository (SUNDR)》，USENIX OSDI，2004 年 | 不可信服务器回滚与分叉视图攻击、分叉一致性理论与版本向量交叉签名实现 |
| 洋葱路由 | Roger Dingledine, Nick Mathewson, Paul Syverson，《Tor, The Second-Generation Onion Router》，USENIX Security，2004 年 | 目录共识、入口守卫、渐进前向保密密钥协商、定长信元三跳剥壳与会合点隐藏服务 |
| 混淆网络 | David L. Chaum，《Untraceable Electronic Mail, Return Addresses, and Digital Pseudonyms》，CACM 24(2)，1981 年；Ania M. Piotrowska 等，《The Loopix Anonymity System》，USENIX Security，2017 年 | 批次洗牌混淆网络、泊松指数随机延迟、恒定速率掩护流量与匿名三难困境权衡 |
| 公开课程 | 麻省理工学院 MIT 6.858 / 6.5660《Computer Systems Security》与普林斯顿大学抗审查及匿名通信专题讲义 | 不可信存储工程、端到端时序关联分析、可插拔传输混淆与内容寻址加纠删码抗删除发布 |
