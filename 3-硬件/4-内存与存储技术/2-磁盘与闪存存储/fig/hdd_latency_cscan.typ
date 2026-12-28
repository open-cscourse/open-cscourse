// 3.4.2 机械硬盘几何延迟模型、C-SCAN 磁道调度与温冷归档分层图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 6.95)
  rect((0, 0), (6.95, 6.20), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((3.47, 5.88), anchor: "center", [*温彻斯特盘片几何与三段访问延迟*])

  // 盘片同心圆示意
  let cx = 1.86
  let cy = 3.85
  circle((cx, cy), radius: 1.42, fill: white, stroke: 0.85pt + ink)
  circle((cx, cy), radius: 1.08, fill: accent.lighten(92%), stroke: 0.7pt + accent)
  circle((cx, cy), radius: 0.75, fill: white, stroke: (paint: ink.lighten(30%), thickness: 0.6pt, dash: "dashed"))
  circle((cx, cy), radius: 0.28, fill: grey, stroke: 0.8pt + ink)

  // 扇区高亮弧段（简化为小色块示意目标扇区）
  line((cx + 0.76, cy + 0.45), (cx + 1.02, cy + 0.60), stroke: 3.5pt + warn)
  content((cx, cy - 1.25), anchor: "center", tiny[同心磁道与扇区])

  // 音圈磁头臂
  circle((0.35, 2.38), radius: 0.15, fill: ink, stroke: none)
  line((0.35, 2.38), (cx - 0.08, cy + 0.88), stroke: 1.8pt + ink)
  rect((cx - 0.20, cy + 0.80), (cx + 0.04, cy + 0.98), fill: warn, stroke: 0.6pt + ink)
  // 径向寻道双向箭头
  line((cx - 0.50, cy + 0.55), (cx - 0.50, cy + 1.18), stroke: 0.75pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.55))

  // 右侧三段延迟拆解框
  unit(draw, (3.55, 4.55), (6.75, 5.45),
    tiny[*1. 寻道延迟 $T_"seek"$* \ 磁臂径向移动 `8.5 ms`],
    new: true, w: 0.75pt)
  unit(draw, (3.55, 3.50), (6.75, 4.40),
    tiny[*2. 旋转等待 $T_"rot"$* \ 等待半圈到位 `4.17 ms`],
    new: true, w: 0.75pt)
  unit(draw, (3.55, 2.45), (6.75, 3.35),
    tiny[*3. 扇区传输 $T_"xfer"$* \ 连续扫过扇区 `200 MiB/s`],
    bg: okcol.lighten(90%), c: okcol, w: 0.75pt)

  // 左下定量鸿沟对比
  unit(draw, (0.22, 0.20), (3.38, 1.98),
    tiny[#text(fill: warn)[*随机 `4 KiB` 访问*] \
      每次耗尽 `12.67 ms` 定位 \ 吞吐仅约 `79 IOPS` \ 有效带宽 `0.31 MiB/s`],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  unit(draw, (3.58, 0.20), (6.75, 1.98),
    tiny[#text(fill: okcol)[*顺序 `64 MiB` 传输*] \
      单次定位被长流摊薄 \ 传输耗时 `320.0 ms` \ 有效带宽 `192.4 MiB/s`],
    bg: okcol.lighten(90%), c: okcol, w: 0.8pt)

  // 右栏外框 (7.25 .. 14.20)
  rect((7.25, 0), (14.20, 6.20), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((10.72, 5.88), anchor: "center", [*C-SCAN 电梯调度与温冷归档介质分层*])

  // 右上 C-SCAN 扫描轨迹图
  rect((7.48, 3.05), (13.98, 5.50), radius: 0.08, fill: white, stroke: 0.7pt + ink)
  content((10.73, 5.25), anchor: "center", tiny[*磁道坐标轴 (`0` 至 `199`) 与单向循环服务轨迹*])
  line((7.85, 4.82), (13.60, 4.82), stroke: 0.8pt + ink)
  for (tx, lbl) in ((7.85, "0"), (8.70, "30"), (9.35, "50"), (11.15, "115"), (13.00, "180"), (13.60, "199")) {
    line((tx, 4.74), (tx, 4.90), stroke: 0.8pt + ink)
    content((tx, 5.02), anchor: "center", tiny[#lbl])
  }
  // 轨迹折线: 50 -> 115 -> 180 (正向服务), 180 ..> 199 ..> 0 (快速折返), 0 -> 30 (继续正向)
  circle((9.35, 4.48), radius: 0.07, fill: accent, stroke: none)
  line((9.35, 4.48), (11.15, 4.22), stroke: 1.0pt + accent, mark: arrow(accent))
  circle((11.15, 4.22), radius: 0.07, fill: accent, stroke: none)
  line((11.15, 4.22), (13.00, 3.96), stroke: 1.0pt + accent, mark: arrow(accent))
  circle((13.00, 3.96), radius: 0.07, fill: accent, stroke: none)
  line((13.00, 3.96), (13.60, 3.86), stroke: 0.75pt + accent)
  line((13.60, 3.86), (7.85, 3.58), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((7.85, 3.58), (8.70, 3.35), stroke: 1.0pt + accent, mark: arrow(accent))
  circle((8.70, 3.35), radius: 0.07, fill: accent, stroke: none)
  content((11.05, 3.40), anchor: "center", tiny[虚线无服务快速归零，消除边缘磁道饥饿])

  // 右下 温冷存储介质对比
  unit(draw, (7.48, 1.62), (13.98, 2.84),
    tiny[*在线温数据层 (企业级充氦 HDD)* \
      单盘容量逾 `20 TB`，十毫秒级随机定位 \
      维持主轴高速旋转需持续耗电约 `6` 至 `9 W`],
    new: true, w: 0.75pt)

  unit(draw, (7.48, 0.20), (13.98, 1.44),
    tiny[*离线冷归档层 (LTO 磁带库与蓝光光盘库)* \
      顺序流达数百 `MB/s`，装带卷绕定位需数十秒 \
      离线存放零静态功耗，介质保存寿命达数十年],
    new: false, w: 0.75pt)
})
