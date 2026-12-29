#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 4.5), (17.0, 6.45), radius: 0.12, fill: panel, stroke: 0.75pt + bad.lighten(30%))
  boxnode(draw, (0.3, 4.72), (4.3, 6.23),
    [HTTP/1.1 持久连接\ 应用层队头阻塞],
    fillc: bad.lighten(92%), strokec: bad)
  boxnode(draw, (4.7, 4.82), (11.1, 6.13),
    small[流 0 大响应独占连接串行回传],
    fillc: bad.lighten(85%), strokec: bad)
  boxnode(draw, (11.3, 4.82), (13.9, 6.13),
    small[流 1 排队],
    fillc: white, strokec: bad)
  boxnode(draw, (14.1, 4.82), (16.7, 6.13),
    small[流 2 排队],
    fillc: white, strokec: bad)

  rect((0.0, 2.25), (17.0, 4.2), radius: 0.12, fill: panel, stroke: 0.75pt + accent.lighten(30%))
  boxnode(draw, (0.3, 2.47), (4.3, 3.98),
    [HTTP/2 二进制分帧\ 传输层队头阻塞],
    fillc: accent.lighten(90%), strokec: accent)
  boxnode(draw, (4.7, 2.57), (7.5, 3.88),
    small[流 0 帧丢包],
    fillc: bad.lighten(86%), strokec: bad)
  boxnode(draw, (7.7, 2.57), (10.6, 3.88),
    small[流 1 被扣留],
    fillc: white, strokec: bad)
  boxnode(draw, (10.8, 2.57), (13.7, 3.88),
    small[流 2 被扣留],
    fillc: white, strokec: bad)
  boxnode(draw, (13.9, 2.57), (16.7, 3.88),
    small[全流等重传],
    fillc: bad.lighten(92%), strokec: bad)

  rect((0.0, 0.0), (17.0, 1.95), radius: 0.12, fill: panel, stroke: 0.75pt + okcol.lighten(30%))
  boxnode(draw, (0.3, 0.22), (4.3, 1.73),
    [HTTP/3 基于 QUIC\ 按流独立隔离丢包],
    fillc: okcol.lighten(90%), strokec: okcol, sw: 0.9pt)
  boxnode(draw, (4.7, 1.03), (16.7, 1.76),
    small[流 0 丢包：仅流 0 独立等待重传补齐],
    fillc: bad.lighten(92%), strokec: bad)
  boxnode(draw, (4.7, 0.19), (16.7, 0.92),
    small[流 1 与流 2 完好到达：绕过流 0 即刻向上层交付],
    fillc: okcol.lighten(88%), strokec: okcol)
})
