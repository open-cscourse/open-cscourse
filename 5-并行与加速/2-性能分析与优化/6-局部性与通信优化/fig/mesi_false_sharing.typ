#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (8.5, 7.6), radius: 0.16, fill: bad.lighten(95%), stroke: 0.85pt + bad)
  content((4.25, 7.05), anchor: "center", text(fill: bad)[紧凑数组 MESI 伪共享乒乓])

  box_node(draw, (0.35, 5.15), (3.45, 6.45),
    tiny[核 0 私有 L1 \ 写 `counts[0]` \ 夺 M 态], bg: white, c: bad)
  box_node(draw, (5.05, 5.15), (8.15, 6.45),
    tiny[核 1 私有 L1 \ 写 `counts[1]` \ 置 I 态], bg: white, c: bad)

  line((3.50, 5.95), (5.00, 5.95), stroke: 0.95pt + bad, mark: arrow(bad))
  line((5.00, 5.60), (3.50, 5.60), stroke: 0.95pt + bad, mark: arrow(bad))
  content((4.25, 6.28), anchor: "center", tiny(text(fill: bad)[RFO 抢占]))

  rect((0.35, 2.45), (8.15, 4.70), radius: 0.14, fill: white, stroke: 0.8pt + bad)
  content((4.25, 4.28), anchor: "center", small(text(fill: bad)[共处同一条 64 B 缓存行]))
  for idx in range(8) {
    let fc = if idx < 2 { bad.lighten(62%) } else { grey }
    rect((0.77 + idx * 0.87, 3.25), (0.77 + (idx + 1) * 0.87, 3.88),
      fill: fc, stroke: 0.55pt + ink)
    content((0.77 + (idx + 0.5) * 0.87, 3.56), anchor: "center", tiny[c#idx])
  }
  content((4.25, 2.82), anchor: "center", tiny[改独立 8 B 槽位，按 64 B 整行作废])

  box_node(draw, (0.35, 0.55), (8.15, 2.00),
    tiny[8 核各写千次触发 7999 次失效 \ 多核耗时反慢于单核],
    bg: bad.lighten(90%), c: bad)

  rect((8.9, 0), (17.5, 7.6), radius: 0.16, fill: okcol.lighten(95%), stroke: 0.85pt + okcol)
  content((13.2, 7.05), anchor: "center", text(fill: okcol)[填充隔离与私有累加解耦])

  box_node(draw, (9.3, 4.75), (17.1, 6.45),
    small[#text(fill: okcol)[`alignas(64)` 缓存行填充] \
      #tiny[每线程独占 64 B 行，跨核失效 0 次]],
    bg: white, c: okcol)

  box_node(draw, (9.3, 2.65), (17.1, 4.35),
    small[#text(fill: accent)[线程私有寄存器累加] \
      #tiny[热循环内写局部变量，末尾单次写回]],
    bg: white, c: accent)

  box_node(draw, (9.3, 0.55), (17.1, 2.25),
    small[#text(fill: purple)[分片锁与本地批缓冲] \
      #tiny[拆为 $S >= 4 P$ 个 64 B 分片，压低 $alpha, beta$]],
    bg: white, c: purple)
})
