"""9.1.5 安全存储与匿名通信配套教学示意代码（仅使用 Python 标准库）。"""
import hashlib
import hmac
import math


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


def _keystream(key: bytes, nonce: bytes, length: int) -> bytes:
    out = bytearray()
    ctr = 0
    while len(out) < length:
        out.extend(hashlib.sha256(key + nonce + ctr.to_bytes(4, "big")).digest())
        ctr += 1
    return bytes(out[:length])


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
