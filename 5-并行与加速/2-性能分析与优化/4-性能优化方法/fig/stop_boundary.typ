#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.5
  let oy = 0.85
  let rx = 11.7
  let ty = 5.3

  rect((ox, oy), (7.4, 4.70), fill: okcol.lighten(94%), stroke: none)
  rect((7.4, oy), (11.3, 4.70), fill: bad.lighten(94%), stroke: none)

  line((ox, oy), (rx, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, ty), stroke: 0.85pt + ink, mark: arrow(ink))
  content(((ox + rx) / 2, 0.22), anchor: "center", small[代码侵入度与优化投入])
  content((0.72, (oy + ty) / 2), anchor: "center", small[幅度])

  line((ox, 4.70), (11.3, 4.70), stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"))
  content((4.3, 5.00), anchor: "center", tiny(text(fill: accent)[屋顶线物理上限]))

  bezier((1.7, 1.10), (7.4, 4.05), (3.1, 3.15), (5.3, 3.88), stroke: 1.3pt + accent)
  bezier((7.4, 4.05), (11.2, 4.42), (8.7, 4.22), (10.0, 4.36), stroke: 1.3pt + accent)
  content((4.4, 3.92), anchor: "south", tiny(text(fill: accent)[有效吞吐趋平]))

  bezier((1.7, 1.00), (7.4, 1.85), (4.0, 1.10), (6.0, 1.40), stroke: 1.3pt + bad)
  bezier((7.4, 1.85), (11.1, 4.50), (8.8, 2.55), (10.1, 3.65), stroke: 1.3pt + bad)
  content((9.3, 1.55), anchor: "center", tiny(text(fill: bad)[副作用陡升]))

  line((7.4, oy), (7.4, 4.90), stroke: (paint: okcol, thickness: 1.0pt, dash: "dashed"))
  circle((7.4, 4.05), radius: 0.11, fill: okcol, stroke: 0.8pt + white)
  content((7.4, 5.08), anchor: "center", tiny(text(fill: okcol)[止损点]))

  unit(draw, (12.1, 2.85), (17.5, 4.70),
    tiny(text(fill: okcol)[工程止损三重判据\ #micro[1. 满足目标并留安全裕度\ 2. 达物理上限七至八成\ 3. 热点全局占比已极低]]),
    bg: okcol.lighten(93%), c: okcol, w: 0.8pt)

  unit(draw, (12.1, 0.85), (17.5, 2.50),
    tiny(text(fill: bad)[越界过度优化代价\ #micro[内存工作集膨胀溢出缓存\ 攒批过深引发尾延迟抖动\ 内联汇编致可读性退化]]),
    bg: bad.lighten(94%), c: bad, w: 0.8pt)
})
