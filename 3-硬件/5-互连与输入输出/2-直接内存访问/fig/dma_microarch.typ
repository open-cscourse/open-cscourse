// 3.5.2 片上 DMA 引擎主从双接口微结构与二维步长（2D Stride）张量乒乓预取图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏：DMA 引擎核心微结构 (0 .. 8.70)
  rect((0, 0), (8.70, 5.95), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((4.35, 5.66), anchor: "center", small[*片上 DMA 引擎主从双接口与弹性重对齐微结构*])

  // 控制从接口 + 通道寄存器 + 仲裁器
  unit(draw, (0.24, 4.28), (2.26, 5.26),
    tiny[*AXI4-Lite 从口*\ 32位轻量映射\ 供 CPU 配参], bg: white, c: ink)
  unit(draw, (2.56, 4.28), (5.38, 5.26),
    tiny[*多通道控制寄存器*\ 源目地址与步长\ SGL 与门铃状态], bg: accent.lighten(92%), c: accent)
  unit(draw, (5.68, 4.28), (8.46, 5.26),
    tiny[*多通道调度仲裁器*\ 实时高优抢占\ 加权重轮询 WRR], new: true)

  line((2.28, 4.77), (2.54, 4.77), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.40, 4.77), (5.66, 4.77), stroke: 0.8pt + accent, mark: arrow(accent))

  // 读写流水线与弹性 FIFO + 桶形移位器
  unit(draw, (0.24, 2.70), (2.78, 3.80),
    tiny[*读地址与突发切分*\ 按最大突发与 `4 KiB`\ 边界拆分在途 `AR`], new: true)
  unit(draw, (3.06, 2.08), (5.70, 3.84),
    tiny[*片上弹性数据 FIFO*\ 吸收读写两侧速率差\ *字节桶形移位器*\ 拼接非对齐首尾字节\ 生成写选通 `WSTRB`],
    bg: okcol.lighten(90%), c: okcol)
  unit(draw, (5.98, 2.70), (8.46, 3.80),
    tiny[*写地址与突发切分*\ 按水位配发 `AW`\ 汇总响应 `B` 计完成], new: true)

  line((7.07, 4.26), (1.51, 3.82), stroke: 0.75pt + accent, mark: arrow(accent))
  line((7.07, 4.26), (7.22, 3.82), stroke: 0.75pt + accent, mark: arrow(accent))

  // 底部：宽位宽 AXI4 主接口
  rect((0.24, 0.20), (8.46, 1.72), radius: 0.10, fill: white, stroke: 0.85pt + accent)
  content((4.35, 1.48), anchor: "center", tiny(text(fill: accent)[*128 位至 512 位宽 AXI4 主接口（直连片上交叉开关或 NoC）*]))
  unit(draw, (0.44, 0.36), (4.22, 1.20),
    tiny[*独立读通道（AR / R）*\ 多笔在途填满带宽延迟积], bg: accent.lighten(92%), c: accent)
  unit(draw, (4.48, 0.36), (8.26, 1.20),
    tiny[*独立写通道（AW / W / B）*\ 字节掩码支持非对齐写入], bg: accent.lighten(92%), c: accent)

  line((1.51, 2.68), (1.51, 1.22), stroke: 0.85pt + accent, mark: arrow(accent))
  line((3.60, 1.22), (3.60, 2.06), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((5.15, 2.06), (5.15, 1.22), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((7.22, 2.68), (7.22, 1.22), stroke: 0.85pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))

  // 右栏：2D Stride 张量分块与双缓冲预取 (8.95 .. 14.20)
  rect((8.95, 0), (14.20, 5.95), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((11.57, 5.66), anchor: "center", small[*二维步长张量分块与双缓冲*])

  // DRAM 大矩阵示意
  rect((9.18, 3.32), (13.96, 5.26), radius: 0.08, fill: white, stroke: 0.75pt + ink)
  content((11.57, 5.04), anchor: "center", tiny[*DRAM 行主序大张量（行距 `src_stride`）*])
  for r in range(3) {
    let y0 = 4.44 - r * 0.35
    rect((9.40, y0), (13.74, y0 + 0.25), fill: grey, stroke: 0.4pt + ink.lighten(50%))
    rect((10.35, y0), (12.45, y0 + 0.25), fill: accent.lighten(75%), stroke: 0.7pt + accent)
  }
  content((11.57, 3.52), anchor: "center", tiny(text(fill: accent)[硬件提取 `y_rows × x_bytes` 子块]))

  // 嵌套计数器说明
  unit(draw, (9.18, 2.26), (13.96, 3.00),
    tiny[*硬件二维 X / Y 嵌套计数器*\ 每传 `x_bytes` 自动跳 `src_stride`], new: true)
  line((11.57, 3.30), (11.57, 3.02), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.57, 2.24), (11.57, 1.94), stroke: 0.8pt + okcol, mark: arrow(okcol))

  // 片上 SRAM 乒乓双缓冲
  rect((9.18, 0.20), (13.96, 1.92), radius: 0.10, fill: white, stroke: 0.8pt + okcol)
  content((11.57, 1.68), anchor: "center", tiny(text(fill: okcol)[*片上暂存器 SRAM 乒乓双缓冲*]))
  unit(draw, (9.34, 0.36), (11.48, 1.44),
    tiny[*缓冲 A（紧凑）*\ 2D DMA 预取\ 下一计算分块], bg: accent.lighten(90%), c: accent)
  unit(draw, (11.66, 0.36), (13.80, 1.44),
    tiny[*缓冲 B（紧凑）*\ 张量核满速消费\ 当前计算分块], bg: okcol.lighten(90%), c: okcol)
})
