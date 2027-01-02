// Fig 1: Contiguous pre-allocation vs PagedAttention block table.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.4

  // Left: contiguous pre-allocation
  rect((0, 0.75), (6.75, 6.20), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((3.38, 5.82), anchor: "center", text(fill: warn)[*连续预分配（`max_seq_len = 2048`）*])

  content((0.35, 5.15), anchor: "west", tiny[*Req A（短对话，220 tok）*])
  rect((0.35, 4.20), (6.40, 4.88), radius: 0.08, fill: warn.lighten(84%), stroke: 0.75pt + warn)
  rect((0.35, 4.20), (1.10, 4.88), radius: 0.08, fill: accent.lighten(75%), stroke: 0.75pt + accent)
  content((0.72, 4.54), anchor: "center", tiny[已用])
  content((3.75, 4.54), anchor: "center", tiny(text(fill: warn)[内部碎片：1828 tok 闲置]))

  content((0.35, 3.65), anchor: "west", tiny[*Req B（长 RAG，1380 tok）*])
  rect((0.35, 2.70), (6.40, 3.38), radius: 0.08, fill: warn.lighten(84%), stroke: 0.75pt + warn)
  rect((0.35, 2.70), (4.42, 3.38), radius: 0.08, fill: accent.lighten(75%), stroke: 0.75pt + accent)
  content((2.38, 3.04), anchor: "center", tiny[已用 1380 tok])
  content((5.41, 3.04), anchor: "center", tiny(text(fill: warn)[闲置 668]))

  unit(draw, (0.35, 1.05), (6.40, 2.15),
    tiny[*KV 浪费率 76.1%*\ 1024 块仅并发 8 路，短请求槽位难释放],
    bg: white, c: warn, w: 0.75pt)

  // Right: PagedAttention
  let rx = 7.15
  rect((rx, 0.75), (W, 6.20), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((rx + 3.62, 5.82), anchor: "center", text(fill: accent)[*PagedAttention（`block_size = 16`）*])

  content((rx + 1.55, 5.22), anchor: "center", tiny[*逻辑块表*])
  unit(draw, (rx + 0.30, 4.35), (rx + 2.80, 4.92), tiny[Req A: `L0 -> P2`], bg: white, c: accent, w: 0.7pt)
  unit(draw, (rx + 0.30, 3.65), (rx + 2.80, 4.22), tiny[Req A: `L1 -> P5`], bg: white, c: accent, w: 0.7pt)
  unit(draw, (rx + 0.30, 2.80), (rx + 2.80, 3.37), tiny[Req B: `L0 -> P0`], bg: white, c: ok, w: 0.7pt)
  unit(draw, (rx + 0.30, 2.10), (rx + 2.80, 2.67), tiny[Req B: `L1 -> P4`], bg: white, c: ok, w: 0.7pt)

  content((rx + 5.35, 5.22), anchor: "center", tiny[*物理块池（非连续）*])
  let px0 = rx + 3.85
  let bw = 1.40
  let bh = 0.62
  let labels = ("P0 (B-L0)", "P1 (空)", "P2 (A-L0)", "P3 (空)", "P4 (B-L1)", "P5 (A-L1)", "P6 (空)", "P7 (空)")
  let cols = (ok.lighten(84%), grey.lighten(25%), accent.lighten(82%), grey.lighten(25%), ok.lighten(84%), accent.lighten(82%), grey.lighten(25%), grey.lighten(25%))
  let strokes = (ok, ink.lighten(45%), accent, ink.lighten(45%), ok, accent, ink.lighten(45%), ink.lighten(45%))

  for i in range(8) {
    let col = calc.rem(i, 2)
    let row = calc.quo(i, 2)
    let x0 = px0 + col * (bw + 0.22)
    let y1 = 4.92 - row * (bh + 0.16)
    let y0 = y1 - bh
    unit(draw, (x0, y0), (x0 + bw, y1), tiny(labels.at(i)), bg: cols.at(i), c: strokes.at(i), w: 0.7pt)
  }

  line((rx + 2.80, 4.63), (px0, 3.83), stroke: 0.75pt + accent, mark: arrow(accent))
  line((rx + 2.80, 3.93), (px0 + bw + 0.22, 3.05), stroke: 0.75pt + accent, mark: arrow(accent))
  line((rx + 2.80, 3.08), (px0, 4.61), stroke: 0.75pt + ok, mark: arrow(ok))
  line((rx + 2.80, 2.38), (px0, 3.05), stroke: 0.75pt + ok, mark: arrow(ok))

  unit(draw, (rx + 0.30, 1.00), (W - 0.30, 1.72),
    tiny[*按需分页分配，仅尾块有零头*\ 浪费率降至 0.8%–1.0%，并发翻倍至 16 路],
    bg: white, c: accent, w: 0.75pt)

  content((W / 2, 0.28), anchor: "center",
    small[用逻辑块表与 16 词元物理块替代整段预留，消除大段内部碎片])
})
