// 3.2.1 第 7 步的单周期处理器（复制自 3.2.1 的 datapath.typ，固定为第 7 步），
// 加上 cpu.v 里的模块实例和线名。蓝框的部件是 cpu.v 实例化的三个子模块，蓝色的字是实例名和 cpu.v 里的线名；
// 两块存储器不在 cpu 模块里，由测试平台 tb_cpu.v 提供，画成灰色虚线框。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let stage = 7
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#let has(f, t: 99) = stage >= f and stage <= t
#let col(f) = ink
#let st(f) = 0.8pt + ink
#let statefill = luma(235)

#canvas(length: 0.75cm, {
  import draw: *
  // 连线：f 是出现的阶段，t 是最后存在的阶段
  // from：从哪个阶段开始画（默认就是 f）；颜色仍按 f 判断是否为新加
  let wire(f, ..pts, t: 99, from: none, arrow: true) = if has(if from == none { f } else { from }, t: t) {
    line(..pts, stroke: st(f), mark: if arrow { (end: ">", fill: col(f), scale: 0.6) } else { none })
  }
  let dot(f, p, t: 99) = if has(f, t: t) { circle(p, radius: 0.07, fill: col(f), stroke: none) }
  let unit(f, a, b, body, state: false, t: 99, outside: false) = if has(f, t: t) {
    rect(a, b, radius: 0.12, stroke: if outside { (paint: ink.lighten(40%), thickness: 0.8pt, dash: "dashed") } else { st(f) },
      fill: if state { statefill } else { white })
    content((a, 50%, b), align(center, body))
  }
  let mux(f, x, y0, y1, t: 99) = if has(f, t: t) {
    rect((x, y0), (x + 0.5, y1), radius: 0.25, stroke: st(f),
      fill: white)
  }
  let sig(f, p, body, t: 99, anchor: "center") = if has(f, t: t) {
    content(p, text(size: 6.5pt, fill: ink.lighten(25%), style: "italic", body), anchor: anchor)
  }
  let lbl(f, p, body, anchor: "south", t: 99) = if has(f, t: t) {
    content(p, text(size: 6.5pt, fill: col(f), body), anchor: anchor, padding: 0.08)
  }
  let small(body) = text(size: 6pt, body)

  // ================= PC 与 PC+4 =================
  unit(0, (1.2, 4.0), (2.2, 5.0), [*PC*], state: true)
  wire(0, (2.2, 4.5), (2.6, 4.5), (2.6, 7.2), (3.0, 7.2))
  unit(0, (3.0, 6.8), (4.0, 7.6), [+4])
  wire(0, (4.0, 7.2), (4.4, 7.2), (4.4, 8.2), (-0.4, 8.2), (-0.4, 4.5), (1.2, 4.5), t: 4)
  wire(0, (4.0, 7.2), (4.4, 7.2), (4.4, 8.2), (-0.4, 8.2), (-0.4, 4.9), (0, 4.9), from: 5)
  lbl(0, (1.8, 8.2), [PC+4])

  // PCSel（第 5 步出现，第 8 步再加两路）
  mux(5, 0, 3.8, 5.2, t: 7)
  mux(8, 0, 3.8, 6.0)
  wire(5, (0.5, 4.5), (1.2, 4.5))
  sig(5, (0.25, 3.45), [PCSel])

  // ================= 取指 =================
  dot(1, (2.6, 4.5))
  wire(1, (2.6, 4.5), (3.2, 4.5))
  unit(1, (3.2, 2.8), (5.2, 5.2), [IMEM\ #small[指令存储器]], state: true, outside: true)
  wire(1, (5.2, 4.0), (6.2, 4.0), t: 1)
  lbl(1, (5.7, 4.0), [指令], t: 1)
  if stage == 1 { content((6.3, 4.0), text(size: 6.5pt, fill: accent)[还没有人用它], anchor: "west") }

  // ================= 指令总线与译码 =================
  if has(2) {
    line((5.2, 4.0), (6.2, 4.0), stroke: st(1))
    line((6.2, 4.0), (6.2, 6.1), stroke: st(2))
    content((5.7, 4.0), text(size: 6.5pt, fill: accent, raw("inst")), anchor: "south", padding: 0.08)
  }
  if has(3) { line((6.2, 1.6), (6.2, 4.0), stroke: st(3)); line((6.2, 6.1), (6.2, 9.4), stroke: st(3)) }
  wire(2, (6.2, 6.1), (7.0, 6.1)); lbl(2, (6.6, 6.1), [rs1])
  wire(2, (6.2, 5.3), (7.0, 5.3)); lbl(2, (6.6, 5.3), [rs2])
  wire(2, (6.2, 4.5), (7.0, 4.5)); lbl(2, (6.6, 4.5), [rd])
  wire(3, (6.2, 1.6), (7.0, 1.6))
  wire(3, (6.2, 9.4), (7.0, 9.4)); lbl(3, (6.1, 9.4), [opcode], anchor: "south-east")

  // 控制
  unit(3, (7.0, 9.0), (22.6, 9.8), t: 6,
    [*控制逻辑*　#small[根据 opcode 产生各个控制信号（蓝色小字）]])
  unit(7, (7.0, 9.0), (22.6, 9.8),
    [*控制存储器（ROM）*　#small[以 opcode 为地址，每个字就是一组控制信号]])

  // ================= 寄存器堆 =================
  unit(2, (7.0, 3.4), (9.4, 6.6), [*RegFile*\ #small[寄存器堆]], state: true)
  sig(4, (8.2, 6.9), [RegWEn])
  content((9.5, 6.3), text(size: 6.5pt, fill: accent, raw("ra")), anchor: "south-west", padding: 0.08)
  content((9.5, 4.3), text(size: 6.5pt, fill: accent, raw("rb")), anchor: "south-west", padding: 0.08)

  // 立即数
  unit(3, (7.0, 1.0), (9.4, 2.2), [ImmGen\ #small[立即数生成]])
  sig(4, (8.2, 0.7), [ImmSel])
  wire(3, (9.4, 1.6), (12.2, 1.6), (12.2, 3.7), (12.6, 3.7))

  // ================= ALU 的两个输入 =================
  wire(2, (9.4, 6.3), (13.6, 6.3), t: 4)
  wire(2, (9.4, 6.3), (12.6, 6.3), from: 5)
  wire(2, (9.4, 4.3), (13.6, 4.3), t: 2)
  wire(2, (9.4, 4.3), (12.6, 4.3), from: 3)
  mux(5, 12.6, 5.9, 7.2); sig(5, (12.85, 7.45), [ASel])
  wire(5, (13.1, 6.55), (13.6, 6.55))
  mux(3, 12.6, 3.4, 4.6); sig(3, (12.85, 3.15), [BSel])
  wire(3, (13.1, 4.0), (13.6, 4.0))
  // PC 送 ASel
  wire(5, (2.6, 7.2), (2.6, 8.6), (12.4, 8.6), (12.4, 6.9), (12.6, 6.9))
  dot(5, (2.6, 7.2)); lbl(5, (8.0, 8.6), [PC])

  // ALU
  if has(2) {
    line((13.6, 3.4), (14.8, 4.3), (14.8, 6.3), (13.6, 7.2), (13.6, 5.6), (13.9, 5.3), (13.6, 5.0),
      close: true, stroke: st(2), fill: white)
    content((14.3, 5.3), [*ALU*])
  }
  sig(7, (14.2, 3.1), [ALUSel])

  // ================= ALU 结果与写回 =================
  wire(2, (14.8, 5.3), (15.6, 5.3), arrow: false)
  wire(2, (15.6, 5.3), (15.6, 6.2), (19.6, 6.2), (19.6, 3.7), (22.0, 3.7), (22.0, -0.6),
    (6.6, -0.6), (6.6, 3.8), (7.0, 3.8), t: 3)
  wire(2, (15.6, 5.3), (15.6, 6.2), (19.6, 6.2), (19.6, 3.7), (21.0, 3.7), from: 4)
  content((17.6, 6.2), text(size: 6.5pt, fill: accent, raw("alu_out")), anchor: "south", padding: 0.08)
  content((14, -0.6), text(size: 6.5pt, fill: accent, raw("wb")), anchor: "north", padding: 0.08)

  // ================= 数据存储器 =================
  dot(4, (15.6, 5.3))
  wire(4, (15.6, 5.3), (15.6, 4.8), (16.0, 4.8))
  unit(4, (16.0, 2.6), (18.2, 5.4), [DMEM\ #small[数据存储器]], state: true, outside: true)
  sig(4, (17.1, 5.7), [MemRW])
  lbl(4, (16.05, 5.05), [地址], anchor: "west")
  dot(4, (10.3, 4.3))
  wire(4, (10.3, 4.3), (10.3, 2.6), (15.4, 2.6), (15.4, 3.2), (16.0, 3.2))
  lbl(4, (16.05, 3.2), [写数据], anchor: "west")
  wire(4, (18.2, 4.0), (18.8, 4.0), (18.8, 3.0), (21.0, 3.0))
  mux(4, 21.0, 2.6, 4.6); sig(4, (21.25, 4.95), [WBSel])
  wire(4, (21.5, 3.6), (22.0, 3.6), (22.0, -0.6), (6.6, -0.6), (6.6, 3.8), (7.0, 3.8))

  // ================= 分支 =================
  unit(5, (10.6, 6.9), (12.2, 7.9), [比较器])
  dot(5, (10.0, 6.3))
  wire(5, (10.0, 6.3), (10.0, 7.6), (10.6, 7.6))
  wire(5, (10.3, 4.3), (10.3, 7.2), (10.6, 7.2))
  dot(5, (10.3, 4.3))
  wire(5, (11.4, 7.9), (11.4, 9.0)); sig(5, (11.5, 8.3), [BrEq], anchor: "west")
  dot(5, (19.6, 3.7))
  wire(5, (19.6, 3.7), (19.6, -0.2), (-0.7, -0.2), (-0.7, 4.1), (0, 4.1))
  lbl(5, (9, -0.2), [跳转目标], anchor: "north")

  // ================= jal：PC+4 写回 =================
  dot(6, (4.4, 8.2))
  wire(6, (4.4, 8.2), (20.6, 8.2), (20.6, 4.3), (21.0, 4.3))

  // ================= 异常：CSR =================
  unit(8, (-3.6, 5.2), (-1.6, 7.0), [CSR\ #small[mtvec mepc\ mcause]], state: true)
  wire(8, (1.7, 5.0), (1.7, 7.7), (-2.6, 7.7), (-2.6, 7.0))
  lbl(8, (-0.3, 7.7), [PC 存入 mepc])
  wire(8, (-1.6, 5.75), (0, 5.75)); lbl(8, (-1.0, 5.75), [mepc])
  wire(8, (-1.6, 5.35), (0, 5.35)); lbl(8, (-1.0, 5.35), [mtvec], anchor: "north")

  // ================= cpu.v 的模块实例与线名 =================
  let name(p, body, anchor) = content(p, text(size: 6.5pt, fill: accent, raw(body)), anchor: anchor, padding: 0.08)
  rect((7.0, 9.0), (22.6, 9.8), radius: 0.12, stroke: 1.4pt + accent)
  name((22.6, 9.8), "control ctl", "south-east")
  rect((7.0, 3.4), (9.4, 6.6), radius: 0.12, stroke: 1.4pt + accent)
  name((7.0, 3.4), "regfile rf", "north-west")
  line((13.6, 3.4), (14.8, 4.3), (14.8, 6.3), (13.6, 7.2), (13.6, 5.6), (13.9, 5.3), (13.6, 5.0),
    close: true, stroke: 1.4pt + accent)
  name((14.8, 6.3), "alu alu0", "south-west")
  content((4.2, 2.8), text(size: 6pt, fill: ink.lighten(30%))[在 tb_cpu.v 中], anchor: "north", padding: 0.08)
  content((17.1, 2.6), text(size: 6pt, fill: ink.lighten(30%))[在 tb_cpu.v 中], anchor: "north", padding: 0.08)
  name((10.8, 1.6), "imm", "south")
})
