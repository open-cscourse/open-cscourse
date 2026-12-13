// 第 4 步与第 5 步：虚拟运行时间与 EEVDF 的两个判据。左边是两种权重的任务各自的钟走得多快，
// 右边是某一时刻的队列：V 是加权平均的虚拟时间，只有虚拟时间不超过 V 的任务有资格被选中，
// 蓝色那个是有资格的里面虚拟截止时间最早的。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：真实时间与虚拟时间
  line((0, 0.3), (3.0, 0.3), stroke: 0.7pt + ink, ..arrow(ink))
  line((0, 0.3), (0, 2.9), stroke: 0.7pt + ink, ..arrow(ink))
  content((1.5, 0.1), anchor: "north", small[真实运行时间])
  content((-0.1, 2.9), anchor: "east", small[虚拟\ 时间])
  line((0, 0.3), (2.7, 2.7), stroke: 1.2pt + warn)
  content((2.75, 2.7), anchor: "west", small(text(fill: warn, [权重 1024])))
  line((0, 0.3), (2.7, 1.2), stroke: 1.2pt + accent)
  content((2.75, 1.2), anchor: "west", small(text(fill: accent, [权重 4096])))
  content((1.35, 1.95), anchor: "east", small[斜率 1024∕权重])

  // 右：某一时刻的就绪队列
  let x0 = 5.4
  line((x0, 0.3), (x0 + 3.6, 0.3), stroke: 0.7pt + ink, ..arrow(ink))
  content((x0 + 1.8, 0.1), anchor: "north", small[虚拟时间])
  let V = x0 + 1.5
  line((V, 0.25), (V, 2.9), stroke: (paint: luma(110), thickness: 0.9pt, dash: "dashed"))
  content((V, 2.95), anchor: "south", small[V])
  let task(y, a, b, ok) = {
    let c = if ok { accent } else { luma(130) }
    circle((a, y), radius: 0.09, fill: c, stroke: none)
    line((a, y), (b, y), stroke: (paint: c, thickness: 0.9pt))
    line((b, y - 0.12), (b, y + 0.12), stroke: 1.2pt + c)
  }
  task(2.5, x0 + 0.6, x0 + 2.4, true)
  task(1.9, x0 + 1.1, x0 + 1.9, true)
  task(1.3, x0 + 2.1, x0 + 3.3, false)
  task(0.7, x0 + 1.9, x0 + 2.7, false)
  content((x0 + 1.9 + 0.02, 1.9 + 0.16), anchor: "south", small(text(fill: accent, [被选中])))
  content((x0 + 3.4, 1.3), anchor: "west", small[虚拟时间超过 V，\ 这一轮没有资格])
})
