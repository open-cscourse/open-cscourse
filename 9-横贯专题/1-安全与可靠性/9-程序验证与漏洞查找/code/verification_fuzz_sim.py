"""9.1.9 程序验证与漏洞查找教学示意代码（纯 Python 标准库实现）。

包含四个核心机制的可运行模型
1. 霍尔逻辑最弱前置条件（WP）、循环不变式验证条件与 8 位定长位向量约束求解及 DPLL 布尔求解
2. 双线程并发互斥协议有限状态模型检测器（广度优先状态可达性搜索与最短反例执行迹提取）
3. 覆盖率引导灰盒模糊测试对比纯随机黑盒模糊测试及混合符号执行分支翻转破关模拟器
4. 按 1/8 比例映射影子内存与中毒红区的迷你地址消毒器（MiniASan，实时捕获 1 字节越界与 UAF）
"""

from collections import deque
import random


def dpll_sat(
    clauses: list[list[int]], assignment: dict[int, bool] | None = None
) -> dict[int, bool] | None:
    """用单元传播与递归分支回溯求解合取范式（CNF）布尔可满足性问题。"""
    assign = {} if assignment is None else dict(assignment)
    pending = [list(c) for c in clauses]
    while True:
        simplified: list[list[int]] = []
        unit_found = False
        for c in pending:
            if any((lit > 0 and assign.get(abs(lit)) is True) or (lit < 0 and assign.get(abs(lit)) is False) for lit in c):
                continue
            rem = [lit for lit in c if abs(lit) not in assign]
            if not rem:
                return None
            if len(rem) == 1:
                assign[abs(rem[0])] = rem[0] > 0
                unit_found = True
            else:
                simplified.append(rem)
        pending = simplified
        if not unit_found:
            break
    if not pending:
        return assign
    var = abs(pending[0][0])
    for val in (True, False):
        trial = dict(assign)
        trial[var] = val
        res = dpll_sat(pending, trial)
        if res is not None:
            return res
    return None


def verify_bv8_midpoint(use_safe_formula: bool) -> tuple[str, dict[str, int] | None]:
    """对 8 位无符号位向量二分中点规约执行最弱前置条件取反求解，判定 UNSAT 或输出反例。"""
    for low in range(256):
        for high in range(low, 256):
            if use_safe_formula:
                mid = (low + (((high - low) & 0xFF) >> 1)) & 0xFF
            else:
                mid = ((low + high) & 0xFF) >> 1
            if not (low <= mid <= high):
                return ("SAT", {"low": low, "high": high, "mid": mid})
    return ("UNSAT", None)


def verify_prefix_sum_loop_vcs(max_n: int = 64) -> dict[str, bool]:
    """核验累加循环 s += i; i += 1 在循环不变式 I 与单调递减秩函数 V = n - i 下的四条验证条件。"""
    init_ok = all((0 == 0 * (0 - 1) // 2 and 0 <= 0 <= n) for n in range(max_n + 1))
    pres_ok = True
    exit_ok = True
    rank_ok = True
    for n in range(max_n + 1):
        for i in range(n + 1):
            s = i * (i - 1) // 2
            if i < n:
                s_next, i_next = s + i, i + 1
                if s_next != i_next * (i_next - 1) // 2 or not (0 <= i_next <= n):
                    pres_ok = False
                if not ((n - i) > (n - i_next) >= 0):
                    rank_ok = False
            else:
                if s != n * (n - 1) // 2:
                    exit_ok = False
    return {"init": init_ok, "preservation": pres_ok, "exit": exit_ok, "termination": rank_ok}


def _next_mutex_states(
    st: tuple[int, int, bool, bool, int], use_peterson: bool
) -> list[tuple[int, int, bool, bool, int]]:
    """枚举双线程互斥协议在当前全局状态下的全部单步并发交错后继状态。"""
    pc, fl, turn = [st[0], st[1]], [st[2], st[3]], st[4]
    out: list[tuple[int, int, bool, bool, int]] = []
    for tid in (0, 1):
        other = 1 - tid
        p, f, t = pc[:], fl[:], turn
        if not use_peterson:
            if p[tid] == 0 and not f[other]:
                p[tid] = 1
            elif p[tid] == 1:
                f[tid], p[tid] = True, 2
            elif p[tid] == 2:
                f[tid], p[tid] = False, 0
            else:
                continue
        else:
            if p[tid] == 0:
                f[tid], t, p[tid] = True, other, 1
            elif p[tid] == 1 and ((not f[other]) or t == tid):
                p[tid] = 2
            elif p[tid] == 2:
                f[tid], p[tid] = False, 0
            else:
                continue
        out.append((p[0], p[1], f[0], f[1], t))
    return out


def model_check_mutex(use_peterson: bool) -> dict[str, object]:
    """对双线程并发状态图做广度优先可达性搜索，核验临界区互斥安全属性并提取最短反例迹。"""
    init = (0, 0, False, False, 0)
    queue = deque([init])
    parent: dict[tuple[int, int, bool, bool, int], tuple[int, int, bool, bool, int] | None] = {init: None}
    while queue:
        cur = queue.popleft()
        if cur[0] == 2 and cur[1] == 2:
            trace, node = [], cur
            while node is not None:
                trace.append(node)
                node = parent[node]
            return {"status": "VIOLATION", "trace": trace[::-1], "states": len(parent)}
        for nxt in _next_mutex_states(cur, use_peterson):
            if nxt not in parent:
                parent[nxt] = cur
                queue.append(nxt)
    return {"status": "VERIFIED", "trace": [], "states": len(parent)}


def _probe_prefix_edges(candidate: bytes, target: bytes) -> int:
    """模拟编译期基本块跳转边插桩，返回输入连续命中的逐字节校验分支深度。"""
    matched = 0
    for b_cand, b_tgt in zip(candidate, target):
        if b_cand != b_tgt:
            break
        matched += 1
    return matched


def fuzz_magic_bytes(target: bytes, max_steps: int, greybox: bool, seed: int = 42) -> dict[str, object]:
    """对比覆盖率引导灰盒模糊测试与纯随机黑盒模糊测试在多级字节分支目标上的突破步数。"""
    rng, n = random.Random(seed), len(target)
    corpus, seen_edges = [bytes(n)], {0}
    for step in range(1, max_steps + 1):
        if greybox:
            buf = bytearray(corpus[-1])
            buf[rng.randrange(n)] = rng.randrange(256)
            cand = bytes(buf)
        else:
            cand = bytes(rng.randrange(256) for _ in range(n))
        edge = _probe_prefix_edges(cand, target)
        if greybox and edge not in seen_edges:
            seen_edges.add(edge)
            corpus.append(cand)
        if edge == n:
            return {"cracked": True, "steps": step, "edges": len(seen_edges)}
    return {"cracked": False, "steps": max_steps, "edges": len(seen_edges)}


def concolic_solve_magic32(prefix_byte0: int, target_magic32: int) -> bytes:
    """模拟混合符号执行对前缀路径约束 b0 == prefix_byte0 与 32 位魔数翻转分支求解精确输入。"""
    magic_bytes = target_magic32.to_bytes(4, byteorder="little")
    return bytes([prefix_byte0 & 0xFF]) + magic_bytes


class MiniASan:
    """按 1/8 比例维护影子内存并在堆块两侧布置中毒红区的迷你地址消毒器。"""

    def __init__(self, total_bytes: int = 4096) -> None:
        self.mem = bytearray(total_bytes)
        self.shadow = [-1] * (total_bytes >> 3)
        self.cursor = 16
        self.alloc_chunks: dict[int, int] = {}

    def malloc(self, size: int) -> int:
        """分配 8 字节对齐堆块，保留左右至少 8 字节红区并按实际长度编码尾部影子字节。"""
        addr = self.cursor
        full_qwords, rem = divmod(size, 8)
        span_qwords = full_qwords + (1 if rem else 0)
        for q in range(full_qwords):
            self.shadow[(addr >> 3) + q] = 0
        if rem:
            self.shadow[(addr >> 3) + full_qwords] = rem
        self.alloc_chunks[addr] = span_qwords
        self.cursor += (span_qwords + 2) * 8
        return addr

    def free(self, addr: int) -> None:
        """将已释放堆块对应的影子字节统一标记为 -2 并押入隔离区，拦截释放后重用。"""
        span_qwords = self.alloc_chunks.pop(addr)
        for q in range(span_qwords):
            self.shadow[(addr >> 3) + q] = -2

    def check_access(self, addr: int, length: int = 1) -> str:
        """在每次访存前核查 addr >> 3 处的有符号影子值，即时捕获 1 字节越界与 UAF。"""
        for a in range(addr, addr + length):
            s = self.shadow[a >> 3]
            if s != 0 and (a & 7) >= s:
                return "USE_AFTER_FREE" if s == -2 else "HEAP_BUFFER_OVERFLOW"
        return "OK"
