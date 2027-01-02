"""迷你进程外壳与管道虚拟内存实验核心引擎（仅依赖 Python 3 标准库）。

模块包含两部分紧密关联的操作系统内核与运行时机制：
- Part A：POSIX 进程外壳、多级管道/重定向执行器，以及确定性进程表、作业控制与信号模拟器。
- Part B：二级页表、组相联 TLB、物理帧分配器、fork 写时复制（COW）与 LRU / Clock 页面置换模拟器。
"""

from __future__ import annotations

from dataclasses import dataclass, field
from enum import Enum
import os
import random
import shlex
from typing import Dict, List, Optional, Sequence, Set, Tuple


# ============================================================================
# Part A: Mini Process Shell, Pipeline Executor & Kernel Process Table
# ============================================================================


class ShellSyntaxError(ValueError):
    """命令行词法或管道/重定向语法错误。"""


@dataclass
class CommandStage:
    """管道中的单个命令阶段。"""

    argv: List[str]
    stdin_file: Optional[str] = None
    stdout_file: Optional[str] = None
    stdout_append: bool = False


@dataclass
class PipelineSpec:
    """解析后的完整管道作业规约。"""

    stages: List[CommandStage]
    background: bool = False


def parse_command_line(line: str) -> PipelineSpec:
    """将含管道（|）、重定向（<, >, >>）与后台符号（&）的命令行解析为 PipelineSpec。"""
    lexer = shlex.shlex(line, posix=True, punctuation_chars="|<>;&")
    lexer.whitespace_split = True
    tokens = list(lexer)
    if not tokens:
        raise ShellSyntaxError("空命令行")

    background = False
    if tokens[-1] == "&":
        background = True
        tokens.pop()
        if not tokens:
            raise ShellSyntaxError("后台符号 & 缺少命令")
    if "&" in tokens:
        raise ShellSyntaxError("后台符号 & 只能出现在命令行末尾")

    raw_stages: List[List[str]] = [[]]
    for tok in tokens:
        if tok == "|":
            if not raw_stages[-1]:
                raise ShellSyntaxError("管道符 | 前缺少命令")
            raw_stages.append([])
        else:
            raw_stages[-1].append(tok)

    if not raw_stages[-1]:
        raise ShellSyntaxError("管道符 | 后缺少下游命令")

    stages: List[CommandStage] = []
    for raw in raw_stages:
        argv: List[str] = []
        stdin_file: Optional[str] = None
        stdout_file: Optional[str] = None
        stdout_append = False
        i = 0
        while i < len(raw):
            tok = raw[i]
            if tok in ("<", ">", ">>"):
                if i + 1 >= len(raw):
                    raise ShellSyntaxError(f"重定向符 {tok} 缺少目标文件名")
                target = raw[i + 1]
                if target in ("<", ">", ">>", "|"):
                    raise ShellSyntaxError(f"重定向目标非法：{target}")
                if tok == "<":
                    stdin_file = target
                elif tok == ">":
                    stdout_file = target
                    stdout_append = False
                else:
                    stdout_file = target
                    stdout_append = True
                i += 2
            else:
                argv.append(tok)
                i += 1
        if not argv:
            raise ShellSyntaxError("命令阶段缺少可执行程序名")
        stages.append(
            CommandStage(
                argv=argv,
                stdin_file=stdin_file,
                stdout_file=stdout_file,
                stdout_append=stdout_append,
            )
        )

    return PipelineSpec(stages=stages, background=background)


@dataclass
class PipelineResult:
    """真实 POSIX 管道执行结果。"""

    stage_pids: List[int]
    stage_exit_codes: List[int]
    exit_code: int
    pipefail_code: int
    stdout: str = ""


class MiniShellExecutor:
    """基于 POSIX os.pipe / os.fork / os.dup2 / os.execvp / os.waitpid 的多级管道执行器。"""

    @staticmethod
    def _decode_wait_status(status: int) -> int:
        if os.WIFEXITED(status):
            return os.WEXITSTATUS(status)
        if os.WIFSIGNALED(status):
            return 128 + os.WTERMSIG(status)
        return 1

    def run_pipeline(
        self,
        cmd_line: str,
        cwd: Optional[str] = None,
        capture_stdout: bool = False,
    ) -> PipelineResult:
        """执行多级管道与文件重定向，并在父进程中回收全部子进程。"""
        spec = parse_command_line(cmd_line)
        n = len(spec.stages)
        stage_pipes: List[Tuple[int, int]] = [os.pipe() for _ in range(n - 1)]

        capture_r: Optional[int] = None
        capture_w: Optional[int] = None
        if capture_stdout and spec.stages[-1].stdout_file is None:
            capture_r, capture_w = os.pipe()

        all_pipe_fds: List[int] = []
        for r_fd, w_fd in stage_pipes:
            all_pipe_fds.extend([r_fd, w_fd])
        if capture_r is not None and capture_w is not None:
            all_pipe_fds.extend([capture_r, capture_w])

        child_pids: List[int] = []
        pgid = 0

        try:
            for idx, stage in enumerate(spec.stages):
                pid = os.fork()
                if pid == 0:
                    # 子进程路径：配置进程组、重定向标准流、关闭冗余描述符后 exec
                    try:
                        try:
                            os.setpgid(0, pgid)
                        except OSError:
                            pass
                        if cwd is not None:
                            os.chdir(cwd)

                        if stage.stdin_file is not None:
                            in_fd = os.open(stage.stdin_file, os.O_RDONLY)
                            os.dup2(in_fd, 0)
                            os.close(in_fd)
                        elif idx > 0:
                            os.dup2(stage_pipes[idx - 1][0], 0)

                        if stage.stdout_file is not None:
                            flags = os.O_WRONLY | os.O_CREAT | (
                                os.O_APPEND if stage.stdout_append else os.O_TRUNC
                            )
                            out_fd = os.open(stage.stdout_file, flags, 0o644)
                            os.dup2(out_fd, 1)
                            os.close(out_fd)
                        elif idx < n - 1:
                            os.dup2(stage_pipes[idx][1], 1)
                        elif capture_w is not None:
                            os.dup2(capture_w, 1)

                        for fd in all_pipe_fds:
                            try:
                                os.close(fd)
                            except OSError:
                                pass

                        os.execvp(stage.argv[0], stage.argv)
                    except FileNotFoundError:
                        os.write(2, f"{stage.argv[0]}: command not found\n".encode())
                        os._exit(127)
                    except OSError as exc:
                        os.write(2, f"{stage.argv[0]}: {exc}\n".encode())
                        os._exit(126)
                else:
                    if idx == 0:
                        pgid = pid
                    try:
                        os.setpgid(pid, pgid)
                    except OSError:
                        pass
                    child_pids.append(pid)
        finally:
            # 父进程必须关闭所有管道端点（除待读取的 capture_r），防止下游永远阻塞在 EOF
            for r_fd, w_fd in stage_pipes:
                os.close(r_fd)
                os.close(w_fd)
            if capture_w is not None:
                os.close(capture_w)

        captured_chunks: List[bytes] = []
        if capture_r is not None:
            try:
                while True:
                    chunk = os.read(capture_r, 4096)
                    if not chunk:
                        break
                    captured_chunks.append(chunk)
            finally:
                os.close(capture_r)

        stage_codes: List[int] = []
        for pid in child_pids:
            _, status = os.waitpid(pid, 0)
            stage_codes.append(self._decode_wait_status(status))

        pipefail_code = 0
        for code in stage_codes:
            if code != 0:
                pipefail_code = code

        return PipelineResult(
            stage_pids=child_pids,
            stage_exit_codes=stage_codes,
            exit_code=stage_codes[-1],
            pipefail_code=pipefail_code,
            stdout=b"".join(captured_chunks).decode("utf-8", errors="replace"),
        )


class ProcessState(Enum):
    """POSIX 进程生命周期状态。"""

    READY = "READY"
    RUNNING = "RUNNING"
    STOPPED = "STOPPED"
    ZOMBIE = "ZOMBIE"
    REAPED = "REAPED"


@dataclass
class PCB:
    """进程控制块（Process Control Block）。"""

    pid: int
    ppid: int
    pgid: int
    cmd: str
    state: ProcessState = ProcessState.READY
    exit_code: Optional[int] = None
    stop_signal: Optional[str] = None
    fd_table: Dict[int, str] = field(
        default_factory=lambda: {0: "tty:in", 1: "tty:out", 2: "tty:err"}
    )
    pending_signals: List[str] = field(default_factory=list)


@dataclass
class Job:
    """外壳作业控制条目（由同一进程组 PGID 标识）。"""

    job_id: int
    pgid: int
    command_line: str
    pids: List[int]
    background: bool
    status: str = "RUNNING"


class KernelProcessManager:
    """确定性内核进程表、作业控制与信号路由模拟器。"""

    def __init__(self) -> None:
        self._next_pid = 2
        self._next_job_id = 1
        self._next_pipe_id = 0
        self.procs: Dict[int, PCB] = {
            1: PCB(pid=1, ppid=0, pgid=1, cmd="init", state=ProcessState.RUNNING)
        }
        self.jobs: Dict[int, Job] = {}
        self.event_log: List[str] = []
        self.shell_pid = self.sys_fork(1, cmd="msh")
        self.procs[self.shell_pid].pgid = self.shell_pid
        self.procs[self.shell_pid].state = ProcessState.RUNNING
        self.fg_pgid: int = self.shell_pid

    def sys_fork(self, parent_pid: int, cmd: Optional[str] = None) -> int:
        parent = self.procs[parent_pid]
        child_pid = self._next_pid
        self._next_pid += 1
        child = PCB(
            pid=child_pid,
            ppid=parent_pid,
            pgid=parent.pgid,
            cmd=cmd if cmd is not None else parent.cmd,
            state=ProcessState.READY,
            fd_table=dict(parent.fd_table),
        )
        self.procs[child_pid] = child
        self.event_log.append(f"fork({parent_pid})->{child_pid}")
        return child_pid

    def sys_exec(self, pid: int, cmd: str) -> None:
        pcb = self.procs[pid]
        if pcb.state in (ProcessState.ZOMBIE, ProcessState.REAPED):
            raise RuntimeError(f"进程 {pid} 已终止，无法 exec")
        pcb.cmd = cmd
        pcb.state = ProcessState.RUNNING
        self.event_log.append(f"exec({pid},{cmd})")

    def launch_pipeline_job(self, cmd_line: str) -> Job:
        """按 POSIX 外壳语义为多级管道创建进程组、布线管道 FD 并注册作业。"""
        spec = parse_command_line(cmd_line)
        n = len(spec.stages)
        pipe_ids = [self._alloc_pipe_id() for _ in range(n - 1)]

        pids: List[int] = []
        pgid = 0
        for idx, stage in enumerate(spec.stages):
            pid = self.sys_fork(self.shell_pid)
            if idx == 0:
                pgid = pid
            pcb = self.procs[pid]
            pcb.pgid = pgid

            if stage.stdin_file is not None:
                pcb.fd_table[0] = f"file:{stage.stdin_file}:r"
            elif idx > 0:
                pcb.fd_table[0] = f"pipe:{pipe_ids[idx - 1]}:r"

            if stage.stdout_file is not None:
                mode = "a" if stage.stdout_append else "w"
                pcb.fd_table[1] = f"file:{stage.stdout_file}:{mode}"
            elif idx < n - 1:
                pcb.fd_table[1] = f"pipe:{pipe_ids[idx]}:w"

            self.sys_exec(pid, " ".join(stage.argv))
            pids.append(pid)

        job_id = self._next_job_id
        self._next_job_id += 1
        job = Job(
            job_id=job_id,
            pgid=pgid,
            command_line=cmd_line,
            pids=pids,
            background=spec.background,
            status="RUNNING",
        )
        self.jobs[job_id] = job
        if not spec.background:
            self.fg_pgid = pgid
        return job

    def _alloc_pipe_id(self) -> int:
        pid_val = self._next_pipe_id
        self._next_pipe_id += 1
        return pid_val

    def sys_exit(self, pid: int, exit_code: int) -> None:
        pcb = self.procs[pid]
        if pcb.state in (ProcessState.ZOMBIE, ProcessState.REAPED):
            return
        pcb.state = ProcessState.ZOMBIE
        pcb.exit_code = exit_code
        pcb.fd_table.clear()

        # 孤儿进程过继给 PID 1（init）
        for other in self.procs.values():
            if other.ppid == pid and other.state != ProcessState.REAPED:
                other.ppid = 1

        if pcb.ppid in self.procs:
            self.procs[pcb.ppid].pending_signals.append("SIGCHLD")
        self.event_log.append(f"exit({pid},{exit_code})->ZOMBIE")
        self._refresh_jobs()

    def sys_waitpid(
        self, parent_pid: int, target_pid: int = -1, nohang: bool = False
    ) -> Tuple[int, Optional[int]]:
        """回收匹配僵尸子进程；若 target_pid == -1 则匹配任意子进程。"""
        candidates = [
            pcb
            for pcb in self.procs.values()
            if pcb.ppid == parent_pid
            and pcb.state == ProcessState.ZOMBIE
            and (target_pid == -1 or pcb.pid == target_pid)
        ]
        if not candidates:
            return (0, None) if nohang else (-1, None)

        victim = sorted(candidates, key=lambda p: p.pid)[0]
        victim.state = ProcessState.REAPED
        code = victim.exit_code
        self.event_log.append(f"waitpid({parent_pid})->reaped({victim.pid},{code})")
        self._refresh_jobs()
        return (victim.pid, code)

    def send_signal_to_pgid(self, pgid: int, sig: str) -> List[int]:
        """向指定进程组广播信号（用于模拟终端 Ctrl-C / Ctrl-Z / fg 恢复）。"""
        affected: List[int] = []
        for pcb in self.procs.values():
            if pcb.pgid != pgid or pcb.state in (ProcessState.ZOMBIE, ProcessState.REAPED):
                continue
            affected.append(pcb.pid)
            if sig == "SIGINT":
                self.sys_exit(pcb.pid, 130)
            elif sig == "SIGTSTP":
                pcb.state = ProcessState.STOPPED
                pcb.stop_signal = "SIGTSTP"
                if pcb.ppid in self.procs:
                    self.procs[pcb.ppid].pending_signals.append("SIGCHLD")
            elif sig == "SIGCONT":
                if pcb.state == ProcessState.STOPPED:
                    pcb.state = ProcessState.RUNNING
                    pcb.stop_signal = None
            else:
                pcb.pending_signals.append(sig)
        self._refresh_jobs()
        return affected

    def send_terminal_signal(self, sig: str) -> List[int]:
        """将终端按键信号（SIGINT / SIGTSTP）仅路由至当前前台进程组。"""
        if self.fg_pgid == self.shell_pid:
            return []
        affected = self.send_signal_to_pgid(self.fg_pgid, sig)
        self.fg_pgid = self.shell_pid
        return affected

    def reap_all_zombies(self, parent_pid: Optional[int] = None) -> List[Tuple[int, int]]:
        """模拟 SIGCHLD 处理器中的非阻塞 waitpid(-1, WNOHANG) 循环回收。"""
        ppid = self.shell_pid if parent_pid is None else parent_pid
        reaped: List[Tuple[int, int]] = []
        while True:
            pid, code = self.sys_waitpid(ppid, target_pid=-1, nohang=True)
            if pid <= 0:
                break
            reaped.append((pid, 0 if code is None else code))
        self.procs[ppid].pending_signals = [
            s for s in self.procs[ppid].pending_signals if s != "SIGCHLD"
        ]
        return reaped

    def count_zombies(self) -> int:
        return sum(1 for pcb in self.procs.values() if pcb.state == ProcessState.ZOMBIE)

    def _refresh_jobs(self) -> None:
        for job in self.jobs.values():
            states = [self.procs[pid].state for pid in job.pids]
            if all(s in (ProcessState.ZOMBIE, ProcessState.REAPED) for s in states):
                job.status = "DONE"
                if self.fg_pgid == job.pgid:
                    self.fg_pgid = self.shell_pid
            elif any(s == ProcessState.STOPPED for s in states):
                job.status = "STOPPED"
            else:
                job.status = "RUNNING"


# ============================================================================
# Part B: Virtual Memory, 2-Level Page Table, TLB, COW & Page Replacement
# ============================================================================

PAGE_SIZE = 4096
OFFSET_BITS = 12
PTX_BITS = 4
PDX_BITS = 4
PT_ENTRIES = 1 << PTX_BITS  # 16
PD_ENTRIES = 1 << PDX_BITS  # 16
MAX_VPN = 1 << (PDX_BITS + PTX_BITS)  # 256 virtual pages (1 MiB address space)


def split_vaddr(vaddr: int) -> Tuple[int, int, int, int]:
    """将 20 位虚拟地址拆分为 (pdx, ptx, offset, vpn)。"""
    offset = vaddr & ((1 << OFFSET_BITS) - 1)
    vpn = (vaddr >> OFFSET_BITS) & (MAX_VPN - 1)
    ptx = vpn & (PT_ENTRIES - 1)
    pdx = (vpn >> PTX_BITS) & (PD_ENTRIES - 1)
    return pdx, ptx, offset, vpn


def make_vaddr(vpn: int, offset: int = 0) -> int:
    """由虚拟页号与页内偏移构造虚拟地址。"""
    return ((vpn & (MAX_VPN - 1)) << OFFSET_BITS) | (offset & (PAGE_SIZE - 1))


@dataclass
class PageTableEntry:
    """二级页表项（PTE）。"""

    present: bool = False
    pfn: int = -1
    writable: bool = True
    cow: bool = False
    referenced: bool = False
    dirty: bool = False
    swapped: bool = False


@dataclass
class PhysicalFrame:
    """物理页帧描述符，维护引用计数与反向映射（rmap）。"""

    pfn: int
    refcount: int = 0
    owners: Set[Tuple[int, int]] = field(default_factory=set)
    referenced: bool = False
    dirty: bool = False
    last_access_tick: int = 0


@dataclass
class TLBEntry:
    """组相联 TLB 缓存条目。"""

    asid: int
    vpn: int
    pfn: int
    writable: bool
    cow: bool
    last_used: int


class SetAssociativeTLB:
    """组相联 TLB（每组内采用 LRU 替换，支持可选 ASID 隔离或上下文切换整表冲刷）。"""

    def __init__(self, num_sets: int = 4, ways: int = 4, use_asid: bool = False) -> None:
        self.num_sets = num_sets
        self.ways = ways
        self.use_asid = use_asid
        self.sets: List[List[TLBEntry]] = [[] for _ in range(num_sets)]
        self._tick = 0

    def _set_index(self, vpn: int) -> int:
        return vpn % self.num_sets

    def lookup(self, asid: int, vpn: int) -> Optional[TLBEntry]:
        self._tick += 1
        bucket = self.sets[self._set_index(vpn)]
        for entry in bucket:
            if entry.vpn == vpn and (not self.use_asid or entry.asid == asid):
                entry.last_used = self._tick
                return entry
        return None

    def insert(self, asid: int, vpn: int, pfn: int, writable: bool, cow: bool) -> None:
        self._tick += 1
        bucket = self.sets[self._set_index(vpn)]
        for entry in bucket:
            if entry.vpn == vpn and (not self.use_asid or entry.asid == asid):
                entry.pfn = pfn
                entry.writable = writable
                entry.cow = cow
                entry.last_used = self._tick
                return
        if len(bucket) >= self.ways:
            victim = min(bucket, key=lambda e: e.last_used)
            bucket.remove(victim)
        bucket.append(
            TLBEntry(
                asid=asid,
                vpn=vpn,
                pfn=pfn,
                writable=writable,
                cow=cow,
                last_used=self._tick,
            )
        )

    def invalidate(self, asid: int, vpn: int) -> None:
        bucket = self.sets[self._set_index(vpn)]
        self.sets[self._set_index(vpn)] = [
            e for e in bucket if not (e.vpn == vpn and (not self.use_asid or e.asid == asid))
        ]

    def flush_all(self) -> None:
        for bucket in self.sets:
            bucket.clear()


@dataclass
class VMStats:
    """虚拟内存与 TLB 运行统计指标。"""

    accesses: int = 0
    tlb_hits: int = 0
    tlb_misses: int = 0
    tlb_flushes: int = 0
    page_walks: int = 0
    page_faults: int = 0
    evictions: int = 0
    dirty_writebacks: int = 0
    cow_faults: int = 0
    cow_copies: int = 0
    cow_in_place_upgrades: int = 0
    total_latency_ns: float = 0.0

    @property
    def tlb_hit_rate(self) -> float:
        return self.tlb_hits / self.accesses if self.accesses else 0.0

    @property
    def page_fault_rate(self) -> float:
        return self.page_faults / self.accesses if self.accesses else 0.0

    @property
    def emat_ns(self) -> float:
        return self.total_latency_ns / self.accesses if self.accesses else 0.0


class VirtualMemorySimulator:
    """二级页表 + 组相联 TLB + 写时复制（COW）+ LRU/Clock 页面置换模拟器。"""

    def __init__(
        self,
        num_frames: int = 64,
        policy: str = "lru",
        tlb_sets: int = 4,
        tlb_ways: int = 4,
        use_asid: bool = False,
        tlb_hit_ns: float = 1.0,
        mem_access_ns: float = 100.0,
        cow_fault_ns: float = 2500.0,
        page_fault_ns: float = 50000.0,
    ) -> None:
        if policy not in ("lru", "clock"):
            raise ValueError(f"不支持的页面置换策略：{policy}")
        self.num_frames = num_frames
        self.policy = policy
        self.tlb = SetAssociativeTLB(num_sets=tlb_sets, ways=tlb_ways, use_asid=use_asid)
        self.use_asid = use_asid

        self.tlb_hit_ns = tlb_hit_ns
        self.mem_access_ns = mem_access_ns
        self.cow_fault_ns = cow_fault_ns
        self.page_fault_ns = page_fault_ns

        self.frames: List[PhysicalFrame] = [PhysicalFrame(pfn=i) for i in range(num_frames)]
        self.page_dirs: Dict[int, List[Optional[List[PageTableEntry]]]] = {}
        self.current_pid: Optional[int] = None
        self.clock_hand: int = 0
        self.tick: int = 0
        self.stats = VMStats()

    def create_process(self, pid: int, initial_pages: int = 0) -> None:
        """创建进程的一级页目录，并可选预映射连续匿名页。"""
        if pid in self.page_dirs:
            raise ValueError(f"进程 {pid} 已存在")
        self.page_dirs[pid] = [None] * PD_ENTRIES
        if self.current_pid is None:
            self.current_pid = pid
        for vpn in range(initial_pages):
            self.map_page(pid, vpn, writable=True)

    def _get_or_create_pte(self, pid: int, vpn: int) -> PageTableEntry:
        pdx = (vpn >> PTX_BITS) & (PD_ENTRIES - 1)
        ptx = vpn & (PT_ENTRIES - 1)
        pdir = self.page_dirs[pid]
        if pdir[pdx] is None:
            pdir[pdx] = [PageTableEntry() for _ in range(PT_ENTRIES)]
        return pdir[pdx][ptx]

    def get_pte(self, pid: int, vpn: int) -> Optional[PageTableEntry]:
        pdx = (vpn >> PTX_BITS) & (PD_ENTRIES - 1)
        ptx = vpn & (PT_ENTRIES - 1)
        pdir = self.page_dirs[pid]
        if pdir[pdx] is None:
            return None
        return pdir[pdx][ptx]

    def allocated_l2_tables(self, pid: int) -> int:
        return sum(1 for tbl in self.page_dirs[pid] if tbl is not None)

    def used_frames_count(self) -> int:
        return sum(1 for f in self.frames if f.refcount > 0)

    def _alloc_frame(self, exclude_pfn: int = -1) -> PhysicalFrame:
        for frame in self.frames:
            if frame.refcount == 0 and frame.pfn != exclude_pfn:
                return frame
        return self._evict_frame(exclude_pfn=exclude_pfn)

    def _evict_frame(self, exclude_pfn: int = -1) -> PhysicalFrame:
        candidates = [f for f in self.frames if f.refcount > 0 and f.pfn != exclude_pfn]
        if not candidates:
            raise RuntimeError("物理帧耗尽且无可用置换帧")

        if self.policy == "lru":
            victim = min(candidates, key=lambda f: f.last_access_tick)
        else:
            # Clock（二次机会）置换算法：扫描引用位，R=1 清零并跳过，R=0 选作牺牲帧
            victim = None
            scanned = 0
            while scanned <= self.num_frames * 2 + 2:
                cand = self.frames[self.clock_hand]
                self.clock_hand = (self.clock_hand + 1) % self.num_frames
                scanned += 1
                if cand.refcount == 0 or cand.pfn == exclude_pfn:
                    continue
                if cand.referenced:
                    cand.referenced = False
                    for owner_pid, owner_vpn in cand.owners:
                        pte = self.get_pte(owner_pid, owner_vpn)
                        if pte is not None:
                            pte.referenced = False
                else:
                    victim = cand
                    break
            if victim is None:
                victim = candidates[0]

        self.stats.evictions += 1
        if victim.dirty:
            self.stats.dirty_writebacks += 1

        for owner_pid, owner_vpn in list(victim.owners):
            pte = self.get_pte(owner_pid, owner_vpn)
            if pte is not None:
                pte.present = False
                pte.pfn = -1
                pte.swapped = True
                pte.referenced = False
                pte.dirty = False
            self.tlb.invalidate(owner_pid, owner_vpn)

        victim.owners.clear()
        victim.refcount = 0
        victim.referenced = False
        victim.dirty = False
        return victim

    def map_page(self, pid: int, vpn: int, writable: bool = True) -> int:
        """为进程映射单个虚拟页，返回分配到的物理帧号。"""
        self.tick += 1
        pte = self._get_or_create_pte(pid, vpn)
        if pte.present:
            return pte.pfn
        frame = self._alloc_frame()
        frame.refcount = 1
        frame.owners.add((pid, vpn))
        frame.referenced = True
        frame.dirty = False
        frame.last_access_tick = self.tick

        pte.present = True
        pte.pfn = frame.pfn
        pte.writable = writable
        pte.cow = False
        pte.referenced = True
        pte.dirty = False
        pte.swapped = False
        return frame.pfn

    def fork_process(
        self, parent_pid: int, child_pid: int, copy_on_write: bool = True
    ) -> int:
        """复制父进程地址空间；COW 模式下共享物理帧并将可写页降级为只读 COW。"""
        if child_pid in self.page_dirs:
            raise ValueError(f"子进程 {child_pid} 已存在")
        self.page_dirs[child_pid] = [None] * PD_ENTRIES
        new_frames_allocated = 0

        for pdx, l2 in enumerate(self.page_dirs[parent_pid]):
            if l2 is None:
                continue
            child_l2 = [PageTableEntry() for _ in range(PT_ENTRIES)]
            self.page_dirs[child_pid][pdx] = child_l2
            for ptx, p_pte in enumerate(l2):
                if not p_pte.present:
                    continue
                vpn = (pdx << PTX_BITS) | ptx
                c_pte = child_l2[ptx]
                if copy_on_write:
                    if p_pte.writable:
                        p_pte.writable = False
                        p_pte.cow = True
                        # 同步撤销父进程在 TLB 中的旧可写缓存，避免父写破坏子进程
                        self.tlb.invalidate(parent_pid, vpn)
                    c_pte.present = True
                    c_pte.pfn = p_pte.pfn
                    c_pte.writable = False
                    c_pte.cow = p_pte.cow
                    c_pte.referenced = p_pte.referenced
                    c_pte.dirty = p_pte.dirty

                    frame = self.frames[p_pte.pfn]
                    frame.refcount += 1
                    frame.owners.add((child_pid, vpn))
                else:
                    # 立即深拷贝基线：为每个已映射页分配独立物理帧
                    self.tick += 1
                    new_frame = self._alloc_frame(exclude_pfn=p_pte.pfn)
                    new_frame.refcount = 1
                    new_frame.owners.add((child_pid, vpn))
                    new_frame.referenced = True
                    new_frame.dirty = False
                    new_frame.last_access_tick = self.tick
                    new_frames_allocated += 1

                    c_pte.present = True
                    c_pte.pfn = new_frame.pfn
                    c_pte.writable = p_pte.writable
                    c_pte.cow = False
                    c_pte.referenced = True
                    c_pte.dirty = False
        return new_frames_allocated

    def context_switch(self, next_pid: int) -> None:
        if next_pid not in self.page_dirs:
            raise ValueError(f"未知进程 {next_pid}")
        if self.current_pid == next_pid:
            return
        self.current_pid = next_pid
        if not self.use_asid:
            self.tlb.flush_all()
            self.stats.tlb_flushes += 1

    def _handle_cow_fault(self, pid: int, vpn: int, pte: PageTableEntry) -> None:
        """处理写时复制保护异常：refcount>1 时分裂新帧，refcount==1 时原地恢复可写。"""
        self.stats.cow_faults += 1
        old_frame = self.frames[pte.pfn]
        if old_frame.refcount > 1:
            new_frame = self._alloc_frame(exclude_pfn=old_frame.pfn)
            old_frame.refcount -= 1
            old_frame.owners.discard((pid, vpn))
            new_frame.refcount = 1
            new_frame.owners.add((pid, vpn))
            new_frame.referenced = new_frame.dirty = True
            new_frame.last_access_tick = self.tick
            pte.pfn = new_frame.pfn
            pte.writable, pte.cow, pte.dirty = True, False, True
            self.stats.cow_copies += 1
        else:
            # 仅剩唯一引用者，无需分配与拷贝，直接原地恢复写权限
            pte.writable, pte.cow, pte.dirty = True, False, True
            old_frame.dirty = True
            self.stats.cow_in_place_upgrades += 1
        self.tlb.insert(pid, vpn, pte.pfn, writable=True, cow=False)

    def access(self, pid: int, vaddr: int, is_write: bool = False) -> int:
        """执行一次虚拟地址翻译与访存，返回最终物理地址。"""
        if self.current_pid != pid:
            self.context_switch(pid)

        self.tick += 1
        self.stats.accesses += 1
        _, _, offset, vpn = split_vaddr(vaddr)

        tlb_entry = self.tlb.lookup(pid, vpn)
        if tlb_entry is not None:
            if not is_write or tlb_entry.writable:
                self.stats.tlb_hits += 1
                self.stats.total_latency_ns += self.tlb_hit_ns + self.mem_access_ns
                frame = self.frames[tlb_entry.pfn]
                frame.referenced = True
                frame.last_access_tick = self.tick
                if is_write:
                    frame.dirty = True
                    pte = self.get_pte(pid, vpn)
                    if pte is not None:
                        pte.dirty = True
                return (tlb_entry.pfn << OFFSET_BITS) | offset
            if is_write and tlb_entry.cow:
                pte = self._get_or_create_pte(pid, vpn)
                self._handle_cow_fault(pid, vpn, pte)
                self.stats.total_latency_ns += (
                    self.tlb_hit_ns + self.cow_fault_ns + self.mem_access_ns
                )
                return (pte.pfn << OFFSET_BITS) | offset
            raise PermissionError(f"进程 {pid} 违规写入只读页 VPN={vpn}")

        # TLB 未命中：执行二级页表遍历（L1 页目录 + L2 页表）
        self.stats.tlb_misses += 1
        self.stats.page_walks += 1
        latency = self.tlb_hit_ns + 2.0 * self.mem_access_ns
        pte = self._get_or_create_pte(pid, vpn)

        if not pte.present:
            self.stats.page_faults += 1
            latency += self.page_fault_ns
            frame = self._alloc_frame()
            frame.refcount = 1
            frame.owners.add((pid, vpn))
            frame.referenced = True
            frame.dirty = is_write
            frame.last_access_tick = self.tick

            pte.present = True
            pte.pfn = frame.pfn
            pte.writable = True
            pte.cow = False
            pte.referenced = True
            pte.dirty = is_write
            pte.swapped = False
        elif is_write and pte.cow:
            self._handle_cow_fault(pid, vpn, pte)
            latency += self.cow_fault_ns
        elif is_write and not pte.writable:
            raise PermissionError(f"进程 {pid} 违规写入只读页 VPN={vpn}")

        frame = self.frames[pte.pfn]
        frame.referenced = True
        frame.last_access_tick = self.tick
        pte.referenced = True
        if is_write:
            frame.dirty = True
            pte.dirty = True

        self.tlb.insert(pid, vpn, pte.pfn, writable=pte.writable, cow=pte.cow)
        self.stats.total_latency_ns += latency + self.mem_access_ns
        return (pte.pfn << OFFSET_BITS) | offset


# ============================================================================
# Trace Generators & Quantitative Benchmarks
# ============================================================================


def generate_locality_trace(
    length: int = 2000, seed: int = 42
) -> List[Tuple[int, bool]]:
    """生成带阶段切换与 80/20 工作集局部性的访存轨迹，元素为 (vaddr, is_write)。"""
    rng = random.Random(seed)
    trace: List[Tuple[int, bool]] = []
    for step in range(length):
        phase = 0 if step < length // 2 else 1
        hot_base = 0 if phase == 0 else 10
        if rng.random() < 0.80:
            vpn = hot_base + rng.randint(0, 7)
        else:
            vpn = rng.randint(0, 31)
        offset = rng.randrange(0, PAGE_SIZE, 64)
        is_write = rng.random() < 0.25
        trace.append((make_vaddr(vpn, offset), is_write))
    return trace


def benchmark_replacement_policies(
    frame_counts: Sequence[int] = (8, 12, 16, 20, 24),
    trace_len: int = 2000,
    seed: int = 42,
) -> Dict[str, List[Dict[str, float]]]:
    """在同一局部性访存轨迹上对比 LRU 与 Clock 在不同物理帧预算下的缺页率与 EMAT。"""
    trace = generate_locality_trace(length=trace_len, seed=seed)
    results: Dict[str, List[Dict[str, float]]] = {"lru": [], "clock": []}
    for policy in ("lru", "clock"):
        for nframes in frame_counts:
            sim = VirtualMemorySimulator(
                num_frames=nframes, policy=policy, tlb_sets=4, tlb_ways=4
            )
            sim.create_process(1)
            for vaddr, is_write in trace:
                sim.access(1, vaddr, is_write=is_write)
            results[policy].append(
                {
                    "frames": float(nframes),
                    "page_faults": float(sim.stats.page_faults),
                    "page_fault_rate": sim.stats.page_fault_rate,
                    "tlb_hit_rate": sim.stats.tlb_hit_rate,
                    "evictions": float(sim.stats.evictions),
                    "emat_ns": sim.stats.emat_ns,
                }
            )
    return results


def generate_scan_trace(
    num_pages: int = 32, passes: int = 4
) -> List[Tuple[int, bool]]:
    """生成跨 32 个虚拟页多轮循环顺序扫描的访存轨迹（演示大循环扫描抖动）。"""
    trace: List[Tuple[int, bool]] = []
    for _ in range(passes):
        for vpn in range(num_pages):
            trace.append((make_vaddr(vpn, 0), False))
            trace.append((make_vaddr(vpn, 64), False))
    return trace


def benchmark_scan_thrashing(
    num_pages: int = 32, passes: int = 4, num_frames: int = 16
) -> Dict[str, Dict[str, float]]:
    """在循环顺序扫描工作负载下量化 LRU 与 Clock 的抖动缺页率。"""
    trace = generate_scan_trace(num_pages=num_pages, passes=passes)
    out: Dict[str, Dict[str, float]] = {}
    for policy in ("lru", "clock"):
        sim = VirtualMemorySimulator(
            num_frames=num_frames, policy=policy, tlb_sets=4, tlb_ways=4
        )
        sim.create_process(1)
        for vaddr, is_write in trace:
            sim.access(1, vaddr, is_write=is_write)
        out[policy] = {
            "accesses": float(sim.stats.accesses),
            "page_faults": float(sim.stats.page_faults),
            "page_fault_rate": sim.stats.page_fault_rate,
            "tlb_hit_rate": sim.stats.tlb_hit_rate,
            "emat_ns": sim.stats.emat_ns,
        }
    return out


def benchmark_cow_prefork(
    parent_pages: int = 40,
    num_workers: int = 4,
    writes_per_worker: int = 4,
) -> Dict[str, float]:
    """对比立即深拷贝与写时复制在 1 父进程 + 多工作子进程稀疏写入场景下的物理帧开销。"""
    eager = VirtualMemorySimulator(num_frames=256, policy="lru")
    eager.create_process(1, initial_pages=parent_pages)
    for w in range(num_workers):
        child_pid = 2 + w
        eager.fork_process(1, child_pid, copy_on_write=False)
        for p in range(writes_per_worker):
            vpn = (w * writes_per_worker + p) % parent_pages
            eager.access(child_pid, make_vaddr(vpn, 0), is_write=True)
    eager_frames = eager.used_frames_count()

    cow = VirtualMemorySimulator(num_frames=256, policy="lru")
    cow.create_process(1, initial_pages=parent_pages)
    for w in range(num_workers):
        child_pid = 2 + w
        cow.fork_process(1, child_pid, copy_on_write=True)
        for p in range(writes_per_worker):
            vpn = (w * writes_per_worker + p) % parent_pages
            cow.access(child_pid, make_vaddr(vpn, 0), is_write=True)
    cow_frames = cow.used_frames_count()

    total_savings = 1.0 - (cow_frames / eager_frames)
    extra_eager = eager_frames - parent_pages
    extra_cow = cow_frames - parent_pages
    extra_savings = 1.0 - (extra_cow / extra_eager) if extra_eager else 0.0
    return {
        "parent_pages": float(parent_pages),
        "num_workers": float(num_workers),
        "writes_per_worker": float(writes_per_worker),
        "eager_frames": float(eager_frames),
        "cow_frames": float(cow_frames),
        "cow_faults": float(cow.stats.cow_faults),
        "cow_copies": float(cow.stats.cow_copies),
        "total_frame_savings": total_savings,
        "extra_frame_savings": extra_savings,
    }


def benchmark_tlb_asid(
    switches: int = 40,
    ops_per_slice: int = 24,
    working_set: int = 6,
) -> Dict[str, Dict[str, float]]:
    """对比上下文切换时无 ASID 整表冲刷与带 ASID 隔离的 TLB 命中率与 EMAT。"""
    out: Dict[str, Dict[str, float]] = {}
    for label, use_asid in (("flush_no_asid", False), ("tagged_asid", True)):
        sim = VirtualMemorySimulator(
            num_frames=64, policy="lru", tlb_sets=4, tlb_ways=4, use_asid=use_asid
        )
        sim.create_process(1, initial_pages=working_set)
        sim.create_process(2, initial_pages=working_set)
        for s in range(switches):
            pid = 1 if s % 2 == 0 else 2
            for op in range(ops_per_slice):
                vpn = op % working_set
                sim.access(pid, make_vaddr(vpn, (op * 64) % PAGE_SIZE), is_write=False)
        out[label] = {
            "tlb_hit_rate": sim.stats.tlb_hit_rate,
            "tlb_flushes": float(sim.stats.tlb_flushes),
            "emat_ns": sim.stats.emat_ns,
        }
    return out
