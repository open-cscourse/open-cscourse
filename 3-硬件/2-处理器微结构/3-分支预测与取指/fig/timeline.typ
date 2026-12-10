// 前端的损失：纵向是指令，横向是时钟周期，格子里是该指令此刻所处的阶段。
// 用法：typst compile --root <仓库根> --input fig=cases timeline.typ timeline-cases.svg
// 蓝色表示这一步新加的内容，红色表示被冲刷的指令，灰色是普通的阶段格子。
#import "@preview/cetz:0.5.3": canvas, draw
#import "common.typ": *
#show: setup
#let which = sys.inputs.at("fig", default: "cases")

#let S = ("IF", "ID", "EX", "MEM", "WB")
// 一条指令正常走过五级：从第 c 个周期开始取指
#let go(c) = S.enumerate().map(((i, s)) => (c + i, s))
// 每个图由若干段组成，每段是（标题，行，附注）；一行是（标签，格子），格子是（周期，阶段名，样式）：n 普通，a 新增，k 被冲刷
#let figs = (
  miss: (
    n: 8,
    secs: (
      ([不预测：每次跳转都在执行级才发现，损失两个周期], (
        ("beq x1, x2, L", go(1)),
        ("pc+4 处的指令　错误路径", ((2, "IF"), (3, "ID", "k"))),
        ("pc+8 处的指令　错误路径", ((3, "IF", "k"),)),
        ("L 处的指令　跳转目标", go(4)),
      ), "a"),
    )),
  cases: (
    n: 8,
    secs: (
      ([预测不跳转，实际也不跳转：没有损失], (
        ("beq x1, x2, L", go(1)),
        ("pc+4 处的指令", go(2)),
        ("pc+8 处的指令", go(3)),
      ), "n"),
      ([译码级预测跳转并给出目标，预测正确：损失一个周期], (
        ("beq x1, x2, L", ((1, "IF"), (2, "ID", "a"), (3, "EX"), (4, "MEM"), (5, "WB"))),
        ("pc+4 处的指令　作废", ((2, "IF", "k"),)),
        ("L 处的指令　跳转目标", go(3)),
      ), "a"),
      ([预测错误，执行级发现：损失两个周期], (
        ("beq x1, x2, L", ((1, "IF"), (2, "ID"), (3, "EX", "a"), (4, "MEM"), (5, "WB"))),
        ("pc+4 处的指令　错误路径", ((2, "IF"), (3, "ID", "k"))),
        ("pc+8 处的指令　错误路径", ((3, "IF", "k"),)),
        ("正确路径上的指令", go(4)),
      ), "n"),
    )),
  btb: (
    n: 7,
    secs: (
      ([BTB 命中：取指级就从记录的目标取指，没有损失], (
        ("beq x1, x2, L", ((1, "IF", "a"), (2, "ID"), (3, "EX"), (4, "MEM"), (5, "WB"))),
        ("L 处的指令　跳转目标", ((2, "IF", "a"), (3, "ID"), (4, "EX"), (5, "MEM"), (6, "WB"))),
        ("L+4 处的指令", go(3)),
      ), "a"),
      ([BTB 没有命中：要等译码级算出目标，损失一个周期], (
        ("beq x1, x2, L", go(1)),
        ("pc+4 处的指令　作废", ((2, "IF", "k"),)),
        ("L 处的指令　跳转目标", go(3)),
      ), "n"),
    )),
)

#let cw = 1.35    // 一个周期占的宽度，包括格子之间的间隙
#let gap = 0.3    // 格子之间的间隙
#let ch = 0.6     // 格子高
#let pitch = 0.85 // 行距
#let lw = 6.6     // 标签区宽

#canvas(length: 0.75cm, {
  import draw: *
  let f = figs.at(which)
  let y = 0.0
  // 周期编号
  for c in range(1, f.n + 1) {
    content((lw + (c - 1) * cw + (cw - gap) / 2, 0.2), text(size: 6.5pt, fill: luma(100))[#c])
  }
  content((lw - 0.3, 0.2), anchor: "east", text(size: 6.5pt, fill: luma(100))[时钟周期])
  y -= 0.7
  for (title, rows, k0) in f.secs {
    content((0, y), anchor: "west", text(weight: "bold", fill: if k0 == "a" { accent } else { ink }, title))
    y -= 0.75
    for (label, cells) in rows {
      content((lw - 0.3, y - ch / 2), anchor: "east", raw(label))
      for t in cells {
        let (c, name) = (t.at(0), t.at(1))
        let k = if t.len() > 2 { t.at(2) } else { "n" }
        let col = if k == "a" { accent } else if k == "k" { bad } else { ink }
        let fill = if k == "a" { accent.lighten(85%) } else if k == "k" { bad.lighten(88%) } else { luma(238) }
        let x = lw + (c - 1) * cw
        rect((x, y), (x + cw - gap, y - ch), fill: fill, stroke: 0.8pt + col, radius: 0.08)
        content((x + (cw - gap) / 2, y - ch / 2), text(size: 6.5pt, fill: col, if k == "k" { name + " ×" } else { name }))
      }
      y -= pitch
    }
    y -= 0.35
  }
})
