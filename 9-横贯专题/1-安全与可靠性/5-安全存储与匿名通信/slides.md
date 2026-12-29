# 安全存储与匿名通信

## 远端存储与通信元数据的信任收缩脉络

<!-- 大纲 哈希树与可验证存储 -->

![](fig/roadmap.svg){width=74%}

远端云存储本身可能篡改或回滚历史，链路加密虽保护载荷却暴露通信元数据。本节依次建立可验证哈希树、SUNDR 分叉一致性与匿名抗审查通信架构。

## 默克尔哈希树域分离与透明日志一致性证明

![](fig/merkle_transparency.svg){width=74%}

叶节点前置 `0x00` 与内部节点前置 `0x01` 严格域分离以阻断二次原像伪装；客户端仅存 32 B 树根即可在对数步内核验单块包含性与只读追加日志历史一致性。

## 对数级兄弟路径包含性证明生成与核验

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

在含十亿个 4 KiB 块的 4 TiB 云盘上，单块随机读仅需附带 30 枚兄弟哈希共 960 B 包含性证明，本地执行 31 次哈希重算即可拦截任意篡改。

## 只读追加透明日志的前缀一致性证明生成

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

证书透明度与软件供应链透明日志借助 $O(\log N)$ 枚中间子树根同时重构新旧树根，在无需下载全量日志的前提下严防服务器静默撤回或改写历史记录。

## 不可信服务器历史欺骗与 SUNDR 分叉一致性

<!-- 大纲 不可信服务器上的安全存储系统 -->

![](fig/sundr_fork.svg){width=74%}

单纯数字签名防不住服务器回放合法旧根或向不同用户展示平行历史分支；SUNDR 版本向量交叉签名迫使任何分叉操作永久不可合并并在带外对账时当场暴露。

## 多用户单调版本向量偏序核验与分叉检测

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

客户端每次读写前校验全部用户签名版本向量单调不减且满足偏序全序链；结合硬件可信单调计数器或拜占庭容错见证节点联署可在写入当场彻底消除分叉。

## 三跳洋葱路由剥壳与混淆网络不可能三角

<!-- 大纲 匿名通信与抗审查发布 -->

![](fig/onion_mixnet.svg){width=74%}

三跳定长信元逐层剥壳消除单点源宿关联，却难防全域被动观察者比对首尾突发时间指纹；混淆网络以批次乱序与掩护流量换取抗时序关联，付出延迟与带宽代价。

## 定长 514 字节洋葱信元三跳封装与逐跳剥壳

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

每跳中继在严格恒定 514 B 信元上原地解开一层临时协商密钥流，杜绝从分组长度变化推断跳数，并在出口跳验证端到端标签以阻断按位篡改标记追踪攻击。

## 端到端时序关联分析与掩护流量抗审查架构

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

恒定速率掩护空包配合批次洗牌将端到端时序相关性压至零；结合可插拔传输层随机流混淆以及默克尔根内容寻址加纠删码跨辖区分片，构筑完整抗封锁发布体系。
