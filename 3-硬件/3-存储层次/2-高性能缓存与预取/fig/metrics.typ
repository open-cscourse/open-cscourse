// 预取的三个指标：覆盖率看缺失被消除了多少，准确率看发出的预取有多少被用到，及时性看被用到的预取数据是否先于需求访问到达。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  let sq(x, y, on) = rect((x, y), (x + 0.9, y + 0.9), stroke: 0.8pt + if on { accent } else { ink },
    fill: if on { accent.lighten(65%) } else { grey })
  // 覆盖率：无预取时的 8 次缺失
  content((-0.3, 9.9), text(weight: "bold")[覆盖率], anchor: "west")
  content((-0.3, 8.9), small[没有预取时的缺失，共 8 次], anchor: "west")
  for i in range(8) { sq(i * 1.1, 7.6, i < 6) }
  content((9.2, 8.05), small[蓝色的 6 次被预取消除，灰色的 2 次仍然缺失。\ 覆盖率是被消除的缺失占全部缺失的比例，这里是 6/8。], anchor: "west")
  // 准确率：发出的 10 次预取
  content((-0.3, 6.4), text(weight: "bold")[准确率], anchor: "west")
  content((-0.3, 5.4), small[发出的预取，共 10 次], anchor: "west")
  for i in range(10) { sq(i * 1.1, 4.1, i < 6) }
  content((11.4, 4.55), small[蓝色的 6 次后来被需求访问用到，灰色的 4 次没有用。\ 准确率是被用到的预取占发出的预取的比例，这里是 6/10。], anchor: "west")
  // 及时性：一次预取的时间线
  content((-0.3, 2.6), text(weight: "bold")[及时性], anchor: "west")
  let tl(y, t_arr, t_use, title, late) = {
    content((-0.3, y + 0.4), small(title), anchor: "west")
    line((8, y + 0.4), (21, y + 0.4), stroke: 0.8pt + ink, mark: arrow(ink))
    line((9, y + 0.1), (9, y + 0.7), stroke: w); content((9, y - 0.2), small[发出预取], anchor: "north")
    line((t_arr, y + 0.1), (t_arr, y + 0.7), stroke: w); content((t_arr, y - 0.2), small[数据到达], anchor: "north")
    line((t_use, y + 0.1), (t_use, y + 0.7), stroke: (paint: ink, thickness: 1.2pt))
    content((t_use, y + 0.9), small[需求访问], anchor: if late { "south-east" } else { "south" })
    if late {
      line((t_use, y + 0.4), (t_arr, y + 0.4), stroke: 2.4pt + ink.lighten(50%))
      content(((t_use + t_arr) / 2, y + 0.9), small[等待], anchor: "south-west")
    }
  }
  tl(1.0, 15, 17.5, [及时：数据先到，需求访问直接命中], false)
  tl(-2.4, 17.5, 14, [太晚：需求访问到时数据还没到，只能等], true)
})
