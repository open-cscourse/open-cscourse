# 迷你进程外壳与管道虚拟内存实验

## 进程生命周期与前台进程组状态机

<!-- 大纲 进程生命周期与多级管道布线 -->

![](fig/process_lifecycle.svg){width=58%}

外壳通过 `fork`、`exec` 与 `waitpid` 编排子进程生命周期。子进程退出后暂留 `ZOMBIE` 等待父进程回收，终端 Ctrl-C 与 Ctrl-Z 仅路由至前台进程组 `fg_pgid`，后台作业不受干扰。

## 多级管道文件描述符表与 dup2 布线

![](fig/pipeline_fd.svg){width=58%}

多级管道在 `fork` 与 `execvp` 之间的窗口期内通过 `dup2` 将各阶段标准流接入内核 64 KiB 环形缓冲区。父进程与全部子进程必须关闭冗余管道端，避免写端引用未归零导致下游死锁。

## 任务一：POSIX 多级管道执行与描述符清理

::: {.并排 left=55%}
```python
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
```

核心实现要点：

- 解析器 `parse_command_line` 支持多级 `|`、`<`、`>`、`>>` 与后台 `&`
- 父子双侧调用 `os.setpgid` 消除进程组竞争
- `execvp` 失败必须调用 `os._exit(127)` 防止刷新父缓冲
- 同步计算末级退出码 `exit_code` 与最右非零 `pipefail_code`
:::

## 任务二：确定性进程表、作业控制与信号路由

::: {.并排 left=55%}
```python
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
```

确定性内核状态机要点：

- `sys_fork` 继承父进程 `fd_table` 与 `pgid`，新建子 PCB
- `sys_exit` 释放描述符、将孤儿进程过继给 PID 1 并投递 `SIGCHLD`
- 前台 `SIGINT` 终止整条前台管道（退出码 130），后台作业保持运行
- `reap_all_zombies` 循环调用非阻塞回收直至僵尸数为 0
:::

## 二级页表遍历与组相联 TLB 快慢路径

<!-- 大纲 二级页表、TLB 与写时复制机制 -->

![](fig/pagetable_tlb.svg){width=56%}

20 位虚拟地址拆分为 4 位一级目录索引、4 位二级页表索引与 12 位页内偏移。TLB 命中快路径耗时 101 ns，未命中需执行两次页表访存升至 301 ns；ASID 标记可避免上下文切换全表冲刷。

## fork 写时复制只读共享与保护异常分裂

![](fig/cow_fork.svg){width=58%}

`fork_process` 在 COW 模式下零拷贝共享物理帧并把父子可写页降级为只读，同时撤销父进程旧可写 TLB 条目。仅当某方写入时才按引用计数决定分裂新帧或原地恢复可写。

## 任务三：写时复制异常分裂与原地升级

::: {.并排 left=55%}
```python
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
```

内存管理与置换要点：

- 物理帧描述符维护 `refcount` 与反向映射 `owners`
- `refcount == 1` 时直接原地恢复可写，避免无谓拷贝
- Clock 算法以单指针扫描引用位，借助 `owners` 同步清理页表项与 TLB
- 置换脏页时累计 `dirty_writebacks` 反映写回代价
:::

## 定量实测：页面置换曲线与 COW 帧节省

<!-- 大纲 基准实测、拓展挑战与评分细则 -->

![](fig/vm_benchmark.svg){width=58%}

在 2000 次工作集局部性访存轨迹上，16 至 24 帧区间内 Clock 缺页数仅高于 LRU 4.5% 至 7.3%；在 1 父加 4 工作子进程稀疏写场景下，COW 将总物理帧由 200 帧降至 56 帧（节省 72.0%）。

## 关键基准指标：ASID 隔离、置换与抖动对比

| 基准场景与配置 | 关键指标 1 | 关键指标 2 | 实测 EMAT（ns） |
| --- | --- | --- | --- |
| 工作集局部性（16 帧，LRU / Clock） | 缺页 206 / 221 | 缺页率 10.30% / 11.05% | 5275.0 / 5651.4 |
| 工作集局部性（24 帧，LRU / Clock） | 缺页 110 / 115 | TLB 命中 88.85% / 88.80% | 2873.3 / 2998.4 |
| 顺序扫描 32 页（16 帧，LRU / Clock） | 缺页 128 / 128 | 缺页率 50.00% / 50.00% | 25201.0 / 25201.0 |
| 上下文切换无 ASID（40 次切换） | TLB 冲刷 39 次 | TLB 命中率 75.00% | 151.0 |
| 上下文切换启用 ASID（40 次切换） | TLB 冲刷 0 次 | TLB 命中率 98.75% | 103.5 |

实测结论：缺页延迟 50000 ns 主导存储层次有效访存时间；启用 ASID 消除切换冲刷后，平均访存延迟由 151.0 ns 降至 103.5 ns（下降 31.5%）。

## 评分细则、一键校验与拓展挑战

| 评分维度 | 分值 | 核心验收要求 |
| --- | --- | --- |
| 管道解析与 POSIX 执行器 | 25 | 四阶段真实管道与重定向正确，无 FD 泄漏且 `pipefail` 准确 |
| 进程表、作业控制与信号路由 | 20 | 状态机完整、孤儿过继 PID 1、前台信号隔离、僵尸清零 |
| 二级页表与 TLB/ASID 隔离 | 20 | 按需分配 L2，切换冲刷 39 次 vs 0 次，命中率 75.00% vs 98.75% |
| COW 分裂与原地升级 | 20 | 撤销父旧可写 TLB，4 子进程省帧 72.0%，单引用免拷贝升级 |
| 页面置换对比与定量分析 | 15 | 复现 LRU/Clock 曲线与顺序扫描 50.00% 抖动，阐明 EMAT 主导项 |

验收命令：`cd code && python3 test.py`（7 项测试全部输出 `PASS`）。拓展方向：支持 `2>&1` 与内建 `cd`、实现 Enhanced Clock 降低脏页写回、探索 64 KiB 大页映射。
