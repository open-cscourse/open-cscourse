# 输入输出基础与外设

## 本节逻辑脉络与核心问题

<!-- 大纲 设备编址与寄存器语义 -->

![](fig/roadmap.svg){width=74%}

纳秒级同步处理器需跨越九个数量级速率协同异构外设。本节依次探讨设备编址契约、轮询中断与 PLIC、嵌入式外设及音视频交互缓冲。

## 设备控制器三类寄存器与设备内存铁律

![](fig/mmio_device_regs.svg){width=71%}

控制器以控制、状态与带副作用的数据寄存器衔接物理介质；MMIO 须叠加不可缓存强序页属性、`volatile` 限定符与硬件内存栅栏。

## 轮询中断开销反转与平台级中断控制器

<!-- 大纲 轮询、中断与 PLIC -->

![](fig/plic_interrupt_flow.svg){width=70%}

低频设备借中断节省空转，百万事件每秒高速设备借主动轮询规避中断活锁；PLIC 经网关、使能与阈值仲裁并以 MSI 消解引脚瓶颈。

## 轮询与中断算力开销及活锁临界核算

```python
def eval_io_overhead(event_rate_hz, cpu_freq_hz=2_000_000_000, poll_cycles=30, isr_cycles=1200, fifo_watermark=1):
    """核算中断模式 CPU 占比、轮询有效处理占比与触发中断活锁的临界事件速率。"""
    if cpu_freq_hz <= 0 or fifo_watermark < 1 or isr_cycles <= 0 or poll_cycles <= 0:
        raise ValueError("invalid timing or watermark parameters")
    irq_rate = event_rate_hz / fifo_watermark
    irq_cpu_share = (irq_rate * isr_cycles) / cpu_freq_hz
    poll_active_share = (event_rate_hz * poll_cycles) / cpu_freq_hz
    livelock_rate_hz = (cpu_freq_hz / isr_cycles) * fifo_watermark
    return round(irq_cpu_share, 6), round(poll_active_share, 6), round(livelock_rate_hz, 1)
```

`100 Hz` 键盘中断仅占 `0.006%` 算力，`14` 字节串口 FIFO 削减 `14` 倍中断；`2.5 MHz` 高速事件触发中断活锁，切轮询仅耗 `3.75%` 有效周期。

## RISC-V PLIC 优先级阈值仲裁与原子认领

::: {.并排 left=48%}
```python
    def best_pending(self, ctx):
        """按优先级严格大于阈值且同级源号最小优先的规则选出目标上下文的最高待决中断源。"""
        best_src, best_prio = 0, self.threshold[ctx]
        for src in sorted(self.pending & self.enable[ctx]):
            prio = self.priority[src]
            if prio > 0 and prio > best_prio:
                best_src, best_prio = src, prio
        return best_src
```

```python
    def claim(self, ctx):
        """原子认领最高优先级待决中断，清除待决位并关闭对应网关直至收到完成通知。"""
        src = self.best_pending(ctx)
        if src != 0:
            self.pending.remove(src)
            self.claimed.add(src)
        return src

    def complete(self, ctx, src):
        """处理器写回完成寄存器，重新打开对应中断源网关以放行后续新请求。"""
        if src in self.enable[ctx]:
            self.claimed.discard(src)
```
:::

同级并列由最小源号胜出且须严格大于 `Threshold`，原子 `claim` 关网关防重入，`complete` 重开网关。

## 嵌入式通用外设微结构与定时脉宽调制

<!-- 大纲 嵌入式通用外设机理 -->

![](fig/embedded_peripherals.svg){width=70%}

GPIO 借上下拉与施密特消抖稳定电平，UART 靠 `16` 倍过采样对齐无时钟异步帧，定时器以 `CCR / ARR` 输出可调占空比 PWM 方波。

## UART 异步串行帧编码与检错状态机

::: {.并排 left=49%}
```python
def encode_uart_frame(byte_val, parity="even", stop_bits=1):
    """将 8 位字节编码为起始位 0、低位先行数据位、可选奇偶校验位与停止位 1 的异步串行比特序列。"""
    if not (0 <= byte_val <= 255) or stop_bits not in (1, 2):
        raise ValueError("invalid byte_val or stop_bits")
    data_bits = [(byte_val >> i) & 1 for i in range(8)]
    ones = sum(data_bits)
    frame = [0] + data_bits
    if parity == "even":
        frame.append(ones % 2)
    elif parity == "odd":
        frame.append((ones + 1) % 2)
    elif parity != "none":
        raise ValueError(f"unknown parity mode {parity}")
    return frame + [1] * stop_bits
```

```python
def decode_uart_frame(bits, parity="even", stop_bits=1):
    """校验并解码单帧 UART 比特序列，检出帧格式错误与奇偶校验错误。"""
    expected_len = 1 + 8 + (0 if parity == "none" else 1) + stop_bits
    if len(bits) != expected_len or bits[0] != 0 or any(b != 1 for b in bits[-stop_bits:]):
        return "FRAMING_ERROR", None
    data_bits = bits[1:9]
    ones = sum(data_bits)
    if parity == "even" and bits[9] != (ones % 2):
        return "PARITY_ERROR", None
    if parity == "odd" and bits[9] != ((ones + 1) % 2):
        return "PARITY_ERROR", None
    val = sum(bit << i for i, bit in enumerate(data_bits))
    return "OK", val
```
:::

起始位下降沿触发采样定位，低位先行拼装字节并校验奇偶位与停止位高电平。

## 键盘扫描、帧缓冲垂直同步与音频双缓冲

<!-- 大纲 键盘、显示与数字音频 -->

![](fig/hci_fb_audio.svg){width=70%}

键盘行列矩阵上报通断扫描码；帧缓冲双缓冲借垂直消隐页翻转消除撕裂；PCM 环形乒乓缓冲凭半满中断守住毫秒级防断音时限。

## 帧缓冲扫描带宽核算与垂直同步页翻转

::: {.并排 left=46%}
```python
def calc_framebuffer_bandwidth(width, height, bpp=32, refresh_hz=60, stride_align=64):
    """核算按缓存行对齐的行步长字节数、单帧容量与每秒持续有效扫描内存带宽（MB/s）。"""
    bytes_per_pixel = bpp // 8
    raw_row = width * bytes_per_pixel
    stride_bytes = ((raw_row + stride_align - 1) // stride_align) * stride_align
    frame_bytes = stride_bytes * height
    bw_mb_s = (frame_bytes * refresh_hz) / 1_000_000
    return stride_bytes, frame_bytes, round(bw_mb_s, 2)
```

```python
def simulate_scanout_frame(num_lines, swap_scanline, double_buffered=False):
    """模拟单帧光栅逐行扫描期间新画面在中途就绪时的送显结果，对比单缓冲撕裂与双缓冲垂直同步。"""
    front, back = "Frame_A", "Frame_A"
    visible_lines = []
    pending_flip = False
    for line in range(num_lines):
        if line == swap_scanline:
            if double_buffered:
                back = "Frame_B"
                pending_flip = True
            else:
                front = "Frame_B"
        visible_lines.append(front)
    if double_buffered and pending_flip:
        front, back = back, front
    tearing = len(set(visible_lines)) > 1
    return tearing, visible_lines, front
```
:::

全高清 `60 Hz` 需 `497.66 MB/s` 持续读带宽，离屏后台渲染配合帧末指针翻转彻底根除单缓冲同屏画面撕裂。
