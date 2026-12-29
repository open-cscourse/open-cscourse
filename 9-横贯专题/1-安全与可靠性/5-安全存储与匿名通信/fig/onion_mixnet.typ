// 三跳洋葱路由层层剥壳与全域被动时序关联攻击对比混淆网络 Mixnet
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.10 cm
  // 上半部 3.30..6.52 (低延迟三跳洋葱路由与全域时序关联软肋)
  rect((0, 3.30), (14.10, 6.52), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((7.05, 6.22), anchor: "center", [*低延迟三跳洋葱路由（Tor 定长 514 B 信元剥壳）与端到端时序关联软肋*])

  // 全域被动观察者横跨入口与出口
  unit(draw, (0.75, 5.26), (13.35, 5.88),
    tiny(text(fill: warn)[*全域被动流量观察者（同时窃听入口与出口链路的突发包到达时间指纹，秒级关联去匿名化 $r approx 0.99$）*]),
    bg: warn.lighten(90%), c: warn, w: 0.8pt)

  let nodes = (
    (0.25, 2.38, [*客户端*\ #tiny[封 3 层密钥\ $E_(K_1)(E_(K_2)(E_(K_3)))$]], accent.lighten(88%), accent),
    (3.15, 5.35, [*入口守卫*\ #tiny[剥外层 $K_1$\ 仅知客户端 IP]], white, ink),
    (6.15, 8.35, [*中间中继*\ #tiny[剥中层 $K_2$\ 不知源与目的]], white, ink),
    (9.15, 11.35, [*出口中继*\ #tiny[剥内层 $K_3$\ 仅知目标站点]], white, ink),
    (12.10, 13.85, [*目标服务*\ #tiny[收业务流\ 不知发起人]], ok.lighten(88%), ok),
  )

  for (x0, x1, txt, bgc, sc) in nodes {
    unit(draw, (x0, 3.50), (x1, 4.78), txt, bg: bgc, c: sc, w: 0.8pt)
  }

  let arrows_x = ((2.38, 3.15), (5.35, 6.15), (8.35, 9.15), (11.35, 12.10))
  for (xa, xb) in arrows_x {
    line((xa + 0.03, 4.14), (xb - 0.03, 4.14), stroke: 0.85pt + accent, mark: arrow(accent))
  }

  // 观察者监听入口链路与出口链路虚线
  line((2.76, 5.26), (2.76, 4.26), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((11.72, 5.26), (11.72, 4.26), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))

  // 下半部 0.00..3.08 (高延迟混淆网络 Chaum Mixnet 与不可能三角权衡)
  rect((0, 0), (14.10, 3.08), radius: 0.12, fill: accent.lighten(95%), stroke: 0.75pt + accent)
  content((7.05, 2.76), anchor: "center", text(fill: accent)[*高延迟混淆网络（Chaum Mixnet）与匿名通信不可能三角权衡*])

  unit(draw, (0.30, 0.45), (3.65, 2.38),
    align(center)[*发送端定速掩护流量*\
      #tiny[空闲期自动注入等长空包\
        （Dummy Cover Traffic）\
        抹平突发沉默时间特征]],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (4.35, 0.45), (8.85, 2.38),
    align(center)[*混淆节点批次洗牌与随机延迟*\
      #tiny[攒满整批信元后剥壳并密码学乱序重排\
        为每枚信元独立注入指数分布随机延迟\
        切断入包与出包时序相关性（$r -> 0$）]],
    bg: gold.lighten(88%), c: gold, w: 0.85pt)

  unit(draw, (9.55, 0.45), (13.80, 2.38),
    align(center)[*匿名、延迟与带宽不可能三角*\
      #tiny[Tor 保低延迟高带宽，弱抗全域观察\
        Mixnet 强抗全域观察，付秒级延迟\
        或数倍掩护流量带宽放大代价]],
    bg: ok.lighten(88%), c: ok, w: 0.85pt)

  line((3.65, 1.42), (4.35, 1.42), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.85, 1.42), (9.55, 1.42), stroke: 0.85pt + ok, mark: arrow(ok))
})
