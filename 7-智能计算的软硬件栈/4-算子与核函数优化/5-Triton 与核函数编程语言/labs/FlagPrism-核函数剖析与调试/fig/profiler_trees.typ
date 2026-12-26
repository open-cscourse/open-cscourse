// prof_tianshu.hatchet 中两棵独立子树并存导致半表 nan 的机理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  unit(draw, (3.6, 5.15), (10.6, 6.00),
    [*根节点 `ROOT`*\ #tiny[汇总全图可累加指标（如 20 轮重放总发射耗时 275.4 ms）]],
    bg: grey.lighten(30%), c: ink, w: 0.9pt)

  // 左子树：脚本标签树
  rect((0, 0.65), (6.85, 4.60), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.42, 4.28), anchor: "center", text(fill: accent)[*子树一 脚本语义标签树（Python 侧注入）*])
  unit(draw, (0.35, 2.75), (6.50, 3.92),
    tiny[*节点层级*\ `elementwise -> vector_add`\ `normalization -> rmsnorm_host`], new: true, w: 0.75pt)
  unit(draw, (0.35, 0.90), (6.50, 2.50),
    tiny[*携带数值*　`bytes`、`flops32`、`cpu_time/ns`\ *显示 `nan`*　`host_launch_duration_ns` 与指令字节\ *成因*　人工标签未与底层重放核函数自动合并],
    bg: white, c: accent, w: 0.75pt)

  // 右子树：ixKN 核函数树
  let dx = 7.35
  rect((dx, 0.65), (W, 4.60), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((dx + 3.42, 4.28), anchor: "center", text(fill: warn)[*子树二 核函数采集树（运行时与 ixKN 构建）*])
  unit(draw, (dx + 0.35, 2.75), (dx + 6.50, 3.92),
    tiny[*节点层级*\ `rmsnorm_kernel`（含 `tt.load` 等子指令）\ `vector_add_kernel`],
    bg: warn.lighten(90%), c: warn, w: 0.75pt)
  unit(draw, (dx + 0.35, 0.90), (dx + 6.50, 2.50),
    tiny[*携带数值*　发射耗时与指令级 `memory_*_bytes`\ *显示 `nan`*　`flops32`、`cpu_time/ns`、子指令耗时\ *注意*　ixKN 下耗时为重放累加（151.9 / 123.5 ms）],
    bg: white, c: warn, w: 0.75pt)

  line((5.6, 5.15), (3.42, 4.60), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.6, 5.15), (dx + 3.42, 4.60), stroke: 0.85pt + warn, mark: arrow(warn))

  content((W / 2, 0.20), anchor: "center",
    small[两棵子树共享同一个 `.hatchet` 文件但互不挂载对方指标，因此查询任意指标时另一半节点必然显示 `nan`])
})
