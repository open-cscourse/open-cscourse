// 7.3.3 多分支有向无环图非法融合致环反例与基于后支配树的合法尾声菱形融合对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 6.80
  let gap = 0.60
  // 总宽度 6.80 * 2 + 0.60 = 14.20 cm

  // --- 左栏 非法融合产生有向环死锁 ---
  let x0 = 0.0
  rect((x0, 0.10), (x0 + pw, 6.25), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((x0 + pw / 2, 5.92), anchor: "center", small(text(fill: warn)[*（a）跨越不兼容旁路强行融合导致有向环死锁*]))

  // 左侧原图 0(ReLU) -> 1(Conv2d) -> 2(Add) 且 0 -> 2
  content((x0 + 1.65, 5.42), anchor: "center", tiny[*原多分支子图*])
  unit(draw, (x0 + 0.35, 4.48), (x0 + 2.85, 5.12),
    align(center)[#tiny[*0 `ReLU`*（单射类）]], bg: white, c: ink, w: 0.75pt)
  unit(draw, (x0 + 1.25, 3.08), (x0 + 3.22, 3.88),
    align(center)[#tiny[*1 `Conv2d`* \ （密集核心类）]], bg: amber.lighten(88%), c: amber, w: 0.8pt)
  unit(draw, (x0 + 0.35, 1.72), (x0 + 2.85, 2.36),
    align(center)[#tiny[*2 `Add`*（`ipdom(0)`）]], bg: white, c: ink, w: 0.75pt)

  // 连线 0->1, 1->2, 0->2
  line((x0 + 2.02, 4.48), (x0 + 2.26, 3.88), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x0 + 2.26, 3.08), (x0 + 2.02, 2.36), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x0 + 0.90, 4.48), (x0 + 0.90, 2.36), stroke: 0.8pt + warn, mark: arrow(warn))

  // 中间箭头至商图死锁
  line((x0 + 3.30, 3.48), (x0 + 3.82, 3.48), stroke: 0.85pt + warn, mark: arrow(warn))
  content((x0 + 3.56, 3.85), anchor: "center", tiny(text(fill: warn)[误融\ 0与2]))

  // 右侧死锁商图
  content((x0 + 5.25, 5.42), anchor: "center", tiny(text(fill: warn)[*错误合并后的依赖环*]))
  unit(draw, (x0 + 3.92, 3.92), (x0 + 6.56, 4.90),
    align(center)[#tiny(text(fill: warn)[*错误融合核 `{0, 2}`* \ 既产出 0 又等待 1])],
    bg: warn.lighten(86%), c: warn, w: 0.85pt)
  unit(draw, (x0 + 3.92, 1.92), (x0 + 6.56, 2.88),
    align(center)[#tiny[*独立核 `1 Conv2d`* \ 依赖 0 才能启动]],
    bg: amber.lighten(88%), c: amber, w: 0.8pt)

  // 双向死锁弧线
  line((x0 + 4.75, 3.92), (x0 + 4.75, 2.88), stroke: 0.9pt + warn, mark: arrow(warn))
  content((x0 + 4.65, 3.40), anchor: "east", tiny(text(fill: warn)[输出0]))
  line((x0 + 5.75, 2.88), (x0 + 5.75, 3.92), stroke: 0.9pt + warn, mark: arrow(warn))
  content((x0 + 5.85, 3.40), anchor: "west", tiny(text(fill: warn)[输出1]))

  unit(draw, (x0 + 0.24, 0.24), (x0 + pw - 0.24, 1.46),
    align(center)[#tiny[*后支配树判据拦截原因* \ 路径 `0->1->2` 含密集核心 `1`，无法并入单射组 \ 合法分组保持 `[0]` 独立，仅将尾声 `[1, 2]` 融合]],
    bg: white, c: warn, w: 0.75pt)

  // --- 右栏 基于后支配树的合法菱形尾声融合 ---
  let x1 = pw + gap
  rect((x1, 0.10), (x1 + pw, 6.25), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((x1 + pw / 2, 5.92), anchor: "center", small(text(fill: accent)[*（b）后支配树全路径兼容下的合法菱形尾声融合*]))

  // 单个大融合虚线框包围 0, 1, 2, 3, 4
  rect((x1 + 0.30, 1.62), (x1 + pw - 0.30, 5.56), radius: 0.12, fill: accent.lighten(87%), stroke: (paint: accent, thickness: 0.95pt, dash: "dashed"))
  content((x1 + pw / 2, 5.30), anchor: "center", tiny(text(fill: accent)[*单一合法融合核 `{0, 1, 2, 3, 4}`*]))

  unit(draw, (x1 + 1.25, 4.46), (x1 + 5.55, 5.04),
    align(center)[#tiny[*0 `MatMul`*（唯一密集核心入口）]], bg: white, c: accent, w: 0.8pt)
  line((x1 + 3.40, 4.46), (x1 + 3.40, 4.10), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x1 + 1.25, 3.52), (x1 + 5.55, 4.08),
    align(center)[#tiny[*1 `BiasAdd`*（单射，`ipdom(1)` 为 4）]], bg: white, c: accent, w: 0.8pt)

  // 两条单射分支 2(Mul) 与 3(GELU)
  unit(draw, (x1 + 0.55, 2.58), (x1 + 3.15, 3.16),
    align(center)[#tiny[*2 `Mul`*（单射左支）]], bg: white, c: accent, w: 0.75pt)
  unit(draw, (x1 + 3.65, 2.58), (x1 + 6.25, 3.16),
    align(center)[#tiny[*3 `GELU`*（单射右支）]], bg: white, c: accent, w: 0.75pt)

  line((x1 + 2.65, 3.52), (x1 + 1.90, 3.16), stroke: 0.8pt + accent, mark: arrow(accent))
  line((x1 + 4.15, 3.52), (x1 + 4.90, 3.16), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x1 + 1.15, 1.74), (x1 + 5.65, 2.30),
    align(center)[#tiny[*4 `Add`*（单射汇合点，直接后支配 1）]], bg: white, c: accent, w: 0.8pt)

  line((x1 + 1.90, 2.58), (x1 + 2.65, 2.30), stroke: 0.8pt + accent, mark: arrow(accent))
  line((x1 + 4.90, 2.58), (x1 + 4.15, 2.30), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x1 + 0.24, 0.24), (x1 + pw - 0.24, 1.46),
    align(center)[#tiny[*后支配树放行条件全部满足* \ `1` 至汇合点 `4` 的中间节点 `{2, 3}` 均为单射且无旁路 \ 全组仅含入口处 `1` 个密集核心且合并商图严格无环]],
    bg: white, c: accent, w: 0.75pt)
})
