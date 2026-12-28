// 3.6.4 布图规划（硬宏贴边与 Halo）、正交供电网格（PDN）与标准单元布局（HPWL）图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 布图规划与多层正交供电网 PDN
  rect((0, 0), (6.85, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.06), anchor: "center", [*布图规划、硬宏 Halo 与供电网*])

  // 裸片外框与 I/O Pad Ring
  rect((0.36, 1.56), (6.48, 5.68), radius: 0.08, fill: white, stroke: 1.0pt + ink)
  content((3.42, 5.48), anchor: "center", tiny[*外围 I/O 焊盘环（Pad Ring）*])

  // 核心区 Core Area
  rect((0.78, 1.88), (6.06, 5.24), radius: 0.06, fill: accent.lighten(95%), stroke: 0.8pt + accent)

  // 左上与右上贴边 SRAM 硬宏 + 虚线 Halo 禁布保护圈
  rect((0.86, 3.66), (2.36, 5.14), radius: 0.05, fill: warn.lighten(92%),
    stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"))
  unit(draw, (0.96, 3.80), (2.22, 5.04), tiny[*`SRAM 0`*\ 贴边摆放\ 端口朝内], bg: warn.lighten(82%), c: warn)

  rect((4.48, 3.66), (5.98, 5.14), radius: 0.05, fill: warn.lighten(92%),
    stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"))
  unit(draw, (4.62, 3.80), (5.88, 5.04), tiny[*`SRAM 1`*\ 虚线框为\ `Halo` 圈], bg: warn.lighten(82%), c: warn)

  // 中央与下部连续标准单元行及正交 VDD/VSS 供电条带
  for r in range(5) {
    let ry = 2.04 + r * 0.30
    line((0.86, ry), (5.98, ry), stroke: 0.55pt + ink.lighten(45%))
  }
  for vx in (2.62, 3.42, 4.22) {
    line((vx, 1.92), (vx, 5.20), stroke: 1.35pt + okcol.lighten(15%))
  }
  content((3.42, 3.42), anchor: "center",
    tiny(text(fill: accent)[*中央连续标准单元区*]))
  content((3.42, 2.50), anchor: "center",
    tiny(text(fill: okcol)[*顶层厚金属正交供电条带*]))

  unit(draw, (0.28, 0.22), (6.58, 1.38),
    align(center)[*硬宏贴边防拥塞，正交供电网抑压降电迁*\
      #v(1pt)
      #tiny[硬宏贴边加 `Halo` 禁布圈留出通道；厚金属低阻供电网\
      直联 `M1` 轨，抑制电压降（`IR Drop`）与电迁移（`EM`）]],
    bg: white, c: ink)

  // 右栏 [7.22, 14.15] 全局解析布局与合法化详细布局（HPWL 优化）
  rect((7.22, 0), (14.15, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.06), anchor: "center", [*标准单元全局与详细布局优化*])

  unit(draw, (7.48, 4.24), (13.88, 5.68),
    align(center)[*第一步全局布局（Global Placement）*\
      #v(2pt)
      #tiny[松弛离散站点网格，建立连续坐标解析优化目标\
      同时最小化*半周长线长（`HPWL`）*与*密度惩罚项*\
      把团聚单元在核心区均匀摊开并拉近紧密互连簇]],
    bg: white, c: accent)

  line((10.68, 4.24), (10.68, 3.88), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (7.48, 2.34), (13.88, 3.86),
    align(center)[*第二步合法化与详细布局（Detailed）*\
      #v(2pt)
      #tiny[*合法化*对齐等高标准单元行与整数站点以消除重叠\
      *详细布局*在合法站点上成对交换相邻单元缩减线长\
      实测 `6` 单元经 `3` 次交换，`HPWL` 由 `27.2` 降至 `17.6 um`]],
    bg: okcol.lighten(91%), c: okcol)

  // HPWL 几何外接框定义示意卡
  rect((7.48, 0.22), (13.88, 2.12), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((9.35, 1.82), anchor: "center", tiny[*超边 `HPWL` 外接框定义*])
  rect((7.78, 0.48), (10.78, 1.54), fill: accent.lighten(92%),
    stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
  circle((7.96, 1.36), radius: 0.10, fill: accent, stroke: none)
  circle((9.25, 0.66), radius: 0.10, fill: accent, stroke: none)
  circle((10.60, 1.18), radius: 0.10, fill: accent, stroke: none)
  content((9.28, 1.02), anchor: "center", tiny[$Delta x + Delta y$])

  content((12.35, 1.16), anchor: "center",
    align(center)[#tiny[框宽 $Delta x = max x - min x$\
      框高 $Delta y = max y - min y$\
      $"HPWL" = sum_e (Delta x_e + Delta y_e)$\
      二三引脚网即最小树长]])
})
