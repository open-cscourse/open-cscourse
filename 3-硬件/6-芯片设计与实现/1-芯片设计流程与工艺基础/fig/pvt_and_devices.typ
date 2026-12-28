// 3.6.1 多工艺角（PVT）建立/保持签核空间与立体栅晶体管器件演进图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] PVT 工艺角空间与建立/保持双端签核
  rect((0, 0), (6.85, 6.40), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.10), anchor: "center", [*PVT 工艺角空间与建立/保持双端签核*])

  // NMOS-PMOS 二维工艺角坐标系
  line((1.15, 2.86), (6.25, 2.86), stroke: 0.8pt + ink, mark: arrow(ink))
  line((1.15, 2.86), (1.15, 5.68), stroke: 0.8pt + ink, mark: arrow(ink))
  content((6.10, 2.60), anchor: "east", tiny[NMOS 速度（慢 $->$ 快）])
  content((1.25, 5.64), anchor: "west", tiny[PMOS 速度（慢 $->$ 快）])

  // 五个工艺角方块
  unit(draw, (1.42, 3.04), (2.78, 3.80),
    tiny[*`SS` 慢角*\ 低压 `0.72 V`\ 签核建立时间], bg: warn.lighten(88%), c: warn)
  unit(draw, (1.42, 4.70), (2.78, 5.38),
    tiny[*`SF` 偏斜角*\ N 慢 P 快], bg: white, c: ink.lighten(25%))
  unit(draw, (3.06, 3.88), (4.36, 4.60),
    tiny[*`TT` 典型角*\ `0.80 V, 25°C`], bg: accent.lighten(90%), c: accent)
  unit(draw, (4.65, 3.04), (6.02, 3.72),
    tiny[*`FS` 偏斜角*\ N 快 P 慢], bg: white, c: ink.lighten(25%))
  unit(draw, (4.65, 4.64), (6.02, 5.40),
    tiny[*`FF` 快角*\ 高压 `0.88 V`\ 签核保持时间], bg: okcol.lighten(88%), c: okcol)

  // 下方建立 vs 保持签核对比卡
  unit(draw, (0.28, 1.32), (6.56, 2.38),
    tiny[*建立时间（Setup）查最慢路径* 传统查 `SS + 125°C`\
    先进低压节点因*温度反转*，`-40°C` 阈值升高\
    令 `SS, 0.72 V, -40°C` 成为更慢临界签核角],
    bg: warn.lighten(93%), c: warn)

  unit(draw, (0.28, 0.18), (6.56, 1.22),
    tiny[*保持时间（Hold）查最快路径* 查 `FF + 0.88 V` 快角\
    约束不含周期 $T_"clk"$，*流片后降频也无法挽救*\
    必须在物理实现阶段插入延迟缓冲器修复],
    bg: okcol.lighten(92%), c: okcol)

  // 右栏 [7.22, 14.15] 平面 MOSFET -> FinFET -> GAA Nanosheet + BSPDN
  rect((7.22, 0), (14.15, 6.40), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.10), anchor: "center", [*抑制短沟道效应的立体栅器件演进*])

  // 1. 平面 MOSFET (>= 28 nm)
  rect((7.46, 4.46), (13.90, 5.72), radius: 0.09, fill: white, stroke: 0.75pt + ink.lighten(25%))
  rect((7.68, 4.60), (9.48, 4.94), fill: grey, stroke: 0.55pt + ink)
  content((8.58, 4.77), anchor: "center", tiny[硅衬底沟道])
  rect((8.02, 4.94), (9.14, 5.10), fill: warm.lighten(60%), stroke: 0.5pt + warm)
  rect((7.92, 5.10), (9.24, 5.50), fill: warn.lighten(70%), stroke: 0.65pt + warn)
  content((8.58, 5.30), anchor: "center", tiny[*顶面单侧栅*])
  content((11.72, 5.09), anchor: "center",
    align(center, tiny[*平面 MOSFET（`28 nm` 及以上）*\
      栅极仅顶面单侧控流，短沟道下\ 漏极电场穿透致 DIBL 漏电失控]))

  // 2. 三维 FinFET (22 nm -> 3 nm)
  rect((7.46, 2.52), (13.90, 4.24), radius: 0.09, fill: white, stroke: 0.8pt + accent)
  rect((7.68, 2.66), (9.48, 2.92), fill: grey, stroke: 0.55pt + ink)
  rect((7.86, 2.92), (9.30, 3.84), fill: warn.lighten(76%), stroke: 0.65pt + warn)
  rect((8.08, 2.92), (8.38, 3.60), fill: accent.lighten(60%), stroke: 0.6pt + accent)
  rect((8.78, 2.92), (9.08, 3.60), fill: accent.lighten(60%), stroke: 0.6pt + accent)
  content((8.58, 4.02), anchor: "center", tiny(text(fill: warn)[*三面栅 + 竖直鳍*]))
  content((11.72, 3.38), anchor: "center",
    align(center, tiny[*三维 FinFET（`22 nm` 至 `3 nm`）*\
      栅极左、顶、右*三面包裹*硅鳍\ 大幅压制漏电，但沟道宽度受\ *整数根鳍量子化*限制（$1, 2, 3 dots$）]))

  // 3. GAA 纳米片 + BSPDN (3 nm / 2 nm 及以下)
  rect((7.46, 0.18), (13.90, 2.32), radius: 0.09, fill: white, stroke: 0.85pt + okcol)
  rect((7.68, 0.30), (9.48, 0.60), fill: warm.lighten(72%), stroke: 0.6pt + warm)
  content((8.58, 0.45), anchor: "center", tiny[背面供电轨])
  rect((7.84, 0.68), (9.32, 1.98), fill: warn.lighten(76%), stroke: 0.65pt + warn)
  for s in range(3) {
    let sy = 0.82 + s * 0.38
    rect((8.06, sy), (9.10, sy + 0.22), fill: okcol.lighten(60%), stroke: 0.6pt + okcol)
  }
  content((8.58, 2.13), anchor: "center", tiny(text(fill: okcol)[*四面栅 + 叠层片*]))
  content((11.72, 1.25), anchor: "center",
    align(center, tiny[*全环绕栅 GAA 纳米片（`2 nm` 级）*\
      栅极*四面全包裹*叠层硅纳米片\ 控流最强且恢复*连续可变片宽*\ 配合背面供电网络解耦布线拥塞]))
})
