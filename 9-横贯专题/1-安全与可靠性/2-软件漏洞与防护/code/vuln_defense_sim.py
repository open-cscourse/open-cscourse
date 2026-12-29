"""9.1.2 软件漏洞与防护教学沙箱模块。

用纯 Python 标准库在内存抽象沙箱中模拟调用栈帧线性溢出、栈金丝雀、写异或执行（NX）、
返回导向编程（ROP）小配件链与硬件影子栈拦截，定量核算整数转换截断与 ASLR 随机位熵，
并验证路径规范化约束、文件描述符原子绑定防 TOCTOU 竞态以及残留敏感缓冲区显式清零。
"""

from dataclasses import dataclass, field
import math
import os
import struct

UINT32_MAX = 0xFFFFFFFF


def simulate_stack_return(
    payload: bytes,
    buf_size: int = 64,
    canary: int | None = None,
    nx_enabled: bool = False,
    shadow_stack_enabled: bool = False,
    stack_buf_addr: int = 0x7FFFFFFFE000,
    legit_ret_addr: int = 0x4012A8,
    gadget_table: dict[int, tuple[str, int]] | None = None,
) -> str:
    """模拟单次未校验长度的栈缓冲区写入及函数尾声返回时的多层硬件与编译防护判定。"""
    canary_bytes = 8 if canary is not None else 0
    extra_rop_bytes = 64
    frame_len = buf_size + canary_bytes + 16 + extra_rop_bytes
    frame = bytearray(frame_len)

    # 初始化合法栈帧控制元数据（小端序 64 位字）
    rbp_off = buf_size + canary_bytes
    rip_off = rbp_off + 8
    if canary is not None:
        struct.pack_into("<Q", frame, buf_size, canary)
    struct.pack_into("<Q", frame, rbp_off, 0x7FFFFFFFE100)
    struct.pack_into("<Q", frame, rip_off, legit_ret_addr)

    # 模拟缺失边界检查的连续高地址方向写入
    write_n = min(len(payload), frame_len)
    frame[0:write_n] = payload[0:write_n]

    # 第一道防线 函数返回前核对栈金丝雀哨兵字
    if canary is not None:
        observed_canary = struct.unpack_from("<Q", frame, buf_size)[0]
        if observed_canary != canary:
            return "BLOCKED_STACK_CANARY"

    target_rip = struct.unpack_from("<Q", frame, rip_off)[0]

    # 第四道防线 硬件影子栈独立比对返回地址
    if shadow_stack_enabled and target_rip != legit_ret_addr:
        return "BLOCKED_SHADOW_STACK"

    if target_rip == legit_ret_addr:
        return "NORMAL_RETURN"

    # 第二道防线 页表 NX 不可执行位拦截跳入数据栈取指
    if stack_buf_addr <= target_rip < stack_buf_addr + buf_size:
        if nx_enabled:
            return "BLOCKED_NX_FAULT"
        return "HIJACKED_SHELLCODE"

    # 代码复用路径 按伪造栈槽逐拍弹出并串联既有可执行小配件
    if gadget_table and target_rip in gadget_table:
        trace: list[str] = []
        cursor = rip_off
        while cursor + 8 <= frame_len:
            addr = struct.unpack_from("<Q", frame, cursor)[0]
            if addr not in gadget_table:
                break
            mnem, pop_slots = gadget_table[addr]
            trace.append(mnem)
            cursor += 8 * (1 + pop_slots)
            if mnem == "syscall":
                break
        return "HIJACKED_ROP_" + "_".join(trace)

    return "CRASH_INVALID_RIP"


def check_signed_and_mul32_bounds(
    req_len: int, max_buf: int, count: int, elem_size: int
) -> dict[str, object]:
    """对比脆弱有符号上界判断与 32 位无符号乘法回绕同严格安全算术校验的结果差异。"""
    # 脆弱路径 仅做有符号上界比较，负数隐式转为 32 位无符号大整数
    naive_len_pass = req_len <= max_buf
    unsigned_copy_bytes = req_len & UINT32_MAX
    safe_len_pass = 0 <= req_len <= max_buf

    # 脆弱路径 32 位无符号乘法溢出回绕导致分配小块却按原计数写入
    actual_needed_bytes = count * elem_size
    wrapped_alloc_bytes = actual_needed_bytes & UINT32_MAX
    mul_overflow = elem_size > 0 and count > (UINT32_MAX // elem_size)
    return {
        "naive_len_pass": naive_len_pass,
        "unsigned_copy_bytes": unsigned_copy_bytes,
        "safe_len_pass": safe_len_pass,
        "wrapped_alloc_bytes": wrapped_alloc_bytes,
        "actual_needed_bytes": actual_needed_bytes,
        "mul_overflow": mul_overflow,
    }


def evaluate_aslr_entropy(
    random_bits: int, leaked_bits: int = 0, probes_per_sec: float = 500.0
) -> dict[str, float | int]:
    """核算地址空间随机化的剩余有效熵、搜索空间规模与崩溃重启碰撞期望耗时。"""
    if random_bits < 0 or probes_per_sec <= 0.0:
        raise ValueError("随机位数与探测速率必须合法")
    eff_bits = max(0, random_bits - max(0, leaked_bits))
    space_size = 1 << eff_bits
    expected_trials = space_size
    median_trials = math.ceil(math.log(2.0) * space_size) if eff_bits > 0 else 1
    expected_seconds = expected_trials / probes_per_sec
    return {
        "effective_bits": eff_bits,
        "space_size": space_size,
        "expected_trials": expected_trials,
        "median_trials": median_trials,
        "expected_seconds": round(expected_seconds, 4),
    }


def resolve_confined_path(base_dir: str, user_rel_path: str) -> str | None:
    """规范化解析真实文件系统路径，拦截 ../ 目录遍历与指向根目录外的符号链接。"""
    if "\x00" in user_rel_path:
        return None
    real_base = os.path.realpath(base_dir)
    joined = os.path.join(real_base, user_rel_path.lstrip("/\\"))
    real_target = os.path.realpath(joined)
    if os.path.commonpath([real_base, real_target]) != real_base:
        return None
    return real_target


@dataclass
class Inode:
    """教学虚拟文件系统索引节点。"""

    inode_id: int
    owner_uid: int
    data: bytearray = field(default_factory=bytearray)


class MiniVFS:
    """支持普通文件与符号链接原子替换的极简目录项与索引节点表。"""

    def __init__(self) -> None:
        self.entries: dict[str, Inode | str] = {}

    def bind_inode(self, path: str, inode: Inode) -> None:
        self.entries[path] = inode

    def bind_symlink(self, path: str, target_path: str) -> None:
        self.entries[path] = target_path

    def lookup(self, path: str, follow_symlink: bool = True) -> Inode | None:
        cur = self.entries.get(path)
        hops = 0
        while isinstance(cur, str):
            if not follow_symlink or hops >= 8:
                return None
            cur = self.entries.get(cur)
            hops += 1
        return cur


def vulnerable_access_then_open(
    vfs: MiniVFS, path: str, caller_uid: int, payload: bytes, race_hook=None
) -> str:
    """脆弱的两步路径调用，access 检查与 open 打开之间存在竞态替换窗口。"""
    checked = vfs.lookup(path, follow_symlink=True)
    if checked is None or checked.owner_uid != caller_uid:
        return "DENIED_AT_CHECK"
    if race_hook is not None:
        race_hook()
    opened = vfs.lookup(path, follow_symlink=True)
    if opened is None:
        return "ENOENT"
    opened.data[:] = payload
    return f"WROTE_INODE_{opened.inode_id}"


def atomic_open_nofollow(
    vfs: MiniVFS, path: str, caller_uid: int, payload: bytes, post_open_hook=None
) -> str:
    """单次 O_NOFOLLOW 打开将句柄直接绑定至底层索引节点，根治路径重解析竞态。"""
    bound_inode = vfs.lookup(path, follow_symlink=False)
    if bound_inode is None:
        return "REJECTED_SYMLINK_OR_MISSING"
    if post_open_hook is not None:
        post_open_hook()
    # fstat(fd) 与 write(fd) 直接作用于已绑定的 bound_inode 对象
    if bound_inode.owner_uid != caller_uid:
        return "DENIED_FSTAT_OWNER"
    bound_inode.data[:] = payload
    return f"WROTE_INODE_{bound_inode.inode_id}"


def secure_zero_buffer(secret_buf: bytearray) -> int:
    """逐字节显式覆写敏感可变缓冲区并返回残余非零字节计数，模拟防死存储擦除语义。"""
    for idx in range(len(secret_buf)):
        secret_buf[idx] = 0
    return sum(1 for b in secret_buf if b != 0)
