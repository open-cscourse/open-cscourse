"""验证 9.1.3 认证、访问控制与隔离配套代码与正文及幻灯片逐字一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import auth_isolation_sim as ais

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 无盐快速哈希与加盐内存困难哈希 Argon2id 在 GPU 显存带宽屋顶线下的离线爆破吞吐对比
fast_sha256_rate = ais.password_crack_roofline(
    compute_hashes_s=2.0e10, mem_bw_gib_s=3200.0, mem_mib=0.0, passes=0
)
argon2_rate = ais.password_crack_roofline(
    compute_hashes_s=2.0e10, mem_bw_gib_s=3200.0, mem_mib=64.0, passes=4, rw_factor=2.0
)
slowdown = fast_sha256_rate / argon2_rate
report(
    "password_memory_hard_roofline",
    abs(fast_sha256_rate - 2.0e10) < 1e-3
    and abs(argon2_rate - 6400.0) < 1e-6
    and abs(slowdown - 3_125_000.0) < 1e-3,
    f"sha256={fast_sha256_rate:.2e}/s argon2={argon2_rate:.0f}/s slowdown={slowdown:.0f}x",
)

# 2. WebAuthn 通行密钥源域名绑定抗网络钓鱼校验
hw_key_secret = b"fido2-hardware-token-private-seed"
challenge = b"random-server-nonce-913"
legit_sig = ais.webauthn_sign_assertion(hw_key_secret, "https://login.example.org", challenge)
phish_sig = ais.webauthn_sign_assertion(hw_key_secret, "https://l0gin-phish.example.net", challenge)
ok_legit = ais.webauthn_verify_assertion(hw_key_secret, "https://login.example.org", challenge, legit_sig)
ok_phish = ais.webauthn_verify_assertion(hw_key_secret, "https://login.example.org", challenge, phish_sig)
report(
    "webauthn_origin_binding",
    ok_legit and (not ok_phish),
    f"legit={ok_legit} relayed_phish={ok_phish}",
)

# 3. ACL 环境权限诱发困惑的代理人覆盖计费日志 vs Capability 显式持证调用天然免疫
acl_table = {
    "/home/mallory/main.c": {"mallory": {"r", "w"}, "compiler_svc": {"r"}},
    "/home/mallory/a.out": {"mallory": {"r", "w"}, "compiler_svc": {"w"}},
    "/etc/billing.log": {"compiler_svc": {"r", "w"}},
}
fs_acl = {"/home/mallory/main.c": "int main(){return 0;}", "/etc/billing.log": "charge:alice\n"}
ais.acl_compile_service(acl_table, fs_acl, caller="mallory", out_path="/etc/billing.log")
acl_corrupted = fs_acl["/etc/billing.log"].startswith("ELF_BINARY_FROM_mallory")

kkey = b"kernel-cap-hmac-key"
fs_cap = {"/home/mallory/main.c": "main_src", "/etc/billing.log": "charge:alice\n"}
src_cap = ais.mint_capability(kkey, "/home/mallory/main.c", "r")
user_out_cap = ais.mint_capability(kkey, "/home/mallory/a.out", "rw")
svc_bill_cap = ais.mint_capability(kkey, "/etc/billing.log", "w")
forged_bill_cap = ("/etc/billing.log", "w", "0000deadbeef0000")
cap_forged_ok = ais.cap_compile_service(kkey, fs_cap, src_cap, forged_bill_cap, svc_bill_cap)
cap_readonly_ok = ais.cap_compile_service(kkey, fs_cap, src_cap, src_cap, svc_bill_cap)
cap_legit_ok = ais.cap_compile_service(kkey, fs_cap, src_cap, user_out_cap, svc_bill_cap)
report(
    "acl_confused_deputy_vs_capability",
    acl_corrupted
    and (not cap_forged_ok)
    and (not cap_readonly_ok)
    and cap_legit_ok
    and fs_cap["/etc/billing.log"].startswith("charge:alice\n"),
    f"acl_corrupted={acl_corrupted} cap_forged={cap_forged_ok} cap_legit={cap_legit_ok}",
)

# 4. SFI 线性内存零分支掩码隔离与 seccomp-bpf 系统调用白名单拦截
wasm_mem = bytearray(65536)
off_attack = ais.sfi_masked_store_u32(wasm_mem, guest_addr=0xDEADBEEF, value_u32=0x12345678)
val_read = int.from_bytes(wasm_mem[off_attack : off_attack + 4], "little")
worker_allow = {"read", "write", "futex", "exit_group"}
act_read = ais.seccomp_filter_syscall(worker_allow, "read")
act_exec = ais.seccomp_filter_syscall(worker_allow, "execve")
report(
    "sfi_and_seccomp_sandbox",
    0 <= off_attack <= 65532
    and (off_attack & 0x3) == 0
    and val_read == 0x12345678
    and act_read == "ALLOW"
    and act_exec == "KILL_PROCESS",
    f"masked_off={off_attack:#x} read={act_read} execve={act_exec}",
)

# 5. Bell-LaPadula 与 Biba 双重多级安全格裁决
# 机密等级 0=公开 1=机密 2=绝密; 完整等级 0=不可信网络 1=普通应用 2=系统核心
ok_normal = ais.mac_dual_check(subj_sec=1, subj_int=1, obj_sec=1, obj_int=1, op="write")
block_leak_down = ais.mac_dual_check(subj_sec=2, subj_int=1, obj_sec=0, obj_int=1, op="write")
block_read_up = ais.mac_dual_check(subj_sec=0, subj_int=1, obj_sec=2, obj_int=1, op="read")
block_dirty_read = ais.mac_dual_check(subj_sec=1, subj_int=2, obj_sec=1, obj_int=0, op="read")
block_corrupt_up = ais.mac_dual_check(subj_sec=1, subj_int=0, obj_sec=1, obj_int=2, op="write")
report(
    "mac_blp_biba_dual_lattice",
    ok_normal
    and (not block_leak_down)
    and (not block_read_up)
    and (not block_dirty_read)
    and (not block_corrupt_up),
    f"normal={ok_normal} leak_down={block_leak_down} dirty_read={block_dirty_read}",
)

# 6. 静态安全类型信息流检查器（放行低向高合法流，拦截显式泄密流与条件分支隐式泄密流）
labels = {"pub_in": 0, "pub_out": 0, "secret_key": 1, "secret_buf": 1}
prog_safe = [("assign", "secret_buf", ["secret_key", "pub_in"]), ("assign", "pub_out", ["pub_in"])]
prog_explicit_leak = [("assign", "pub_out", ["secret_key"])]
prog_implicit_leak = [("if", ["secret_key"], [("assign", "pub_out", [])])]
report(
    "ifc_explicit_and_implicit_flow",
    ais.ifc_check_program(prog_safe, labels)
    and (not ais.ifc_check_program(prog_explicit_leak, labels))
    and (not ais.ifc_check_program(prog_implicit_leak, labels)),
    "safe=True explicit_leak=False implicit_leak=False",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
