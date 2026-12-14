// 三种调度方式在负载不均的循环上的差别。循环有 64 块，第 j 块的工作量正比于 j+1，
// 两条线程。时间条的长度按 ../code/v2.c 实测的墙上时间画。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 迭代的工作量
  content((-0.15, 4.3), anchor: "east", small[每块的工作量])
  for j in range(16) {
    let h = 0.06 + j * 0.035
    rect((j * 0.4, 4.1), (j * 0.4 + 0.34, 4.1 + h), stroke: 0.4pt + ink, fill: grey)
  }
  content((3.3, 4.05), anchor: "north", small[第 0 块到第 63 块，越往后越重])
  // 三种调度的时间线
  let rows = (
    ([静态], (0.254, 0.746), 1.339, true),
    ([动态], (0.49, 0.51), 1.973, false),
    ([导引], (0.49, 0.51), 1.973, false),
  )
  for (i, r) in rows.enumerate() {
    let y = 3.1 - i * 0.95
    content((-0.15, y + 0.1), anchor: "east", small(r.at(0)))
    for t in range(2) {
      let w = r.at(1).at(t) * 6.4
      let c = if r.at(3) and t == 1 { warn } else { accent }
      rect((0, y - t * 0.36), (w, y + 0.26 - t * 0.36), radius: 0.03,
        stroke: 0.5pt + c, fill: c.lighten(78%))
      content((0.1, y + 0.13 - t * 0.36), anchor: "west", tiny[线程 #t])
    }
    content((6.6, y - 0.05), anchor: "west", small[#r.at(2) 倍])
  }
  line((6.4, 3.5), (6.4, 0.9), stroke: (paint: luma(150), thickness: 0.6pt, dash: "dashed"))
  content((6.45, 3.55), anchor: "south-west", tiny[串行的时间])
  content((-1.6, 0.6), anchor: "north-west", note(9.2cm)[静态调度把 64 块平均切成两半，后一半的工作量占全部的 74.6%，那条线程成了瓶颈，预测的时间是串行的 74.6%、加速比 1.34，与实测的 1.339 对得上。动态与导引让先做完的线程回来再领一块，两条线程几乎同时收工。代价是每领一块要同步一次，块数太多时这笔代价就显出来。])
})
