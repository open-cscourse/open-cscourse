"""验证 3.5.1 输入输出基础与外设配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import io_peripherals as iop

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 轮询与中断 CPU 开销反转及硬件 FIFO 水位降频效应验证
kbd_irq, _, _ = iop.eval_io_overhead(100, fifo_watermark=1)
uart_1b_irq, _, _ = iop.eval_io_overhead(11520, fifo_watermark=1)
uart_14b_irq, _, _ = iop.eval_io_overhead(11520, fifo_watermark=14)
nvme_irq, nvme_poll, livelock_hz = iop.eval_io_overhead(2_500_000, fifo_watermark=1)
report(
    "polling_vs_interrupt_crossover",
    kbd_irq == 0.00006
    and abs(uart_1b_irq / uart_14b_irq - 14.0) < 0.02
    and nvme_irq == 1.5
    and nvme_poll == 0.0375
    and abs(livelock_hz - 1666666.7) < 1.0,
    f"kbd_irq={kbd_irq} uart14={uart_14b_irq} nvme_irq={nvme_irq} nvme_poll={nvme_poll}",
)

# 2. RISC-V PLIC 优先级、阈值过滤、同级最小源号决胜与 Claim/Complete 网关闭环验证
plic = iop.RiscvPlic(num_sources=4, num_contexts=2)
plic.priority[1], plic.priority[2], plic.priority[3] = 2, 5, 5
plic.enable[0] = {1, 2, 3}
plic.threshold[0] = 2
plic.raise_irq(1)
plic.raise_irq(2)
plic.raise_irq(3)
c1 = plic.claim(0)          # 源 2 与源 3 同为优先级 5 > 阈值 2，源号更小的 2 先胜出
plic.raise_irq(2)           # 源 2 尚未 complete，网关阻断重入，pending 不应重新置位
c2 = plic.claim(0)          # 源 3 胜出
c3 = plic.claim(0)          # 源 1 优先级 2 不严格大于阈值 2，被屏蔽返回 0
plic.threshold[0] = 1
c4 = plic.claim(0)          # 降阈值至 1 后，源 1 被成功认领
plic.complete(0, 2)
plic.raise_irq(2)
c5 = plic.claim(0)          # complete 重开网关后，源 2 的新请求得以再次认领
report(
    "riscv_plic_arbitration_and_gateway",
    (c1, c2, c3, c4, c5) == (2, 3, 0, 1, 2),
    f"claims={(c1, c2, c3, c4, c5)}",
)

# 3. UART 异步串行帧编码（低位先行）、奇偶校验检错与停止位帧错误检错验证
bits_a = iop.encode_uart_frame(0x41, parity="even", stop_bits=1)  # 'A' = 0b01000001 -> LSB first: 1,0,0,0,0,0,1,0
st_ok, val_ok = iop.decode_uart_frame(bits_a, parity="even", stop_bits=1)
corrupt_bit = list(bits_a)
corrupt_bit[3] ^= 1
st_par, _ = iop.decode_uart_frame(corrupt_bit, parity="even", stop_bits=1)
corrupt_stop = list(bits_a)
corrupt_stop[-1] = 0
st_frm, _ = iop.decode_uart_frame(corrupt_stop, parity="even", stop_bits=1)
report(
    "uart_frame_codec_and_error_check",
    bits_a == [0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 1]
    and (st_ok, val_ok) == ("OK", 0x41)
    and st_par == "PARITY_ERROR"
    and st_frm == "FRAMING_ERROR",
    f"bits={bits_a} ok={val_ok:#x} parity_err={st_par} frame_err={st_frm}",
)

# 4. 帧缓冲缓存行步长对齐带宽核算及单缓冲撕裂 vs 双缓冲 VSync 翻转验证
stride_fhd, frame_fhd, bw_fhd = iop.calc_framebuffer_bandwidth(1920, 1080, bpp=32, refresh_hz=60, stride_align=64)
stride_wxga, _, _ = iop.calc_framebuffer_bandwidth(1366, 768, bpp=32, refresh_hz=60, stride_align=64)
tear_single, lines_single, _ = iop.simulate_scanout_frame(8, swap_scanline=3, double_buffered=False)
tear_double, lines_double, next_front = iop.simulate_scanout_frame(8, swap_scanline=3, double_buffered=True)
report(
    "framebuffer_stride_and_vsync",
    (stride_fhd, frame_fhd, bw_fhd) == (7680, 8294400, 497.66)
    and stride_wxga == 5504
    and tear_single is True
    and lines_single[:3] == ["Frame_A"] * 3
    and lines_single[3:] == ["Frame_B"] * 5
    and tear_double is False
    and set(lines_double) == {"Frame_A"}
    and next_front == "Frame_B",
    f"fhd_bw={bw_fhd}MB/s wxga_stride={stride_wxga} single_tear={tear_single} double_tear={tear_double}",
)

# 5. 数字音频 PCM 比特率与环形乒乓双缓冲防断音响应时限验证
byte_rate, half_bytes, deadline_ms = iop.calc_pcm_buffer_budget(48000, bit_depth=16, channels=2, half_buffer_frames=256)
report(
    "pcm_audio_pingpong_deadline",
    (byte_rate, half_bytes, deadline_ms) == (192000, 1024, 5.333),
    f"byte_rate={byte_rate}B/s half_bytes={half_bytes}B deadline={deadline_ms}ms",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
