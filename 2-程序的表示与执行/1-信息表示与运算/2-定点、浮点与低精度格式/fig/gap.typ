// 定点数处处等距，浮点数每跨过一个 2 的幂间距就翻一番。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 1.5
  let sw = 9.2            // 数轴长度，代表 0 到 16
  let px(v) = x0 + sw * v / 16

  // 定点数：每 0.25 一个刻度，处处相同
  content((x0 - 0.15, 4.3), anchor: "east", small[定点])
  line((x0, 4.3), (x0 + sw + 0.3, 4.3), mark: arrow(ink), stroke: 0.7pt + ink)
  for i in range(0, 65) {
    line((px(i * 0.25), 4.3), (px(i * 0.25), 4.5), stroke: 0.5pt + ink)
  }
  content((x0 + sw / 2, 4.78), anchor: "south",
    small[小数位数取 2 时，可表示的值在整条数轴上等距排开，间距处处是 0.25])

  // 浮点数：尾数 2 位的玩具格式，每跨一个 2 的幂间距翻番
  content((x0 - 0.15, 3.1), anchor: "east", small[浮点])
  line((x0, 3.1), (x0 + sw + 0.3, 3.1), mark: arrow(accent), stroke: 0.7pt + accent)
  let vals = ()
  for e in range(-2, 4) {
    for m in range(0, 4) {
      vals.push(calc.pow(2.0, e) * (1.0 + m / 4.0))
    }
  }
  vals.push(16.0)
  for v in vals {
    line((px(v), 3.1), (px(v), 3.3), stroke: 0.5pt + accent)
  }
  content((px(1.0) - 0.12, 2.78), anchor: "north-east", small(text(fill: accent)[间距]))
  for (e, lab) in ((0, "0.25"), (1, "0.5"), (2, "1"), (3, "2")) {
    let a = calc.pow(2.0, e)
    line((px(a), 2.85), (px(a * 2), 2.85), mark: both(accent), stroke: 0.5pt + accent)
    content(((px(a) + px(a * 2)) / 2, 2.78), anchor: "north", small(text(fill: accent, lab)))
  }
  content((x0, 2.3), anchor: "west",
    small[尾数同样取 2 位，可表示的值在每个 #sym.space $[2^e, 2^(e+1))$ #sym.space 内等距，跨过去就翻一番])

  // 实测：单精度在各处的间距
  content((0, 1.75), anchor: "west", small[单精度在各处的实测间距，相对间距恒为 #sym.space $2^(-23) approx 1.2 times 10^(-7)$])
  let rows = (
    ("1e-7", "7.1e-15"), ("1/3", "3.0e-08"), ("1.0", "1.2e-07"),
    ("16.695", "1.9e-06"), ("65536", "0.0078"), ("1e8", "8"),
  )
  for (k, (v, g)) in rows.enumerate() {
    let x = 0.1 + k * 1.85
    rect((x, 0.75), (x + 1.7, 1.4), radius: 0.05,
      stroke: 0.6pt + (if k == 5 { warn } else { accent }),
      fill: if k == 5 { warn.lighten(90%) } else { accent.lighten(90%) })
    content((x + 0.85, 1.2), align(center, mono(v)))
    content((x + 0.85, 0.95), align(center, small[间距 #g]))
  }
  content((0.1, 0.35), anchor: "west",
    small[最右一格是关键：在 #sym.space $10^8$ #sym.space 附近相邻两个单精度数已经相差 8，往上加个 1 一位也不会变])
})
