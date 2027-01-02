// Fig 5: Quantitative 3-policy metrics comparison on 48-request mixed trace.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.4

  // Legend
  rect((1.65, 5.95), (2.05, 6.22), fill: warn.lighten(45%), stroke: 0.6pt + warn)
  content((2.18, 6.08), anchor: "west", tiny[S1: Static Contiguous])
  rect((5.35, 5.95), (5.75, 6.22), fill: accent.lighten(40%), stroke: 0.6pt + accent)
  content((5.88, 6.08), anchor: "west", tiny[S2: Continuous Paged])
  rect((9.20, 5.95), (9.60, 6.22), fill: ok.lighten(38%), stroke: 0.6pt + ok)
  content((9.73, 6.08), anchor: "west", tiny[S3: Paged + Prefix + Chunked])

  let bar_panel(x0, y0, pw, ph, title, vals, labels, vmax, unit_str) = {
    rect((x0, y0), (x0 + pw, y0 + ph), radius: 0.10, stroke: 0.75pt + ink.lighten(35%), fill: white)
    content((x0 + pw / 2, y0 + ph - 0.34), anchor: "center", small[*#title*])
    let base_y = y0 + 0.72
    let max_h = ph - 1.55
    line((x0 + 0.35, base_y), (x0 + pw - 0.35, base_y), stroke: 0.7pt + ink)
    let colors = (warn.lighten(45%), accent.lighten(40%), ok.lighten(38%))
    let strokes = (warn, accent, ok)
    let bw = 0.88
    let gap = (pw - 0.90 - 3 * bw) / 2
    for i in range(3) {
      let bx = x0 + 0.45 + i * (bw + gap)
      let bh = calc.max(0.08, (vals.at(i) / vmax) * max_h)
      rect((bx, base_y), (bx + bw, base_y + bh), fill: colors.at(i), stroke: 0.7pt + strokes.at(i))
      content((bx + bw / 2, base_y + bh + 0.22), anchor: "center", tiny[*#labels.at(i)*])
      let tag = ("S1", "S2", "S3").at(i)
      content((bx + bw / 2, base_y - 0.28), anchor: "center", tiny(tag))
    }
    content((x0 + pw - 0.32, y0 + ph - 0.70), anchor: "east", tiny(text(fill: ink.lighten(35%))[#unit_str]))
  }

  let pw = 4.45
  let ph = 4.95
  let y0 = 0.78

  bar_panel(0.10, y0, pw, ph, "KV 显存浪费率（越低越优）",
    (76.06, 0.80, 1.01), ("76.1%", "0.8%", "1.0%"), 88.0, "占比")

  bar_panel(4.97, y0, pw, ph, "生成吞吐量（越高越优）",
    (214.8, 398.3, 473.2), ("214.8", "398.3", "473.2"), 540.0, "tok/s")

  bar_panel(9.84, y0, pw, ph, "解码尾延迟 TPOT p99",
    (12.7, 223.7, 36.7), ("12.7*", "223.7", "36.7"), 260.0, "ms")

  content((W / 2, 0.28), anchor: "center",
    small[S3 较 S1 吞吐提升 2.20x、浪费降至 1.0%；较 S2 压降 TPOT p99 达 83.6%（注：S1 以 11.4s TTFT 为代价）])
})
