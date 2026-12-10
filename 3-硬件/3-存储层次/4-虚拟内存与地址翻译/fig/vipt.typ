// 虚拟索引、物理标记（VIPT）的一级缓存：用页内偏移取缓存组，同时用 TLB 翻译出物理页号作标记比较。
#import "common.typ": *
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  // 虚拟地址
  content((-0.2, 9.5), anchor: "east", [虚拟地址])
  rect((0, 9.0), (4.0, 10.0), stroke: 0.8pt + ink, fill: white)
  rect((4.0, 9.0), (7.6, 10.0), stroke: 1.6pt + accent, fill: accent.lighten(80%))
  rect((7.6, 9.0), (9.6, 10.0), stroke: 1.6pt + accent, fill: accent.lighten(80%))
  content((2.0, 9.5), [虚拟页号]); content((5.8, 9.5), [组索引]); content((8.6, 9.5), [块内偏移])
  content((6.8, 10.5), small[页内偏移（12 位），翻译前后不变])
  line((4.0, 10.25), (9.6, 10.25), stroke: 0.6pt + ink)
  // TLB
  unit(false, (0, 5.4), (4.0, 7.2), [*TLB*])
  wire(false, (2.0, 9.0), (2.0, 7.2))
  // 缓存阵列
  rect((5.0, 1.4), (9.6, 7.2), stroke: 1.6pt + accent, fill: accent.lighten(92%), radius: 0.12)
  for i in range(1, 5) { line((5.0, 1.4 + i * 1.16), (9.6, 1.4 + i * 1.16), stroke: 0.5pt + accent) }
  rect((5.0, 4.88), (9.6, 6.04), stroke: 0.5pt + accent, fill: accent.lighten(55%))
  line((7.0, 1.4), (7.0, 7.2), stroke: 0.5pt + accent)
  content((6.0, 6.46), small[标记]); content((8.3, 6.46), small[数据块])
  content((7.3, 0.9), small[缓存，每一行保存物理地址的标记])
  wire(true, (6.7, 9.0), (6.7, 5.46))
  content((6.8, 8.4), anchor: "west", tiny[同时进行])
  // 标记比较
  unit(true, (1.0, 2.0), (4.0, 3.6), [标记与物理页号\ 相等？])
  wire(false, (2.0, 5.4), (2.0, 3.6))
  content((2.1, 4.5), anchor: "west", tiny[物理页号])
  wire(true, (5.0, 5.46), (4.4, 5.46), (4.4, 2.8), (4.0, 2.8))
  wire(true, (2.5, 2.0), (2.5, 0.8))
  content((2.6, 1.4), anchor: "west", tiny[命中])
  wire(true, (8.3, 4.88), (8.3, 4.2), (11.0, 4.2))
  content((11.1, 4.2), anchor: "west", small[数据])
})
