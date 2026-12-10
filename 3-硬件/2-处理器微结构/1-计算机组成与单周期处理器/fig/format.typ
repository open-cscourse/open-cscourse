// 一种 RV32I 指令格式，以及一条实例指令的 32 位编码。
//   typst compile --root <仓库根> --input fmt=R format.typ format-R.svg
// 实例指令的机器码由 code/asm.py 生成并校验。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let fmt = sys.inputs.at("fmt", default: "R")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

// 每种格式：(字段列表 (高位, 低位, 名字, 实例中的含义), 实例汇编, 实例机器码)
#let formats = (
  R: ((
    (31, 25, "funct7", [0 表示 add\ 32 表示 sub]), (24, 20, "rs2", [x2]), (19, 15, "rs1", [x1]),
    (14, 12, "funct3", [0]), (11, 7, "rd", [x3]), (6, 0, "opcode", [0x33\ R 型运算]),
  ), "add x3, x1, x2", 2130355),
  I: ((
    (31, 20, "imm[11:0]", [−13]), (19, 15, "rs1", [x3]),
    (14, 12, "funct3", [0]), (11, 7, "rd", [x4]), (6, 0, "opcode", [0x13\ 立即数运算]),
  ), "addi x4, x3, -13", 4281434643),
  S: ((
    (31, 25, "imm[11:5]", [合起来\ 是 −8]), (24, 20, "rs2", [x1\ 要存的值]), (19, 15, "rs1", [x2\ 基址]),
    (14, 12, "funct3", [2 表示字]), (11, 7, "imm[4:0]", [合起来\ 是 −8]), (6, 0, "opcode", [0x23\ store]),
  ), "sw x1, -8(x2)", 4262538275),
  B: ((
    (31, 31, "imm[12]", []), (30, 25, "imm[10:5]", []), (24, 20, "rs2", [x0]), (19, 15, "rs1", [x2]),
    (14, 12, "funct3", [0 表示 beq]), (11, 8, "imm[4:1]", [各段合起来\ 是 8]), (7, 7, "imm[11]", []),
    (6, 0, "opcode", [0x63\ branch]),
  ), "beq x2, x0, 8", 66659),
  J: ((
    (31, 31, "imm[20]", []), (30, 21, "imm[10:1]", [各段合起来是 12]), (20, 20, "imm[11]", []),
    (19, 12, "imm[19:12]", []), (11, 7, "rd", [x1]), (6, 0, "opcode", [0x6f\ jal]),
  ), "jal x1, 12", 12583151),
)
#let (fields, asm, word) = formats.at(fmt)
#let bit(i) = calc.rem(calc.quo(word, calc.pow(2, i)), 2)

#canvas(length: 0.42cm, {
  import draw: *
  let X(i) = 31 - i                      // 第 i 位左边缘的横坐标
  content((-0.4, 1.5), anchor: "east", text(weight: "bold", fill: accent)[#fmt 型])
  content((-0.4, -0.5), anchor: "east", raw(asm))
  for (k, (hi, lo, name, note)) in fields.enumerate() {
    let isimm = name.starts-with("imm")
    let f = if isimm { accent.lighten(80%) } else { luma(238) }
    let w = hi - lo + 1
    // 字段名
    rect((X(hi), 0.9), (X(lo) + 1, 2.1), fill: f, stroke: 0.6pt + ink)
    let label = if w <= 2 and name.contains("[") {
      let p = name.position("[")
      text(size: 5.5pt)[#name.slice(0, p)\ #name.slice(p)]
    } else { text(size: 7pt, name) }
    content((X(hi) + w / 2, 1.5), align(center, label))
    // 位号
    content((X(hi) + 0.5, 2.45), text(size: 5.5pt, fill: gray.darken(30%), str(hi)))
    if lo != hi { content((X(lo) + 0.5, 2.45), text(size: 5.5pt, fill: gray.darken(30%), str(lo))) }
    // 实例的每一位
    for i in range(lo, hi + 1) {
      rect((X(i), -1.0), (X(i) + 1, 0.0), fill: f, stroke: 0.4pt + gray)
      content((X(i) + 0.5, -0.5), raw(str(bit(i))))
    }
    rect((X(hi), -1.0), (X(lo) + 1, 0.0), stroke: 0.6pt + ink)
    if note != [] { content((X(hi) + w / 2, -1.3), anchor: "north", align(center, text(size: 6.5pt, note))) }
  }
})
