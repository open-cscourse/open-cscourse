// Fig 4: Long prefill stall vs Chunked Prefill & KV preemption loop.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.4

  // Top-left: Unchunked stall
  rect((0, 3.80), (9.05, 6.40), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((4.52, 6.08), anchor: "center", text(fill: warn)[*非分块调度：长预填充阻塞共驻解码*])

  unit(draw, (0.30, 4.75), (1.75, 5.65), tiny[Decode\ 16 ms], bg: accent.lighten(82%), c: accent, w: 0.7pt)
  unit(draw, (1.82, 4.75), (7.15, 5.65),
    tiny(text(fill: warn)[*长 RAG 整段 Prefill（约 1300 tok）*\ 解码停顿，TPOT p99 飙升至 223.7 ms]),
    bg: warn.lighten(85%), c: warn, w: 0.8pt)
  unit(draw, (7.22, 4.75), (8.75, 5.65), tiny[Decode\ 16 ms], bg: accent.lighten(82%), c: accent, w: 0.7pt)
  content((4.52, 4.20), anchor: "center", tiny(text(fill: warn)[解码步长剧烈抖动，破坏流式输出体验]))

  // Bottom-left: Chunked Prefill
  rect((0, 0.72), (9.05, 3.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((4.52, 3.12), anchor: "center", text(fill: accent)[*分块预填充（`token_budget = 192`）：混合迭代*])

  for k in range(4) {
    let bx = 0.30 + k * 2.15
    rect((bx, 1.50), (bx + 2.00, 2.72), radius: 0.08, fill: white, stroke: 0.75pt + accent)
    rect((bx + 0.08, 2.18), (bx + 1.92, 2.64), radius: 0.06, fill: ok.lighten(82%), stroke: 0.6pt + ok)
    content((bx + 1.00, 2.41), anchor: "center", tiny[Decode (N tok)])
    rect((bx + 0.08, 1.58), (bx + 1.92, 2.10), radius: 0.06, fill: accent.lighten(84%), stroke: 0.6pt + accent)
    content((bx + 1.00, 1.84), anchor: "center", tiny[Prefill 块 #{k + 1}])
  }
  content((4.52, 1.08), anchor: "center", tiny(text(fill: accent)[每步 <= 192 tok，TPOT p99 压降至 36.7 ms（降 83.6%）]))

  // Right: Preemption loop
  let rx = 9.40
  rect((rx, 0.72), (W, 6.40), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(45%))
  content((rx + 2.50, 6.08), anchor: "center", text(fill: ink)[*KV 抢占恢复闭环*])

  unit(draw, (rx + 0.35, 4.90), (W - 0.35, 5.72),
    tiny[*1. 显存耗尽*\ `available_blocks == 0`], bg: warn.lighten(88%), c: warn, w: 0.75pt)
  unit(draw, (rx + 0.35, 3.68), (W - 0.35, 4.55),
    tiny[*2. LIFO 驱逐*\ 释放物理块\ 置 `PREEMPTED`], bg: white, c: warn, w: 0.75pt)
  unit(draw, (rx + 0.35, 2.38), (W - 0.35, 3.30),
    tiny[*3. 队头重入*\ 老请求 EOS 释块后\ 重算上下文恢复], bg: white, c: accent, w: 0.75pt)
  unit(draw, (rx + 0.35, 1.10), (W - 0.35, 1.98),
    tiny[*4. 无损完工*\ `leaked_blocks = 0`], bg: ok.lighten(86%), c: ok, w: 0.75pt)

  line((rx + 2.50, 4.90), (rx + 2.50, 4.55), stroke: 0.8pt + warn, mark: arrow(warn))
  line((rx + 2.50, 3.68), (rx + 2.50, 3.30), stroke: 0.8pt + ink, mark: arrow(ink))
  line((rx + 2.50, 2.38), (rx + 2.50, 1.98), stroke: 0.8pt + ok, mark: arrow(ok))

  content((W / 2, 0.25), anchor: "center",
    small[令牌预算压制解码尾延迟，LIFO 抢占与重算确保紧显存下零丢包、零泄漏])
})
