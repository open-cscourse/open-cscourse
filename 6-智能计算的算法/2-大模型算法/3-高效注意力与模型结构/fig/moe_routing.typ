// 6.2.3 细粒度加常驻共享专家的稀疏 MoE 路由与无辅助损失动态偏置负载均衡图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00

  rect((0.0, 0.0), (W, 5.48), radius: 0.12, fill: white, stroke: 0.8pt + ink.lighten(35%))
  content((W / 2, 5.14), anchor: "center", small[*细粒度加常驻共享专家架构与无辅助损失动态偏置负载均衡闭环*])

  // 输入词元
  unit(draw, (0.24, 2.35), (1.60, 3.35), tiny[*输入向量* \ $u_t in RR^d$], bg: grey, w: 0.8pt)

  // 上通路 常驻共享专家
  unit(draw, (3.20, 3.88), (10.50, 4.74),
    tiny[*常驻共享专家组（$N_s$ 个专家确定性全激活）* \ 无需门控竞争，专职承载通用语法与跨领域高频共性知识],
    bg: gold.lighten(88%), c: gold, w: 0.8pt)
  line((0.92, 3.35), (0.92, 4.31), stroke: 0.75pt + gold)
  line((0.92, 4.31), (3.20, 4.31), stroke: 0.75pt + gold, mark: arrow(gold))

  // 中通路 路由器与无偏加权
  unit(draw, (1.96, 2.22), (4.72, 3.48),
    tiny[*路由器加偏置选路* \ 亲和度 $s_(i,t)$ \ $"Top-"K(s_(i,t) + b_i)$],
    new: true, w: 0.8pt)
  line((1.60, 2.85), (1.96, 2.85), stroke: 0.75pt + accent, mark: arrow(accent))

  // 细粒度专家池
  let ey_list = (3.12, 2.48, 1.84)
  for idx in range(3) {
    let ey = ey_list.at(idx)
    let active = idx != 1
    unit(draw, (5.10, ey), (8.02, ey + 0.52),
      tiny[#if active { [*细粒度专家 #(idx+1)（激活）*] } else { [细粒度专家 #(idx+1)（跳过）] }],
      bg: if active { accent.lighten(88%) } else { grey.lighten(55%) },
      c: if active { accent } else { ink.lighten(55%) },
      w: if active { 0.8pt } else { 0.55pt })
    if active {
      line((4.72, 2.85), (5.10, ey + 0.26), stroke: 0.7pt + accent, mark: arrow(accent))
    }
  }

  // 原始无偏门控加权
  unit(draw, (8.40, 2.15), (11.32, 3.52),
    tiny[*无偏门控归一化* \ $g_(i,t) = s_(i,t) / (sum_(j in cal(K)_t) s_(j,t))$ \ 偏置 $b_i$ 零前向干扰],
    new: true, w: 0.8pt)
  line((8.02, 3.38), (8.40, 3.02), stroke: 0.7pt + accent, mark: arrow(accent))
  line((8.02, 2.10), (8.40, 2.62), stroke: 0.7pt + accent, mark: arrow(accent))

  // 汇总残差输出
  unit(draw, (11.72, 2.38), (13.76, 3.58),
    tiny[*汇合残差输出* \ $u_t + y_s + y_r$],
    bg: grey, w: 0.8pt)
  line((10.50, 4.31), (12.74, 4.31), stroke: 0.75pt + gold)
  line((12.74, 4.31), (12.74, 3.58), stroke: 0.75pt + gold, mark: arrow(gold))
  line((11.32, 2.88), (11.72, 2.88), stroke: 0.75pt + accent, mark: arrow(accent))

  // 下方 动态偏置反馈回路
  unit(draw, (0.90, 0.28), (13.10, 1.42),
    tiny[*无辅助损失动态偏置更新闭环（消除路由坍塌且零梯度干扰）* \ 统计批次内各专家分配词元数 $c_i$，若 $c_i > overline(c)$ 则下调 $b_i <- b_i - gamma$，若 $c_i < overline(c)$ 则上调 $b_i <- b_i + gamma$],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)
  line((6.56, 1.84), (6.56, 1.42), stroke: (paint: warn, thickness: 0.7pt, dash: "dashed"), mark: arrow(warn))
  line((3.34, 1.42), (3.34, 2.22), stroke: 0.75pt + warn, mark: arrow(warn))
})
