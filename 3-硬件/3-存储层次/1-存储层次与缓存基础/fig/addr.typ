// 把一个 32 位地址拆成标记、组索引和块内偏移（块 64 字节，512 组）。
#import "common.typ": *
#show: base
#let addr = 0x00012A4C
#let offset = calc.rem(addr, 64)
#let index = calc.rem(calc.quo(addr, 64), 512)
#let tag = calc.quo(addr, 64 * 512)
#let bits(v, n) = {
  let s = ""
  for i in range(n - 1, -1, step: -1) { s += str(calc.rem(calc.quo(v, calc.pow(2, i)), 2)) }
  s
}
#canvas(length: 0.75cm, {
  import draw: *
  let seg(x0, x1, name, bs, val, lo, hi, new) = {
    rect((x0, 0), (x1, 1.2), stroke: 1.1pt + if new { accent } else { ink },
      fill: if new { accent.lighten(88%) } else { grey })
    content(((x0 + x1) / 2, 0.6), text(font: "DejaVu Sans Mono", size: 7pt, bs))
    content(((x0 + x1) / 2, 1.9), text(weight: "bold", name))
    content(((x0 + x1) / 2, -0.8), small[取值 #val，第 #hi 到 #lo 位])
  }
  seg(0, 8.5, [标记（17 位）], bits(tag, 17), [#tag], 15, 31, false)
  seg(8.5, 15.0, [组索引（9 位）], bits(index, 9), [#index], 6, 14, true)
  seg(15.0, 19.5, [块内偏移（6 位）], bits(offset, 6), [#offset], 0, 5, false)
  content((-0.2, 0.6), small[地址 0x00012A4C], anchor: "east")
})
