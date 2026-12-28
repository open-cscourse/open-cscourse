// 4.2.2 流水线滑动窗口选择性重传与 RFC 6298 自适应 RTO 估算机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 流水线滑动窗口字节空间与 SACK 选择性补发 (0 .. 7.25)
  rect((0, 0.10), (7.25, 5.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.62, 5.55), anchor: "center", [*流水线滑动窗口与 SACK 选择性重传*])

  // 发送方字节流数组 (每格留足宽度与边距)
  content((3.62, 5.10), anchor: "center", tiny[发送方按字节编址序列号空间（有效窗口上限 `W`）])
  unit(draw, (0.22, 4.22), (1.92, 4.88), tiny[已确认字节\ `< snd_una`], bg: okcol.lighten(88%), c: okcol)
  unit(draw, (1.92, 4.22), (3.52, 4.88), tiny[在途丢失段\ `1000..1999`], bg: warn.lighten(88%), c: warn)
  unit(draw, (3.52, 4.22), (5.38, 4.88), tiny[乱序已达段\ `2000..3999`], new: true)
  unit(draw, (5.38, 4.22), (7.03, 4.88), tiny[窗内可发段\ `>= snd_nxt`], bg: white, c: accent)

  // 滑动窗口括弧
  line((1.92, 4.04), (1.92, 4.16), stroke: 0.8pt + accent)
  line((7.03, 4.04), (7.03, 4.16), stroke: 0.8pt + accent)
  line((1.92, 4.10), (7.03, 4.10), stroke: 0.8pt + accent)
  content((4.47, 3.88), anchor: "center", tiny(text(fill: accent)[发送滑动窗口 `[snd_una, snd_una + W)`]))

  // 时空报文交互示意
  let sx = 1.05
  let rx = 6.20
  line((sx, 3.35), (sx, 0.30), stroke: 1.0pt + ink)
  line((rx, 3.35), (rx, 0.30), stroke: 1.0pt + ink)
  content((sx, 3.54), anchor: "center", tiny[*发送端*])
  content((rx, 3.54), anchor: "center", tiny[*接收缓冲*])

  // Seg 1000 丢失
  line((sx, 3.22), (3.25, 2.94), stroke: 0.8pt + warn, mark: arrow(warn))
  content((3.38, 2.92), anchor: "west", tiny(text(fill: warn)[`seq=1000` 途中丢包]))

  // Seg 2000, 3000 连续流水线到达 (文字置于斜线上方干净空白处)
  line((sx, 2.74), (rx, 2.34), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.40, 2.78), anchor: "center", tiny[`seq=2000`])
  line((sx, 2.32), (rx, 1.92), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.40, 2.36), anchor: "center", tiny[`seq=3000`])

  // SACK 反馈
  line((rx, 1.78), (sx, 1.36), stroke: (paint: purple, thickness: 0.8pt, dash: "dashed"), mark: arrow(purple))
  content((3.62, 1.78), anchor: "center", tiny(text(fill: purple)[`ACK=1000, SACK=[2000,4000)`]))

  // 仅精准补发 1000..1999
  line((sx, 1.18), (rx, 0.82), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((3.62, 1.18), anchor: "center", tiny(text(fill: okcol)[*仅补发缺失段 `1000..1999`*]))
  line((rx, 0.70), (sx, 0.36), stroke: 0.8pt + okcol, mark: arrow(okcol))
  content((3.62, 0.38), anchor: "center", tiny(text(fill: okcol)[拼齐推进窗口回 `ACK=4000`]))

  // 右栏 RFC 6298 自适应 RTO 估算与 Karn 规则 (7.52 .. 14.18)
  rect((7.52, 0.10), (W, 5.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.85, 5.55), anchor: "center", [*自适应超时估算与 Karn 消歧规则*])

  unit(draw, (7.72, 4.08), (13.98, 5.20),
    tiny[仅采信*未重传*报文段纯净往返样本 $R$\
      均值 $"SRTT" <- (7/8)"SRTT" + (1/8)R$\
      偏差 $"RTTVAR" <- (3/4)"RTTVAR" + (1/4)|"SRTT" - R|$],
    new: true)

  line((10.85, 4.08), (10.85, 3.68), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.72, 2.66), (13.98, 3.66),
    tiny[*动态安全裕度重传超时阈值*\
      $"RTO" = "SRTT" + max(G, 4 times "RTTVAR")$\
      抖动加剧时 $4 times "RTTVAR"$ 自动撑开防误重传],
    bg: okcol.lighten(90%), c: okcol)

  // Karn 规则重传歧义对比框
  unit(draw, (7.72, 0.28), (13.98, 2.42),
    tiny[*Karn 规则化解重传确认时间歧义*\
      超时重传后收到的 `ACK`，无法区分归属首次发送\
      （真实长往返）抑或重传发送（虚假短往返）\
      *规则一* 禁用重传报文段样本更新 `SRTT` 与偏差\
      *规则二* 连续超时触发 `RTO` 指数退避翻倍],
    bg: warn.lighten(92%), c: warn)
})
