// 进出内核要多少钱。横条按对数排开，本机实测与 1997 年的那篇论文放在一起比。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 4.4
  let w = 6.6
  // 对数坐标，从 1 纳秒到 100 微秒
  let px(v) = x0 + w * calc.log(v) / 5
  let rows = (
    ("普通函数调用", 1.5, "1.5 纳秒", true),
    ("getpid 系统调用", 862.0, "862 纳秒，合 1900 个周期", true),
    ("管道上写一次读一次", 2100.0, "2.1 微秒，两次系统调用加一次拷贝", true),
    ("进程间往返一次", 7400.0, "7.4 微秒，其中两次上下文切换各约 1.6 微秒", true),
    ("1997 年 Linux 的 getpid", 1680.0, "1.68 微秒，但只合 223 个周期", false),
    ("L4 之上的 Linux", 3950.0, "3.95 微秒，系统调用变成两次消息", false),
    ("Mach 之上的 Linux", 15410.0, "15.41 微秒", false),
  )
  for (k, (nm, v, note, mine)) in rows.enumerate() {
    let y = 4.2 - k * 0.6
    let c = if mine { accent } else { ink }
    content((x0 - 0.2, y + 0.2), anchor: "east", small(nm))
    rect((x0, y), (px(v), y + 0.4), radius: 0.04, stroke: 0.6pt + c,
      fill: if mine { accent.lighten(86%) } else { grey })
    content((px(v) + 0.15, y + 0.2), anchor: "west", small(text(fill: c, note)))
  }
  // 刻度
  line((x0, 0.1), (x0 + w, 0.1), stroke: 0.7pt + ink)
  for (v, lab) in ((1, "1 纳秒"), (10, "10"), (100, "100"), (1000, "1 微秒"), (10000, "10"), (100000, "100 微秒")) {
    line((px(v), 0.1), (px(v), 0.22), stroke: 0.7pt + ink)
    content((px(v), 0.0), anchor: "north", small(lab))
  }
  content((0, -0.5), anchor: "west",
    small[前四条是本机实测，后三条取自 1997 年那篇微内核论文在 133 兆赫兹奔腾上的测量。])
  content((0, -1.0), anchor: "west",
    small[机器快了十六倍，一次系统调用的绝对时间只缩短了一半，按周期算反而是原来的八倍半。])
})
