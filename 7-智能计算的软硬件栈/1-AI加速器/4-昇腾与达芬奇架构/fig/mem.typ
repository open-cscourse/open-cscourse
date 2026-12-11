// 两台机器的片上存储层次，以及达芬奇一侧各级带宽相对运算单元的比值。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.3, 6.5), strong(small[本书这台机器]))
  unit(draw, (0.2, 0.5), (4.4, 1.1), small[片外主存])
  unit(draw, (0.2, 2.9), (1.5, 3.5), text(size: 5.5pt)[输入便笺])
  unit(draw, (1.65, 2.9), (2.95, 3.5), text(size: 5.5pt)[权重便笺])
  unit(draw, (3.1, 2.9), (4.4, 3.5), text(size: 5.5pt)[输出便笺])
  unit(draw, (0.2, 5.3), (4.4, 5.9), small[脉动阵列与向量单元])
  line((2.3, 1.1), (2.3, 2.9), stroke: 0.8pt + ink, mark: (start: ">", end: ">", fill: ink, scale: 0.6))
  content((2.4, 2.0), anchor: "west", text(size: 5.5pt)[每拍 16 字节])
  line((2.3, 3.5), (2.3, 5.3), stroke: 0.8pt + ink, mark: (start: ">", end: ">", fill: ink, scale: 0.6))
  content((2.4, 4.4), anchor: "west", text(size: 5.5pt)[每块每拍 64 字节])
  content((2.3, 6.1), text(size: 5.5pt)[两级，相差 4 倍])
  // 右：达芬奇一侧的四级存储
  content((10.0, 6.5), strong(small[昇腾 910 上的一个达芬奇核]))
  unit(draw, (6.9, 0.5), (13.4, 1.1), small[HBM，32 GB，1.2 TB/s], new: true)
  unit(draw, (6.9, 1.7), (13.4, 2.3), small[L2 片上缓冲，32 MB], new: true)
  unit(draw, (6.9, 2.9), (10.0, 3.5), small[L1 缓冲，1 MB], new: true)
  unit(draw, (6.9, 4.1), (8.4, 4.7), text(size: 5.5pt)[L0A 64 KB], new: true)
  unit(draw, (8.55, 4.1), (10.0, 4.7), text(size: 5.5pt)[L0B 64 KB], new: true)
  unit(draw, (6.9, 5.3), (10.0, 5.9), small[16³ Cube], new: true)
  unit(draw, (10.6, 5.3), (13.4, 5.9), small[L0C 256 KB], new: true)
  unit(draw, (10.6, 4.1), (13.4, 4.7), small[统一缓冲 256 KB], new: true)
  unit(draw, (10.6, 2.9), (13.4, 3.5), small[8×16 向量单元], new: true)
  line((8.45, 1.1), (8.45, 1.7), stroke: 0.8pt + accent, mark: (start: ">", end: ">", fill: accent, scale: 0.6))
  line((8.45, 2.3), (8.45, 2.9), stroke: 0.8pt + accent, mark: (start: ">", end: ">", fill: accent, scale: 0.6))
  line((7.6, 3.5), (7.6, 4.1), stroke: 1.4pt + accent, mark: arrow(accent))
  content((7.5, 3.8), anchor: "east", text(size: 5pt)[每拍 8192 位])
  line((9.3, 3.5), (9.3, 4.1), stroke: 0.5pt + accent, mark: arrow(accent))
  content((9.4, 3.8), anchor: "west", text(size: 5pt)[每拍 2048 位])
  line((8.45, 4.7), (8.45, 5.3), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.0, 5.6), (10.6, 5.6), stroke: 0.8pt + accent, mark: arrow(accent))
  line((12.0, 5.3), (12.0, 4.7), stroke: 0.8pt + accent, mark: arrow(accent))
  line((12.0, 4.1), (12.0, 3.5), stroke: 0.8pt + accent, mark: (start: ">", end: ">", fill: accent, scale: 0.6))
  line((10.6, 4.4), (10.3, 4.4), (10.3, 2.3), stroke: 0.8pt + accent, mark: arrow(accent))
  content((10.42, 2.75), anchor: "west", text(size: 5pt)[出核的数据都经统一缓冲])
  for (y, lab) in ((0.8, [1/2000]), (2.0, [1/100]), (3.2, [1/10]), (4.4, [1]), (5.6, [1])) {
    content((6.75, y), anchor: "east", text(size: 5.5pt, lab))
  }
  content((6.75, 6.1), anchor: "east", text(size: 5.5pt)[带宽比值])
})
