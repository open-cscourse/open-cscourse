"""迷你进程外壳与管道虚拟内存实验自动化测试与定量验收脚本（仅依赖 Python 3 标准库）。"""

from __future__ import annotations

import os
import re
import sys
import tempfile
import textwrap

import os_lab


def _count_open_fds() -> int:
    if os.path.isdir("/proc/self/fd"):
        return len(os.listdir("/proc/self/fd"))
    return 0


def test_pipeline_and_redirection() -> None:
    # 1) 命令行语法解析与非法语法拦截
    spec = os_lab.parse_command_line("sort < in.txt | uniq -c | wc -l >> out.txt &")
    assert spec.background is True
    assert len(spec.stages) == 3
    assert spec.stages[0].stdin_file == "in.txt"
    assert spec.stages[2].stdout_file == "out.txt" and spec.stages[2].stdout_append is True

    for bad in ("", "| ls", "ls |", "ls >", "ls & | wc"):
        try:
            os_lab.parse_command_line(bad)
            raise AssertionError(f"应拒绝非法命令行：{bad!r}")
        except os_lab.ShellSyntaxError:
            pass

    # 2) 真实 POSIX 四阶段管道执行与无 FD 泄漏校验
    fd_before = _count_open_fds()
    sh = os_lab.MiniShellExecutor()
    res = sh.run_pipeline(
        'printf "cherry\\napple\\nbanana\\napple\\n" | sort | uniq -c | wc -l',
        capture_stdout=True,
    )
    assert res.exit_code == 0 and res.pipefail_code == 0
    assert res.stage_exit_codes == [0, 0, 0, 0]
    assert res.stdout.strip() == "3"

    # 3) pipefail 语义与缺失命令退出码 127
    pf = sh.run_pipeline("false | true", capture_stdout=True)
    assert pf.stage_exit_codes == [1, 0]
    assert pf.exit_code == 0 and pf.pipefail_code == 1

    nf = sh.run_pipeline("nonexistent_cmd_os_lab_xyz", capture_stdout=True)
    assert nf.exit_code == 127

    # 4) 输入重定向 <、覆盖 > 与追加 >>
    with tempfile.TemporaryDirectory() as tmp:
        in_path = os.path.join(tmp, "in.txt")
        out_path = os.path.join(tmp, "out.txt")
        with open(in_path, "w", encoding="utf-8") as fh:
            fh.write("delta\nalpha\nalpha\nbeta\n")

        r1 = sh.run_pipeline("sort < in.txt | uniq > out.txt", cwd=tmp)
        assert r1.exit_code == 0
        r2 = sh.run_pipeline('printf "omega\\n" >> out.txt', cwd=tmp)
        assert r2.exit_code == 0

        lines = open(out_path, encoding="utf-8").read().splitlines()
        assert lines == ["alpha", "beta", "delta", "omega"]

    fd_after = _count_open_fds()
    assert fd_before == fd_after, f"检测到文件描述符泄漏：{fd_before} -> {fd_after}"
    print("PASS test_pipeline_and_redirection: 4-stage POSIX pipeline, < > >> redirection, pipefail & zero FD leak")


def test_kernel_process_table_and_signals() -> None:
    km = os_lab.KernelProcessManager()
    bg_job = km.launch_pipeline_job("worker_bg &")
    fg_job = km.launch_pipeline_job("producer < data.bin | consumer > res.bin")

    assert bg_job.background is True and fg_job.background is False
    assert km.fg_pgid == fg_job.pgid
    p1, p2 = fg_job.pids
    assert km.procs[p1].pgid == km.procs[p2].pgid == fg_job.pgid
    assert km.procs[p1].fd_table[0] == "file:data.bin:r"
    assert km.procs[p1].fd_table[1] == "pipe:0:w"
    assert km.procs[p2].fd_table[0] == "pipe:0:r"
    assert km.procs[p2].fd_table[1] == "file:res.bin:w"

    # Ctrl-Z 挂起前台管道，后台作业保持 RUNNING
    stopped = km.send_terminal_signal("SIGTSTP")
    assert set(stopped) == {p1, p2}
    assert fg_job.status == "STOPPED"
    assert bg_job.status == "RUNNING"

    # SIGCONT 恢复前台并切换回前台控制权，再用 Ctrl-C (SIGINT) 终止前台组
    km.send_signal_to_pgid(fg_job.pgid, "SIGCONT")
    km.fg_pgid = fg_job.pgid
    assert fg_job.status == "RUNNING"
    killed = km.send_terminal_signal("SIGINT")
    assert set(killed) == {p1, p2}
    assert km.count_zombies() == 2
    assert bg_job.status == "RUNNING"
    assert "SIGCHLD" in km.procs[km.shell_pid].pending_signals

    reaped = km.reap_all_zombies()
    assert reaped == [(p1, 130), (p2, 130)]
    assert km.count_zombies() == 0
    assert km.fg_pgid == km.shell_pid

    # 孤儿进程过继给 PID 1 (init)
    parent_mid = km.sys_fork(km.shell_pid, cmd="mid_parent")
    km.sys_exec(parent_mid, "mid_parent")
    orphan = km.sys_fork(parent_mid, cmd="orphan_child")
    km.sys_exec(orphan, "orphan_child")
    km.sys_exit(parent_mid, 0)
    assert km.procs[orphan].ppid == 1
    km.reap_all_zombies()
    assert km.count_zombies() == 0
    print("PASS test_kernel_process_table_and_signals: fork/exec/waitpid, PGID SIGINT/SIGTSTP isolation, orphan->PID1 & zero zombies")


def test_two_level_pagetable_and_tlb_asid() -> None:
    pdx, ptx, offset, vpn = os_lab.split_vaddr(0x3A123)
    assert (pdx, ptx, offset, vpn) == (0x3, 0xA, 0x123, 0x3A)

    sim = os_lab.VirtualMemorySimulator(num_frames=32, policy="lru", tlb_sets=4, tlb_ways=4)
    sim.create_process(1)
    # 仅映射跨越两个不同一级页目录槽位的页面，验证二级页表按需分配
    pfn_a = sim.map_page(1, 0x05)
    pfn_b = sim.map_page(1, 0x42)
    assert sim.allocated_l2_tables(1) == 2

    pa1 = sim.access(1, os_lab.make_vaddr(0x05, 0x080), is_write=False)
    assert pa1 == (pfn_a << os_lab.OFFSET_BITS) | 0x080
    assert sim.stats.tlb_misses == 1 and sim.stats.page_walks == 1
    assert sim.stats.total_latency_ns == 301.0

    pa2 = sim.access(1, os_lab.make_vaddr(0x05, 0x0C0), is_write=False)
    assert pa2 == (pfn_a << os_lab.OFFSET_BITS) | 0x0C0
    assert sim.stats.tlb_hits == 1
    assert sim.stats.total_latency_ns == 301.0 + 101.0

    pa3 = sim.access(1, os_lab.make_vaddr(0x42, 0x010), is_write=False)
    assert pa3 == (pfn_b << os_lab.OFFSET_BITS) | 0x010

    # 上下文切换：无 ASID 冲刷 vs 带 ASID 隔离
    asid_res = os_lab.benchmark_tlb_asid()
    no_asid = asid_res["flush_no_asid"]
    with_asid = asid_res["tagged_asid"]
    assert int(no_asid["tlb_flushes"]) == 39
    assert abs(no_asid["tlb_hit_rate"] - 0.75) < 1e-9
    assert abs(no_asid["emat_ns"] - 151.0) < 1e-6
    assert int(with_asid["tlb_flushes"]) == 0
    assert abs(with_asid["tlb_hit_rate"] - 0.9875) < 1e-9
    assert abs(with_asid["emat_ns"] - 103.5) < 1e-6
    print("PASS test_two_level_pagetable_and_tlb_asid: lazy L2 tables, 101/301ns path, ASID hit 75.00%->98.75% & EMAT 151.0->103.5ns")


def test_cow_fork_refcount_and_savings() -> None:
    sim = os_lab.VirtualMemorySimulator(num_frames=64, policy="lru")
    sim.create_process(1, initial_pages=4)
    # 先让父进程写入 VPN=1 令其可写条目进入 TLB
    sim.access(1, os_lab.make_vaddr(1, 0), is_write=True)
    orig_pfn = sim.get_pte(1, 1).pfn
    assert sim.frames[orig_pfn].refcount == 1

    # COW fork 后父子共享物理帧且父旧可写 TLB 被撤销
    new_alloc = sim.fork_process(1, 2, copy_on_write=True)
    assert new_alloc == 0
    assert sim.get_pte(1, 1).pfn == sim.get_pte(2, 1).pfn == orig_pfn
    assert sim.frames[orig_pfn].refcount == 2
    assert sim.get_pte(1, 1).writable is False and sim.get_pte(1, 1).cow is True
    assert sim.get_pte(2, 1).writable is False and sim.get_pte(2, 1).cow is True

    # 子进程写入触发保护异常并分裂出新物理帧
    sim.access(2, os_lab.make_vaddr(1, 16), is_write=True)
    child_pfn = sim.get_pte(2, 1).pfn
    assert child_pfn != orig_pfn
    assert sim.frames[orig_pfn].refcount == 1
    assert sim.frames[child_pfn].refcount == 1
    assert sim.stats.cow_faults == 1 and sim.stats.cow_copies == 1

    # 父进程随后写入同一虚拟页：因仅剩唯一引用者，触发原地可写升级而非再次拷贝
    sim.access(1, os_lab.make_vaddr(1, 32), is_write=True)
    assert sim.get_pte(1, 1).pfn == orig_pfn
    assert sim.get_pte(1, 1).writable is True and sim.get_pte(1, 1).cow is False
    assert sim.stats.cow_in_place_upgrades == 1 and sim.stats.cow_copies == 1

    # 1 父 + 4 工作子进程预派生基准（40 页，各稀疏写 4 页）
    cow = os_lab.benchmark_cow_prefork()
    assert int(cow["eager_frames"]) == 200
    assert int(cow["cow_frames"]) == 56
    assert int(cow["cow_faults"]) == 16 and int(cow["cow_copies"]) == 16
    assert abs(cow["total_frame_savings"] - 0.72) < 1e-9
    assert abs(cow["extra_frame_savings"] - 0.90) < 1e-9
    print("PASS test_cow_fork_refcount_and_savings: COW split, in-place upgrade & 200->56 frames (72.0% total / 90.0% extra savings)")


def test_lru_vs_clock_replacement() -> None:
    rep = os_lab.benchmark_replacement_policies()
    lru_faults = [int(r["page_faults"]) for r in rep["lru"]]
    clk_faults = [int(r["page_faults"]) for r in rep["clock"]]
    assert lru_faults == [640, 309, 206, 152, 110], f"LRU faults mismatch: {lru_faults}"
    assert clk_faults == [682, 388, 221, 161, 115], f"Clock faults mismatch: {clk_faults}"

    # 随物理帧增加，缺页率与 EMAT 单调下降
    for pol in ("lru", "clock"):
        rows = rep[pol]
        for i in range(len(rows) - 1):
            assert rows[i]["page_faults"] > rows[i + 1]["page_faults"]
            assert rows[i]["emat_ns"] > rows[i + 1]["emat_ns"]

    # 在 16-24 帧区间内，Clock 缺页数与 LRU 差距小于 8%
    for idx in (2, 3, 4):
        gap = (clk_faults[idx] - lru_faults[idx]) / lru_faults[idx]
        assert gap < 0.08
    print("PASS test_lru_vs_clock_replacement: LRU [640,309,206,152,110] vs Clock [682,388,221,161,115] & monotonic EMAT drop")


def test_sequential_scan_thrashing() -> None:
    scan = os_lab.benchmark_scan_thrashing()
    for pol in ("lru", "clock"):
        r = scan[pol]
        assert int(r["accesses"]) == 256
        assert int(r["page_faults"]) == 128
        assert abs(r["page_fault_rate"] - 0.50) < 1e-9
        assert abs(r["tlb_hit_rate"] - 0.50) < 1e-9
        assert abs(r["emat_ns"] - 25201.0) < 1e-6
    print("PASS test_sequential_scan_thrashing: 32-page scan on 16 frames yields 50.00% fault rate & 25201.0ns EMAT")


def test_doc_and_slides_verbatim_consistency() -> None:
    code_dir = os.path.dirname(os.path.abspath(__file__))
    lab_dir = os.path.dirname(code_dir)
    src = open(os.path.join(code_dir, "os_lab.py"), encoding="utf-8").read()
    src_lines = [line.rstrip() for line in src.splitlines()]

    checked = 0
    for rel in ("content.md", "slides.md"):
        md = open(os.path.join(lab_dir, rel), encoding="utf-8").read()
        blocks = re.findall(r"```python\n(.*?)```", md, flags=re.S)
        assert blocks, f"{rel} 缺少 Python 代码块"
        for blk in blocks:
            norm_lines = [line.rstrip() for line in textwrap.dedent(blk).strip("\n").splitlines()]
            found = False
            for start in range(len(src_lines) - len(norm_lines) + 1):
                window = [line.rstrip() for line in textwrap.dedent("\n".join(src_lines[start : start + len(norm_lines)])).splitlines()]
                if window == norm_lines:
                    found = True
                    break
            assert found, f"{rel} 中引用的 Python 代码块与 code/os_lab.py 不一致：\n{norm_lines[0]}"
            checked += 1
    print(f"PASS test_doc_and_slides_verbatim_consistency: verified {checked} Python code blocks verbatim against code/os_lab.py")


def main() -> int:
    tests = [
        test_pipeline_and_redirection,
        test_kernel_process_table_and_signals,
        test_two_level_pagetable_and_tlb_asid,
        test_cow_fork_refcount_and_savings,
        test_lru_vs_clock_replacement,
        test_sequential_scan_thrashing,
        test_doc_and_slides_verbatim_consistency,
    ]
    for fn in tests:
        fn()
    print(f"ALL {len(tests)}/{len(tests)} TESTS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
