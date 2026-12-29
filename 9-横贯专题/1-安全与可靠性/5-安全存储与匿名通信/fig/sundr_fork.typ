// 恶意存储服务器回滚与分叉视图欺骗及 SUNDR 分叉一致性防御机理
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.10 cm
  // 上半部 3.65..6.30 (单纯签名树根无法防御的两类状态历史攻击)
  rect((0, 3.65), (14.10, 6.30), radius: 0.12, fill: warn.lighten(95%), stroke: 0.75pt + warn.lighten(30%))
  content((7.05, 5.98), anchor: "center", text(fill: warn)[*恶意云存储服务器绕过静态数字签名的两类状态历史欺骗*])

  // 左上 回滚重放攻击
  unit(draw, (0.30, 3.88), (6.85, 5.64),
    align(center)[*回滚与陈旧重放攻击（Rollback Attack）*\
      #tiny[时刻 $t_1$ 用户写入并签名旧根 `Sig(V=1, R_old)`\
        时刻 $t_2$ 用户更新并签名新根 `Sig(V=2, R_new)`\
        时刻 $t_3$ 服务器隐瞒 $V=2$ 回放 $V=1$，静态验签仍合法]],
    bg: white, c: warn, w: 0.8pt)

  // 右上 分叉视图攻击
  unit(draw, (7.25, 3.88), (13.80, 5.64),
    align(center)[*分叉视图欺骗（Forking / Equivocation）*\
      #tiny[协作时服务器对甲隐瞒乙更新，对乙隐瞒甲更新\
        甲与乙各自看到的单侧历史均签名合法且内部自洽\
        无跨用户版本绑定时，服务器可维持两条隔离分支]],
    bg: white, c: warn, w: 0.8pt)

  // 下半部 0.00..3.45 (SUNDR 版本向量交叉签名与分叉一致性检测)
  rect((0, 0), (14.10, 3.45), radius: 0.12, fill: accent.lighten(95%), stroke: 0.75pt + accent)
  content((7.05, 3.16), anchor: "center", text(fill: accent)[*SUNDR 每用户单调版本向量交叉签名与分叉一致性（Fork-Linearizability）*])

  unit(draw, (0.30, 1.18), (3.40, 2.58),
    [*共同基线状态*\ #tiny[版本向量 `[甲1, 乙1]`\ 甲乙双方签名一致]],
    bg: white, c: ink, w: 0.8pt)

  // 分叉上下两条分支
  unit(draw, (4.10, 1.98), (8.55, 2.86),
    tiny[*服务器喂给甲的分支视图*\ 甲递增签 `[甲2, 乙1]`（缺乙更新）],
    bg: gold.lighten(88%), c: gold, w: 0.8pt)
  unit(draw, (4.10, 0.76), (8.55, 1.64),
    tiny[*服务器喂给乙的分支视图*\ 乙递增签 `[甲1, 乙2]`（缺甲更新）],
    bg: gold.lighten(88%), c: gold, w: 0.8pt)

  line((3.40, 2.15), (4.10, 2.42), stroke: 0.8pt + warn, mark: arrow(warn))
  line((3.40, 1.65), (4.10, 1.20), stroke: 0.8pt + warn, mark: arrow(warn))

  // 右下 不可合并铁律与检测收敛
  unit(draw, (9.20, 0.68), (13.80, 2.92),
    align(center)[*偏序不可比，欺骗必被抓获*\
      #tiny[`[甲2, 乙1]` 与 `[甲1, 乙2]` 互不支配\
        服务器永远无法再合并两人后续视图\
        带外互换 32 B 摘要即当场坐实分叉\
        加硬件计数器或 BFT 见证可消除分叉]],
    bg: ok.lighten(88%), c: ok, w: 0.85pt)

  line((8.55, 2.42), (9.20, 2.15), stroke: 0.8pt + ok, mark: arrow(ok))
  line((8.55, 1.20), (9.20, 1.50), stroke: 0.8pt + ok, mark: arrow(ok))

  content((7.05, 0.34), anchor: "center",
    tiny[分叉一致性保证服务器要么对全体用户诚实呈现线性一致顺序，要么一旦对两人分叉便永远无法再让他们看到彼此新写入])
})
