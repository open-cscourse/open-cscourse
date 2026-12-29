"""验证 9.1.5 安全存储与匿名通信配套代码功能与正文及幻灯片逐字一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import secure_storage_anon as ssa

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 默克尔哈希树 O(log N) 包含性证明核验、单字节篡改拦截与二次原像内部节点伪装防御
blocks = [f"cloud-block-{i:04d}".encode() for i in range(16)]
root16 = ssa.merkle_tree_hash(blocks)
proof5 = ssa.merkle_inclusion_proof(blocks, 5)
inc_ok = ssa.merkle_verify_inclusion(blocks[5], proof5, root16)
inc_tampered = ssa.merkle_verify_inclusion(blocks[5] + b"!", proof5, root16)

# 构造二次原像攻击尝试：将左右两个叶哈希直接拼接成 64 B 伪造数据块，试图冒充深度少 1 层的叶节点
h0 = ssa.merkle_leaf_hash(blocks[0])
h1 = ssa.merkle_leaf_hash(blocks[1])
fake_64b_leaf = h0 + h1
spoof_proof = proof5[1:]  # 去掉最底层兄弟哈希后的截断路径
root2 = ssa.merkle_tree_hash(blocks[:2])
spoof_blocked = not ssa.merkle_verify_inclusion(fake_64b_leaf, [], root2)
report(
    "merkle_inclusion_and_domain_sep",
    len(proof5) == 4 and inc_ok and (not inc_tampered) and spoof_blocked,
    f"proof_len={len(proof5)} valid={inc_ok} tamper_rejected={not inc_tampered} domain_sep={spoof_blocked}",
)

# 2. 只读追加透明日志一致性证明（覆盖 2 的幂与任意非 2 的幂尺寸增长及历史篡改拦截）
all_logs = [f"ct-cert-entry-{i}".encode() for i in range(1, 14)]
cons_ok = True
for old_m in (1, 3, 4, 6, 8, 11, 13):
    for new_n in range(old_m, 14):
        old_r = ssa.merkle_tree_hash(all_logs[:old_m])
        new_r = ssa.merkle_tree_hash(all_logs[:new_n])
        c_proof = ssa.merkle_consistency_proof(old_m, all_logs[:new_n])
        if not ssa.merkle_verify_consistency(old_m, new_n, old_r, new_r, c_proof):
            cons_ok = False
# 模拟恶意日志服务器在追加 B4, B5 时暗中篡改历史记录 B1
old_r4 = ssa.merkle_tree_hash(all_logs[:4])
mutated_logs = list(all_logs[:6])
mutated_logs[1] = b"silently-rewritten-history-entry"
bad_r6 = ssa.merkle_tree_hash(mutated_logs)
bad_proof = ssa.merkle_consistency_proof(4, mutated_logs)
rewrite_rejected = not ssa.merkle_verify_consistency(4, 6, old_r4, bad_r6, bad_proof)
report(
    "transparency_consistency_proof",
    cons_ok and rewrite_rejected,
    f"all_prefix_pairs={cons_ok} history_rewrite_rejected={rewrite_rejected}",
)

# 3. SUNDR 版本向量偏序核验、回滚重放检测与多用户分叉视图（Equivocation）捕获
vv_base = {"alice": 1, "bob": 1}
vv_honest_1 = {"alice": 2, "bob": 1}
vv_honest_2 = {"alice": 2, "bob": 2}
honest_audit = ssa.audit_sundr_views(vv_base, [vv_honest_1, vv_honest_2])

# 回滚攻击：客户端已记住 [alice:2, bob:1]，恶意服务器回放旧签名状态 [alice:1, bob:1]
rollback_audit = ssa.audit_sundr_views(vv_honest_1, [vv_base])

# 分叉视图攻击：服务器对甲展示 [alice:2, bob:1]，同时对乙隐瞒甲的更新并展示 [alice:1, bob:2]
vv_bob_fork = {"alice": 1, "bob": 2}
fork_audit = ssa.audit_sundr_views(vv_base, [vv_honest_1, vv_bob_fork])
report(
    "sundr_rollback_and_fork_detection",
    honest_audit["linearizable"]
    and rollback_audit["rollback_detected"]
    and fork_audit["fork_detected"]
    and (not fork_audit["linearizable"]),
    f"honest={honest_audit['linearizable']} rollback={rollback_audit['rollback_detected']} fork={fork_audit['fork_detected']}",
)

# 4. 三跳定长 514 B 洋葱信元嵌套封装、逐跳恒定长度剥壳与密文篡改拦截
keys = [b"guard-hop-key-01", b"middle-hop-key-2", b"exit-hop-key-003"]
nonces = [b"nonce-g1", b"nonce-m2", b"nonce-e3"]
msg = b"GET /anonymous-whistleblower-drop HTTP/1.1"
c0 = ssa.onion_wrap_cell(msg, keys, nonces, cell_size=514)
c1 = ssa.onion_peel_hop(c0, keys[0], nonces[0], is_exit=False)
c2 = ssa.onion_peel_hop(c1, keys[1], nonces[1], is_exit=False)
plain = ssa.onion_peel_hop(c2, keys[2], nonces[2], is_exit=True)
# 中间跳按位翻转篡改信元，出口跳认证标签校验应立即拒绝并返回 None
tampered_c1 = bytes([c1[0] ^ 0xFF]) + c1[1:]
tampered_c2 = ssa.onion_peel_hop(tampered_c1, keys[1], nonces[1], is_exit=False)
tampered_out = ssa.onion_peel_hop(tampered_c2, keys[2], nonces[2], is_exit=True)
report(
    "onion_three_hop_fixed_cell",
    len(c0) == 514
    and len(c1) == 514
    and len(c2) == 514
    and c0 != c1 != c2
    and plain == msg
    and tampered_out is None,
    f"wire_sizes={[len(c0), len(c1), len(c2)]} payload_ok={plain == msg}",
)

# 5. 全域被动观察者时序相关性去匿名化与 Mixnet 恒定速率掩护流量消相关性对比
ingress_bursts = [2, 18, 0, 25, 1, 0, 19, 3, 22, 10]
# 低延迟洋葱链路仅产生微弱抖动，保留突发包时间指纹
low_latency_egress = [2, 17, 1, 24, 2, 0, 19, 3, 21, 11]
r_tor = ssa.pearson_timing_correlation(ingress_bursts, low_latency_egress)
mix_egress, bw_amp = ssa.mixnet_constant_cover_schedule(ingress_bursts, target_rate=30)
r_mix = ssa.pearson_timing_correlation(ingress_bursts, mix_egress)
report(
    "timing_correlation_vs_mixnet",
    r_tor > 0.98 and abs(r_mix) < 1e-9 and abs(bw_amp - 3.0) < 1e-9,
    f"r_low_latency={r_tor:.4f} r_mixnet={r_mix:.4f} bw_amp={bw_amp:.1f}x",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
