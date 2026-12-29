# 调试

## 故障传播因果链与逆向溯源
<!-- 大纲 故障因果溯源与符号调试 -->

![](fig/defect_chain.svg){width=64%}

崩溃所在的代码行往往只是静态缺陷引发内部状态污染并经长程静默扩散后的最终受害现场。排错须先冻结随机种子与线程亲和性实现稳定复现，再逆着数据流把失真状态夹逼至首次污染点。

## 分块差分裁剪与轨迹二分定位

::: {.并排 left=55%}
```python
def bisect_first_infection(snapshots, invariant_fn):
    """沿执行快照序列二分检验状态不变量，返回首次违背不变量的步号与探测次数。"""
    assert invariant_fn(snapshots[0]), "起点状态必须满足不变量"
    assert not invariant_fn(snapshots[-1]), "终点状态必须已发生违背"
    lo, hi = 0, len(snapshots) - 1
    probes = 0
    while lo + 1 < hi:
        mid = (lo + hi) // 2
        probes += 1
        if invariant_fn(snapshots[mid]):
            lo = mid
        else:
            hi = mid
    return hi, probes
```

经分块差分算法裁剪出最小触发输入后，依托自动化状态不变量在干净起点与失效终点间实施二分校验。长度为 1000 步的执行轨迹仅需不超过 10 次探测即可锁定首次污染跃迁步，同一原理亦支撑 `git bisect` 快速定位引入缺陷的历史提交。
:::

## 调试符号映射与核心转储事后剖析

![](fig/dwarf_coredump.svg){width=64%}

编译传入 `-g` 与 `-Og` 向 ELF 文件写入 DWARF 调试节区，精确记录机器指令地址与源码行号、变量位置及栈展开规则的映射。配合操作系统落盘的核心转储快照，GDB 无需重跑故障作业即可离线还原崩溃瞬间的多层调用栈帧与寄存器现场。

## 地址消毒器八比一影子内存架构
<!-- 大纲 动态消毒与复杂系统排错 -->

![](fig/asan_shadow.svg){width=64%}

地址消毒器 ASan 将每 8 字节对齐的应用虚拟内存右移 3 位映射为 1 字节影子状态码，并在堆块两侧布置毒化红区。释放后的内存块被刷为释放毒化码并暂存隔离队列，以约 2 倍的轻量运行耗时在违规发生瞬间拦截缓冲区越界与释放后重用。

## 影子内存字节级访存前插桩校验

::: {.并排 left=55%}
```python
    def check_access(self, addr, size=1):
        """模拟编译期插入的访存前影子内存检查，返回访问结论与首个违规地址。"""
        for b_addr in range(addr, addr + size):
            slot, offset = b_addr >> 3, b_addr & 7
            if slot < 0 or slot >= len(self.shadow):
                return ("heap-buffer-overflow", b_addr)
            s = self.shadow[slot]
            if s == SHADOW_FREED:
                return ("heap-use-after-free", b_addr)
            if s == SHADOW_REDZONE or (s > 0 and offset >= s):
                return ("heap-buffer-overflow", b_addr)
        return ("ok", None)
```

编译器在每次内存读写前织入影子查表逻辑，利用正整数影子值精确刻画非 8 字节对齐尾槽的合法字节数。日常调试构建联合开启 ASan 与未定义行为消毒器 UBSan，可将越界读写、悬垂指针与有符号整数溢出当场截获。
:::

## 并发竞态检测与时间旅行反向重放

![](fig/time_travel_rr.svg){width=64%}

多线程数据竞争遇到断点或打印会改变交错时序而沦为海森堡缺陷，可借助维护向量时钟的线程消毒器 TSan 动态检验先行发生同步偏序。确定性调试器 `rr` 则录制系统调用返回与硬件分支退休计数以固化交错轨迹，支持在崩溃点挂装硬件观察点反向回溯至最后一次篡改指令。

## 内核远程交叉调试与分布式因果树

![](fig/dist_lamport_trace.svg){width=64%}

裸机与操作系统内核采用开发主机交叉 GDB 经远程串行协议 RSP 连接 QEMU 或 JTAG 硬件调试桩的分离架构。跨服务器分布式系统通过在报文头透传全局追踪号与父子跨度号，结合单调递增的兰波特逻辑时钟消除多机晶振时钟偏斜。

## 逻辑时钟排序与首发叶子错误提取

::: {.并排 left=55%}
```python
def locate_trace_root_cause(spans, target_trace_id):
    """按追踪号聚合跨节点事件，依据逻辑时钟还原因果序并定位最深层首发错误跨度。"""
    matched = [s for s in spans if s["trace_id"] == target_trace_id]
    ordered = sorted(matched, key=lambda s: (s["lamport_ts"], s["span_id"]))
    failed_children = {
        s["parent_id"] for s in ordered if s["status"] == "ERROR" and s["parent_id"]
    }
    leaf_errors = [
        s for s in ordered
        if s["status"] == "ERROR" and s["span_id"] not in failed_children
    ]
    root_err = leaf_errors[0] if leaf_errors else None
    return [s["span_id"] for s in ordered], root_err
```

接收跨机消息时按兰波特规则推进本地逻辑时间戳，确保父跨度时间戳严格小于所有子跨度。按追踪号聚合调用有向树后检索名下没有任何报错子跨度的叶子错误节点，即可穿透上游级联超时直达底层首发故障源。
:::

## 软件断点陷阱状态机与硬件观察点
<!-- 大纲 断点状态机与无侵入探针 -->

![](fig/trap_watchpoint.svg){width=64%}

处理器核内仅提供 4 个硬件调试地址寄存器，通过在流水线访存层并行比对地址实现零减速的数据观察点。针对成百上千处代码断点，调试器依托 `ptrace` 临时将目标指令首字节覆写为单字节陷阱码 `0xCC`，命中后回退程序计数器并恢复原字节供交互检查。

## 硬件单步跨过与陷阱重装实现

::: {.并排 left=55%}
```python
    def _step_and_rearm(self):
        """单步执行已恢复的原指令，并在单步陷阱返回后重新写入 TRAP。"""
        addr = self.rearm_addr
        self.vm.single_step = True
        sig = self.vm.step_one()
        if addr in self.breakpoints and sig != "HALT":
            self.vm.code[addr] = ("TRAP",)
        self.rearm_addr = None
        return sig
```

从断点处恢复运行时，直接全速放行会令后续循环漏掉断点，立即写回陷阱码又会在原地死循环陷入异常。调试器必须先开启处理器硬件单步标志仅执行已恢复的那一条原指令，在单步完成陷阱中重新装填 `0xCC` 后再恢复全速执行。
:::

## 系统调用跟踪与内核无侵入动态探针

![](fig/probe_boundary.svg){width=64%}

黑盒排错可用 `strace` 与 `ltrace` 透视系统调用及动态库边界，但每次拦截均触发强制挂起与两次跨进程上下文切换。高吞吐生产环境改用 `perf` 硬件计数器采样与经内核静态验证器审查的 eBPF 动态探针就地聚合直方图，并将每次排错提炼的最小复现反例沉淀为自动化回归测试。
