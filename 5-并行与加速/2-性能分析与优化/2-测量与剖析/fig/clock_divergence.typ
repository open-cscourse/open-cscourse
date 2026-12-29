// Wall-clock time vs user/kernel CPU time under I/O blocking and multi-core parallelism.
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.10), (16.40, 7.60), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(40%))
  content((8.20, 7.18), anchor: "center", small[单线程输入输出阻塞场景])

  line((0.50, 6.45), (15.90, 6.45), stroke: 0.85pt + ink, mark: biarrow(ink))
  content((8.20, 6.72), anchor: "center", tiny[单调墙钟时间 1.0 s（端到端响应延迟基准）])

  box_node(draw, (0.50, 4.95), (2.70, 6.05), tiny[用户态\ 0.1 s], bg: accent.lighten(88%), c: accent)
  box_node(draw, (2.80, 4.95), (5.00, 6.05), tiny[内核态\ 0.1 s], bg: ok.lighten(88%), c: ok)
  box_node(draw, (5.10, 4.95), (15.90, 6.05), tiny[磁盘或网络阻塞休眠 0.8 s（不计入进程 CPU 时间）], bg: bad.lighten(92%), c: bad)

  line((0.50, 4.55), (5.00, 4.55), stroke: 0.85pt + accent, mark: biarrow(accent))
  content((2.75, 4.30), anchor: "center", tiny(text(fill: accent)[进程 CPU 时间合计 0.2 s]))

  rect((0, 0.10), (16.40, 3.80), radius: 0.14, fill: white, stroke: 0.75pt + ink.lighten(40%))
  content((8.20, 3.38), anchor: "center", small[四核并行满载场景])

  let cores = ("核心 0", "核心 1", "核心 2", "核心 3")
  for i in range(4) {
    let y1 = 2.40 - i * 0.62
    content((1.15, y1 + 0.24), anchor: "center", tiny[#cores.at(i)])
    box_node(draw, (2.10, y1), (11.20, y1 + 0.48), tiny[用户态满载计算 1.0 s], bg: accent.lighten(90%), c: accent, r: 0.08)
  }

  box_node(draw, (11.70, 0.55), (15.95, 2.88),
    tiny[墙钟流逝 1.0 s\ 累计核时 4.0 s\ 加速比按墙钟核算],
    bg: ok.lighten(92%), c: ok)
})
