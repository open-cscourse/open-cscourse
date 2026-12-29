# 模拟器与仿真

## 跨六个数量级的速度精度谱系与研发左移

<!-- 大纲 速度精度谱系与功能解释 -->

![](fig/sim_spectrum.svg){width=64%}

未流片芯片依赖软件模型实现系统软件研发左移、零侵入白盒观测与故障确定性重放。从每秒十亿指令的动态二进制翻译到千赫兹级门级仿真，时序保真度与吞吐横跨六个数量级。

## 指令集解释器的状态容器与取指译码循环

![](fig/isa_interpreter.svg){width=64%}

功能解释器维护程序计数器、捍卫 `x0` 恒零不变量的寄存器堆与稀疏分页内存字典。主循环先读低 16 位判别 2 字节压缩指令或 4 字节标准指令，再经补码扩展与跳表分派更新状态。

## 稀疏分页内存按需建页与外设区间回调

::: {.并排 left=55%}
```python
        handler, rel = self._find_mmio(addr)
        if handler is not None:
            handler("W", rel, val32 & 0xFFFFFFFF)
            return
        self.store_u16(addr, val32 & 0xFFFF)
        self.store_u16(addr + 2, (val32 >> 16) & 0xFFFF)
```

- 按 4 KiB 页号建字典，首次写入才分配字节页
- 4 GiB 空间运行求和负载仅占 1 个物理内存页
- 高地址窗口绑定 MMIO 回调，统一承接主存外设
:::

按需建页避免了大地址空间初始化时的宿主机内存耗尽问题。同一访存入口在命中外设物理窗口时直接分流至设备状态机回调。

## 用户态系统调用转发对比全系统硬件虚拟化

![](fig/syscall_vs_fullsys.svg){width=64%}

用户态模拟器不装载目标内核，捕获环境调用后将服务号与参数转换为宿主机系统调用。全系统模拟器则补齐虚拟内存管理与软快表、外设回调及虚拟中断控制器以完整引导目标内核。

## 环境调用指令在双模式下的特权边界分流

::: {.并排 left=55%}
```python
        if self.full_system:
            self.mepc = self.pc
            self.priv = "M"
            self.pc = self.mtvec
            return
        sysno, arg0 = self.regs[17], self.regs[10]
        if sysno == 1:
            self.out_stream.append(sign_extend(arg0, 32))
```

- 用户态提取 `a7` 与 `a0`，由宿主进程代办服务
- 全系统保存 `pc` 至 `mepc`，特权级升至机器态
- 随后跳往 `mtvec` 入口，交由目标机内核接管
:::

同一条 `ecall` 指令划清了跨架构单进程代理与裸机特权级虚拟化的边界。在全系统模式下，异常陷入精准将控制流移交至内核入口 `0x8000`。

## 动态二进制翻译缓存与基本块链接机制

<!-- 大纲 动态二进制翻译提速机制 -->

![](fig/dbt_chaining.svg){width=64%}

逐条解释器受制于热点循环内的重复位域拆解与集中跳表引发的宿主机间接分支预测失误。动态二进制翻译以基本块为单位编译为宿主原生码，并借块链接原地修补跳转以绕开顶层调度循环。

## 基本块一次性编译与代码页写保护失效

::: {.并排 left=55%}
```python
        stale_pcs = self.page_to_pcs.pop(page_no, None)
        if not stale_pcs:
            return
        for pc in stale_pcs:
            self.code_cache.pop(pc, None)
        for tb in self.code_cache.values():
            if tb.next_taken and tb.next_taken.start_pc in stale_pcs:
                tb.next_taken = None
```

- 169 条动态指令仅在冷遇基本块时译码 17 次
- 顶层查找仅 4 次，38 次回边经块链接直跳
- 自修改写入时触发钩子按页清空陈旧翻译块
:::

基本块翻译与块链接将循环体内的重复译码和调度查找开销摊销了近九成。配合按页内存写钩子，目标程序动态覆写代码段时仍能严格维持语义一致性。

## 离线踪迹回放对比在线执行驱动微架构模拟

<!-- 大纲 离散事件与统计采样仿真 -->

![](fig/trace_vs_exec.svg){width=64%}

离线踪迹驱动模拟将静态指令与访存序列单向送入评估器，缺失分支错误路径缓存污染与多核抢锁次序反馈。执行驱动模拟使功能执行与乱序流水线、缓存一致性协议在线闭环联动以保证微架构保真度。

## 离散事件仿真最小堆跳跃推进虚拟时间戳

![](fig/gvsoc_des.svg){width=64%}

异构片上系统仿真器 GVSoC 利用最小堆优先队列按时间戳升序弹出状态跃迁事件，零开销跳过全部空闲时钟拍。在 38 拍三方并发场景中，引擎仅处理 4 个离散事件便精确算出计算搬运重叠与 22 拍总线排队停顿。

## 百亿指令负载的基本块向量聚类与采样流程

![](fig/simpoint_sampling.svg){width=64%}

针对百亿指令负载在详细周期模型上的耗时瓶颈，SimPoint 依据阶段性行为提取基本块向量聚类选出少数代表点。仿真时从磁盘恢复架构检查点省去前序空跑，经微结构预热后按簇权重加权合成全局每指令周期数。

## 检查点微结构预热窗口消除冷缓存采样失真

::: {.并排 left=55%}
```python
    for idx, addr in enumerate(addrs[: warmup + measure]):
        line = addr >> 6
        s_idx, tag = line % num_sets, line // num_sets
        hit = cache_tags[s_idx] == tag
        cache_tags[s_idx] = tag
        step_cyc = base_cyc if hit else (base_cyc + miss_pen)
        if idx >= warmup:
            cycles += step_cyc
```

- 检查点不含缓存标签与分支历史，初始为冷态
- 无预热直接采样测得 CPI 为 9.750，偏差 59.2%
- 垫入 16 步预热后仅测 5% 步数，误差降至 2.0%
:::

微结构预热窗口消除了检查点冷启动强制缺失带来的采样偏置。工程评估中还须警惕孤立比较单指标、只测启动初始化期以及将自旋锁空转误计入有效吞吐三类陷阱。
