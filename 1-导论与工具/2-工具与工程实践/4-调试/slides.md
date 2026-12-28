# 调试

## 本节逻辑脉络与核心问题

<!-- 大纲 因果链与二分调试策略 -->

![](fig/roadmap.svg){width=74%}

编译通过仅代表语法合规，底层静态缺陷常经长程状态演化才引发外部崩溃。本节依次剖析因果链与二分策略、符号调试与动态消毒、并发内核与分布式排错以及调试器底层原理。

## 缺陷传播因果链与状态流二分收缩

![](fig/defect_chain.svg){width=75%}

程序故障依次经历静态缺陷、运行期内部状态污染与外部可观测失效三阶段；排错须先固定随机源并裁剪最小输入，再沿执行轨迹二分检验状态不变量以锁定首次污染点。

## 执行轨迹二分定位首次状态污染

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

起点满足不变量而终点违背不变量时，每次取区间中点校验即可排除一半轨迹，千步执行序列仅需十次观测即可精确定位干净状态首次跃迁为污染状态的步骤。

## 调试符号与地址消毒器影子内存

<!-- 大纲 单机符号调试与动态消毒 -->

![](fig/asan_shadow.svg){width=73%}

编译器生成的 DWARF 调试节区支撑 GDB 实施源码断点、硬件内存观察点与核心转储验尸；地址消毒器则通过八比一影子内存、两侧红区与释放隔离队列当场捕获内存越界与悬垂读写。

## 影子内存红区与释放隔离访存校验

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

释放内存时将对应影子槽位刷为隔离毒化码并暂缓复用地址；每次访存前右移三位查影子字节，即可在单字节精度下实时区分合法访问、缓冲区越界与释放后再次使用。

## 并发重放、内核远程调试与分布式溯源

<!-- 大纲 并发、内核与分布式排错 -->

![](fig/complex_debug.svg){width=76%}

面对断点扰动时序的海森堡缺陷与跨机解耦环境，并发程序依托向量时钟竞态检测与 `rr` 确定性反向重放，裸机内核依托远程串行协议交叉调试，分布式系统依托全局追踪号与逻辑时钟溯源。

## 逻辑时钟排序与分布式根因跨度定位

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

多台服务器物理墙上时钟常存在毫秒级偏斜；按全局追踪号聚合跨度后依据单调递增的兰波特逻辑时钟排序，并检索名下无报错子节点的叶子错误跨度，即可穿透级联超时直达首发故障源。

## 软件断点指令覆写与单步重装闭环

<!-- 大纲 调试器底层原理与现代踪迹 -->

![](fig/trap_cycle.svg){width=75%}

调试器借助操作系统 `ptrace` 接口读写子进程内存与寄存器，通过保存原指令首字节、覆写单字节陷阱码 `0xCC`、命中后回退程序计数器以及硬件单步执行后重装陷阱四步闭环实现无限量软件断点。

## 软件断点重装状态机与低开销动态踪迹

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

恢复执行时须先借硬件单步跨过已恢复的原指令并重新装填陷阱码；生产高吞吐场景为规避 `ptrace` 跨进程切换开销，改用 `perf` 硬件采样与内核验证沙箱内的 eBPF 动态探针就地聚合指标。
