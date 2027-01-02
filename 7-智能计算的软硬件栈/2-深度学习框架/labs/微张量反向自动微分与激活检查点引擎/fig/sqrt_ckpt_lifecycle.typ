// Fig 4: sqrt(L) segment checkpointing forward-discard & backward-recompute lifecycle (L=16, K=4).
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  let x0 = 1.45
  let x_fwd_end = 5.45
  let x1 = 13.45
  let y0 = 1.05
  let y_max = 5.15
  let h_max = y_max - y0

  // Map element count [0, 12608] -> y
  let y_of(v) = y0 + (v / 12608.0) * h_max

  // Reference line for standard peak (12608) & sqrt peak (3616)
  line((x0, y_of(12608)), (x1, y_of(12608)), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"))
  content((x1 - 0.1, y_of(12608) + 0.22), anchor: "east", tiny(text(fill: warn)[标准反向峰值 `12,608` (`100%`)]))

  line((x0, y_of(3616)), (x1, y_of(3616)), stroke: (paint: ok, thickness: 0.8pt, dash: "dashed"))
  content((x1 - 0.1, y_of(3616) + 0.22), anchor: "east", tiny(text(fill: ok)[*`sqrt(L)` 峰值上限 `3,616` (`28.7%`)*]))

  // Forward phase (no_grad): only 4 boundary checkpoints grow 128 -> 256 -> 384 -> 512
  let pts_fwd = (
    (x0, y_of(128)),
    (x0 + 1.0, y_of(256)),
    (x0 + 2.0, y_of(384)),
    (x0 + 3.0, y_of(512)),
    (x_fwd_end, y_of(512)),
  )
  // Fill forward checkpoint bar
  line((x0, y0), ..pts_fwd, (x_fwd_end, y0), close: true, fill: accent.lighten(86%), stroke: none)
  line(..pts_fwd, stroke: 1.4pt + accent)

  // Backward sawtooth: 4 segments (S3, S2, S1, S0), each width 2.0 cm
  // Base checkpoints before segment s finishes: 512, 384, 256, 128; peak adds 3104
  let seg_bases = (512, 384, 256, 128)
  let seg_names = ("段 3", "段 2", "段 1", "段 0")
  for (i, base_v) in seg_bases.enumerate() {
    let sx = x_fwd_end + i * 2.0
    let sx_mid = sx + 1.0
    let sx_end = sx + 2.0
    let peak_v = base_v + 3104
    let end_v = base_v - 128
    line(
      (sx, y0),
      (sx, y_of(base_v)),
      (sx_mid, y_of(peak_v)),
      (sx_end, y_of(end_v)),
      (sx_end, y0),
      close: true,
      fill: ok.lighten(86%),
      stroke: none,
    )
    line((sx, y_of(base_v)), (sx_mid, y_of(peak_v)), stroke: 1.35pt + accent)
    line((sx_mid, y_of(peak_v)), (sx_end, y_of(end_v)), stroke: 1.35pt + ok)
    circle((sx_mid, y_of(peak_v)), radius: 0.065, fill: ok, stroke: white + 0.5pt)
    content((sx_mid, y0 - 0.30), anchor: "center", tiny(seg_names.at(i)))
  }

  // Axes
  line((x0, y0), (x1 + 0.35, y0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((x0, y0), (x0, y_max + 0.40), stroke: 0.9pt + ink, mark: arrow(ink))
  line((x_fwd_end, y0), (x_fwd_end, y_of(5500)), stroke: (paint: ink, thickness: 0.7pt, dash: "dotted"))

  // Y ticks
  content((x0 - 0.15, y0), anchor: "east", tiny[`0`])
  content((x0 - 0.15, y_of(3616)), anchor: "east", tiny(text(fill: ok)[*`3,616`*]))
  content((x0 - 0.15, y_of(12608)), anchor: "east", tiny[`12,608`])
  content((x0, y_max + 0.58), anchor: "west", small[*活跃激活元素数*])

  // Bottom phase captions
  content(((x0 + x_fwd_end) / 2, y0 - 0.30), anchor: "center", tiny[`no_grad` 前向])
  content(((x0 + x_fwd_end) / 2, y0 - 0.68), anchor: "center", small(text(fill: accent)[*仅存 4 个边界 (`512`)*]))
  content(((x_fwd_end + x1) / 2, y0 - 0.68), anchor: "center", small(text(fill: ok)[*按段逆序：重算 4 层 `+3,104` -> 反传释放*]))

  // Callout box in open upper-middle space
  unit(draw, (1.85, 3.05), (7.95, 4.65),
    [*锯齿状 `O(sqrt(L))` 激活驻留 (`L = 16, K = 4`)*\
     #tiny[前向丢弃段内全部激活；反向逐段局部重算并即时回收\
           峰值 = `4` 检查点 (`512`) + `1` 活跃段 (`3,104`) = `3,616`]],
    bg: white, c: ok, w: 0.85pt)
})
