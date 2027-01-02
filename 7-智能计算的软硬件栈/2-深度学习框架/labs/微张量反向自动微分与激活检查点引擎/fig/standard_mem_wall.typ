// Fig 3: Standard backprop O(L) activation memory wall (L=16, B=8, D=16, H=32).
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // Plot frame
  let x0 = 1.45
  let x_mid = 7.45
  let x1 = 13.45
  let y0 = 1.05
  let y_top = 5.15
  let h_max = y_top - y0

  // Grid lines
  for frac in (0.25, 0.50, 0.75, 1.00) {
    let yy = y0 + frac * h_max
    line((x0, yy), (x1, yy), stroke: (paint: grey, thickness: 0.6pt, dash: "dashed"))
  }

  // Filled triangle area representing live activation memory
  line(
    (x0, y0),
    (x_mid, y_top),
    (x1, y0),
    close: true,
    fill: warn.lighten(88%),
    stroke: none,
  )

  // Step-like outline for forward buildup and backward drain
  line((x0, y0), (x_mid, y_top), stroke: 1.5pt + accent)
  line((x_mid, y_top), (x1, y0), stroke: 1.5pt + warn)

  // Axes
  line((x0, y0), (x1 + 0.35, y0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((x0, y0), (x0, y_top + 0.45), stroke: 0.9pt + ink, mark: arrow(ink))
  line((x_mid, y0), (x_mid, y_top + 0.25), stroke: (paint: ink, thickness: 0.7pt, dash: "dotted"))

  // Y ticks
  content((x0 - 0.15, y0), anchor: "east", tiny[`0`])
  content((x0 - 0.15, y0 + 0.5 * h_max), anchor: "east", tiny[`6,304`])
  content((x0 - 0.15, y_top), anchor: "east", tiny(text(fill: warn)[*`12,608`*]))
  content((x0, y_top + 0.66), anchor: "west", small[*活跃激活元素数*])

  // X ticks
  content((x0, y0 - 0.32), anchor: "center", tiny[前向起点 `L0`])
  content((x_mid, y0 - 0.32), anchor: "center", tiny[*损失回传起点 `L16`*])
  content((x1, y0 - 0.32), anchor: "center", tiny[反向终点 `L0`])
  content(((x0 + x_mid) / 2, y0 - 0.72), anchor: "center", small(text(fill: accent)[*前向逐层堆积：每层 `+776` 元素*]))
  content(((x_mid + x1) / 2, y0 - 0.72), anchor: "center", small(text(fill: warn)[*反向逐层释放：终点归 `0`*]))

  // Peak callout
  circle((x_mid, y_top), radius: 0.09, fill: warn, stroke: white + 0.7pt)
  unit(draw, (8.35, 4.30), (13.30, 5.45),
    [*`O(L)` 激活显存墙 (`L = 16`)*\
     #tiny[`16 x 776 + 192 = 12,608` 元素\
           前向必须全部驻留供反向 VJP 使用]],
    bg: white, c: warn, w: 0.85pt)
  line((8.35, 4.95), (x_mid + 0.12, y_top - 0.02), stroke: 0.8pt + warn, mark: arrow(warn))

  // Per-block breakdown box
  unit(draw, (1.70, 3.55), (6.85, 5.00),
    [*单层残差块保存 `776` 元素*\
     #tiny[`LN(x_hat, inv_std)`: `136` | `Linear1`: `128`\
           `ReLU(z1)`: `256` | `Linear2(a1)`: `256`]],
    bg: white, c: accent, w: 0.8pt)
})
