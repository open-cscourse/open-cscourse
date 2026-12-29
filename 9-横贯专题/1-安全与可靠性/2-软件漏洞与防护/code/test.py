"""验证 9.1.2 软件漏洞与防护配套代码功能与正文逐字一致性：python3 test.py"""
import glob
import os
import re
import shutil
import struct
import sys
import tempfile

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import vuln_defense_sim as vds

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 经典栈缓冲区溢出与多层防护（无防护劫持 -> 金丝雀拦截 -> 泄露金丝雀后 NX 拦截 -> ROP 绕过 NX -> 硬件影子栈拦截）
STACK_ADDR = 0x7FFFFFFFE000
LEGIT_RET = 0x4012A8
CANARY_VAL = 0x9F8E7D6C5B4A3900
GADGETS = {
    0x7F801020: ("pop_rdi", 1),
    0x7F802450: ("pop_rax", 1),
    0x7F803890: ("syscall", 0),
}

r_norm = vds.simulate_stack_return(b"hello", canary=CANARY_VAL, nx_enabled=True)
shell_payload = b"\x90" * 64 + struct.pack("<QQ", 0x4141414141414141, STACK_ADDR + 8)
r_hijack = vds.simulate_stack_return(shell_payload, canary=None, nx_enabled=False)
r_canary_blk = vds.simulate_stack_return(b"A" * 80 + struct.pack("<Q", STACK_ADDR), canary=CANARY_VAL, nx_enabled=False)
leaked_shell_payload = b"\x90" * 64 + struct.pack("<QQQ", CANARY_VAL, 0x4242, STACK_ADDR + 8)
r_nx_blk = vds.simulate_stack_return(leaked_shell_payload, canary=CANARY_VAL, nx_enabled=True)

rop_chain = struct.pack(
    "<QQQQQ",
    0x7F801020,  # Gadget 1: pop rdi ; ret
    0x7F809A00,  # "/bin/sh" 指针参数
    0x7F802450,  # Gadget 2: pop rax ; ret
    0x3B,        # execve 系统调用号 59
    0x7F803890,  # Gadget 3: syscall ; ret
)
rop_payload = b"A" * 64 + struct.pack("<QQ", CANARY_VAL, 0x4242) + rop_chain
r_rop_ok = vds.simulate_stack_return(
    rop_payload, canary=CANARY_VAL, nx_enabled=True, shadow_stack_enabled=False, gadget_table=GADGETS
)
r_shstk_blk = vds.simulate_stack_return(
    rop_payload, canary=CANARY_VAL, nx_enabled=True, shadow_stack_enabled=True, gadget_table=GADGETS
)

report(
    "stack_overflow_rop_mitigations",
    r_norm == "NORMAL_RETURN"
    and r_hijack == "HIJACKED_SHELLCODE"
    and r_canary_blk == "BLOCKED_STACK_CANARY"
    and r_nx_blk == "BLOCKED_NX_FAULT"
    and r_rop_ok == "HIJACKED_ROP_pop_rdi_pop_rax_syscall"
    and r_shstk_blk == "BLOCKED_SHADOW_STACK",
    f"rop={r_rop_ok} shstk={r_shstk_blk}",
)

# 2. 有符号负数隐式转换与 32 位无符号乘法溢出回绕核算（0x10000004 * 16 mod 2^32 == 64B）
res_int = vds.check_signed_and_mul32_bounds(req_len=-16, max_buf=64, count=0x10000004, elem_size=16)
report(
    "integer_conversion_and_mul_wrap",
    res_int["naive_len_pass"] is True
    and res_int["safe_len_pass"] is False
    and res_int["unsigned_copy_bytes"] == 4294967280
    and res_int["wrapped_alloc_bytes"] == 64
    and res_int["actual_needed_bytes"] == 4294967360
    and res_int["mul_overflow"] is True,
    f"copy={res_int['unsigned_copy_bytes']} alloc={res_int['wrapped_alloc_bytes']}B",
)

# 3. 32 位（16 bit 熵）与 64 位（28 bit 熵）ASLR 暴力碰撞耗时及单次指针泄露降熵核算
e32 = vds.evaluate_aslr_entropy(random_bits=16, leaked_bits=0, probes_per_sec=500.0)
e64 = vds.evaluate_aslr_entropy(random_bits=28, leaked_bits=0, probes_per_sec=500.0)
e_leak = vds.evaluate_aslr_entropy(random_bits=28, leaked_bits=28, probes_per_sec=500.0)
report(
    "aslr_entropy_32_vs_64_and_leak",
    e32["space_size"] == 65536
    and abs(float(e32["expected_seconds"]) - 131.072) < 1e-3
    and e64["space_size"] == 268435456
    and abs(float(e64["expected_seconds"]) - 536870.912) < 1e-2
    and e_leak["expected_trials"] == 1,
    f"32b={e32['expected_seconds']}s 64b={e64['expected_seconds']}s leak_trials={e_leak['expected_trials']}",
)

# 4. 路径规范化约束（放行合法子路径，拦截 ../../ 遍历与指向外部敏感文件的符号链接）
tmp_root = tempfile.mkdtemp(prefix="oc912_")
try:
    web_root = os.path.join(tmp_root, "srv_docs")
    secret_file = os.path.join(tmp_root, "secret.key")
    os.makedirs(os.path.join(web_root, "guide"), exist_ok=True)
    open(os.path.join(web_root, "guide", "intro.txt"), "w", encoding="utf-8").write("ok")
    open(secret_file, "w", encoding="utf-8").write("TOP_SECRET")
    os.symlink(secret_file, os.path.join(web_root, "guide", "escape_link.txt"))

    p_ok = vds.resolve_confined_path(web_root, "guide/intro.txt")
    p_trav = vds.resolve_confined_path(web_root, "guide/../../secret.key")
    p_sym = vds.resolve_confined_path(web_root, "guide/escape_link.txt")
    report(
        "path_traversal_and_symlink_confinement",
        p_ok is not None and p_ok.endswith("intro.txt") and p_trav is None and p_sym is None,
        f"ok={os.path.basename(p_ok or '')} trav={p_trav} sym={p_sym}",
    )
finally:
    shutil.rmtree(tmp_root, ignore_errors=True)

# 5. TOCTOU 竞态时间窗口攻击复现对比 O_NOFOLLOW + 文件描述符绑定索引节点防御
vfs = vds.MiniVFS()
user_inode = vds.Inode(inode_id=101, owner_uid=1000, data=bytearray(b"init"))
shadow_inode = vds.Inode(inode_id=1, owner_uid=0, data=bytearray(b"root_hash"))
vfs.bind_inode("/etc/shadow", shadow_inode)
vfs.bind_inode("/tmp/report.log", user_inode)

res_toctou = vds.vulnerable_access_then_open(
    vfs,
    "/tmp/report.log",
    caller_uid=1000,
    payload=b"pwned_root",
    race_hook=lambda: vfs.bind_symlink("/tmp/report.log", "/etc/shadow"),
)
# 重置后测试原子无跟随打开，打开前已被换成软链应直接拒止，正常打开后再替换路径仍锁定原 user_inode
res_sym_reject = vds.atomic_open_nofollow(vfs, "/tmp/report.log", caller_uid=1000, payload=b"try")
shadow_inode.data[:] = b"root_hash"
vfs.bind_inode("/tmp/report.log", user_inode)
res_fd_safe = vds.atomic_open_nofollow(
    vfs,
    "/tmp/report.log",
    caller_uid=1000,
    payload=b"safe_log",
    post_open_hook=lambda: vfs.bind_symlink("/tmp/report.log", "/etc/shadow"),
)
report(
    "toctou_race_vs_fd_atomic_binding",
    res_toctou == "WROTE_INODE_1"
    and res_sym_reject == "REJECTED_SYMLINK_OR_MISSING"
    and res_fd_safe == "WROTE_INODE_101"
    and bytes(shadow_inode.data) == b"root_hash"
    and bytes(user_inode.data) == b"safe_log",
    f"vuln={res_toctou} sym_blk={res_sym_reject} safe={res_fd_safe}",
)

# 6. 敏感密钥缓冲区显式清零防数据残留
key_buf = bytearray(b"AES256_MASTER_KEY_0123456789ABCD")
rem_nonzero = vds.secure_zero_buffer(key_buf)
report("secure_buffer_zeroing", rem_nonzero == 0 and all(b == 0 for b in key_buf), f"remaining_nonzero={rem_nonzero}")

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
