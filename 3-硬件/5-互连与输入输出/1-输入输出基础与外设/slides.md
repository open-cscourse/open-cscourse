# 输入输出基础与外设

## 异构外设速率鸿沟与三类编程寄存器
<!-- 大纲 设备寄存器与内存映射强序通路 -->

![](fig/controller_regs.svg){width=64%}

同步处理器经设备控制器跨越九个数量级速率协同异构外设。控制器向软件公开控制寄存器、写一清零状态寄存器与带副作用的数据寄存器。

## 端口映射与内存映射三重软硬件强序保障

![](fig/pmio_mmio_order.svg){width=64%}

现代架构以统一物理地址译码的内存映射取代 64 KiB 独立端口。常规访存指令操作设备须协同 `volatile`、硬件 `fence` 栅栏与不可缓存页属性。

## 忙等轮询、高频中断活锁与自适应混合收包
<!-- 大纲 轮询中断反转与平台级中断仲裁 -->

![](fig/pio_irq_livelock.svg){width=64%}

低频外设借中断省去空转，百万赫兹高速设备逐包中断则会耗尽周期触发活锁。Linux 网络 NAPI 以低速中断唤醒结合高速定额轮询兼顾能效与吞吐。

## 轮询与中断周期账本及活锁临界速率核算

::: {.并排 left=55%}
```python
    irq_rate = event_rate_hz / fifo_watermark
    irq_cpu_share = (irq_rate * isr_cycles) / cpu_freq_hz
    poll_active_share = (event_rate_hz * poll_cycles) / cpu_freq_hz
    livelock_rate_hz = (cpu_freq_hz / isr_cycles) * fifo_watermark
    return round(irq_cpu_share, 6), round(poll_active_share, 6), round(livelock_rate_hz, 1)
```

| 典型外设负载 | 中断占用 | 轮询有效占比 |
|---|---|---|
| 100 Hz 键盘 | 0.006% | 0.00015% |
| 串口 14 字节水位 | 0.0494% | 0.0173% |
| 2.5 MHz 高速设备 | 150%（活锁） | 3.75% |
:::

2 GHz 核心在每次中断 1200 周期下于 1.67 MHz 处越过活锁红线。14 字节队列水位将串口中断降 14 倍，高速负载切轮询仅占 3.75% 周期。

## 平台级中断控制器仲裁闭环与门铃中断演进

![](fig/plic_arbitration.svg){width=64%}

平台级中断控制器经网关锁存待决位图，结合使能矩阵与阈值过滤派发中断。消息信号中断以门铃内存写免除物理线并天然保障主存数据可见。

## 平台级中断控制器优先级决胜与原子认领

::: {.并排 left=55%}
```python
        best_src, best_prio = 0, self.threshold[ctx]
        for src in sorted(self.pending & self.enable[ctx]):
            prio = self.priority[src]
            if prio > 0 and prio > best_prio:
                best_src, best_prio = src, prio
        return best_src
```

```python
        src = self.best_pending(ctx)
        if src != 0:
            self.pending.remove(src)
            self.claimed.add(src)
        return src
```
:::

同级并列由更小源号胜出，且最高优先级须严格大于上下文 `Threshold`。核心原子读 `Claim` 关网关防重入，服务完毕写 `Complete` 重开网关。

## 通用引脚驱动消抖与异步串口过采样判决
<!-- 大纲 嵌入式外设与音视频实时双缓冲 -->

![](fig/gpio_uart_oversample.svg){width=64%}

通用引脚以推挽开漏驱动输出，借上下拉与施密特迟滞采样滤除簧片弹跳。异步串口靠 16 倍过采样在下降沿后数 8 拍锁定码元中心稳健判决。

## 异步串行帧低位先行编码与检错状态机

::: {.并排 left=55%}
```python
    data_bits = [(byte_val >> i) & 1 for i in range(8)]
    ones = sum(data_bits)
    frame = [0] + data_bits
    if parity == "even":
        frame.append(ones % 2)
    elif parity == "odd":
        frame.append((ones + 1) % 2)
```

```python
    data_bits = bits[1:9]
    ones = sum(data_bits)
    if parity == "even" and bits[9] != (ones % 2):
        return "PARITY_ERROR", None
    if parity == "odd" and bits[9] != ((ones + 1) % 2):
        return "PARITY_ERROR", None
    val = sum(bit << i for i, bit in enumerate(data_bits))
```
:::

异步帧以起始位 0 打破空闲高电平，低位先行移出载荷并校验奇偶与停止位 1。工业串口配合队列水位线与 4 字符超时中断兼顾吞吐与低延迟。

## 硬件定时器预分频、脉宽调制与独立看门狗

![](fig/timer_pwm_wdt.svg){width=64%}

总线时钟经 `PSC` 分频驱动 `CNT` 至 `ARR` 归零，提供操作系统调度周期节拍。比较寄存器按 `CCR / ARR` 输出脉宽调制方波，看门狗超时直拉硬复位。

## 光栅帧缓冲垂直同步与数字音频乒乓双缓冲

![](fig/fb_vsync_pcm.svg){width=64%}

单缓冲扫描中途覆写造成画面撕裂，离屏绘制配合垂直消隐页翻转即可零拷贝消除。等时音频数模转换依托环形乒乓双缓冲半满中断接力防断音。

## 显示扫描带宽、无撕裂翻转与音频防断音预算

::: {.并排 left=55%}
```python
    bytes_per_pixel = bpp // 8
    raw_row = width * bytes_per_pixel
    stride_bytes = ((raw_row + stride_align - 1) // stride_align) * stride_align
    frame_bytes = stride_bytes * height
    bw_mb_s = (frame_bytes * refresh_hz) / 1_000_000
```

```python
    frame_bytes = (bit_depth // 8) * channels
    byte_rate = sample_rate_hz * frame_bytes
    half_bytes = half_buffer_frames * frame_bytes
    deadline_ms = (half_buffer_frames / sample_rate_hz) * 1000.0
    return byte_rate, half_bytes, round(deadline_ms, 3)
```
:::

全高清 60 Hz 需 497.66 MB/s 读带宽，48 kHz 音频在 256 帧半缓冲下仅留 5.333 ms 时限。将核心从逐字搬运中解放出来正是下一节直接内存访问的使命。
