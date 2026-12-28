// 3.6.5 芯片面积预算构成（焊盘受限 vs 核心受限、kGE 归一化与 SRAM 面积主导）图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 焊盘受限（Pad-limited）对比核心受限（Core-limited）
  rect((0, 0), (6.85, 6.75), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.42), anchor: "center", [*焊盘受限对比核心受限裸片边界*])

  // 左小图：MCU Pad-limited
  rect((0.36, 2.62), (3.24, 5.84), radius: 0.06, fill: white, stroke: 0.9pt + warn)
  content((1.80, 5.62), anchor: "center", tiny(text(fill: warn)[*焊盘受限 `MCU`*]))
  for i in range(8) {
    let px = 0.68 + i * 0.295
    rect((px, 5.26), (px + 0.19, 5.40), fill: warn.lighten(45%), stroke: none)
    rect((px, 2.76), (px + 0.19, 2.90), fill: warn.lighten(45%), stroke: none)
  }
  for i in range(7) {
    let py = 3.02 + i * 0.295
    rect((0.46, py), (0.60, py + 0.19), fill: warn.lighten(45%), stroke: none)
    rect((3.00, py), (3.14, py + 0.19), fill: warn.lighten(45%), stroke: none)
  }
  rect((0.70, 2.98), (2.90, 5.18), fill: grey.lighten(35%),
    stroke: (paint: ink.lighten(40%), thickness: 0.55pt, dash: "dashed"))
  unit(draw, (1.26, 3.70), (2.34, 4.48), tiny[*核心*\ `0.27mm²`], bg: accent.lighten(88%), c: accent)
  content((1.80, 3.24), anchor: "center", tiny[外围留白硅面积浪费])
  content((1.80, 2.38), anchor: "center", tiny[`144` 焊盘撑至 `5.20 mm²`])

  // 右小图：AI NPU Core-limited
  rect((3.62, 2.62), (6.50, 5.84), radius: 0.06, fill: white, stroke: 0.9pt + okcol)
  content((5.06, 5.62), anchor: "center", tiny(text(fill: okcol)[*核心受限 `AI NPU`*]))
  for i in range(5) {
    let px = 4.00 + i * 0.48
    rect((px, 5.26), (px + 0.22, 5.40), fill: okcol.lighten(35%), stroke: none)
    rect((px, 2.76), (px + 0.22, 2.90), fill: okcol.lighten(35%), stroke: none)
  }
  unit(draw, (3.88, 2.98), (6.24, 5.18),
    tiny[*高密度核心填满内部*\ `SRAM 14.17 mm²`\ 逻辑 `6.94 mm²`\ `PHY 2.80 mm²`],
    bg: okcol.lighten(88%), c: okcol)
  content((5.06, 2.38), anchor: "center", tiny[核心撑至 `26.94 mm²`])

  unit(draw, (0.28, 0.24), (6.58, 2.10),
    align(center)[*焊盘间距难随摩尔定律微缩的几何边界*\
      #v(1.5pt)
      #tiny[内框边长取焊盘周长 $ceil(N_"pad"/4) p_"pad"$ 与 $sqrt(A_"core")$ 较大者\
      多引脚小芯片易受焊盘环制约，推动高速串行接口普及]],
    bg: white, c: ink)

  // 右栏 [7.22, 14.15] 核心面积三要素核算与 SRAM 缩放放缓
  rect((7.22, 0), (14.15, 6.75), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.42), anchor: "center", [*核心面积构成与 SRAM 主导效应*])

  // NPU 23.91 mm^2 核心面积分段条形图
  rect((7.48, 4.54), (13.88, 6.02), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((10.68, 5.76), anchor: "center", tiny[*实测 `AI NPU` 核心区 `23.91 mm²` 面积拆解*])
  unit(draw, (7.64, 4.72), (11.12, 5.48),
    tiny[*`SRAM` 硬宏*\ `14.17 mm² (59.3%)`], bg: warm.lighten(86%), c: warm)
  unit(draw, (11.16, 4.72), (12.94, 5.48),
    tiny[*标准单元*\ `6.94 (29%)`], bg: accent.lighten(88%), c: accent)
  unit(draw, (12.98, 4.72), (13.72, 5.48),
    tiny[*`PHY`*\ `12%`], bg: grey, c: ink)

  unit(draw, (7.48, 2.40), (13.88, 4.32),
    align(center)[*等效门数（`kGE`）与布局利用率余量*\
      #v(1.5pt)
      #tiny[标准单元面积除以 `NAND2_X1` 面积得等效门数\
      布局利用率控制在 *`65%` 至 `80%`*（测例取 `72%`）\
      把 `5.00 mm²` 膨胀至 `6.94 mm²` 留出缓冲与绕线轨道]],
    bg: white, c: accent)

  unit(draw, (7.48, 0.24), (13.88, 2.18),
    align(center)[*`6T SRAM` 微缩趋缓与外围电路开销*\
      #v(1.5pt)
      #tiny[先进工艺 `6T` 位单元微缩显著放缓，且须附加\
      行译码、灵敏放大器与自测试外围（效率约 `72%`）\
      令现代处理器与加速器片上缓存常占核心 *`50%` 至 `70%`*]],
    bg: warm.lighten(92%), c: warm)
})
