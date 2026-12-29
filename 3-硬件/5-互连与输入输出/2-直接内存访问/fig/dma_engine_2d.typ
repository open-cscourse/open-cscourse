// 3.5.2 图7：片上 DMA 双接口微结构、4 KiB 突发切分与二维步长乒乓双缓冲
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：片上 DMA 主从双接口流水线 (0 .. 9.6)
  rect((0, 0), (9.6, 5.8), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((4.8, 5.45), anchor: "center", small[片上 DMA 双接口与重对齐流水线])

  box_node(draw, (0.30, 4.15), (2.90, 5.08),
    tiny[`AXI4-Lite`\ 32 位控制从口], bg: white, c: ink)
  box_node(draw, (3.25, 4.15), (6.25, 5.08),
    tiny[通道寄存器组\ 地址与门铃], bg: accent.lighten(92%), c: accent)
  box_node(draw, (6.60, 4.15), (9.30, 5.08),
    tiny[通道仲裁器\ WRR 权重轮询], new: true)

  line((2.93, 4.61), (3.22, 4.61), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.28, 4.61), (6.57, 4.61), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (0.30, 2.30), (2.95, 3.55),
    tiny[读突发切分\ 4 KiB 边界\ 多笔在途 `AR`], new: true)
  box_node(draw, (3.30, 2.15), (6.30, 3.70),
    tiny[弹性 FIFO\ 与桶形移位器\ 非对齐 `WSTRB`], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (6.65, 2.30), (9.30, 3.55),
    tiny[写突发切分\ 水位发 `AW`\ 计响应 `B`], new: true)

  line((7.95, 4.12), (1.62, 3.58), stroke: 0.75pt + accent, mark: arrow(accent))
  line((7.95, 4.12), (7.97, 3.58), stroke: 0.75pt + accent, mark: arrow(accent))

  box_node(draw, (0.30, 0.35), (9.30, 1.55),
    tiny[128 至 512 位宽 `AXI4` 高速数据主口\ 独立 `AR / R` 与 `AW / W / B` 五通道],
    bg: white, c: accent)

  line((1.62, 2.27), (1.62, 1.58), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.10, 1.58), (4.10, 2.12), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((5.50, 2.12), (5.50, 1.58), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((7.97, 2.27), (7.97, 1.58), stroke: 0.85pt + accent, mark: arrow(accent))

  // 右栏：二维步长张量分块与乒乓双缓冲 (10.0 .. 16.8)
  rect((10.0, 0), (16.8, 5.8), radius: 0.14, fill: accent.lighten(96%), stroke: 0.7pt + accent.lighten(35%))
  content((13.4, 5.45), anchor: "center", small(text(fill: accent)[二维步长与乒乓双缓冲]))

  rect((10.35, 3.55), (16.45, 5.08), radius: 0.10, fill: white, stroke: 0.75pt + ink)
  content((13.40, 4.82), anchor: "center", tiny[DRAM 矩阵（行距 `src_stride`）])
  for r in range(3) {
    let y0 = 4.30 - r * 0.23
    rect((10.65, y0), (16.15, y0 + 0.16), fill: grey, stroke: 0.4pt + ink.lighten(45%))
    rect((11.85, y0), (14.45, y0 + 0.16), fill: accent.lighten(72%), stroke: 0.65pt + accent)
  }

  box_node(draw, (10.35, 2.18), (16.45, 3.12),
    tiny[二维 X/Y 步长计数器\ 跨步提取 `y_rows × x_bytes`], new: true)
  line((13.40, 3.52), (13.40, 3.15), stroke: 0.8pt + accent, mark: arrow(accent))
  line((13.40, 2.15), (13.40, 1.82), stroke: 0.8pt + okcol, mark: arrow(okcol))

  box_node(draw, (10.35, 0.35), (13.25, 1.80),
    tiny[缓冲 A\ 后台预取\ 下一分块], bg: accent.lighten(90%), c: accent)
  box_node(draw, (13.55, 0.35), (16.45, 1.80),
    tiny[缓冲 B\ 张量核读\ 当前分块], bg: okcol.lighten(90%), c: okcol)
})
