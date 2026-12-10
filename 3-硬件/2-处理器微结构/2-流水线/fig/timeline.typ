// 流水线的时空图：纵向是指令，横向是时钟周期，格子里是该指令此刻所处的阶段。
// 用法：typst compile --root <仓库根> --input fig=ideal timeline.typ timeline-ideal.svg
// 蓝色表示这一步新加的内容，红色表示错误或被冲刷的指令，灰色是普通的阶段格子。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#let which = sys.inputs.at("fig", default: "ideal")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#let S = ("IF", "ID", "EX", "MEM", "WB")
// 一条指令正常走过五级：从第 c 个周期开始取指
#let go(c, skip: ()) = S.enumerate().map(((i, s)) => (c + i, s)).filter(t => t.at(0) not in skip)
// 单元格样式：n 普通，a 新增（蓝），k 被冲刷（红）
#let figs = (
  ideal: (
    rows: (
      ("addi x1, x0, 5", ((1, "IF"), (2, "ID"), (3, "EX"), (4, "MEM"), (5, "WB", "a"))),
      ("nop", go(2)),
      ("nop", go(3)),
      ("add x2, x1, x1", ((4, "IF"), (5, "ID", "a"), (6, "EX"), (7, "MEM"), (8, "WB"))),
    ),
    arrows: (),
    note: (1, "两个蓝色格子在同一个周期：寄存器堆在前半个周期写入，译码级在后半个周期读到新值。", "a"),
    n: 8),
  hazard: (
    rows: (
      ("addi x1, x0, 5", go(1)),
      ("add x2, x1, x1", go(2)),
      ("sub x3, x1, x2", go(3)),
      ("add x4, x1, x1", go(4)),
    ),
    arrows: ((0, 5, "w", 1, 3, "n", "k"), (0, 5, "w", 2, 4, "n", "k")),
    note: (1, "x1 在第 5 个周期才写进寄存器堆，第二、三条指令读到的是旧值。", "k"),
    n: 8),
  stall: (
    rows: (
      ("addi x1, x0, 5", go(1)),
      ("add x2, x1, x1", ((2, "IF"), (3, "ID", "a"), (4, "ID", "a"), (5, "ID"), (6, "EX"), (7, "MEM"), (8, "WB"))),
      ("addi x4, x0, 1", ((3, "IF", "a"), (4, "IF", "a"), (5, "IF"), (6, "ID"), (7, "EX"), (8, "MEM"), (9, "WB"))),
    ),
    arrows: (),
    note: (1, "蓝色格子是停顿的周期：add 的译码重复两次，后面的指令也跟着推迟。", "a"),
    n: 9),
  fwd: (
    rows: (
      ("addi x1, x0, 5", go(1)),
      ("add x2, x1, x1", go(2)),
      ("sub x3, x1, x2", go(3)),
    ),
    arrows: ((0, 3, "e", 1, 4, "w", "a", "gap"), (1, 4, "e", 2, 5, "w", "a", "gap"),
             (0, 5, "w", 2, 5, "w", "a", "gap")),
    note: (1, "结果从流水线寄存器直接送回执行级的输入，不必等到写回。", "a"),
    n: 7),
  lu: (
    rows: (
      ("lw x1, 512(x0)", go(1)),
      ("add x2, x1, x1", ((2, "IF"), (3, "ID"), (4, "ID", "a"), (5, "EX"), (6, "MEM"), (7, "WB"))),
      ("addi x4, x0, 1", ((3, "IF"), (4, "IF", "a"), (5, "ID"), (6, "EX"), (7, "MEM"), (8, "WB"))),
    ),
    arrows: ((0, 4, "e", 1, 5, "w", "a", "gap"),),
    note: (1, "lw 的数据在访存级结束时才得到，add 只能晚一个周期进入执行级，再从 MEM/WB 前递。", "a"),
    n: 8),
  flush: (
    rows: (
      ("beq x1, x2, L", go(1)),
      ("add x3, x3, x3　错误路径", ((2, "IF"), (3, "ID", "k"))),
      ("addi x4, x4, 1　错误路径", ((3, "IF", "k"),)),
      ("sw x1, 0(x0)　跳转目标 L", go(4)),
    ),
    arrows: ((0, 3, "e", 3, 4, "w", "a", "gap"),),
    note: (1, "执行级发现分支成立时，已经取进来的两条错误路径指令被冲刷，下个周期从目标处取指。", "a"),
    n: 8),
  exc: (
    rows: (
      ("非法指令", go(1)),
      ("sw x1, 600(x0)", ((2, "IF"), (3, "ID"), (4, "EX"), (5, "MEM", "k"))),
      ("addi x2, x0, 1", ((3, "IF"), (4, "ID"), (5, "EX", "k"))),
      ("add x3, x1, x2", ((4, "IF"), (5, "ID", "k"))),
      ("add x4, x1, x2", ((5, "IF", "k"),)),
      ("addi x20, x20, 1　处理程序", go(6)),
    ),
    arrows: ((0, 5, "e", 5, 6, "w", "a", "gap"),),
    note: (1, "写回级发现异常时，后面所有的指令作废，包括这个周期正在访存的 sw，PC 改为处理程序的入口。", "a"),
    n: 10),
)

#let cw = 1.35    // 一个周期占的宽度，包括格子之间的间隙
#let gap = 0.3    // 格子之间的间隙
#let ch = 0.6     // 格子高
#let pitch = 0.85 // 行距
#let lw = 5.2     // 标签区宽

#canvas(length: 0.75cm, {
  import draw: *
  if which == "compare" {
    // 单周期与流水线的对比，横轴按皮秒
    let u = 0.0125
    let names = ("lw", "add", "sw")
    let cols = (accent.lighten(30%), accent.lighten(50%), accent.lighten(30%), accent.lighten(50%), accent.lighten(30%))
    let ds = (200, 100, 200, 200, 100)
    let sn = ("取指", "译码", "执行", "访存", "写回")
    content((-0.3, 0.55), anchor: "east", text(weight: "bold")[单周期：每 800 ps 完成一条指令])
    for i in range(3) {
      let y = -i * pitch - 0.3
      content((-0.3, y), anchor: "east", raw(names.at(i)))
      rect((i * 800 * u, y - 0.3), ((i + 1) * 800 * u, y + 0.3), fill: luma(235), stroke: 0.7pt + ink)
      content(((i + 0.5) * 800 * u, y), "一条指令用一个很长的周期")
    }
    let y0 = -3 * pitch - 0.8
    content((-0.3, y0 + 0.55), anchor: "east", text(weight: "bold")[流水线：每 200 ps 完成一条指令])
    for i in range(3) {
      let y = y0 - i * pitch - 0.3
      content((-0.3, y), anchor: "east", raw(names.at(i)))
      for k in range(5) {
        let x = (i + k) * 200 * u
        rect((x, y - 0.3), (x + 200 * u, y + 0.3), fill: cols.at(k), stroke: 0.7pt + white)
        content((x + 100 * u, y), text(fill: white, weight: "bold", sn.at(k)))
      }
    }
    let yb = y0 - 3 * pitch - 0.2
    line((0, yb), (800 * 3 * u + 0.4, yb), stroke: 0.6pt + ink, mark: (end: ">", fill: ink, scale: 0.6))
    content((800 * 3 * u + 0.5, yb), anchor: "west", [时间])
    for t in (0, 800, 1600, 2400) {
      line((t * u, yb), (t * u, yb - 0.15), stroke: 0.6pt + ink)
      content((t * u, yb - 0.2), anchor: "north", text(size: 6.5pt)[#t ps])
    }
  } else {
    let f = figs.at(which)
    let pos(r, c, a) = {
      let x0 = lw + (c - 1) * cw
      let y1 = -r * pitch
      let y0 = y1 - ch
      let x1 = x0 + cw - gap
      if a == "n" { ((x0 + x1) / 2, y1) }
      else if a == "s" { ((x0 + x1) / 2, y0) }
      else if a == "e" { (x1, (y0 + y1) / 2) }
      else if a == "w" { (x0, (y0 + y1) / 2) }
      else { ((x0 + x1) / 2, (y0 + y1) / 2) }
    }
    // 周期编号
    for c in range(1, f.n + 1) {
      content(pos(-1, c, "c"), text(size: 6.5pt, fill: luma(100))[#c])
    }
    content((lw - 0.3, pos(-1, 1, "c").at(1)), anchor: "east", text(size: 6.5pt, fill: luma(100))[时钟周期])
    for (r, (label, cells)) in f.rows.enumerate() {
      content((lw - 0.3, pos(r, 1, "c").at(1)), anchor: "east", raw(label))
      for t in cells {
        let (c, name) = (t.at(0), t.at(1))
        let k = if t.len() > 2 { t.at(2) } else { "n" }
        let col = if k == "a" { accent } else if k == "k" { bad } else { ink }
        let fill = if k == "a" { accent.lighten(85%) } else if k == "k" { bad.lighten(88%) } else { luma(238) }
        let (x, y) = pos(r, c, "w")
        rect((x, y - ch / 2), (x + cw - gap, y + ch / 2), fill: fill, stroke: 0.8pt + col, radius: 0.08)
        content(pos(r, c, "c"), text(size: 6.5pt, fill: col, if k == "k" { name + " ×" } else { name }))
      }
    }
    for a in f.arrows {
      let col = if a.at(6) == "a" { accent } else if a.at(6) == "k" { bad } else { ink }
      let p0 = pos(a.at(0), a.at(1), a.at(2))
      let p1 = pos(a.at(3), a.at(4), a.at(5))
      let pts = if a.len() > 7 {
        let gx = if a.at(2) == "e" { p0.at(0) + gap / 2 } else { p0.at(0) - gap / 2 }
        (p0, (gx, p0.at(1)), (gx, p1.at(1)), p1)
      } else { (p0, p1) }
      line(..pts, stroke: 1.2pt + col, mark: (end: ">", fill: col, scale: 0.6))
    }
    if "note" in f {
      let (_, body, k) = f.note
      let col = if k == "k" { bad } else { accent }
      content((0, -f.rows.len() * pitch + 0.05), anchor: "north-west",
        box(width: (lw + f.n * cw - gap) * 0.75cm, text(size: 6.5pt, fill: col, body)))
    }
  }
})
