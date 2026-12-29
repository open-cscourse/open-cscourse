#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (5.6, 7.2), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((2.8, 6.7), anchor: "center", [位置透明假象])

  boxnode(draw, (0.4, 4.9), (5.2, 6.1), small[1-2 可靠零延迟\ 纳秒内存寻址], bg: white, c: muted)
  boxnode(draw, (0.4, 3.4), (5.2, 4.6), small[3/8 无限带宽且同质\ 原生指针直传], bg: white, c: muted)
  boxnode(draw, (0.4, 1.9), (5.2, 3.1), small[5-7 拓扑固定零开销\ 单一管理域], bg: white, c: muted)
  boxnode(draw, (0.4, 0.4), (5.2, 1.6), small[4 封闭受信内存\ 免认证加密], bg: white, c: muted)

  line((5.6, 5.5), (7.3, 5.5), stroke: 0.85pt + bad, mark: arrow(bad))
  line((5.6, 4.0), (7.3, 4.0), stroke: 0.85pt + bad, mark: arrow(bad))
  line((5.6, 2.5), (7.3, 2.5), stroke: 0.85pt + bad, mark: arrow(bad))
  line((5.6, 1.0), (7.3, 1.0), stroke: 0.85pt + bad, mark: arrow(bad))
  content((6.45, 6.65), anchor: "center", small(text(fill: bad)[八大谬误]))

  rect((7.3, 0), (17.6, 7.2), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((12.45, 6.7), anchor: "center", [分布式物理现实与代价])

  boxnode(draw, (7.7, 4.9), (17.2, 6.1),
    small[随时丢包分区，往返慢 4-6 个量级（0.2-130 ms）],
    bg: bad.lighten(92%), c: bad)
  boxnode(draw, (7.7, 3.4), (17.2, 4.6),
    small[带宽有限且字节序异构，须序列化为线上字节流],
    bg: accent.lighten(92%), c: accent)
  boxnode(draw, (7.7, 1.9), (17.2, 3.1),
    small[节点动态漂移，分帧编解码消耗 CPU 与网卡],
    bg: accent.lighten(92%), c: accent)
  boxnode(draw, (7.7, 0.4), (17.2, 1.6),
    small[公网与内网可被截获，须双向认证与传输加密],
    bg: okcol.lighten(91%), c: okcol)
})
