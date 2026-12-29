// 大词表全量对数几率实例化对比分块流式在线交叉熵与反向轻量重算。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：朴素全词表实例化
  content((4.15, 7.45), anchor: "center", text(fill: org_s)[朴素全词表实例化（峰值逾 15.6 GiB）])
  box_node(draw, (0.25, 5.45), (8.05, 6.95),
    small[隐状态 $H$ ($32768 times 4096$)\ 乘全词表权重 $W^top$ ($V = 128256$)], tone: "orange", bg: white)
  line((4.15, 5.45), (4.15, 4.75), stroke: 0.85pt + org_s, mark: arrow(org_s))
  box_node(draw, (0.25, 2.55), (8.05, 4.72),
    small[HBM 落地全量对数几率 $Z$ ($15.66$ GiB)\ 反向缓存概率矩阵 $P$ 再占 $15.66$ GiB], tone: "orange")
  line((4.15, 2.55), (4.15, 1.85), stroke: 0.85pt + org_s, mark: arrow(org_s))
  box_node(draw, (0.25, 0.25), (8.05, 1.82),
    small[巨量中间张量冲刷 HBM，极易触发显存溢出], tone: "orange", bg: white)

  // 右栏：词表分块流式在线交叉熵
  content((13.40, 7.45), anchor: "center", text(fill: blue_s)[词表分块流式交叉熵（兆字节缓冲）])
  box_node(draw, (9.25, 5.45), (17.55, 6.95),
    small[词表维切片 $B_V = 4096$，流式加载子块 $W_c$], tone: "blue", bg: white)
  line((13.40, 5.45), (13.40, 4.75), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (9.25, 2.55), (17.55, 4.72),
    small[片上求局部 $Z_c$ 并更新上界 $m'$\ 按 $exp(m - m')$ 重缩放分母 $d'$ 与梯度和], tone: "blue")
  line((13.40, 2.55), (13.40, 1.85), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (9.25, 0.25), (17.55, 1.82),
    small[局部块用毕即弃，反向片上轻量重算省带宽], tone: "green")
})
