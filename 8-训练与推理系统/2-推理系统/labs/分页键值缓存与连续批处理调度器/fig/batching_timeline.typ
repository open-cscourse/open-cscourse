// Fig 3: Static batching HoL bubbles vs Continuous Batching timeline.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.4

  // Top: Static Batching
  rect((0, 3.70), (W, 6.45), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((W / 2, 6.12), anchor: "center", text(fill: warn)[*静态批处理（Static Batching）：队头阻塞与空泡*])

  let x0 = 1.65
  content((0.25, 5.50), anchor: "west", tiny[槽位 0])
  content((0.25, 4.90), anchor: "west", tiny[槽位 1])
  content((0.25, 4.30), anchor: "west", tiny[槽位 2])

  unit(draw, (x0, 5.25), (3.85, 5.75), tiny[Req 1（短）], bg: accent.lighten(82%), c: accent, w: 0.7pt)
  unit(draw, (3.85, 5.25), (9.80, 5.75), tiny(text(fill: warn)[空泡：等待 Batch 1 结束]), bg: warn.lighten(86%), c: warn, w: 0.7pt)
  unit(draw, (x0, 4.65), (9.80, 5.15), tiny[Req 2（长 RAG，拖慢全批）], bg: accent.lighten(72%), c: accent, w: 0.75pt)
  unit(draw, (x0, 4.05), (4.45, 4.55), tiny[Req 3（短）], bg: accent.lighten(82%), c: accent, w: 0.7pt)
  unit(draw, (4.45, 4.05), (9.80, 4.55), tiny(text(fill: warn)[空泡：KV 块无法释放]), bg: warn.lighten(86%), c: warn, w: 0.7pt)

  line((9.80, 3.92), (9.80, 5.88), stroke: (paint: warn, thickness: 1.0pt, dash: "dashed"))
  unit(draw, (9.85, 5.25), (13.95, 5.75), tiny[Req 4（Batch 2 准入）], bg: ok.lighten(84%), c: ok, w: 0.7pt)
  unit(draw, (9.85, 4.65), (13.95, 5.15), tiny[Req 5（排队高 TTFT）], bg: ok.lighten(84%), c: ok, w: 0.7pt)
  unit(draw, (9.85, 4.05), (12.15, 4.55), tiny[Req 6], bg: ok.lighten(84%), c: ok, w: 0.7pt)

  // Bottom: Continuous Batching
  rect((0, 0.75), (W, 3.40), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((W / 2, 3.07), anchor: "center", text(fill: accent)[*迭代级连续批处理（Continuous Batching）：EOS 即刻补位*])

  content((0.25, 2.50), anchor: "west", tiny[槽位 0])
  content((0.25, 1.90), anchor: "west", tiny[槽位 1])
  content((0.25, 1.30), anchor: "west", tiny[槽位 2])

  unit(draw, (x0, 2.25), (3.85, 2.75), tiny[Req 1], bg: accent.lighten(82%), c: accent, w: 0.7pt)
  unit(draw, (3.90, 2.25), (7.65, 2.75), tiny[Req 4（即刻补位）], bg: ok.lighten(82%), c: ok, w: 0.7pt)
  unit(draw, (7.70, 2.25), (10.50, 2.75), tiny[Req 7], bg: accent.lighten(88%), c: accent, w: 0.7pt)

  unit(draw, (x0, 1.65), (9.40, 2.15), tiny[Req 2（长 RAG 独立解码，不阻塞他槽）], bg: accent.lighten(72%), c: accent, w: 0.75pt)
  unit(draw, (9.45, 1.65), (11.60, 2.15), tiny[Req 8], bg: ok.lighten(82%), c: ok, w: 0.7pt)

  unit(draw, (x0, 1.05), (4.45, 1.55), tiny[Req 3], bg: accent.lighten(82%), c: accent, w: 0.7pt)
  unit(draw, (4.50, 1.05), (8.25, 1.55), tiny[Req 5（即刻补位）], bg: ok.lighten(82%), c: ok, w: 0.7pt)
  unit(draw, (8.30, 1.05), (10.90, 1.55), tiny[Req 6], bg: accent.lighten(88%), c: accent, w: 0.7pt)

  unit(draw, (11.85, 1.05), (14.05, 2.75),
    tiny[*完工显著提前*\ 消除空泡后\ 吞吐提升至\ 1.85x–2.20x],
    bg: white, c: accent, w: 0.75pt)

  line((x0, 0.52), (13.95, 0.52), stroke: 0.8pt + ink, mark: arrow(ink))
  content((7.8, 0.25), anchor: "center", small[时间轴（按单次前向迭代推进）])
})
