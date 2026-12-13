// 第 0 步与第 1 步：三个任务同时到达，一个要算 100 毫秒，两个各要 10 毫秒。
// 上半是先来先服务，下半是短作业优先，蓝色是两个短任务。数字由 ../code/sim.c 算出。
#import "common.typ": *
#show: base
#let u = 0.088                             // 每毫秒画多宽
#canvas(length: 1cm, {
  import draw: *
  let row(y, label, segs, avg) = {
    content((-0.15, y + 0.26), anchor: "east", small(label))
    for (a, b, nm, hot) in segs {
      rect((a * u, y), (b * u, y + 0.52), radius: 0.06, stroke: 0.8pt + ink,
        fill: if hot { accent.lighten(70%) } else { grey })
      content(((a + b) / 2 * u, y + 0.26), small(nm))
    }
    content((122 * u, y + 0.26), anchor: "west", small(text(fill: if avg == 70 { warn } else { accent },
      [平均等待 #avg 毫秒])))
  }
  row(1.3, [先来先服务], ((0, 100, [长任务], false), (100, 110, [短], true), (110, 120, [短], true)), 70)
  row(0.3, [短作业优先], ((0, 10, [短], true), (10, 20, [短], true), (20, 120, [长任务], false)), 10)
  line((0, 0.1), (120 * u, 0.1), stroke: 0.7pt + ink)
  for t in (0, 20, 40, 60, 80, 100, 120) {
    line((t * u, 0.05), (t * u, 0.15), stroke: 0.6pt + ink)
    content((t * u, -0.02), anchor: "north", small(str(t)))
  }
  content((60 * u, -0.38), anchor: "north", small[时刻（毫秒）])
})
