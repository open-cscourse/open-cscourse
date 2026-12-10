// 指令集是圈对程序员的约定。stage 0 约定，1 编码，2 循环，3 寄存器分组，4 异常，5 变长编码。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let mk = (end: ">", fill: ink, scale: 0.7)
#let mka = (end: ">", fill: accent, scale: 0.7)
#let mkb = (end: ">", fill: bad, scale: 0.7)
#let P(r, a) = (r * calc.cos(a * 1deg), r * calc.sin(a * 1deg))
#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    // 圈：从 PC 出发又回到 PC。左边是约定的状态，右边是被约定隐藏起来的实现
    let R = 2.2
    for k in range(8) {
      let a0 = 90 - 45 * k - 4
      let a1 = 90 - 45 * (k + 1) + 4
      arc(P(R, a0), start: a0 * 1deg, stop: a1 * 1deg, radius: R, stroke: 1.6pt + ink, mark: (end: ">", fill: ink, scale: 0.7))
    }
    rect((-0.55, R - 0.32), (0.55, R + 0.32), fill: white, stroke: 1.2pt + ink, radius: 0.06)
    content((0, R), text(weight: "bold")[PC])
    content((0, 0.6), [每个周期一条指令])
    content((0, -0.3), text(size: 8pt)[读 PC 处的指令])
    content((0, -0.8), text(size: 8pt)[改写状态，算出新 PC])
    rect((-9.5, -1.7), (-4.0, 1.7), radius: 0.15, stroke: 1.4pt + accent, fill: accent.lighten(90%))
    content((-6.75, 1.2), text(fill: accent, weight: "bold")[约定规定的程序员可见状态])
    content((-6.75, 0.25), text(size: 8.5pt)[程序计数器 PC])
    content((-6.75, -0.35), text(size: 8.5pt)[32 个通用寄存器])
    content((-6.75, -0.95), text(size: 8.5pt)[内存与控制状态寄存器])
    line((-4.0, 0), (-2.6, 0), stroke: 1.1pt + accent, mark: mka)
    rect((4.0, -1.7), (9.5, 1.7), radius: 0.15, stroke: (paint: ink, thickness: 1.2pt, dash: "dashed"), fill: luma(245))
    content((6.75, 1.2), text(weight: "bold")[约定不规定的实现])
    content((6.75, 0.25), text(size: 8.5pt)[流水线、乱序、缓存]) 
    content((6.75, -0.35), text(size: 8.5pt)[多发射、预测、多核])
    content((6.75, -0.95), text(size: 8.5pt)[只要结果如同一条条按序执行])
    line((4.0, 0), (2.6, 0), stroke: 1.1pt + ink, mark: mk)
  } else if stage == 1 {
    let u = 0.36
    let row(y, name, fields) = {
      content((-0.3, y + 0.4), anchor: "east", text(size: 9pt, weight: "bold")[#name])
      let x = 0
      for (w, t, c) in fields {
        rect((x * u, y), ((x + w) * u, y + 0.8), fill: c, stroke: 0.8pt + ink)
        content(((x + w / 2) * u, y + 0.4), text(size: 7.5pt)[#t])
        x += w
      }
    }
    let g = luma(235)
    let a1 = accent.lighten(80%)
    let a2 = accent.lighten(55%)
    let b1 = bad.lighten(80%)
    row(3.4, "R 型", ((7, "funct7", g), (5, "rs2", a1), (5, "rs1", a1), (3, [funct3], g), (5, "rd", a2), (7, "opcode", b1)))
    row(2.2, "I 型", ((12, "立即数 11:0", g), (5, "rs1", a1), (3, [funct3], g), (5, "rd", a2), (7, "opcode", b1)))
    row(1.0, "S 型", ((7, "imm 11:5", g), (5, "rs2", a1), (5, "rs1", a1), (3, [funct3], g), (5, "imm 4:0", g), (7, "opcode", b1)))
    for (i, t) in ((0, "31"), (7, "25"), (12, "20"), (17, "15"), (20, "12"), (25, "7"), (32, "0")) {
      content((i * u, 4.5), text(size: 7pt)[#t])
    }
    content((16 * u, 0.2), text(size: 8pt)[#raw("add x5, x6, x7") 编码为 #raw("0x007302B3")，#raw("lw x5, 8(x6)") 编码为 #raw("0x00832283")])
    content((16 * u, -0.5), text(size: 8pt)[操作码和源寄存器都在固定的位置，译码只需要取出这些字段])
  } else if stage == 2 {
    // 循环：条件分支把 PC 改回前面
    let code = (
      ("", "sum:", "li   a2, 0"), ("", "", "beqz a1, done"), ("", "loop:", "lw   a3, 0(a0)"),
      ("", "", "addi a0, a0, 4"), ("", "", "addi a1, a1, -1"), ("", "", "add  a2, a2, a3"),
      ("", "", "bnez a1, loop"), ("", "done:", "mv   a0, a2"), ("", "", "ret"),
    )
    for (i, (_, l, t)) in code.enumerate() {
      let y = -i * 0.75
      content((0, y), anchor: "west", text(size: 8.5pt, fill: accent, weight: "bold")[#raw(l)])
      content((1.7, y), anchor: "west", text(size: 8.5pt)[#raw(t)])
    }
    // 返回前面的箭头
    line((5.3, -4.5), (5.9, -4.5), (5.9, -1.5), (5.3, -1.5), stroke: 1.3pt + bad, mark: mkb)
    content((6.1, -3.0), anchor: "west", text(size: 8pt, fill: bad)[循环尾部的分支 \ 绝大多数时候往回跳])
    content((1.7, -6.9), anchor: "west", text(size: 8pt)[其余指令都让 PC 加 4，只有分支和跳转改变它])
  } else if stage == 3 {
    // 32 个整数寄存器按调用约定分组
    let grp = (
      ("zero", 0), ("ra", 1), ("sp", 2), ("gp", 3), ("tp", 4), ("t0", 5), ("t1", 6), ("t2", 7),
      ("s0", 8), ("s1", 9), ("a0", 10), ("a1", 11), ("a2", 12), ("a3", 13), ("a4", 14), ("a5", 15),
      ("a6", 16), ("a7", 17), ("s2", 18), ("s3", 19), ("s4", 20), ("s5", 21), ("s6", 22), ("s7", 23),
      ("s8", 24), ("s9", 25), ("s10", 26), ("s11", 27), ("t3", 28), ("t4", 29), ("t5", 30), ("t6", 31),
    )
    let col(n, i) = if n == "zero" or n in ("gp", "tp") { luma(225) } else if n == "ra" { bad.lighten(70%) } else if n == "sp" { bad.lighten(70%) } else if n.starts-with("a") { accent.lighten(55%) } else if n.starts-with("s") { accent.lighten(85%) } else { white }
    for (n, i) in grp {
      let x = calc.rem(i, 8) * 1.3
      let y = -calc.quo(i, 8) * 1.3
      rect((x, y), (x + 1.2, y + 1.1), fill: col(n, i), stroke: 0.9pt + ink)
      content((x + 0.6, y + 0.72), text(size: 8pt, weight: "bold")[#raw(n)])
      content((x + 0.6, y + 0.3), text(size: 6.5pt)[#raw("x" + str(i))])
    }
    let lg(x, y, c, t) = {
      rect((x, y), (x + 0.5, y + 0.5), fill: c, stroke: 0.8pt + ink)
      content((x + 0.7, y + 0.25), anchor: "west", text(size: 8pt)[#t])
    }
    lg(0, -5.9, accent.lighten(55%), [传参与返回值])
    lg(4.2, -5.9, white, [临时寄存器，调用者负责保存])
    lg(0, -6.6, accent.lighten(85%), [被调用者使用前保存，返回前恢复])
    lg(6.2, -6.6, bad.lighten(70%), [返回地址与栈指针])
    content((0, -7.4), anchor: "west", text(size: 8pt)[硬件只规定 #raw("jal") 把返回地址写进 #raw("ra")，其余分工是软件之间的约定])
  } else if stage == 4 {
    let box(x, w, t, fill: white, c: ink) = {
      rect((x, 2.2), (x + w, 3.2), fill: fill, stroke: 1.2pt + c)
      content((x + w / 2, 2.7), text(size: 8.5pt)[#t])
    }
    box(0, 1.6, [i1])
    box(2.2, 1.6, [i2])
    box(4.4, 3.6, [i3 访问非法地址], fill: bad.lighten(80%), c: bad)
    box(10.8, 1.8, [i3 或 i4])
    for x in (1.6, 3.8) { line((x, 2.7), (x + 0.6, 2.7), stroke: 1.1pt + ink, mark: mk) }
    line((8.0, 2.7), (10.8, 2.7), stroke: (paint: luma(160), dash: "dashed", thickness: 1pt))
    content((9.4, 3.05), text(size: 7.5pt, fill: luma(100))[原本的下一步])
    rect((3.0, -0.3), (9.4, 1.1), radius: 0.12, fill: accent.lighten(88%), stroke: 1.3pt + accent)
    content((6.2, 0.4), text(fill: accent, weight: "bold")[异常处理程序，运行在更高的特权级])
    line((5.6, 2.2), (5.6, 1.1), stroke: 1.3pt + bad, mark: mkb)
    content((5.8, 1.65), anchor: "west", text(size: 8pt, fill: bad)[PC 换成 #raw("mtvec")])
    line((9.4, 0.7), (11.7, 2.2), stroke: 1.3pt + accent, mark: mka)
    content((10.3, 0.7), anchor: "west", text(size: 8pt, fill: accent)[#raw("mret") 把 PC 换回 #raw("mepc")])
    content((3.0, -1.0), anchor: "west", text(size: 8pt)[#raw("mepc") 保存出错指令的地址，#raw("mcause") 保存出错的原因])
  } else if stage == 5 {
    // 同样的几条指令：x86-64 的长度各不相同，RISC-V 都是 4 字节
    let u = 0.55
    let ins(x0, y, n, t, c) = {
      for i in range(n) { rect((x0 + i * u, y), (x0 + (i + 1) * u, y + 0.7), fill: c, stroke: 0.8pt + ink) }
      content((x0 + n * u / 2, y + 0.35), text(size: 6.5pt)[#t])
    }
    content((-0.3, 3.0), anchor: "east", text(weight: "bold")[x86-64])
    let items = (("ret", 1), ("add rax,rbx", 3), ("mov rax,[rbp-8]", 4), ("add [rbx+rcx*8+16],5", 6), ("mov rax,imm64", 10))
    let x = 0
    let ys = 2.5
    for (t, n) in items {
      rect((x, ys), (x + n * u, ys + 0.7), fill: accent.lighten(80%), stroke: 1pt + accent)
      for i in range(1, n) { line((x + i * u, ys), (x + i * u, ys + 0.7), stroke: 0.4pt + accent) }
      content((x + n * u / 2, ys + 1.15), text(size: 7pt)[#raw(t)])
      content((x + n * u / 2, ys + 0.35), text(size: 7.5pt)[#n])
      x += n * u + 0.12
    }
    content((-0.3, 0.7), anchor: "east", text(weight: "bold")[RISC-V])
    let x2 = 0
    for k in range(5) {
      rect((x2, 0.35), (x2 + 4 * u, 1.05), fill: luma(235), stroke: 1pt + ink)
      for i in range(1, 4) { line((x2 + i * u, 0.35), (x2 + i * u, 1.05), stroke: 0.4pt + ink) }
      content((x2 + 2 * u, 0.7), text(size: 7.5pt)[4])
      x2 += 4 * u + 0.12
    }
    content((5, -0.2), text(size: 8pt)[每格是一个字节。第 k 条指令从 4k 开始，定长使得可以同时译码好几条])
  }
})
