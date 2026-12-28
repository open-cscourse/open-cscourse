"""3.5.1 输入输出基础与外设教学示意代码（轮询中断开销、RISC-V PLIC、UART 帧与音视频双缓冲模型）。"""


def eval_io_overhead(event_rate_hz, cpu_freq_hz=2_000_000_000, poll_cycles=30, isr_cycles=1200, fifo_watermark=1):
    """核算中断模式 CPU 占比、轮询有效处理占比与触发中断活锁的临界事件速率。"""
    if cpu_freq_hz <= 0 or fifo_watermark < 1 or isr_cycles <= 0 or poll_cycles <= 0:
        raise ValueError("invalid timing or watermark parameters")
    irq_rate = event_rate_hz / fifo_watermark
    irq_cpu_share = (irq_rate * isr_cycles) / cpu_freq_hz
    poll_active_share = (event_rate_hz * poll_cycles) / cpu_freq_hz
    livelock_rate_hz = (cpu_freq_hz / isr_cycles) * fifo_watermark
    return round(irq_cpu_share, 6), round(poll_active_share, 6), round(livelock_rate_hz, 1)


class RiscvPlic:
    """符合 RISC-V PLIC 规范的平台级中断控制器教学状态机（支持优先级、使能、阈值与原子认领）。"""

    def __init__(self, num_sources=8, num_contexts=2):
        self.priority = [0] * (num_sources + 1)
        self.pending = set()
        self.claimed = set()
        self.enable = [set() for _ in range(num_contexts)]
        self.threshold = [0] * num_contexts

    def raise_irq(self, src):
        """外设触发中断请求，网关仅在该源未处于已认领处理态时置位待决标志。"""
        if src > 0 and src not in self.claimed:
            self.pending.add(src)

    def best_pending(self, ctx):
        """按优先级严格大于阈值且同级源号最小优先的规则选出目标上下文的最高待决中断源。"""
        best_src, best_prio = 0, self.threshold[ctx]
        for src in sorted(self.pending & self.enable[ctx]):
            prio = self.priority[src]
            if prio > 0 and prio > best_prio:
                best_src, best_prio = src, prio
        return best_src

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


def calc_framebuffer_bandwidth(width, height, bpp=32, refresh_hz=60, stride_align=64):
    """核算按缓存行对齐的行步长字节数、单帧容量与每秒持续有效扫描内存带宽（MB/s）。"""
    bytes_per_pixel = bpp // 8
    raw_row = width * bytes_per_pixel
    stride_bytes = ((raw_row + stride_align - 1) // stride_align) * stride_align
    frame_bytes = stride_bytes * height
    bw_mb_s = (frame_bytes * refresh_hz) / 1_000_000
    return stride_bytes, frame_bytes, round(bw_mb_s, 2)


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


def calc_pcm_buffer_budget(sample_rate_hz=48000, bit_depth=16, channels=2, half_buffer_frames=256):
    """核算线性 PCM 音频字节率、乒乓半缓冲区字节数及避免断音（Underrun）的最大中断响应时限。"""
    frame_bytes = (bit_depth // 8) * channels
    byte_rate = sample_rate_hz * frame_bytes
    half_bytes = half_buffer_frames * frame_bytes
    deadline_ms = (half_buffer_frames / sample_rate_hz) * 1000.0
    return byte_rate, half_bytes, round(deadline_ms, 3)
