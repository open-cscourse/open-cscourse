// 一个达芬奇核上四条流水线的时间线：标量单元顺序发射，三条队列并行推进，队列之间靠事件同步衔接。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let lanes = ((4.35, [标量流水]), (3.35, [存储转换队列]), (2.35, [矩阵队列]), (1.35, [向量队列]))
  for (y, name) in lanes {
    line((2.5, y), (13.4, y), stroke: 0.5pt + luma(190))
    content((2.4, y + 0.22), anchor: "east", text(size: 5.5pt, name))
  }
  // 标量流水逐条发射指令
  for k in range(16) {
    rect((2.6 + k * 0.42, 4.35), (2.6 + k * 0.42 + 0.3, 4.7), fill: grey, stroke: 0.4pt + ink)
  }
  let blk(x0, x1, y, body) = {
    rect((x0, y), (x1, y + 0.45), radius: 0.06, fill: accent.lighten(85%), stroke: 0.8pt + accent)
    content(((x0 + x1) / 2, y + 0.225), text(size: 5.5pt, body))
  }
  blk(2.7, 5.2, 3.35, [搬入第 0 块])
  blk(6.0, 8.5, 3.35, [搬入第 1 块])
  blk(9.9, 11.6, 3.35, [搬出第 0 块])
  blk(5.5, 9.3, 2.35, [第 0 块的矩阵指令])
  blk(9.6, 13.4, 2.35, [第 1 块的矩阵指令])
  blk(9.3, 10.6, 1.35, [激活与池化])
  // 事件同步
  let sync(x0, y0, x1, y1, lab) = {
    line((x0, y0), (x1, y1), stroke: (dash: "dashed", paint: warn, thickness: 0.7pt), mark: arrow(warn))
    content(((x0 + x1) / 2, (y0 + y1) / 2 + 0.12), anchor: "south", text(size: 5pt, fill: warn, lab))
  }
  sync(5.2, 3.35, 5.5, 2.8, [等数据到位])
  sync(9.3, 2.35, 9.3, 1.8, [])
  content((9.2, 2.07), anchor: "east", text(size: 5pt, fill: warn)[等矩阵结果])
  sync(10.6, 1.35, 10.6, 0.95, [])
  line((10.6, 0.95), (9.9, 0.95), (9.9, 3.35), stroke: (dash: "dashed", paint: warn, thickness: 0.7pt), mark: arrow(warn))
  content((10.7, 0.95), anchor: "west", text(size: 5pt, fill: warn)[算完才搬得出去])
  line((2.5, 0.5), (13.4, 0.5), stroke: 0.8pt + ink, mark: arrow(ink))
  content((13.4, 0.3), anchor: "east", text(size: 5.5pt)[时间])
})
