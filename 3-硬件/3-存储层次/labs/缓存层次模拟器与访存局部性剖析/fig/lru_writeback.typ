// Fig 3: 4-way LRU stack update & Write-Back dirty bit state flow.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // Top: LRU update
  rect((0.0, 3.65), (W, 6.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((W / 2, 6.12), anchor: "center", text(fill: accent)[*4 路组内 LRU 访问序更新（命中升 MRU，缺失淘汰 LRU）*])

  unit(draw, (0.35, 4.15), (3.85, 5.72),
    tiny[*组内 4 路（新 -> 旧）*\ `MRU [A:9] [B:7]`\ `[C:5] [D:2] LRU`],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (4.75, 4.98), (9.05, 5.82),
    tiny[*访 C（Hit）*\ `C.last_used = 10`，升 MRU],
    bg: ok.lighten(90%), c: ok, w: 0.8pt)
  unit(draw, (9.65, 4.98), (13.85, 5.82),
    tiny[*新序* `[C:10] [A:9] [B:7] [D:2]`\ 无驱逐，零下级流量],
    bg: white, c: ok, w: 0.75pt)

  unit(draw, (4.75, 3.92), (9.05, 4.78),
    tiny[*访 E（Miss）*\ 淘汰最小时间戳 D],
    bg: warn.lighten(90%), c: warn, w: 0.8pt)
  unit(draw, (9.65, 3.92), (13.85, 4.78),
    tiny[*新序* `[E:10] [A:9] [B:7] [C:5]`\ 若 D 脏则写回下级],
    bg: white, c: warn, w: 0.75pt)

  line((3.85, 5.20), (4.75, 5.40), stroke: 0.8pt + ok, mark: arrow(ok))
  line((9.05, 5.40), (9.65, 5.40), stroke: 0.8pt + ok, mark: arrow(ok))
  line((3.85, 4.55), (4.75, 4.35), stroke: 0.8pt + warn, mark: arrow(warn))
  line((9.05, 4.35), (9.65, 4.35), stroke: 0.8pt + warn, mark: arrow(warn))

  // Bottom: Write-Back + Write-Allocate state flow
  rect((0.0, 0.72), (W, 3.30), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(62%))
  content((W / 2, 2.98), anchor: "center", [*写回 + 写分配（Write-Back / Write-Allocate）脏位流转*])

  unit(draw, (0.40, 1.32), (3.15, 2.50),
    tiny[*无效行*\ `V=0, D=0`],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (4.20, 1.32), (7.15, 2.50),
    tiny[*干净行*\ `V=1, D=0`\ 读缺失载入],
    new: true, w: 0.8pt)

  unit(draw, (8.25, 1.32), (11.20, 2.50),
    tiny[*脏行*\ `V=1, D=1`\ 多次写合并],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  unit(draw, (11.80, 1.32), (13.85, 2.50),
    tiny[*写回下级*\ 整块 64 B],
    bg: warn.lighten(82%), c: warn, w: 0.85pt)

  line((3.15, 1.92), (4.20, 1.92), stroke: 0.8pt + accent, mark: arrow(accent))
  content((3.68, 2.15), anchor: "center", tiny[读缺失])
  line((7.15, 1.92), (8.25, 1.92), stroke: 0.8pt + warn, mark: arrow(warn))
  content((7.70, 2.15), anchor: "center", tiny[写命中])
  line((11.20, 1.92), (11.80, 1.92), stroke: 0.8pt + warn, mark: arrow(warn))
  content((11.50, 2.70), anchor: "center", tiny[驱逐])

  line((1.78, 1.32), (1.78, 0.94), (9.72, 0.94), (9.72, 1.32),
    stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"), mark: arrow(warn))
  content((5.75, 1.10), anchor: "center", tiny[写缺失：读块并置 `D=1`（写分配）])

  content((W / 2, 0.25), anchor: "center",
    small[写回策略合并同块多次写操作，实测 GEMM 写入次数仅为写直达的 1/20])
})
