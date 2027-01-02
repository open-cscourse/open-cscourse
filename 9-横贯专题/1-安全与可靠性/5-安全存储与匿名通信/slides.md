# 安全存储与匿名通信

## 默克尔哈希树域分离与按需包含性证明
<!-- 大纲 默克尔哈希树与透明日志 -->

![](fig/merkle_domain_inclusion.svg){width=54%}

叶节点前置 `0x00` 与内部节点前置 `0x01` 严格域分离阻断跨层二次原像伪装；客户端仅存 32 B 树根即可借对数级兄弟哈希完成单块完整性核验。

## 对数级包含性证明生成与核验实现

::: {.并排 left=58%}
```python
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

在含十亿个 4 KiB 数据块的 4 TiB 云盘上，单块随机读仅需附带 30 枚兄弟哈希共 960 B 证明，本地执行 31 次短哈希运算即可拦截任意篡改。
:::

## 只读追加透明日志的前缀一致性证明

![](fig/merkle_consistency_log.svg){width=54%}

证书透明度与软件供应链透明日志依托一致性证明，凭本地旧根与对数级增量子树根同时重构新旧树根，在不下载全量日志的前提下严防静默篡改历史。

## 任意尺寸透明日志一致性证明实现

::: {.并排 left=58%}
```python
def _subproof(m: int, blocks: list[bytes], complete: bool) -> list[bytes]:
    n = len(blocks)
    if m == n:
        return [] if complete else [merkle_tree_hash(blocks)]
    k = 1 << ((n - 1).bit_length() - 1)
    if m <= k:
        return _subproof(m, blocks[:k], complete) + [merkle_tree_hash(blocks[k:])]
    return _subproof(m - k, blocks[k:], False) + [merkle_tree_hash(blocks[:k])]


def merkle_consistency_proof(old_size: int, blocks: list[bytes]) -> list[bytes]:
    """生成只读追加透明日志的前缀一致性证明节点序列。"""
    if not (1 <= old_size <= len(blocks)):
        raise ValueError("old_size out of range")
    return _subproof(old_size, blocks, True)
```

按最大 2 的整数次幂 $k = 2^{\lfloor \log_2(n-1) \rfloor}$ 递归拆分非满二叉树区间，至多提供 $2\lceil \log_2 n \rceil$ 枚子树根即可严格证明旧树完整构成新树前缀。
:::

## 不可信云存储的回滚与分叉视图攻击
<!-- 大纲 不可信云存储与分叉一致性 -->

![](fig/storage_history_attacks.svg){width=54%}

客户端端到端认证加密与默克尔根签名可防窥探与凭空捏造，却防不住恶意服务器重放旧签名树根回滚状态，或向不同协作者展示各自自洽的平行分叉历史。

## 版本向量交叉签名与分叉一致性反制

![](fig/sundr_fork_linearizability.svg){width=54%}

SUNDR 要求每位用户签署全局单调版本向量；一旦服务器制造分叉，涉事分支即刻陷入偏序不可比状态而无法再合并，带外互换 32 B 摘要必当场坐实作恶。

## 版本向量偏序核验与分叉审计实现

::: {.并排 left=58%}
```python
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

客户端每次读写前审计全员签名版本向量是否单调递增且构成偏序全序链；结合硬件可信单调计数器或 $3f+1$ 拜占庭见证节点联署可在写入当场彻底消除分叉。
:::

## 三跳洋葱路由与定长信元逐跳剥壳
<!-- 大纲 洋葱路由、混淆网络与抗审查 -->

![](fig/tor_onion_peeling.svg){width=54%}

Tor 借助目录共识、固定入口守卫与逐跳渐进前向保密握手，以恒定 514 B 信元三层剥壳切断单点源宿关联，并借会合点支撑 `.onion` 六跳双向匿名隐藏服务。

## 定长 514 B 洋葱信元逐跳剥壳实现

::: {.并排 left=58%}
```python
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

每跳中继原地解开一层等长流式密钥并维持线上传输恒为 514 B，杜绝由包长缩放推断跳数，并在出口跳常数时间核验 16 B 端到端标签阻断按位篡改追踪。
:::

## 端到端时序关联软肋与混淆网络权衡

![](fig/timing_correlation_vs_mixnet.svg){width=54%}

低延迟洋葱路由即时转发保留突发时间指纹（出入口相关系数近 0.998），难防全域被动观察者；Chaum 混淆网络以批次洗牌、随机延迟与掩护空包换取零相关性。

## 时序相关性度量与恒定速率掩护实现

::: {.并排 left=58%}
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

按 30 枚/窗恒定速率注入掩护空包可将时序相关性严格压至 0，但须承受秒级排队延迟与 3 倍至 30 倍带宽放大，定量刻画了匿名三难困境。
:::

## 抗审查协议混淆与内容寻址纠删发布

![](fig/censorship_content_erasure.svg){width=54%}

入口侧依托秘密网桥、`obfs4` 随机字节流混淆与加密客户端问候（ECH）绕过深度包检测；发布侧结合默克尔根内容标识与跨国 $(k, m)$ 纠删码分片实现抗删除自验证重构。
