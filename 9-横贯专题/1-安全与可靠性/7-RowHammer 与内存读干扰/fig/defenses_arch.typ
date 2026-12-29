// 9.1.7 黑盒定长表 TRR 被挤出绕过与四类架构级可证明 RowHammer 防护范式对比图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  // 上半左 0 .. 6.78 (y: 3.45 .. 7.10)
  rect((0, 3.45), (6.78, 7.10), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((3.39, 6.76), anchor: "center", text(fill: warn)[*芯片内黑盒定长表 TRR 挤出失守机理*])

  unit(draw, (0.28, 4.92), (3.08, 6.36),
    align(center)[*多边敲击流*\ #tiny[真实行 $A_1, A_2$ \ 诱饵行 $D_1 dots D_18$]],
    bg: warn.lighten(86%), c: warn, w: 0.85pt)

  line((3.10, 5.64), (3.56, 5.64), stroke: 0.9pt + warn, mark: arrow(warn))

  unit(draw, (3.58, 4.92), (6.50, 6.36),
    align(center)[*微型黑盒表（16 项）*\ #tiny[诱饵行轮番占满槽位 \ 真实攻击行被挤出清零]],
    bg: white, c: warn, w: 0.85pt)

  unit(draw, (0.28, 3.66), (6.50, 4.66),
    align(center)[#tiny[违背 9.1.1 开放设计原则，依赖电路细节保密 \ `REF` 仅补刷表尾诱饵邻行，真实受害行超阈值翻位]],
    bg: white, c: warn, w: 0.75pt)

  // 上半右 7.17 .. 13.95 (y: 3.45 .. 7.10)
  rect((7.17, 3.45), (W, 7.10), radius: 0.12, fill: ok.lighten(95%), stroke: 0.8pt + ok)
  content((10.56, 6.76), anchor: "center", text(fill: ok)[*Graphene 有界流计数确定性零漏报*])

  unit(draw, (7.45, 4.92), (10.55, 6.36),
    align(center)[*$k = floor(W_"max" / T)$ 槽位*\ #tiny[仅替换等于 `spill` 之行 \ 达标行恒大于 `spill`]],
    bg: ok.lighten(88%), c: ok, w: 0.85pt)

  line((10.57, 5.64), (11.00, 5.64), stroke: 0.9pt + ok, mark: arrow(ok))

  unit(draw, (11.02, 4.92), (13.67, 6.36),
    align(center)[*溢出计 `spill`*\ #tiny[数学上界恒满足 \ $"spill" <= T - 1$]],
    bg: white, c: ok, w: 0.85pt)

  unit(draw, (7.45, 3.66), (13.67, 4.66),
    align(center)[#tiny[计数每跨越 $T$ 的整数倍即补刷邻行且不归零 \ 全秩仅约 41 KiB 存储（压缩逾 70 倍）且零漏报]],
    bg: white, c: ok, w: 0.75pt)

  // 下半部 0 .. 13.95 (y: 0 .. 3.15)
  rect((0, 0), (W, 3.15), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink)
  content((6.97, 2.82), anchor: "center", [*四类架构级可证明 RowHammer 防护范式的设计空间权衡*])

  let cw = 3.19
  let cg = 0.26
  let x0 = 0.20
  let archs = (
    (0, accent, accent.lighten(90%), [*PARA 概率补刷*],
      [片上零计数表状态 \ 关行按概率刷邻行 \ 低阈值刷新开销高 \ 难防长开低频攻击]),
    (1, ok, ok.lighten(90%), [*Graphene 计数*],
      [紧致流算法计数表 \ 数学证明零漏报率 \ 仅对高危行做补刷 \ 可按时长折算计数]),
    (2, gold, gold.lighten(90%), [*BlockHammer*],
      [双布隆过滤器识别 \ 调度层延迟高频行 \ 零额外补刷保公平 \ 融合导通时长度量]),
    (3, ink, white, [*RRS 随机行交换*],
      [达阈值随机远行换 \ 打断定点持续累积 \ 隐藏真实物理拓扑 \ 常配内核隔离页区]),
  )

  for (idx, col, bgc, ttl, body) in archs {
    let xl = x0 + idx * (cw + cg)
    unit(draw, (xl, 0.22), (xl + cw, 2.48),
      align(center)[#text(fill: col)[#ttl] \ #tiny(body)],
      bg: bgc, c: col, w: 0.85pt)
  }
})
