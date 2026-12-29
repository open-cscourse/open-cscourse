// 5.2.1 右偏长尾分布与扇出分布式服务下的 P99 尾延迟放大效应。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：单节点右偏长尾分布 (x in 0.4..7.8)
  let ox = 0.6
  let oy = 1.2
  let pw = 7.0
  let ph = 4.6

  content((ox + pw / 2, 6.45), anchor: "center", small[单节点右偏延迟分布])
  line((ox, oy), (ox + pw, oy), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph), stroke: 0.8pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.55), anchor: "center", tiny[单机响应耗时（ms）])
  content((ox + 0.15, oy + ph + 0.15), anchor: "west", tiny[请求密度])

  // 绘制右偏对数正态风格曲线与 P99 阴影尾部
  let pts = ()
  for i in range(0, 68) {
    let x = i * 0.1
    let t = x + 0.15
    let y = 3.9 * calc.exp(-calc.pow(calc.ln(t / 1.1), 2) / 0.72) / calc.sqrt(t)
    pts.push((ox + x, oy + calc.min(y, 4.1)))
  }

  // 尾部 > P99 阴影区域 (x >= 5.2)
  let tail_pts = ((ox + 5.2, oy),)
  for i in range(52, 68) {
    let x = i * 0.1
    let t = x + 0.15
    let y = 3.9 * calc.exp(-calc.pow(calc.ln(t / 1.1), 2) / 0.72) / calc.sqrt(t)
    tail_pts.push((ox + x, oy + calc.min(y, 4.1)))
  }
  tail_pts.push((ox + 6.7, oy))
  line(..tail_pts, close: true, fill: bad.lighten(80%), stroke: none)
  line(..pts, stroke: 1.2pt + accent)

  // P50、均值、P99 标线
  line((ox + 1.2, oy), (ox + 1.2, oy + 3.7), stroke: (paint: okcol, thickness: 0.75pt, dash: "dashed"))
  content((ox + 1.2, oy - 0.3), anchor: "center", tiny(text(fill: okcol)[P50]))

  line((ox + 2.2, oy), (ox + 2.2, oy + 3.1), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))
  content((ox + 2.35, oy + 3.3), anchor: "west", tiny(text(fill: accent)[均值 2 ms]))

  line((ox + 5.2, oy), (ox + 5.2, oy + 1.4), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"))
  content((ox + 5.2, oy + 1.75), anchor: "center", tiny(text(fill: bad)[P99 = 10 ms \ 尾部 1%]))

  // 右侧：百路并行扇出放大 (x in 8.4..17.8)
  content((13.1, 6.45), anchor: "center", small[百路扇出同步等待（$m = 100$）])

  boxnode(draw, (8.4, 3.4), (10.4, 4.8), [前端 \ 网关], bg: accent.lighten(90%), c: accent)

  boxnode(draw, (11.2, 5.0), (14.9, 5.95), [#tiny[节点 1（1.4 ms）]], bg: white, c: okcol)
  boxnode(draw, (11.2, 3.85), (14.9, 4.8), [#tiny[节点 2（1.9 ms）]], bg: white, c: okcol)
  content((13.05, 3.42), anchor: "center", tiny[$dots.v$])
  boxnode(draw, (11.2, 2.05), (14.9, 3.05), [#tiny(text(fill: bad)[慢节点 k（> 10 ms）])], bg: bad.lighten(90%), c: bad)

  boxnode(draw, (15.7, 3.2), (17.8, 5.0), [聚合 \ 屏障], bg: gold.lighten(90%), c: gold)

  for ty in (5.47, 4.32, 2.55) {
    line((10.4, 4.1), (11.2, ty), stroke: 0.7pt + ink, mark: arrow(ink))
    line((14.9, ty), (15.7, 4.1), stroke: 0.7pt + (if ty < 3.0 { bad } else { ink }), mark: arrow(if ty < 3.0 { bad } else { ink }))
  }

  boxnode(draw, (8.4, 0.35), (17.8, 1.75),
    [#tiny[全在 10 ms 内返回概率 $0.99^100 approx 36.6%$ \
     #text(fill: bad)[高达 $63.4%$ 的用户请求突破单机 P99 阈值]]],
    bg: bad.lighten(93%), c: bad)
})
