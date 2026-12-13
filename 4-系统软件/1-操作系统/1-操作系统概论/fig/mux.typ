// 第 1 步：一个处理器上的时间复用。蓝色是内核拿到控制权的那几拍。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 1.9
  let w = 10.6
  let seg = w / 8
  // 两条时间线
  for (r, nm) in (("进程甲", 0), ("进程乙", 1)).enumerate() {
    let y = 4.3 - r * 0.95
    content((x0 - 0.15, y + 0.25), anchor: "east", small(nm.at(0)))
    for i in range(8) {
      let run = calc.rem(i, 2) == r
      rect((x0 + i * seg, y), (x0 + (i + 1) * seg - 0.06, y + 0.5), radius: 0.04,
        stroke: 0.6pt + (if run { ink } else { luma(200) }),
        fill: if run { grey } else { white })
      if run { content((x0 + (i + 0.5) * seg - 0.03, y + 0.25), small[在跑]) }
    }
  }
  // 中断与切换
  for i in range(1, 8) {
    line((x0 + i * seg - 0.03, 5.05), (x0 + i * seg - 0.03, 3.25), stroke: 0.7pt + accent)
  }
  content((x0 + w / 2, 5.5), small(text(fill: accent)[每隔一个时间片，时钟中断把控制权交给内核，内核决定下一个由谁跑]))
  content((x0 - 0.15, 5.15), anchor: "east", small(text(fill: accent)[中断]))
  // 时间轴
  line((x0, 2.95), (x0 + w, 2.95), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x0 + w / 2, 2.8), anchor: "north", small[墙上时间])
  line((x0, 3.1), (x0 + seg - 0.06, 3.1), stroke: 0.8pt + accent, mark: both(accent))
  content((x0 + seg / 2, 3.15), anchor: "south", small(text(fill: accent)[一个时间片]))

  // 实测
  let rows = (
    ("本机的时间片", [实测平均 2.3 到 3.6 毫秒被抢走一次。内核的基本时间片是 0.75 毫秒乘以 1+log₂(核数)，四核上是 2.25 毫秒，再被 250 赫兹的时钟凑成 4 毫秒的倍数]),
    ("两个进程绑在一个核上", [墙上过去 2.000 秒，机器空闲时两个进程各拿到 0.94 秒处理器时间，计数各推进四亿六千万次]),
    ("进程加到四个", [每个拿到的处理器时间按比例变少，两人或四人之和都不超过一个核能给出的全部]),
  )
  for (k, (nm, v)) in rows.enumerate() {
    let y = 1.9 - k * 0.78
    content((0, y + 0.32), anchor: "west", small(nm))
    rect((4.0, y), (12.5, y + 0.64), radius: 0.05, stroke: 0.6pt + accent, fill: accent.lighten(92%))
    content((4.15, y + 0.32), anchor: "west",
      box(width: 8.2cm, par(leading: 0.35em, text(fill: accent, size: 6.2pt, v))))
  }
})
