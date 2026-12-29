#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((4.25, 6.85), anchor: "center", [叶脊 1:1 全对分拓扑与 ECMP 碰撞])

  for (i, lbl, hot) in ((0, [脊 S1\ 200G 拥塞], true), (1, [脊 S2\ 空闲轻载], false), (2, [脊 S3\ 空闲轻载], false)) {
    let x0 = i * 3.0
    node(draw, (x0, 4.75), (x0 + 2.5, 6.25), lbl,
      fill-c: if hot { bad.lighten(90%) } else { white },
      stroke-c: if hot { bad } else { accent })
  }

  for (i, lbl) in ((0, [机顶叶 L1\ 发双大象流]), (1, [机顶叶 L2\ 全交叉上联]), (2, [机顶叶 L3\ 收双大象流])) {
    let x0 = i * 3.0
    node(draw, (x0, 1.75), (x0 + 2.5, 3.25), lbl,
      fill-c: accent.lighten(90%), stroke-c: accent)
  }

  for i in range(3) {
    for j in range(3) {
      let sx = i * 3.0 + 1.25
      let lx = j * 3.0 + 1.25
      let hot = (i == 0 and (j == 0 or j == 2))
      line((lx, 3.28), (sx, 4.72),
        stroke: if hot { 1.35pt + bad } else { 0.65pt + muted })
    }
  }

  node(draw, (0.0, 0.0), (8.5, 1.25),
    [五元组静态哈希同落 S1 致吞吐减半],
    fill-c: white, stroke-c: ink)

  line((8.85, 0.0), (8.85, 7.1), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))

  content((13.6, 6.85), anchor: "center", [多对一同步扇入微突发（Incast）])

  for (i, yv, lbl) in ((0, 5.15, [源节点 1]), (1, 3.65, [源节点 2]), (2, 2.15, [源节点 N])) {
    node(draw, (9.2, yv), (11.5, yv + 1.10), lbl, fill-c: white, stroke-c: ink)
    line((11.55, yv + 0.55), (12.15, 4.20), stroke: 0.85pt + bad, mark: arrow(bad))
  }

  node(draw, (12.2, 2.15), (15.4, 6.25),
    [叶交换机\ 片上浅缓冲\ 瞬时满溢\ 批量丢包],
    fill-c: bad.lighten(90%), stroke-c: bad)

  line((15.45, 4.20), (15.95, 4.20), stroke: 0.9pt + accent, mark: arrow(accent))

  node(draw, (16.0, 3.10), (18.2, 5.30),
    [聚合端\ 同步等齐],
    fill-c: accent.lighten(90%), stroke-c: accent)

  node(draw, (9.2, 0.0), (18.2, 1.60),
    [并发回包微秒内打满浅 SRAM 缓冲\ 整窗丢失跌入毫秒级重传超时崩溃],
    fill-c: bad.lighten(92%), stroke-c: bad)
})
