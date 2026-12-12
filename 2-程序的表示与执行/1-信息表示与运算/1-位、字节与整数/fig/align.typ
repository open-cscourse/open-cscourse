// 三个字段换一个次序，结构体就少占四个字节，少掉的全是填充。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.62
  let x0 = 2.9
  // cells 是若干 (占几格, 标签, 类别) 三元组，类别 "pad" 画成填充色
  let layout(y, cells, label, note) = {
    content((x0 - 0.2, y + 0.25), anchor: "east", mono(label))
    let k = 0
    for (n, name, kind) in cells {
      let a = x0 + k * cw
      let b = x0 + (k + n) * cw
      rect((a, y), (b, y + 0.5), radius: 0.05,
        stroke: 0.7pt + (if kind == "pad" { warn } else { accent }),
        fill: if kind == "pad" { warn.lighten(88%) } else { accent.lighten(88%) })
      content(((a + b) / 2, y + 0.25),
        small(text(fill: if kind == "pad" { warn } else { accent }, name)))
      k = k + n
    }
    content((x0 + 12 * cw + 0.25, y + 0.25), anchor: "west", small(note))
  }

  content((0, 4.6), anchor: "west",
    small[每一格是一个字节，格子上方的刻度是字段相对结构体开头的偏移])
  for k in range(13) {
    line((x0 + k * cw, 4.1), (x0 + k * cw, 4.25), stroke: 0.4pt + ink)
    if calc.rem(k, 4) == 0 and k < 12 {
      content((x0 + k * cw, 4.28), anchor: "south", small[#k])
    }
  }

  layout(3.5, ((1, "a", "f"), (3, "填充", "pad"), (4, "b", "f"), (1, "c", "f"), (3, "填充", "pad")),
    "char a; int b; char c;", [实测 12 字节])
  layout(2.7, ((1, "a", "f"), (1, "c", "f"), (2, "填充", "pad"), (4, "b", "f")),
    "char a; char c; int b;", [实测 8 字节])
  layout(1.9, ((1, "a", "f"), (4, "b", "f"), (1, "c", "f")),
    "加上 packed 属性", [实测 6 字节])

  content((0, 1.3), anchor: "west",
    small[红色的格子是编译器补上的填充，一百万个元素的数组上，上下两行差出 4 MB])
})
