// 第 7 步：把一个任务搬到另一个核上要付两笔钱。左边是搬家这个动作本身，右边是搬过去
// 之后走完一圈工作集的平均访存时间。数字由 ../code/mp.c 在本机测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：换核这个动作本身
  content((0, 2.85), anchor: "west", small[改一次处理器亲和性的时间])
  let w(v) = v / 14.0 * 2.3
  let b1(y, v, nm, hot) = {
    rect((0, y), (w(v), y + 0.42), radius: 0.05, stroke: 0.8pt + if hot { accent } else { ink },
      fill: if hot { accent.lighten(70%) } else { grey })
    content((w(v) + 0.1, y + 0.21), anchor: "west", small[#v 微秒　#nm])
  }
  b1(2.15, 1.5, [不换核], false)
  b1(1.5, 13.5, [换到另一个核], true)
  content((0, 1.1), anchor: "west", small[作为对照，一次上下文切换 1.6 微秒（见 4.1.6）])

  // 右：搬过去之后第一圈的平均访存时间
  let x0 = 4.0
  content((x0, 2.85), anchor: "west", small[搬过去之后第一圈的平均访存时间])
  let groups = (([16 KiB], (1.64, 4.96, 4.69)), ([1 MiB], (13.33, 18.64, 24.77)))
  let h(v) = v / 27.0 * 1.9
  for (gi, g) in groups.enumerate() {
    let gx = x0 + 0.25 + gi * 1.8
    for i in range(3) {
      let x = gx + i * 0.45
      rect((x, 0.4), (x + 0.33, 0.4 + h(g.at(1).at(i))), radius: 0.04,
        stroke: 0.7pt + ink, fill: if i == 0 { grey } else { accent.lighten(72%) })
      content((x + 0.165, 0.4 + h(g.at(1).at(i)) + 0.05), anchor: "south",
        text(size: 5.5pt, [#g.at(1).at(i)]))
    }
    content((gx + 0.66, 0.3), anchor: "north", small(g.at(0)))
  }
  line((x0 + 0.1, 0.4), (x0 + 3.7, 0.4), stroke: 0.7pt + ink)
  content((x0, 2.5), anchor: "west", small[纳秒；三根柱子依次是原地、换到同胞超线程、换到另一个物理核])
})
