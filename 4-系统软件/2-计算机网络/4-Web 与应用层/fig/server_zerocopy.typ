#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 3.7), (17.0, 6.8), radius: 0.12, fill: panel, stroke: 0.75pt + bad.lighten(30%))
  content((8.5, 6.32), anchor: "center", small(text(fill: bad)[传统 read 加 write 通路：4 次特权级切换，2 次冗余 CPU 内存拷贝]))

  boxnode(draw, (0.4, 4.1), (3.1, 5.7), [磁盘文件], fillc: white, strokec: ink)
  boxnode(draw, (4.7, 4.1), (7.8, 5.7), [内核页缓存], fillc: accent.lighten(90%), strokec: accent)
  boxnode(draw, (9.6, 4.1), (12.8, 5.7), [用户态缓冲], fillc: bad.lighten(90%), strokec: bad)
  boxnode(draw, (14.4, 4.1), (16.6, 5.7), [网卡发包], fillc: white, strokec: ink)

  line((3.1, 4.9), (4.7, 4.9), stroke: 0.8pt + ink, mark: arrow(ink))
  content((3.9, 5.30), anchor: "center", small[DMA])

  line((7.8, 4.9), (9.6, 4.9), stroke: 0.85pt + bad, mark: arrow(bad))
  content((8.7, 5.30), anchor: "center", small(text(fill: bad)[CPU]))

  line((12.8, 4.9), (14.4, 4.9), stroke: 0.85pt + bad, mark: arrow(bad))
  content((13.6, 5.30), anchor: "center", small(text(fill: bad)[CPU]))

  rect((0.0, 0.0), (17.0, 3.1), radius: 0.12, fill: panel, stroke: 0.8pt + okcol)
  content((8.5, 2.62), anchor: "center", small(text(fill: okcol)[sendfile 加分散聚集 DMA 零拷贝通路：2 次特权级切换，0 次 CPU 拷贝]))

  boxnode(draw, (0.4, 0.4), (3.5, 2.0), [磁盘文件], fillc: white, strokec: ink)
  boxnode(draw, (5.7, 0.4), (11.1, 2.0),
    [内核页缓存（仅挂接页描述符）],
    fillc: accent.lighten(90%), strokec: accent, sw: 0.9pt)
  boxnode(draw, (13.3, 0.4), (16.6, 2.0),
    [网卡 SG-DMA],
    fillc: okcol.lighten(88%), strokec: okcol, sw: 0.9pt)

  line((3.5, 1.2), (5.7, 1.2), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.6, 1.60), anchor: "center", small[DMA 读入])

  line((11.1, 1.2), (13.3, 1.2), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((12.2, 1.60), anchor: "center", small(text(fill: okcol)[DMA 直读]))
})
