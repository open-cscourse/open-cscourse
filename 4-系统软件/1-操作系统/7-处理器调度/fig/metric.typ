// 第 0 步：一个任务的一生，以及从它身上量得的几个指标。蓝色是真的在处理器上跑的时段。
#import "common.typ": *
#show: base
#let u = 0.52                              // 每毫秒画多宽
#canvas(length: 1cm, {
  import draw: *
  let y = 1.6
  // 时间轴
  line((0, y - 0.45), (13 * u, y - 0.45), stroke: 0.7pt + ink, ..arrow(ink))
  for t in (0, 2, 5, 8, 11, 13) {
    line((t * u, y - 0.5), (t * u, y - 0.4), stroke: 0.6pt + ink)
    content((t * u, y - 0.62), anchor: "north", small(str(t)))
  }
  content((6.5 * u, y - 1.0), anchor: "north", small[时刻（毫秒）])
  // 任务的各个时段
  let seg(a, b, body, fill) = {
    rect((a * u, y), (b * u, y + 0.52), radius: 0.06, stroke: 0.8pt + ink, fill: fill)
    content(((a + b) / 2 * u, y + 0.26), small(body))
  }
  seg(0, 2, [等待], grey)
  seg(2, 5, [运行], accent.lighten(70%))
  seg(5, 8, [等 I/O], white)
  seg(8, 11, [等待], grey)
  seg(11, 13, [运行], accent.lighten(70%))
  // 指标
  let span(a, b, yy, body, c) = {
    line((a * u, yy), (b * u, yy), stroke: (paint: c, thickness: 0.8pt), mark: (symbol: "|", fill: c, scale: 0.5))
    content(((a + b) / 2 * u, yy + 0.08), anchor: "south", small(text(fill: c, body)))
  }
  span(0, 13, y + 1.35, [周转时间 13 毫秒：从到达到做完], ink)
  span(0, 2, y + 0.75, [响应时间 2 毫秒], accent)
  span(8, 11, y + 0.75, [这一次的调度延迟 3 毫秒], warn)
  content((0, y + 0.08), anchor: "east", small[到达])
})
