// 泛基因组有向无环变异图（DAG）消除单一线性参考偏见及其图访存局部性挑战
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.75), (17.6, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((8.8, 7.82), anchor: "center", text(fill: redc)[单一线性参考（GRCh38）引发的参考偏见])

  boxnode(draw, (0.5, 6.35), (4.5, 7.3), tiny[左翼 10 bp\ ACGTGCTAGC], bg: white, c: slate)
  line((4.5, 6.825), (5.3, 6.825), stroke: 0.85pt + slate, mark: arrow(slate))
  boxnode(draw, (5.3, 6.35), (7.3, 7.3), tiny[参考\ A], bg: white, c: slate)
  line((7.3, 6.825), (8.1, 6.825), stroke: 0.85pt + slate, mark: arrow(slate))
  boxnode(draw, (8.1, 6.35), (12.1, 7.3), tiny[右翼 10 bp\ ATCGATCGAT], bg: white, c: slate)

  boxnode(draw, (12.6, 5.15), (17.1, 7.3),
    tiny(text(fill: redc)[8 bp 插入读段\ 遭 7 bp 空位重罚\ 得分跌至 21 分\ 易遭丢弃]),
    bg: red_bg, c: redc)

  boxnode(draw, (0.5, 5.15), (12.1, 6.05),
    tiny(text(fill: orange)[28 bp 读段：ACGTGCTAGC + ATTGCCGA（插入）+ ATCGATCGAT]),
    bg: orange_bg, c: orange)

  rect((0, 0.0), (17.6, 4.35), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.8, 3.98), anchor: "center", text(fill: green)[泛基因组有向无环变异图（DAG）无偏拓扑比对])

  boxnode(draw, (0.5, 1.95), (3.9, 3.0), tiny[节点 0（左翼）\ ACGTGCTAGC], bg: blue_bg, c: blue)

  line((3.9, 2.75), (4.8, 3.15), stroke: 0.85pt + slate, mark: arrow(slate))
  boxnode(draw, (4.8, 2.75), (8.4, 3.55), tiny[节点 1（参考）A], bg: white, c: slate)
  line((8.4, 3.15), (9.3, 2.75), stroke: 0.85pt + slate, mark: arrow(slate))

  line((3.9, 2.2), (4.8, 1.75), stroke: 1.0pt + green, mark: arrow(green))
  boxnode(draw, (4.8, 1.35), (8.4, 2.25), tiny(text(fill: green)[节点 2（多态插入）\ ATTGCCGA]), bg: green_bg, c: green)
  line((8.4, 1.75), (9.3, 2.2), stroke: 1.0pt + green, mark: arrow(green))

  boxnode(draw, (9.3, 1.95), (12.5, 3.0), tiny[节点 3（右翼）\ ATCGATCGAT], bg: blue_bg, c: blue)

  boxnode(draw, (12.9, 1.35), (17.1, 3.55),
    tiny(text(fill: green)[沿 0-2-3 匹配\ 拓扑 DP 取全部入边\ 前驱 $"Pred"(c)$ 极值\ 满分 56 分]),
    bg: green_bg, c: green)

  boxnode(draw, (0.5, 0.3), (17.1, 1.05),
    tiny(text(fill: orange)[微结构代价：图分叉使前驱 $"Pred"(c)$ 非连续，引发稀疏图指针追逐与向量化退化]),
    bg: orange_bg, c: orange)
})
