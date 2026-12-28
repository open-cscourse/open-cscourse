// 5.2.4 成对欧氏距离矩阵五阶段对数耗时瀑布与主导瓶颈迁移图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 表头栏
  rect((0, 5.42), (W, 5.95), radius: 0.08, fill: accent.lighten(88%), stroke: 0.75pt + accent)
  content((1.45, 5.68), anchor: "center", tiny[*版本阶段*])
  content((5.55, 5.68), anchor: "center", tiny[*稳态耗时对数条形瀑布（红虚线为 $20$ ms 服务目标）*])
  content((9.75, 5.68), anchor: "center", tiny[*流量 $Q$ 与强度 $I$*])
  content((12.35, 5.68), anchor: "center", tiny[*当前主导瓶颈（剖析归因）*])

  let bx0 = 2.95
  let blen(log_ms) = 0.35 + (log_ms - 1.0) * 0.88
  let x_slo = bx0 + blen(1.301)

  let rows = (
    (4.42, [*`V0` 朴素基线*\ #micro[Python 三重循环]], 6.204, warn.lighten(38%),
      [$1,600,000$ ms ($1.0 times$)], [对象指针追逐\ 解释器支配], [字节码分发与装箱对象\ 占 $98.5%$ 处理器周期]),
    (3.38, [*`V1` 一阶向量化*\ #micro[逐行批处理加削减]], 4.125, gold.lighten(42%),
      [$13,333$ ms ($120 times$)], [$Q = 320$ GB\ $I = 0.075$], [每行生成 $64$ MB 临时数组\ 单核主存带宽饱和]),
    (2.34, [*`V2` 二阶代数化*\ #micro[预存范数与内积]], 3.415, accent.lighten(45%),
      [$2,600$ ms ($615 times$)], [$Q = 64.1$ GB\ $I = 0.250$], [$32$ MB 矩阵超三级缓存\ 容量缺失重复搬运]),
    (1.30, [*`V3` 三阶分块化*\ #micro[二级缓存对齐分块]], 3.176, purple.lighten(55%),
      [$1,500$ ms ($1,067 times$)], [$Q = 0.736$ GB\ $I = 21.8$], [越过平衡点后受困于\ 单核单累加器依赖链]),
    (0.26, [*`V4` 四阶并行化*\ #micro[多累加器加十六核]], 1.161, okcol.lighten(42%),
      [$14.5$ ms ($110,345 times$)], [$Q = 0.736$ GB\ $I = 21.8$], [达整机峰值 $73.7%$\ 优于目标，停止优化]),
  )

  for (y, stage_lbl, log_t, bcol, t_lbl, qi_lbl, bot_lbl) in rows {
    rect((0, y), (W, y + 0.88), radius: 0.07, fill: grey.lighten(65%), stroke: 0.55pt + grey.darken(15%))
    content((1.42, y + 0.44), anchor: "center", align(center, tiny(stage_lbl)))

    let bw = blen(log_t)
    rect((bx0, y + 0.20), (bx0 + bw, y + 0.68), radius: 0.05, fill: bcol, stroke: 0.65pt + ink)
    if bw > 2.65 {
      content((bx0 + bw - 0.14, y + 0.44), anchor: "east", micro[*#t_lbl*])
    } else {
      content((bx0 + bw + 0.14, y + 0.44), anchor: "west", micro[*#t_lbl*])
    }

    content((9.75, y + 0.44), anchor: "center", align(center, micro(qi_lbl)))
    unit(draw, (10.72, y + 0.10), (13.98, y + 0.78), align(center, micro(bot_lbl)),
      bg: white, c: ink.lighten(35%), w: 0.65pt)
  }

  // SLO 垂直警戒虚线
  line((x_slo, 0.14), (x_slo, 5.38), stroke: (paint: warn, thickness: 0.95pt, dash: "dashed"))
  content((x_slo + 0.10, 0.14), anchor: "south-west", micro(text(fill: warn)[*目标上限 $20$ ms*]))
})
