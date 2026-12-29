// 6.1.5 工业推荐高基数稀疏嵌入查表与双塔召回、特征交叉精排架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let W = 17.5

  // 左半幅 高基数稀疏嵌入表随机查表 (0 .. 7.90)
  rect((0, 0.15), (7.90, 7.65), radius: 0.14, fill: white, stroke: 0.8pt + bad)
  content((3.95, 7.20), anchor: "center", small(text(fill: bad)[*高基数稀疏类别嵌入查表*]))

  box-node(draw, (0.38, 5.65), (3.75, 6.48), tiny[用户 `user_id`], bg: grey.lighten(38%))
  box-node(draw, (4.15, 5.65), (7.52, 6.48), tiny[物品 `item_id`], bg: grey.lighten(38%))

  box-node(draw, (0.38, 2.65), (3.75, 4.95),
    align(center)[#tiny[*用户嵌入表 $E_u$*]\ #v(2pt)
      #tiny[亿级行 $V_u times d$]\
      #tiny[随机按行读取]],
    bg: bad.lighten(92%), c: bad, w: 0.85pt)

  box-node(draw, (4.15, 2.65), (7.52, 4.95),
    align(center)[#tiny[*物品嵌入表 $E_i$*]\ #v(2pt)
      #tiny[千万行 $V_i times d$]\
      #tiny[百吉字节容量]],
    bg: bad.lighten(92%), c: bad, w: 0.85pt)

  line((2.06, 5.65), (2.06, 4.95), stroke: 0.85pt + bad, mark: arrow(bad))
  line((5.84, 5.65), (5.84, 4.95), stroke: 0.85pt + bad, mark: arrow(bad))

  box-node(draw, (0.38, 0.38), (7.52, 2.00),
    align(center)[#tiny[查表算术强度低且跨行跳转\
      受限于容量与随机带宽]],
    bg: bad.lighten(94%), c: bad, w: 0.75pt)

  // 右半幅 双塔粗筛召回与特征交叉精排两级流水 (8.35 .. 17.50)
  rect((8.35, 0.15), (W, 7.65), radius: 0.14, fill: white, stroke: 0.85pt + accent)
  content((12.92, 7.20), anchor: "center", small(text(fill: accent)[*双塔召回与特征交叉精排*]))

  // 阶段一 双塔召回
  box-node(draw, (8.72, 5.35), (10.65, 6.45), tiny[用户塔\ $e_u$], hi: true)
  box-node(draw, (10.90, 5.35), (12.92, 6.45), tiny[物品塔 $e_i$\ 离线索引], hi: true)
  box-node(draw, (8.72, 3.45), (12.92, 4.65),
    align(center)[#tiny[*内积召回* $chevron.l e_u, e_i chevron.r$]\ #tiny[ANN 毫秒检索]],
    bg: okc.lighten(90%), c: okc, w: 0.85pt)
  line((9.68, 5.35), (10.25, 4.65), stroke: 0.8pt + okc, mark: arrow(okc))
  line((11.91, 5.35), (11.35, 4.65), stroke: 0.8pt + okc, mark: arrow(okc))

  // 阶段二 特征交叉精排
  box-node(draw, (13.48, 5.35), (17.15, 6.45),
    align(center)[#tiny[*二阶点积交叉*]\ #tiny[DLRM / DeepFM]],
    hi: true, w: 0.85pt)
  box-node(draw, (13.48, 3.45), (17.15, 4.65),
    align(center)[#tiny[*顶层 MLP 精排*]\ #tiny[点击率 $hat(y)_(u, i)$]],
    bg: okc.lighten(90%), c: okc, w: 0.85pt)
  line((15.32, 5.35), (15.32, 4.65), stroke: 0.85pt + okc, mark: arrow(okc))
  line((12.92, 4.05), (13.48, 4.05), stroke: 0.9pt + accent, mark: arrow(accent))

  box-node(draw, (8.72, 0.38), (17.15, 2.00),
    align(center)[#tiny[双塔离线索引支撑千万库召回\
      成对点积交叉提升候选精排精度]],
    hi: true, w: 0.75pt)
})
