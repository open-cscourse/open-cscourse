// 第 6 步：过量提交与内存真的用完。上半的五个量由 ../code/m6.c 的 commit 模式读出，
// 下半是在一个 memory.max 设成 64 MiB 的控制组里把内存写满的结果。
#import "common.typ": *
#show: base
#let rows = (("一个进程申请下来的地址空间", 63488, accent), ("它真正占着的物理内存", 5, warn),
  ("全系统的 Committed_AS", 69234, ink), ("CommitLimit", 7998, soft),
  ("物理内存 MemTotal", 15996, ink))
#canvas(length: 1cm, {
  import draw: *
  let X(m) = calc.log(m + 1, base: 10) * 1.3
  for (i, (name, mib, col)) in rows.enumerate() {
    let y = -i * 0.56
    content((-0.15, y + 0.19), anchor: "east", small[#name])
    rect((0, y), (X(mib), y + 0.38), stroke: 0.7pt + col, fill: col.lighten(82%))
    content((X(mib) + 0.12, y + 0.19), anchor: "west",
      tiny[#{ if mib < 10 { "5 MiB 上下" } else { str(mib) + " MiB" } }])
  }
  content((0, 0.5), anchor: "south-west", tiny[横轴是对数刻度，单位 MiB])
  // 下半：控制组里的结局
  let y0 = -3.5
  unit(draw, (0, y0), (3.3, y0 + 0.62), tiny[控制组 memory.max = 64 MiB], new: true)
  unit(draw, (3.9, y0), (6.9, y0 + 0.62), tiny[组里的进程一直写，顶到上限])
  unit(draw, (7.5, y0), (10.8, y0 + 0.62), tiny[内核在组内挑一个杀掉，9 号信号],
    col: warn, bg: warn.lighten(90%))
  line((3.3, y0 + 0.31), (3.9, y0 + 0.31), stroke: 0.7pt + ink, mark: arrow(ink))
  line((6.9, y0 + 0.31), (7.5, y0 + 0.31), stroke: 0.7pt + warn, mark: arrow(warn))
  content((0, y0 - 0.15), anchor: "north-west", small[申请的时候内核只记一笔账，记完就放行。])
})
