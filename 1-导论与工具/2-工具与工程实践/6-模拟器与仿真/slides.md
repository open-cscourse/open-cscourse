# 模拟器与仿真

## 本节逻辑脉络与核心工程矛盾

<!-- 大纲 研发刚需与速度精度谱系 -->

![](fig/roadmap.svg){width=74%}

围绕无真实硅片或无物理探针时的软硬协同需求，本节依次剖析速度精度谱系、指令集解释器、动态二进制翻译与全平台采样仿真。

## 研发左移价值与跨数量级速度精度谱系

![](fig/sim_spectrum.svg){width=74%}

软件模型支撑流片前软件左移、零侵入探针观测与确定性重放；从每秒数亿指令的功能模拟到千赫兹门级仿真横跨六个速度数量级。

## 逐条取指译码循环与动态二进制翻译对比

<!-- 大纲 指令集功能模拟器的实现 -->

![](fig/isa_dbt_pipeline.svg){width=74%}

逐条解释器在热点循环反复执行位域译码与间接分支；动态二进制翻译将基本块编译入代码缓存，借块链接直跳消除调度往返。

## 稀疏分页内存外设回调与双模系统调用

::: {.并排 left=48%}
```python
    def store_u32(self, addr, val32):
        """写入 32 位小端序字，命中外设区间走 MMIO 回调，普通内存按需建页。"""
        handler, rel = self._find_mmio(addr)
        if handler is not None:
            handler("W", rel, val32 & 0xFFFFFFFF)
            return
        self.store_u16(addr, val32 & 0xFFFF)
        self.store_u16(addr + 2, (val32 >> 16) & 0xFFFF)
```

```python
    def handle_ecall(self, inst_len):
        """处理 ecall 指令，用户态模式直接代理服务，全系统模式陷入 mtvec 特权入口。"""
        if self.full_system:
            self.mepc = self.pc
            self.priv = "M"
            self.pc = self.mtvec
            return
        sysno, arg0 = self.regs[17], self.regs[10]  # a7=x17, a0=x10
        if sysno == 1:
            self.out_stream.append(sign_extend(arg0, 32))
        elif sysno == 93:
            self.halted = True
        self.pc += inst_len
```
:::

按 `4 KiB` 懒分配稀疏字典兼顾大地址空间与 `MMIO` 外设钩子；`ecall` 按模式分流至宿主机代理服务或 `mtvec` 特权内核入口。

## 基本块一次性翻译与按页写失效一致性

<!-- 大纲 全系统模拟与即时编译 -->

::: {.并排 left=52%}
```python
    def translate_block(self, start_pc):
        """从单入口扫描至分支或系统调用，一次性译码构建基本块并填入代码缓存。"""
        cur_pc = start_pc
        body_ops = []
        while True:
            dec = decode_one(self.sim.mem, cur_pc)
            self.sim.decode_count += 1
            tag, length = dec[0], dec[1]
            self.page_to_pcs.setdefault(cur_pc >> PAGE_SHIFT, set()).add(start_pc)
            cur_pc += length
            if tag in ("BNE", "ECALL"):
                tb = TranslationBlock(start_pc, cur_pc, body_ops, dec)
                self.code_cache[start_pc] = tb
                return tb
            body_ops.append(dec)
```

```python
    def invalidate_page(self, page_no):
        """目标代码页发生内存写入时，清空关联翻译块并解除块链接指针以保证一致性。"""
        stale_pcs = self.page_to_pcs.pop(page_no, None)
        if not stale_pcs:
            return
        for pc in stale_pcs:
            self.code_cache.pop(pc, None)
        for tb in self.code_cache.values():
            if tb.next_taken and tb.next_taken.start_pc in stale_pcs:
                tb.next_taken = None
            if tb.next_fall and tb.next_fall.start_pc in stale_pcs:
                tb.next_fall = None
```
:::

`169` 条动态指令仅首次冷遇译码 `17` 次并借块链接直跳 `38` 次；自修改代码写入代码页时触发钩子按页失效陈旧翻译块。

## 异构片上系统离散事件驱动全平台仿真

<!-- 大纲 全平台仿真与采样评估 -->

![](fig/gvsoc_des.svg){width=74%}

GVSoC 以最小堆优先队列调度计算簇、异步 `DMA` 与共享互连事件，零开销跳过空闲拍，兼顾数十 `MIPS` 高速与周期近似精度。

## 最小堆事件跳跃调度与共享总线排队

::: {.并排 left=46%}
```python
    def schedule(self, delay, callback):
        """向优先队列投递未来时刻 now + delay 触发的状态跃迁事件。"""
        self._seq += 1
        heapq.heappush(self._queue, (self.now + delay, self._seq, callback))

    def run_until_idle(self):
        """按时间戳单调弹出事件并直接跳至事件时刻，零开销跳过中间空闲周期。"""
        while self._queue:
            ts, _, callback = heapq.heappop(self._queue)
            self.now = ts
            self.events_processed += 1
            callback()
        return self.now
```

```python
    def request_bus_transfer(self, tag, bytes_len, bw_bytes_per_cyc, on_done):
        """模拟共享片上互连总线仲裁与带宽耗时，若总线繁忙则自动顺延排队。"""
        xfer_cycles = math.ceil(bytes_len / bw_bytes_per_cyc)
        start_at = max(self.now, self.bus_free_at)
        stall = start_at - self.now
        finish_at = start_at + xfer_cycles
        self.bus_free_at = finish_at

        def _complete():
            self.trace.append((self.now, tag, stall))
            if on_done is not None:
                on_done()

        self.schedule(finish_at - self.now, _complete)
```
:::

引擎仅弹出 `4` 个离散事件便推进完 `38` 拍并发流程，精准算出主控核访存因后台 `DMA` 占线而顺延排队 `22` 拍。

## 阶段性基本块向量采样与检查点预热评估

![](fig/simpoint_sampling.svg){width=74%}

针对百亿指令负载，SimPoint 按基本块向量聚类挑选代表切片，从架构检查点恢复并经微结构预热后加权还原整体每指令周期数。

## 检查点微结构预热消除冷缓存采样失真

::: {.并排 left=54%}
```python
def measure_window_cpi(addrs, num_sets=16, warmup=0, measure=32, base_cyc=1, miss_pen=20):
    """从冷缓存状态出发先执行 warmup 步预热，再统计 measure 步测量窗口内的实测 CPI。"""
    cache_tags = [-1] * num_sets
    cycles = 0
    measured = 0
    for idx, addr in enumerate(addrs[: warmup + measure]):
        line = addr >> 6
        s_idx, tag = line % num_sets, line // num_sets
        hit = cache_tags[s_idx] == tag
        cache_tags[s_idx] = tag
        step_cyc = base_cyc if hit else (base_cyc + miss_pen)
        if idx >= warmup:
            cycles += step_cyc
            measured += 1
    return cycles / max(1, measured)
```

```python
def estimate_sampled_cpi(rep_slices, num_sets=16, warmup=32, measure=32):
    """对聚类选出的代表性切片分别预热并测量 CPI，按阶段权重 w_k 加权还原全程序 CPI。"""
    est = 0.0
    for weight, slice_addrs in rep_slices:
        cpi_k = measure_window_cpi(slice_addrs, num_sets=num_sets, warmup=warmup, measure=measure)
        est += weight * cpi_k
    return round(est, 4)
```
:::

跳过预热直接从冷检查点采样导致估算误差高达 $59.2\%$；垫入 `16` 步预热窗口填热缓存后，仅测 $5\%$ 步数便将误差压至 $2.0\%$。
