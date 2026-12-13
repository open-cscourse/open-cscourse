// 第 3 步：硬件只给一位访问位时的两种写法。左边是环形的时钟，右边是队列形式的第二次机会，
// 两者在同一条引用串上逐点给出相同的缺页次数（由 ../code/v3.c 验证）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：时钟。指针停在一个访问位为 0 的页框上，这一个就是牺牲页。
  let cx = 2.3
  let cy = 2.2
  let r = 1.5
  let bits = (1, 0, 1, 1, 0, 1, 1, 1)
  circle((cx, cy), radius: r, stroke: (paint: luma(200), thickness: 0.8pt, dash: "dashed"))
  for (i, b) in bits.enumerate() {
    let a = 90deg - i * 45deg
    let px = cx + r * calc.cos(a)
    let py = cy + r * calc.sin(a)
    circle((px, py), radius: 0.34,
      fill: if b == 0 { warn.lighten(82%) } else { accent.lighten(85%) },
      stroke: 0.7pt + (if b == 0 { warn } else { accent }))
    content((px, py), tiny[#b])
  }
  let a1 = 90deg - 1 * 45deg
  line((cx, cy), (cx + (r - 0.42) * calc.cos(a1), cy + (r - 0.42) * calc.sin(a1)),
    stroke: 1.4pt + ink, mark: arrow(ink))
  content((cx, cy - 0.45), anchor: "north", tiny[指针])
  content((cx, cy + r + 0.55), anchor: "south", small[时钟])
  content((cx, 0.1), anchor: "north", tiny[访问位为 1 就清成 0 并前进一格，\ 为 0 就选中它])

  // 右边：第二次机会。队头访问位为 1 就清零并挂回队尾，为 0 就逐出。
  let x0 = 5.6
  let bw = 0.78
  for (i, b) in bits.enumerate() {
    rect((x0 + i * bw, 2.0), (x0 + (i + 1) * bw, 2.7),
      fill: if b == 0 { warn.lighten(82%) } else { accent.lighten(85%) },
      stroke: 0.7pt + (if b == 0 { warn } else { accent }))
    content((x0 + (i + 0.5) * bw, 2.35), tiny[#b])
  }
  content((x0, 2.85), anchor: "south-west", tiny[队头])
  content((x0 + 8 * bw, 2.85), anchor: "south-east", tiny[队尾])
  line((x0 + 0.39, 2.0), (x0 + 0.39, 1.45), (x0 + 7.6 * bw, 1.45), (x0 + 7.6 * bw, 2.0),
    stroke: 1pt + accent, mark: arrow(accent))
  content((x0 + 4 * bw, 1.38), anchor: "north", tiny(text(fill: accent)[访问位为 1：清成 0，挂回队尾]))
  content((x0 + 4 * bw, 3.3), anchor: "south", small[第二次机会])
})
