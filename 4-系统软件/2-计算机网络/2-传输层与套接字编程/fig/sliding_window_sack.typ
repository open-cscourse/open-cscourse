// 4.2.2 发送滑动窗口四区段划分、累积确认加 SACK 与快速重传。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.2, 7.3), radius: 0.16, fill: grey.lighten(62%), stroke: 0.75pt + ink.lighten(45%))
  content((8.6, 6.84), anchor: "center", [*按字节滑动窗口四区段与 SACK 选择性快速重传*])

  // 顶部四区段
  boxnode(draw, (0.5, 5.25), (4.4, 6.35),
    tiny[已确认释放区\ `< snd_una (0..999)`],
    bg: okcol.lighten(90%), c: okcol)
  boxnode(draw, (4.4, 5.25), (8.4, 6.35),
    tiny[在途丢失段\ `1000..1999`],
    bg: bad.lighten(90%), c: bad)
  boxnode(draw, (8.4, 5.25), (12.7, 6.35),
    tiny[在途乱序已达区\ `2000..4999` (SACK)],
    bg: accent.lighten(90%), c: accent)
  boxnode(draw, (12.7, 5.25), (16.7, 6.35),
    tiny[窗内待发区\ `>= snd_nxt`],
    bg: white, c: accent)

  // 滑动窗口范围标注
  line((4.4, 5.02), (4.4, 5.18), stroke: 0.9pt + accent)
  line((16.7, 5.02), (16.7, 5.18), stroke: 0.9pt + accent)
  line((4.4, 5.10), (16.7, 5.10), stroke: 0.9pt + accent)
  content((10.55, 4.78), anchor: "center", tiny(text(fill: accent)[发送滑动窗口 `[snd_una, snd_una + W)`]))

  // 下半部时空交互
  let sx = 2.6
  let rx = 11.4
  line((sx, 4.20), (sx, 0.40), stroke: 1.0pt + ink)
  line((rx, 4.20), (rx, 0.40), stroke: 1.0pt + ink)
  content((sx, 4.44), anchor: "center", small[*发送端*])
  content((rx, 4.44), anchor: "center", small[*接收端*])

  // 1000 丢包
  line((sx, 4.00), (6.4, 3.65), stroke: 0.85pt + bad, mark: arrow(bad))
  content((6.6, 3.65), anchor: "west", tiny(text(fill: bad)[`seq=1000` 丢包]))

  // 2000, 3000, 4000 连续到达
  line((sx, 3.45), (rx, 2.95), stroke: 0.8pt + accent, mark: arrow(accent))
  content((7.0, 3.48), anchor: "center", tiny[`seq=2000..4999` 连续抵达])

  // 接收端乱序缓存说明框
  boxnode(draw, (12.0, 2.35), (16.7, 3.75),
    tiny[乱序缓存暂存 `2000..4999`\ 连续三次重复确认触发\ 发送端快速重传],
    bg: purple.lighten(92%), c: purple)

  // SACK 回传
  line((rx, 2.60), (sx, 2.05), stroke: (paint: purple, thickness: 0.85pt, dash: "dashed"), mark: arrow(purple))
  content((7.0, 2.60), anchor: "center", tiny(text(fill: purple)[`ACK=1000, SACK=[2000,5000)`]))

  // 快速重传缺失段
  line((sx, 1.75), (rx, 1.25), stroke: 0.95pt + okcol, mark: arrow(okcol))
  content((7.0, 1.75), anchor: "center", tiny(text(fill: okcol)[*仅快速重传缺失段 `1000..1999`*]))

  // 累积确认推进
  line((rx, 1.05), (sx, 0.55), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((7.0, 0.55), anchor: "center", tiny(text(fill: okcol)[拼齐连续前缀，回 `ACK=5000` 推进窗口]))
})
