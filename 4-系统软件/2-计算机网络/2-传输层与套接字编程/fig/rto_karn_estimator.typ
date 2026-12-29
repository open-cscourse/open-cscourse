// 4.2.2 RFC 6298 自适应往返超时估算与 Karn 重传时间消歧。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左区：重传确认时间歧义与 Karn 规则 (0 .. 8.3)
  rect((0, 0), (8.3, 6.6), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((4.15, 6.14), anchor: "center", [*重传确认时间歧义与 Karn 规则*])

  let sx = 2.0
  let rx = 6.6
  line((sx, 5.45), (sx, 2.15), stroke: 1.0pt + ink)
  line((rx, 5.45), (rx, 2.15), stroke: 1.0pt + ink)
  content((sx, 5.68), anchor: "center", tiny[*发送端*])
  content((rx, 5.68), anchor: "center", tiny[*接收端*])

  line((sx, 5.20), (rx, 3.60), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))
  content((1.75, 5.20), anchor: "east", tiny[$t_0$ 首传])

  line((sx, 3.90), (rx, 3.25), stroke: 0.85pt + bad, mark: arrow(bad))
  content((1.75, 3.90), anchor: "east", tiny(text(fill: bad)[$t_1$ 重传]))

  line((rx, 3.05), (sx, 2.40), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((1.75, 2.40), anchor: "east", tiny[$t_2$ 收 `ACK`])
  content((4.55, 2.32), anchor: "center", tiny[同序号 `ACK` 归属难辨])

  boxnode(draw, (0.35, 0.35), (7.95, 1.85),
    tiny[规则一 拒采重传段样本更新均值与偏差\ 规则二 连续超时将 `RTO` 指数退避翻倍],
    bg: bad.lighten(92%), c: bad)

  // 右区：RFC 6298 平滑估算闭环 (8.7 .. 17.2)
  rect((8.7, 0), (17.2, 6.6), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((12.95, 6.14), anchor: "center", [*RFC 6298 自适应超时估算*])

  boxnode(draw, (9.1, 4.65), (16.8, 5.65),
    tiny[仅采信未重传报文段的纯净往返样本 $R$],
    bg: white, c: accent)

  line((12.95, 4.65), (12.95, 4.10), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (9.1, 2.40), (16.8, 4.05),
    tiny[平滑均值 $"SRTT" <- (7/8)"SRTT" + (1/8)R$\ 波动偏差 $"RTTVAR" <- (3/4)"RTTVAR" + (1/4)|"SRTT" - R|$],
    bg: accent.lighten(90%), c: accent)

  line((12.95, 2.40), (12.95, 1.85), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (9.1, 0.35), (16.8, 1.85),
    tiny[超时阈值 $"RTO" = "SRTT" + max(G, 4 times "RTTVAR")$\ 链路抖动增大时自动放宽四倍偏差裕度],
    bg: okcol.lighten(90%), c: okcol)
})
