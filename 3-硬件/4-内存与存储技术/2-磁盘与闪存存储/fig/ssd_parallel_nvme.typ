// 3.4.2 图4：NVMe 多队列直连前端与 SSD 多通道多裸片多平面三级并行架构。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.00, 6.65), radius: 0.14, fill: panel, stroke: 0.8pt + ink)

  // 顶层：主机多核无锁 NVMe 队列对
  for i in range(3) {
    let hx = 0.45 + i * 3.80
    let lbl = if i < 2 { "CPU 核 " + str(i) + " 提交/完成队列" } else { "CPU 核 N 提交/完成队列" }
    box_node(draw, (hx, 5.55), (hx + 3.45, 6.32), tiny[#lbl], bg: white, c: ink)
    line((hx + 1.72, 5.55), (hx + 1.72, 4.88), stroke: 0.85pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.6))
  }
  box_node(draw, (12.00, 5.55), (16.55, 6.32),
    tiny[PCIe 高速直连无锁门铃 \ 支持逾六万对深队列], bg: accent.lighten(90%), c: accent)

  // 中层：SSD 控制器与板载 DRAM + PLP
  box_node(draw, (0.45, 3.25), (11.20, 4.85),
    tiny[SSD 多核控制器芯片 \ NVMe 队列 DMA 仲裁  |  闪存转换层 FTL 固件  |  硬件 LDPC 纠错与加密],
    bg: accent.lighten(90%), c: accent, w: 0.85pt)

  line((11.22, 4.05), (11.98, 4.05), stroke: 0.85pt + okcol, mark: (start: "stealth", end: "stealth", fill: okcol, scale: 0.6))

  box_node(draw, (12.00, 3.25), (16.55, 4.85),
    tiny[板载 DRAM 与掉电保护 PLP \ 常驻 L2P 页级映射表 \ 断电借电容刷回脏缓冲],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)

  // 底层：多通道 -> 多裸片 -> 多平面并行交错
  let cw = 3.75
  let cg = 0.36
  for c in range(4) {
    let cx = 0.45 + c * (cw + cg)
    let cname = if c < 3 { "闪存通道 " + str(c) } else { "闪存通道 7..15" }
    let tap_x = if c < 3 { cx + cw / 2 } else { 10.20 }
    line((tap_x, 3.25), (cx + cw / 2, 2.76), stroke: 0.85pt + accent, mark: arrow(accent))
    rect((cx, 0.30), (cx + cw, 2.74), radius: 0.10, fill: white, stroke: 0.75pt + accent)
    content((cx + cw / 2, 2.46), anchor: "center", tiny(text(fill: accent)[#cname]))

    box_node(draw, (cx + 0.20, 1.38), (cx + cw - 0.20, 2.18),
      tiny[裸片 0 (双平面)], bg: panel, c: accent)
    box_node(draw, (cx + 0.20, 0.46), (cx + cw - 0.20, 1.26),
      tiny[裸片 1 (双平面)], bg: panel, c: accent)
  }
})
