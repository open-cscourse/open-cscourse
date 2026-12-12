// 同一串字节，换五份约定去读，读出来是五样完全不同的东西。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bytes = ("e4", "b8", "ad", "e6", "96", "87", "21", "00")
  let x0 = 2.6
  let cw = 0.62
  // 内存里的八个字节，前四个是下面要反复解释的那一个 32 位的字
  content((x0 - 0.15, 5.1), anchor: "east", small[内存里的八个字节])
  for (k, b) in bytes.enumerate() {
    let x = x0 + k * cw
    let hit = k < 4
    rect((x, 4.85), (x + cw, 5.35), radius: 0.05,
      stroke: (if hit { 1pt + accent } else { 0.6pt + ink }),
      fill: if hit { accent.lighten(85%) } else { grey })
    content((x + cw / 2, 5.1), mono(b))
    content((x + cw / 2, 5.42), anchor: "south", small[#k])
  }
  content((x0 + 8 * cw + 0.15, 5.1), anchor: "west", small[地址从左往右增大])

  // 五份约定，各自读出一个结果
  let rows = (
    ("按 32 位无符号整数读", "3870144740", false),
    ("按 32 位有符号整数读", "-424822556", false),
    ("按 32 位 IEEE 754 浮点数读", "-4.102e+23", false),
    ("按四个 Latin-1 字符读", "228, 184, 173, 230", false),
    ("按 UTF-8 文本读", "“中”，再加上“文”的第一个字节", true),
  )
  let top = 3.95
  let last = top - 4 * 0.62
  // 从那四个字节引一条主干下来，再分给五份约定
  line((x0 + 2 * cw, 4.85), (x0 + 2 * cw, 4.55), (1.6, 4.55), (1.6, last + 0.25),
    stroke: 0.8pt + accent)
  for (k, (name, val, wide)) in rows.enumerate() {
    let y = top - k * 0.62
    line((1.6, y + 0.25), (2.0, y + 0.25), mark: arrow(accent), stroke: 0.8pt + accent)
    rect((2.0, y), (6.4, y + 0.5), radius: 0.05, stroke: 0.6pt + ink, fill: grey)
    content((2.15, y + 0.25), anchor: "west", small(name))
    rect((6.8, y), (if wide { 11.6 } else { 9.6 }, y + 0.5), radius: 0.05,
      stroke: 0.8pt + accent, fill: accent.lighten(90%))
    content((6.95, y + 0.25), anchor: "west",
      if wide { small(val) } else { mono(val) })
    line((6.4, y + 0.25), (6.8, y + 0.25), mark: arrow(ink), stroke: 0.6pt + ink)
  }
})
