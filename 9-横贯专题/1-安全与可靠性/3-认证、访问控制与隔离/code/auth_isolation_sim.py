"""9.1.3 认证、访问控制与隔离教学示意模型与定量核算器（纯 Python 标准库实现）。"""
import hashlib
import hmac


def password_crack_roofline(
    compute_hashes_s: float, mem_bw_gib_s: float, mem_mib: float, passes: int, rw_factor: float = 2.0
) -> float:
    """核算单卡 GPU 在算力上限与显存带宽屋顶线双重约束下的口令离线猜测吞吐率（次每秒）。"""
    if mem_mib <= 0.0 or passes <= 0:
        return compute_hashes_s
    gib_per_hash = (rw_factor * passes * mem_mib) / 1024.0
    bw_bound_hashes_s = mem_bw_gib_s / gib_per_hash
    return min(compute_hashes_s, bw_bound_hashes_s)


def webauthn_sign_assertion(device_secret: bytes, browser_tls_origin: str, challenge: bytes) -> str:
    """模拟硬件安全密钥将浏览器实测 TLS 源域名与服务端随机挑战绑定签发认证断言。"""
    msg = browser_tls_origin.encode("utf-8") + b"|" + challenge
    return hmac.new(device_secret, msg, hashlib.sha256).hexdigest()


def webauthn_verify_assertion(
    registered_secret: bytes, expected_rp_origin: str, challenge: bytes, signature_hex: str
) -> bool:
    """服务端按自身真实源域名核验通行密钥断言，自动阻断经钓鱼域名中继的伪造响应。"""
    expected_sig = webauthn_sign_assertion(registered_secret, expected_rp_origin, challenge)
    return hmac.compare_digest(expected_sig, signature_hex)


def acl_compile_service(
    acl_table: dict[str, dict[str, set[str]]], fs: dict[str, str], caller: str, out_path: str
) -> bool:
    """基于环境权限 ACL 的编译服务因直接动用自身高权限写任意目标路径而触发困惑的代理人漏洞。"""
    if "r" not in acl_table.get("/home/" + caller + "/main.c", {}).get("compiler_svc", set()):
        return False
    if "w" not in acl_table.get(out_path, {}).get("compiler_svc", set()):
        return False
    fs[out_path] = "ELF_BINARY_FROM_" + caller
    fs["/etc/billing.log"] = fs.get("/etc/billing.log", "") + f"charge:{caller}\n"
    return True


def mint_capability(kernel_key: bytes, obj_path: str, perms: str) -> tuple[str, str, str]:
    """内核签发绑定目标客体与权限掩码的不可伪造能力凭证句柄。"""
    tag = hmac.new(kernel_key, f"{obj_path}|{perms}".encode("utf-8"), hashlib.sha256).hexdigest()[:16]
    return (obj_path, perms, tag)


Cap = tuple[str, str, str]


def cap_compile_service(
    kernel_key: bytes, fs: dict[str, str], src_cap: Cap, out_cap: Cap, billing_cap: Cap
) -> bool:
    """基于能力凭证的编译服务要求调用者显式传入输出句柄，从架构根源消除困惑的代理人。"""
    for path, perms, tag in (src_cap, out_cap, billing_cap):
        if mint_capability(kernel_key, path, perms)[2] != tag:
            return False
    if "r" not in src_cap[1] or "w" not in out_cap[1] or "w" not in billing_cap[1]:
        return False
    fs[out_cap[0]] = "ELF_BINARY_FROM_" + fs[src_cap[0]]
    fs[billing_cap[0]] = fs.get(billing_cap[0], "") + "charge:1\n"
    return True


def sfi_masked_store_u32(linear_mem: bytearray, guest_addr: int, value_u32: int) -> int:
    """通过位掩码将不可信插件访存偏移强制折叠进 2 的幂次线性沙箱内存，实现零分支越界隔离。"""
    size = len(linear_mem)
    if size < 4 or (size & (size - 1)) != 0:
        raise ValueError("linear_mem size must be a power of two >= 4")
    safe_off = guest_addr & (size - 4)
    linear_mem[safe_off : safe_off + 4] = (value_u32 & 0xFFFFFFFF).to_bytes(4, "little")
    return safe_off


def seccomp_filter_syscall(allowlist: set[str], syscall_name: str) -> str:
    """模拟内核 seccomp-bpf 系统调用白名单过滤器对受限沙箱工作进程的实时裁决。"""
    return "ALLOW" if syscall_name in allowlist else "KILL_PROCESS"


def mac_dual_check(subj_sec: int, subj_int: int, obj_sec: int, obj_int: int, op: str) -> bool:
    """联合执行 Bell-LaPadula 保密格（不上读不下写）与 Biba 完整性格（不下读不上写）强制访问裁决。"""
    if op == "read":
        return subj_sec >= obj_sec and subj_int <= obj_int
    if op == "write":
        return subj_sec <= obj_sec and subj_int >= obj_int
    return False


def ifc_check_program(stmts: list[tuple], var_labels: dict[str, int], pc_label: int = 0) -> bool:
    """静态安全类型信息流检查器，同时拦截高密级向低密级的显式赋值流与条件分支隐式信息流。"""
    for item in stmts:
        kind = item[0]
        if kind == "assign":
            _, dst, src_vars = item
            rhs_label = max([pc_label] + [var_labels[v] for v in src_vars])
            if rhs_label > var_labels[dst]:
                return False
        elif kind == "if":
            _, cond_vars, body = item
            branch_pc = max([pc_label] + [var_labels[v] for v in cond_vars])
            if not ifc_check_program(body, var_labels, branch_pc):
                return False
    return True
