#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Upper path: strace / ptrace stop-the-world boundary
  content((0.0, 6.05), anchor: "west", text(fill: bad)[*`strace` 进程跟踪路径（每次系统调用经历两次跨进程切换）*])

  box_node(draw, (0.0, 3.70), (5.1, 5.50),
    [*目标进程系统调用* \ #small[陷入内核强制暂停]],
    bg: bad.lighten(92%), c: bad)

  line((5.15, 4.60), (6.45, 4.60), stroke: 0.85pt + bad, mark: arrow(bad))
  content((5.80, 4.90), anchor: "south", small(text(fill: bad)[切换]))

  box_node(draw, (6.5, 3.70), (11.8, 5.50),
    [*外部 `strace` 进程* \ #small[跨空间读参并打印]],
    bg: white, c: bad)

  line((11.85, 4.60), (13.05, 4.60), stroke: 0.85pt + bad, mark: arrow(bad))
  content((12.45, 4.90), anchor: "south", small(text(fill: bad)[放行]))

  box_node(draw, (13.1, 3.70), (17.6, 5.50),
    [*微秒级停顿开销* \ #small[高并发下易致超时]],
    bg: bad.lighten(86%), c: bad)

  // Lower path: eBPF dynamic probes in-kernel aggregation
  content((0.0, 2.75), anchor: "west", text(fill: accent)[*eBPF 动态探针路径（零进程挂起、内核态就地统计聚合）*])

  box_node(draw, (0.0, 0.40), (5.1, 2.20),
    [*验证器静态审查* \ #small[即时编译原生机器码]],
    bg: accent.lighten(90%), c: accent)

  line((5.15, 1.30), (6.45, 1.30), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.80, 1.60), anchor: "south", small(text(fill: accent)[挂载]))

  box_node(draw, (6.5, 0.40), (11.8, 2.20),
    [*调用、网络与块层* \ #small[动态探针无锁触发]],
    bg: accent.lighten(92%), c: accent)

  line((11.85, 1.30), (13.05, 1.30), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((12.45, 1.60), anchor: "south", small(text(fill: ok_col)[汇总]))

  box_node(draw, (13.1, 0.40), (17.6, 2.20),
    [*内核直方图聚合* \ #small[用户态异步低损拉取]],
    bg: ok_col.lighten(90%), c: ok_col)
})
