// 第 1 步：以零结尾的字节序列，数组名与指针的差别，以及指针加一走多远。
// 图中的三个 sizeof 和三个步长由 ../code/w1.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.62
  content((0, 4.55), anchor: "west", small[#mono("char word[32]")：键存在这里，结尾的零也要占一格])
  cells(draw, 0, 3.75, cw, 0.5, ("t", "h", "e", "\\0", "?", "?", "?", "?"), hit: (3,))
  content((8 * cw + 0.15, 4.0), anchor: "west", small[…（一共 32 格）])
  content((8 * cw + 0.15, 3.78), anchor: "north-west",
    small[#mono("sizeof word") 是 32，\ 数组名代表整个数组])

  unit(draw, (0, 2.3), (1.3, 2.8), mono("p"), new: true)
  line((0.65, 2.8), (0.65, 3.2), (0.3, 3.2), (0.3, 3.7), stroke: 0.9pt + accent,
    mark: arrow(accent))
  content((1.5, 2.55), anchor: "west",
    small[#mono("const char *p = word;") 数组在这里退化成了指向第 0 个元素的指针，\
      #mono("sizeof p") 是 8，它只是一个地址，长度无从问起])

  // 指针加一走多远
  line((0, 1.95), (11.6, 1.95), stroke: (paint: luma(190), dash: "dashed", thickness: 0.5pt))
  content((0, 1.75), anchor: "north-west", small[#mono("p + 1") 走一个元素，一个元素有多少字节由指针所指的类型决定])
  let bw = 0.42
  let bx = 2.9
  for (k, row) in ((0, [#mono("char *") ], 1, "1 字节"),
                   (1, [#mono("int32_t *")], 4, "4 字节"),
                   (2, [#mono("char *const *")], 8, "8 字节")).enumerate() {
    let y = 1.0 - row.at(0) * 0.46
    content((bx - 0.2, y + 0.16), anchor: "east", small(row.at(1)))
    for j in range(12) {
      rect((bx + j * bw, y), (bx + (j + 1) * bw, y + 0.32), stroke: 0.4pt + luma(150), fill: grey)
    }
    rect((bx, y), (bx + row.at(2) * bw, y + 0.32), stroke: 1pt + accent, fill: accent.lighten(86%))
    line((bx, y - 0.1), (bx + row.at(2) * bw, y - 0.1), stroke: 0.7pt + accent,
      mark: arrow(accent))
    content((bx + 12 * bw + 0.2, y + 0.16), anchor: "west",
      small(text(fill: accent, row.at(3))))
  }
})
