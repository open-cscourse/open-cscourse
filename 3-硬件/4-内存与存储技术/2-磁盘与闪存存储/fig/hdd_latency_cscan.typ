// 3.4.2 图1：机械磁盘三段访问延迟分解与 C-SCAN 单向循环电梯调度轨迹。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：温彻斯特盘片与三段延迟 (0 .. 8.35)
  rect((0, 0), (8.35, 6.60), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((4.17, 6.20), anchor: "center", [温彻斯特盘片与三段串行延迟])

  let cx = 1.95
  let cy = 4.25
  circle((cx, cy), radius: 1.35, fill: white, stroke: 0.85pt + ink)
  circle((cx, cy), radius: 0.96, fill: accent.lighten(92%), stroke: 0.7pt + accent)
  circle((cx, cy), radius: 0.62, fill: white, stroke: (paint: ink.lighten(35%), thickness: 0.6pt, dash: "dashed"))
  circle((cx, cy), radius: 0.24, fill: grey, stroke: 0.75pt + ink)
  line((cx + 0.68, cy + 0.40), (cx + 0.92, cy + 0.54), stroke: 3.2pt + bad)

  // 音圈磁头臂
  circle((0.45, 2.75), radius: 0.14, fill: ink, stroke: none)
  line((0.45, 2.75), (cx - 0.06, cy + 0.82), stroke: 1.7pt + ink)
  rect((cx - 0.18, cy + 0.74), (cx + 0.05, cy + 0.92), fill: bad, stroke: 0.6pt + ink)
  content((cx, 2.55), anchor: "center", tiny[旋转磁道与摆臂])

  // 三段延迟框
  box_node(draw, (3.65, 4.78), (8.05, 5.72),
    tiny[1. 寻道延迟 $T_"seek"$ (8.5 ms)], bg: accent.lighten(90%), c: accent)
  box_node(draw, (3.65, 3.68), (8.05, 4.62),
    tiny[2. 半圈旋转 $T_"rot"$ (4.17 ms)], bg: accent.lighten(90%), c: accent)
  box_node(draw, (3.65, 2.58), (8.05, 3.52),
    tiny[3. 扇区传输 $T_"xfer"$ (200 MiB/s)], bg: okcol.lighten(90%), c: okcol)

  // 随机与顺序带宽落差
  box_node(draw, (0.28, 0.30), (4.02, 2.10),
    tiny[#text(fill: bad)[随机 4 KiB 读写] \ 定位占时 99.8% \ 78.8 IOPS (0.31 MiB/s)],
    bg: bad.lighten(92%), c: bad)
  box_node(draw, (4.30, 0.30), (8.05, 2.10),
    tiny[#text(fill: okcol)[顺序 64 MiB 传输] \ 单次定位摊薄于长流 \ 带宽 192.4 MiB/s (625 倍)],
    bg: okcol.lighten(90%), c: okcol)

  // 右栏：C-SCAN 单向循环电梯调度 (8.75 .. 17.20)
  rect((8.75, 0), (17.20, 6.60), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((12.97, 6.20), anchor: "center", [C-SCAN 单向循环电梯轨迹])

  rect((9.05, 2.15), (16.90, 5.72), radius: 0.10, fill: white, stroke: 0.7pt + ink)
  line((9.50, 5.05), (16.45, 5.05), stroke: 0.8pt + ink)
  for (tx, lbl) in ((9.50, "0"), (10.55, "30"), (11.25, "50"), (13.50, "115"), (14.72, "150"), (15.78, "180"), (16.45, "199")) {
    line((tx, 4.95), (tx, 5.15), stroke: 0.75pt + ink)
    content((tx, 5.36), anchor: "center", tiny[#lbl])
  }

  // 轨迹: 50 -> 115 -> 150 -> 180 -> 199 ..> 0 -> 10 -> 30
  let pts = ((11.25, 4.65), (13.50, 4.35), (14.72, 4.08), (15.78, 3.80))
  for i in range(pts.len()) {
    circle(pts.at(i), radius: 0.08, fill: accent, stroke: none)
    if i + 1 < pts.len() {
      line(pts.at(i), pts.at(i + 1), stroke: 1.0pt + accent, mark: arrow(accent))
    }
  }
  line((15.78, 3.80), (16.45, 3.65), stroke: 0.8pt + accent)
  line((16.45, 3.65), (9.50, 3.20), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  line((9.50, 3.20), (9.85, 2.92), stroke: 1.0pt + accent, mark: arrow(accent))
  circle((9.85, 2.92), radius: 0.08, fill: accent, stroke: none)
  line((9.85, 2.92), (10.55, 2.65), stroke: 1.0pt + accent, mark: arrow(accent))
  circle((10.55, 2.65), radius: 0.08, fill: accent, stroke: none)
  content((13.55, 2.75), anchor: "center", tiny[虚线触边快速归零])

  box_node(draw, (9.05, 0.30), (16.90, 1.82),
    tiny[单向递增服务累计跨 378 轨（先来先服务需 610 轨） \ 消除往返抖动并保证内外边缘柱面响应上界],
    bg: white, c: accent)
})
