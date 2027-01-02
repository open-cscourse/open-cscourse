// 单侧敲击与双侧夹击几何构型、波及半径与真反相单元翻转极性
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 5.65), (17.6, 7.65), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.28), anchor: "center", text(fill: accent)[微结构绕过：清缓存 + 同存储体行冲突])

  boxnode(draw, (0.4, 5.95), (5.3, 6.90),
    small(text(fill: blue)[1. `clflush` 或驱逐集清缓存]),
    bg: blue_bg, c: blue)
  line((5.3, 6.42), (6.1, 6.42), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (6.1, 5.95), (11.5, 6.90),
    small(text(fill: orange)[2. 同体交替读 $X <-> Y$]),
    bg: orange_bg, c: orange)
  line((11.5, 6.42), (12.3, 6.42), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (12.3, 5.95), (17.2, 6.90),
    small(text(fill: redc)[3. 连续触发 `ACT`/`PRE`]),
    bg: red_bg, c: redc)

  rect((0, 0), (10.3, 5.25), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((5.15, 4.82), anchor: "center", text(fill: accent)[单侧 vs 双侧夹击与波及半径])

  content((2.4, 4.22), anchor: "center", small(text(fill: slate)[单侧敲击]))
  boxnode(draw, (0.5, 3.25), (4.3, 3.92), tiny(text(fill: redc)[攻击行 $R-1$]), bg: red_bg, c: redc)
  boxnode(draw, (0.5, 2.30), (4.3, 2.97), tiny(text(fill: blue)[受害行 $R$]), bg: blue_bg, c: blue)
  boxnode(draw, (0.5, 1.35), (4.3, 2.02), tiny(text(fill: slate)[邻行 $R+1$]), bg: white, c: border)
  boxnode(draw, (0.5, 0.35), (4.3, 1.02), tiny(text(fill: orange)[冲突行 $Y$]), bg: orange_bg, c: orange)

  content((7.5, 4.22), anchor: "center", small(text(fill: redc)[双侧夹击与波及]))
  boxnode(draw, (5.0, 3.40), (10.0, 3.98), tiny(text(fill: orange)[$R-2$（次级波及）]), bg: orange_bg, c: orange)
  boxnode(draw, (5.0, 2.62), (10.0, 3.20), tiny(text(fill: redc)[攻击行 $R-1$]), bg: red_bg, c: redc)
  boxnode(draw, (5.0, 1.84), (10.0, 2.42), tiny(text(fill: blue)[受害行 $R$（>95% 翻转）]), bg: blue_bg, c: blue, w: 1.1pt)
  boxnode(draw, (5.0, 1.06), (10.0, 1.64), tiny(text(fill: redc)[攻击行 $R+1$]), bg: red_bg, c: redc)
  boxnode(draw, (5.0, 0.28), (10.0, 0.86), tiny(text(fill: orange)[$R+2$（次级波及）]), bg: orange_bg, c: orange)

  rect((10.8, 0), (17.6, 5.25), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((14.2, 4.82), anchor: "center", text(fill: accent)[单元编码极性与翻转方向])

  boxnode(draw, (11.2, 2.85), (17.2, 4.30),
    small(text(fill: blue)[真单元（True-Cell，BL）\ 高荷 = 1，失荷 $=> 1 -> 0$]),
    bg: blue_bg, c: blue)

  boxnode(draw, (11.2, 1.10), (17.2, 2.55),
    small(text(fill: orange)[反相单元（Anti-Cell，$overline("BL")$）\ 高荷 = 0，失荷 $=> 0 -> 1$]),
    bg: orange_bg, c: orange)

  content((14.2, 0.52), anchor: "center", tiny(text(fill: slate)[物理失荷恒单向，差分位线显双向]))
})
