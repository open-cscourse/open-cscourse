// 6.2.3 细粒度加常驻共享专家架构与无辅助损失动态偏置负载均衡闭环图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 输入
  bnode(draw, (0.20, 2.75), (2.65, 4.25), [输入隐向量 \ $u_t in RR^d$], fill: slate-f, stroke-c: slate-s)

  // 上通路：常驻共享专家组
  bnode(draw, (3.55, 5.25), (14.65, 6.35),
    [常驻共享专家组（全词元确定性激活，承载高频共性知识）],
    fill: green-f, stroke-c: green-s)
  line((1.42, 4.25), (1.42, 5.80), stroke: 0.75pt + green-s)
  line((1.42, 5.80), (3.55, 5.80), stroke: 0.75pt + green-s, mark: arr(green-s))

  // 中通路：加偏置选路与细粒度专家池
  bnode(draw, (3.35, 2.55), (7.15, 4.45),
    [加偏置选路排序 \ $"Top-"K(s_(i,t) + b_i)$],
    fill: blue-f, stroke-c: blue-s)
  line((2.65, 3.50), (3.35, 3.50), stroke: 0.75pt + blue-s, mark: arr(blue-s))

  let eys = (3.95, 2.98, 2.01)
  for idx in range(3) {
    let ey = eys.at(idx)
    let act = (idx != 1)
    bnode(draw, (7.80, ey), (10.90, ey + 0.80),
      [细粒度专家 #(idx + 1)],
      fill: if act { blue-f } else { slate-f },
      stroke-c: if act { blue-s } else { slate-s.lighten(45%) })
    if act {
      line((7.15, 3.50), (7.80, ey + 0.40), stroke: 0.7pt + blue-s, mark: arr(blue-s))
    }
  }

  // 无偏门控加权
  bnode(draw, (11.55, 2.55), (14.75, 4.45),
    [无偏亲和度加权 \ $g_(i,t) = s_(i,t) / sum s_(j,t)$],
    fill: green-f, stroke-c: green-s)
  line((10.90, 4.35), (11.55, 3.80), stroke: 0.7pt + green-s, mark: arr(green-s))
  line((10.90, 2.41), (11.55, 3.20), stroke: 0.7pt + green-s, mark: arr(green-s))

  // 残差汇总输出
  bnode(draw, (15.35, 2.75), (17.55, 4.25), [残差汇总 \ $y_t in RR^d$], fill: slate-f, stroke-c: slate-s)
  line((14.65, 5.80), (16.45, 5.80), stroke: 0.75pt + green-s)
  line((16.45, 5.80), (16.45, 4.25), stroke: 0.75pt + green-s, mark: arr(green-s))
  line((14.75, 3.50), (15.35, 3.50), stroke: 0.75pt + green-s, mark: arr(green-s))

  // 下通路：无辅助损失动态偏置更新闭环
  bnode(draw, (3.35, 0.30), (14.75, 1.42),
    [批次负载计数闭环微调偏置 $b_i <- b_i minus.plus gamma$（不参与反向梯度传播）],
    fill: orange-f, stroke-c: orange-s)
  line((9.35, 2.01), (9.35, 1.42), stroke: (paint: orange-s, thickness: 0.75pt, dash: "dashed"), mark: arr(orange-s))
  line((5.25, 1.42), (5.25, 2.55), stroke: 0.75pt + orange-s, mark: arr(orange-s))
})
