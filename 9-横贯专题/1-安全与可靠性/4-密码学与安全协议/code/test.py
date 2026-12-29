"""验证 9.1.4 密码学与安全协议配套代码与正文及幻灯片逐字一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import crypto_protocol_sim as cps

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 无认证流式加密按位翻转延展篡改 vs AEAD 密文及关联数据完整性防护
key = b"914-master-aead-secret-key-32byt"
nonce = b"unique-n-001"
aad = b"hdr:from=alice;to=bob;ver=1"
msg = b"PAY 100 USD"
raw_ct = cps.unauthenticated_ctr_crypt(key, nonce, msg)
delta = b"\x00\x00\x00\x00" + bytes([ord("1") ^ ord("9")]) + b"\x00" * 6
forged_pt = cps.unauthenticated_ctr_crypt(key, nonce, cps.xor_bytes(raw_ct, delta))

ct, tag = cps.aead_seal(key, nonce, msg, aad)
opened_ok = cps.aead_open(key, nonce, ct, aad, tag)
tampered_ct = bytes([ct[0] ^ 0x01]) + ct[1:]
tampered_aad = aad[:-1] + b"2"
opened_bad_ct = cps.aead_open(key, nonce, tampered_ct, aad, tag)
opened_bad_aad = cps.aead_open(key, nonce, ct, tampered_aad, tag)
report(
    "aead_integrity_vs_bitflip",
    forged_pt == b"PAY 900 USD"
    and opened_ok == msg
    and opened_bad_ct is None
    and opened_bad_aad is None,
    f"raw_bitflip={forged_pt!r} bad_ct={opened_bad_ct} bad_aad={opened_bad_aad}",
)

# 2. 同一密钥下重复使用 Nonce 导致密钥流抵消并直接泄露两段明文异或
reused_nonce = b"reused-n-999"
m1 = b"HTTP/1.1 200 OK\r\nCookie: guest01"
m2 = b"HTTP/1.1 200 OK\r\nCookie: K=7F9A!"
c1, _ = cps.aead_seal(key, reused_nonce, m1, aad)
c2, _ = cps.aead_seal(key, reused_nonce, m2, aad)
leaked_xor = cps.xor_bytes(c1, c2)
recovered_m2 = cps.xor_bytes(leaked_xor, m1)
report(
    "nonce_reuse_keystream_cancel",
    leaked_xor == cps.xor_bytes(m1, m2) and recovered_m2 == m2,
    f"recovered={recovered_m2[-7:]!r}",
)

# 3. 生日悖论精确碰撞概率与近似公式校验（16 比特小空间精确比对与 256 比特碰撞界）
exact_16, approx_16 = cps.birthday_collision_prob(output_bits=16, queries=302)
_, p_sha256_half = cps.birthday_collision_prob(output_bits=256, queries=1 << 128)
_, p_64_50pct = cps.birthday_collision_prob(output_bits=64, queries=5_056_937_541)
report(
    "birthday_paradox_bounds",
    abs(exact_16 - approx_16) < 1e-3
    and 0.499 < exact_16 < 0.502
    and abs(p_sha256_half - 0.393469) < 1e-5
    and abs(p_64_50pct - 0.5000) < 1e-3,
    f"16b_exact={exact_16:.4f} 256b_2^128={p_sha256_half:.4f} 64b_50pct={p_64_50pct:.4f}",
)

# 4. 纯 Diffie-Hellman 主动中间人双向劫持对比 TLS 1.3 证书签名绑定完整握手转录哈希
mitm = cps.dh_mitm_intercept(a_priv=101, b_priv=202, m1_priv=303, m2_priv=404)
mitm_hijacked = (
    mitm["client_key"] == mitm["mitm_left_key"]
    and mitm["server_key"] == mitm["mitm_right_key"]
    and mitm["client_key"] != mitm["server_key"]
)

srv_sk, srv_pk = cps.schnorr_keygen(seed_int=914_2026_778899)
_, rogue_pk = cps.schnorr_keygen(seed_int=666_000_111)
hs_ok = cps.tls13_1rtt_handshake(
    b"cli-rand-16bytes", b"srv-rand-16bytes", c_eph_x=1234567, s_eph_y=7654321,
    server_sk=srv_sk, cert_pk=srv_pk, trusted_pk=srv_pk,
)
hs_downgrade = cps.tls13_1rtt_handshake(
    b"cli-rand-16bytes", b"srv-rand-16bytes", c_eph_x=1234567, s_eph_y=7654321,
    server_sk=srv_sk, cert_pk=srv_pk, trusted_pk=srv_pk,
    c_offer=b"TLS_AES_256_GCM", wire_offer=b"TLS_WEAK_EXPORT",
)
hs_rogue_cert = cps.tls13_1rtt_handshake(
    b"cli-rand-16bytes", b"srv-rand-16bytes", c_eph_x=1234567, s_eph_y=7654321,
    server_sk=srv_sk, cert_pk=srv_pk, trusted_pk=rogue_pk,
)
report(
    "mitm_vs_tls13_transcript_auth",
    mitm_hijacked
    and hs_ok is not None
    and hs_ok["c2s_key"] != hs_ok["s2c_key"]
    and hs_downgrade is None
    and hs_rogue_cert is None,
    f"mitm_hijacked={mitm_hijacked} downgrade_blocked={hs_downgrade is None}",
)

# 5. 前向保密会话隔离（不同临时指数产生完全独立密钥）与滑动窗口抗重放拦截
hs_next = cps.tls13_1rtt_handshake(
    b"cli-rand-session2", b"srv-rand-session2", c_eph_x=89101112, s_eph_y=21110198,
    server_sk=srv_sk, cert_pk=srv_pk, trusted_pk=srv_pk,
)
win = cps.ReplayWindow(width=64)
r_seq = [
    win.accept(10),   # True 首次接收
    win.accept(12),   # True 正常推进窗口
    win.accept(11),   # True 窗口内合法乱序包
    win.accept(11),   # False 拦截重放包
    win.accept(80),   # True 大幅推进窗口上界至 80
    win.accept(15),   # False 拦截滑出窗口左界的过期旧包 (15 <= 80 - 64)
    win.accept(20),   # True 仍在窗口 [17, 80] 内的未收包
]
report(
    "forward_secrecy_and_replay_window",
    hs_ok is not None
    and hs_next is not None
    and hs_ok["c2s_key"] != hs_next["c2s_key"]
    and r_seq == [True, True, True, False, True, False, True],
    f"window_results={r_seq}",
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
