// 单周期 RV32I 数据通路。用法：
//   typst compile --root ../../../.. --input hl=lw datapath.typ datapath-lw.svg
// hl 取 none / add / lw / sw / beq，高亮该指令用到的连线与部件。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let hl = sys.inputs.at("hl", default: "none")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#let on(tags) = hl != "none" and (tags == "all" or hl in tags)
#let dim = if hl == "none" { ink } else { gray.lighten(20%) }
#let st(tags) = if on(tags) { 1.8pt + accent } else { 0.8pt + dim }
#let fl(tags) = if on(tags) { accent.lighten(85%) } else { white }

#canvas(length: 0.75cm, {
  import draw: *
  let wire(tags, ..pts, arrow: true) = line(..pts, stroke: st(tags),
    mark: if arrow { (end: ">", fill: if on(tags) { accent } else { dim }, scale: 0.6) } else { none })
  let dot(tags, p) = circle(p, radius: 0.07, fill: if on(tags) { accent } else { dim }, stroke: none)
  let unit(tags, a, b, body) = {
    rect(a, b, radius: 0.12, stroke: st(tags), fill: fl(tags))
    content((rel: (0, 0), to: (a, 50%, b)), align(center, body))
  }
  let mux(tags, x, y0, y1, sel) = {
    rect((x, y0), (x + 0.5, y1), radius: 0.25, stroke: st(tags), fill: fl(tags))
    content((x + 0.25, y1 + 0.35), text(size: 6.5pt, fill: accent.darken(10%), sel))
  }
  let lbl(p, body, anchor: "south") = content(p, text(size: 6.5pt, body), anchor: anchor, padding: 0.08)

  let A = "all"
  let seq = ("add", "lw", "sw")

  // ---- 取指 ----
  mux(A, 0, 3.8, 5.2, [PCSel])
  wire(A, (0.5, 4.5), (1.2, 4.5))
  unit(A, (1.2, 4.0), (2.2, 5.0), [*PC*])
  wire(A, (2.2, 4.5), (3.2, 4.5))
  dot(A, (2.6, 4.5))
  unit(A, (3.2, 2.8), (5.2, 5.2), [IMEM\ #text(size: 6pt)[指令存储器]])
  // PC+4
  wire(seq, (2.6, 4.5), (2.6, 7.2), (3.0, 7.2))
  unit(seq, (3.0, 6.8), (4.0, 7.6), [+4])
  wire(seq, (4.0, 7.2), (4.4, 7.2), (4.4, 8.2), (-0.4, 8.2), (-0.4, 4.9), (0, 4.9))
  wire("jal", (4.4, 8.2), (20.6, 8.2), (20.6, 4.3), (21.0, 4.3))
  dot(seq, (4.4, 8.2))
  lbl((17, 8.2), [PC+4])

  // ---- 指令总线与译码 ----
  wire(A, (5.2, 4.0), (6.2, 4.0), arrow: false)
  line((6.2, 1.6), (6.2, 9.4), stroke: st(A))
  wire(A, (6.2, 9.4), (7.0, 9.4))
  unit(A, (7.0, 9.0), (22.6, 9.8),
    [*控制逻辑*　#text(size: 6.5pt)[输入：指令、BrEq/BrLT　输出：PCSel ImmSel RegWEn BrUn ASel BSel ALUSel MemRW WBSel]])
  wire(("add", "lw", "sw", "beq"), (6.2, 6.1), (7.0, 6.1)); lbl((6.6, 6.1), [rs1])
  wire(("add", "sw", "beq"), (6.2, 5.3), (7.0, 5.3)); lbl((6.6, 5.3), [rs2])
  wire(("add", "lw"), (6.2, 4.5), (7.0, 4.5)); lbl((6.6, 4.5), [rd])
  wire(("lw", "sw", "beq"), (6.2, 1.6), (7.0, 1.6))
  lbl((5.7, 4.0), [指令])

  // ---- 寄存器堆与立即数 ----
  unit(("add", "lw", "sw", "beq"), (7.0, 3.4), (9.4, 6.6), [*RegFile*\ #text(size: 6pt)[寄存器堆]])
  content((8.2, 6.9), text(size: 6.5pt, fill: accent.darken(10%), [RegWEn]))
  unit(("lw", "sw", "beq"), (7.0, 1.0), (9.4, 2.2), [ImmGen\ #text(size: 6pt)[立即数生成]])
  content((8.2, 0.7), text(size: 6.5pt, fill: accent.darken(10%), [ImmSel]))

  // R[rs1]
  wire(("add", "lw", "sw"), (9.4, 6.1), (12.6, 6.1)); lbl((9.5, 6.1), [R\[rs1\]], anchor: "south-west")
  wire("beq", (10.0, 6.1), (10.0, 7.6), (10.6, 7.6)); dot("beq", (10.0, 6.1))
  // R[rs2]
  wire("add", (9.4, 4.6), (12.6, 4.6)); lbl((9.5, 4.6), [R\[rs2\]], anchor: "south-west")
  line((9.4, 4.6), (10.3, 4.6), stroke: st(("add", "sw", "beq")))
  wire("beq", (10.3, 4.6), (10.3, 7.2), (10.6, 7.2)); dot(("sw", "beq"), (10.3, 4.6))
  wire("sw", (10.3, 4.6), (10.3, 2.6), (15.4, 2.6), (15.4, 3.2), (16.0, 3.2))
  // 比较器
  unit("beq", (10.6, 6.9), (12.2, 7.9), [比较器])
  content((10.6, 8.15), text(size: 6.5pt, fill: accent.darken(10%), [BrUn]))
  wire("beq", (11.8, 7.9), (11.8, 9.0)); lbl((11.9, 8.45), [BrEq BrLT], anchor: "west")
  // 立即数
  wire(("lw", "sw", "beq"), (9.4, 1.6), (12.2, 1.6), (12.2, 4.0), (12.6, 4.0))
  // PC 送 ASel
  wire("beq", (2.6, 4.5), (2.6, 0.3), (11.8, 0.3), (11.8, 6.6), (12.6, 6.6))
  lbl((7, 0.3), [PC])

  // ---- 执行 ----
  mux(("add", "lw", "sw", "beq"), 12.6, 5.7, 7.0, [ASel])
  mux(("add", "lw", "sw", "beq"), 12.6, 3.6, 4.9, [BSel])
  wire(("add", "lw", "sw", "beq"), (13.1, 6.3), (13.6, 6.3))
  wire(("add", "lw", "sw", "beq"), (13.1, 4.3), (13.6, 4.3))
  let t = ("add", "lw", "sw", "beq")
  line((13.6, 3.4), (14.8, 4.3), (14.8, 6.3), (13.6, 7.2), (13.6, 5.6), (13.9, 5.3),
    (13.6, 5.0), close: true, stroke: st(t), fill: fl(t))
  content((14.3, 5.3), [*ALU*])
  content((14.2, 3.2), text(size: 6.5pt, fill: accent.darken(10%), [ALUSel]))
  wire(t, (14.8, 5.3), (15.6, 5.3), arrow: false)
  dot(t, (15.6, 5.3))
  wire(("lw", "sw"), (15.6, 5.3), (15.6, 4.8), (16.0, 4.8))
  wire(("add", "beq"), (15.6, 5.3), (15.6, 6.2), (19.6, 6.2), (19.6, 3.7), arrow: false)
  lbl((17.6, 6.2), [ALU 结果])
  wire("add", (19.6, 3.7), (21.0, 3.7))
  dot(("add", "beq"), (19.6, 3.7))
  wire("beq", (19.6, 3.7), (19.6, -0.2), (-0.7, -0.2), (-0.7, 4.1), (0, 4.1))
  lbl((9, -0.2), [跳转目标], anchor: "north")

  // ---- 访存 ----
  unit(("lw", "sw"), (16.0, 2.6), (18.2, 5.4), [DMEM\ #text(size: 6pt)[数据存储器]])
  content((17.1, 5.7), text(size: 6.5pt, fill: accent.darken(10%), [MemRW]))
  lbl((16.05, 5.05), [地址], anchor: "west")
  wire("lw", (18.2, 4.0), (18.8, 4.0), (18.8, 3.0), (21.0, 3.0))

  // ---- 写回 ----
  mux(("add", "lw"), 21.0, 2.6, 4.6, [WBSel])
  wire(("add", "lw"), (21.5, 3.6), (22.0, 3.6), (22.0, -0.6), (6.6, -0.6), (6.6, 3.8), (7.0, 3.8))
  lbl((14, -0.6), [写回数据], anchor: "north")
})
