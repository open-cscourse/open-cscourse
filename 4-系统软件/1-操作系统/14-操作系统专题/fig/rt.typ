// 可调度性分析要三个量，而通用内核在每一处都留下一个不封口的区间。
// 红色是本机实测或由 4.1.3、4.1.9 实测得出的不确定性来源。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上半：一个周期任务的三个量
  content((0, 3.5), anchor: "west", small[一个周期任务要申报的三个量])
  line((0.2, 2.2), (8.2, 2.2), stroke: 0.9pt + ink, mark: arrow(ink))
  for (i, x) in (0.6, 3.4, 6.2).enumerate() {
    line((x, 2.05), (x, 2.45), stroke: 1pt + ink)
    content((x, 1.95), anchor: "north", tiny[释放])
    rect((x, 2.3), (x + 1.3, 2.9), fill: accent.lighten(85%), stroke: 0.8pt + accent)
    content((x + 0.65, 2.6), tiny[算 $C$])
  }
  content((2.0, 3.05), anchor: "south", tiny(text(fill: accent)[最坏执行时间 $C$]))
  content((3.4, 1.6), anchor: "north", tiny[周期 $P$，截止期在下一次释放])
  content((8.3, 2.2), anchor: "west", small[时间])
  // 下半：通用内核的四处不确定性
  content((0, 1.1), anchor: "west", small[通用内核里每一处都给不出上界])
  let items = (
    ("中断随时打进来", "本机空闲时每秒 1825 次中断"),
    ("缓存与翻译缓存冷热不定", "同一片 16 KiB 快慢差三倍（4.1.7）"),
    ("缺页要等外存", "一次主缺页 790 微秒（4.1.9）"),
    ("内核里持锁与回收", "回收不出页就只能杀进程（4.1.9）"),
  )
  for (i, it) in items.enumerate() {
    let y = 0.3 - i * 0.78
    unit(draw, (0.2, y - 0.6), (4.4, y), small(it.at(0)), col: warn, bg: warn.lighten(93%))
    content((4.6, y - 0.3), anchor: "west", tiny(text(fill: ink.lighten(20%), it.at(1))))
  }
})
