// 第 6 步：两级缓存。L1 缺失时到 L2 查找，L2 也缺失才访问主存。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  unit(draw, (0, 0), (3.2, 2.2), [处理器])
  unit(draw, (6.2, 0), (9.4, 2.2), [L1 缓存\ #small[4 周期]])
  unit(draw, (12.4, 0), (15.6, 2.2), [L2 缓存\ #small[12 周期]], new: true)
  unit(draw, (18.6, 0), (21.8, 2.2), [主存\ #small[100 周期]])
  line((3.2, 1.1), (6.2, 1.1), stroke: 1pt + ink, mark: arrow(ink))
  line((9.4, 1.1), (12.4, 1.1), stroke: w, mark: arrow(accent))
  line((15.6, 1.1), (18.6, 1.1), stroke: w, mark: arrow(accent))
  content((10.9, 1.1), text(size: 6.5pt, fill: accent)[L1 缺失率 m₁], anchor: "south", padding: 0.1)
  content((17.1, 1.1), text(size: 6.5pt, fill: accent)[L2 缺失率 m₂], anchor: "south", padding: 0.1)
  content((10.9, -1.0), text(fill: accent)[平均访存时间 T = t₁ + m₁ (t₂ + m₂ t₃)], anchor: "north")
  content((10.9, -2.0), small[其中 t₃ 是主存的访问时间，m₁ 和 m₂ 是局部缺失率，m₂ 是到达 L2 的访问中在 L2 缺失的比例。], anchor: "north")
})
