// 9.1.7 RowHammer 高频开关对比 RowPress 字线长开时序波形及 Half-Double 半双步耦合机理图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  // 上半部左 0 .. 6.78 (y: 3.70 .. 7.05)
  rect((0, 3.70), (6.78, 7.05), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink)
  content((3.39, 6.72), anchor: "center", [*传统 RowHammer（高频开关字线主导）*])

  line((0.45, 5.18), (6.40, 5.18), stroke: 0.75pt + ink, mark: arrow(ink))
  content((6.38, 4.92), anchor: "east", tiny[时间 $t$（窄脉冲 $t_"ON" approx 35" ns"$）])
  content((0.45, 6.22), anchor: "west", tiny[攻击行字线电压 $V_"WL"$])

  let xcur = 0.65
  for i in range(11) {
    let xp = xcur + i * 0.48
    line((xp, 5.18), (xp, 5.96), (xp + 0.22, 5.96), (xp + 0.22, 5.18), stroke: 0.95pt + accent)
  }

  unit(draw, (0.28, 3.88), (6.50, 4.72),
    align(center)[#tiny[依赖数千至数万次密集 `ACT/PRE` 电压跳变耦合 \ 纯统计激活次数的计数器可观测到高 `ACT` 计数]],
    new: true, w: 0.8pt)

  // 上半部右 7.17 .. 13.95 (y: 3.70 .. 7.05)
  rect((7.17, 3.70), (W, 7.05), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink)
  content((10.56, 6.72), anchor: "center", text(fill: warn)[*RowPress（单次激活拉长字线导通）*])

  line((7.62, 5.18), (13.60, 5.18), stroke: 0.75pt + ink, mark: arrow(ink))
  content((13.58, 4.92), anchor: "east", tiny[时间 $t$（长导通 $t_"ON" >> t_"RAS,min"$）])
  content((7.62, 6.22), anchor: "west", tiny[攻击行字线电压 $V_"WL"$])

  rect((7.88, 5.18), (10.35, 5.96), fill: warn.lighten(82%), stroke: 1.0pt + warn)
  content((9.11, 5.57), anchor: "center", tiny(text(fill: warn)[*持续高电平诱导漏电*]))
  rect((10.82, 5.18), (13.30, 5.96), fill: warn.lighten(82%), stroke: 1.0pt + warn)
  content((12.06, 5.57), anchor: "center", tiny(text(fill: warn)[*开放页列读维持导通*]))

  unit(draw, (7.45, 3.88), (13.67, 4.72),
    align(center)[#tiny[翻位所需 `ACT` 总次数锐减一至两个数量级 \ 直接令忽视导通时长 $t_"ON"$ 的纯计数防护失灵]],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  // 下半部 0 .. 13.95 (y: 0 .. 3.40)
  rect((0, 0), (W, 3.40), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink)
  content((6.97, 3.08), anchor: "center", [*Half-Double 半双步距离 2 接力耦合与 TRRespass 多行诱饵协同*])

  unit(draw, (0.28, 1.48), (2.68, 2.74),
    align(center)[*核心攻击行 $R$*\ #tiny[高频主体敲击]],
    bg: warn.lighten(86%), c: warn, w: 0.9pt)

  line((2.70, 2.11), (3.26, 2.11), stroke: 0.95pt + warn, mark: arrow(warn))
  content((2.98, 2.40), anchor: "center", tiny(text(fill: warn)[耦合]))

  unit(draw, (3.28, 1.48), (5.88, 2.74),
    align(center)[*近邻行 $R+1$*\ #tiny[累积亚阈值扰动 \ 偶发补刷作接力]],
    bg: gold.lighten(86%), c: gold, w: 0.9pt)

  line((5.90, 2.11), (6.46, 2.11), stroke: 0.95pt + gold, mark: arrow(gold))
  content((6.18, 2.40), anchor: "center", tiny(text(fill: gold)[接力]))

  unit(draw, (6.48, 1.48), (8.88, 2.74),
    align(center)[*远邻行 $R+2$*\ #tiny[距离 2 发生翻位]],
    bg: warn.lighten(90%), c: warn, w: 0.9pt)

  unit(draw, (0.28, 0.24), (8.88, 1.24),
    align(center)[#tiny[单独敲击 $R$ 或极少量激活 $R+1$ 各自均不足以导致位翻转 \ 但芯片对 $R+1$ 的偶发补刷会将干扰接力传递至距离 2 的 $R+2$]],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (9.15, 0.24), (13.68, 2.74),
    align(center)[#text(fill: accent)[*TRRespass / Blacksmith*\ *多行非均匀协同敲击*]\
      #tiny[芯片内 TRR 仅十余个槽位 \ 同步编排超额诱饵攻击行 \ 或构造频域非均匀相位流 \ 在采样前挤出真实攻击行]],
    new: true, w: 0.85pt)
})
