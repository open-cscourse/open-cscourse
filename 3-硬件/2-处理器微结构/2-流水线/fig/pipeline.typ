// 五级流水线数据通路的逐步演变，画法沿用单周期处理器的 datapath.typ。用法：
//   typst compile --root <仓库根> --input stage=2 pipeline.typ pipeline-2.svg
// stage 0  五级与四组流水线寄存器      1  冒险检测与停顿      2  前递
//       3  load-use 停顿              4  分支冲刷            5  精确异常
// 每一步新加的部件和连线画成蓝色；灰底的是状态元件；黑色是单周期处理器里就有的部分。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let stage = int(sys.inputs.at("stage", default: "5"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)

#let has(f, t: 99) = stage >= f and stage <= t
#let col(f) = if f == stage { accent } else { ink }
#let st(f) = if f == stage { 1.6pt + accent } else { 0.8pt + ink }
#let statefill = luma(235)

#canvas(length: 0.62cm, {
  import draw: *
  // f 为 -1 表示单周期处理器里原有的部分，其余是出现的阶段
  let wire(f, ..pts, t: 99, arrow: true) = if has(f, t: t) {
    line(..pts, stroke: st(f), mark: if arrow { (end: ">", fill: col(f), scale: 0.6) } else { none })
  }
  let dot(f, p, t: 99) = if has(f, t: t) { circle(p, radius: 0.07, fill: col(f), stroke: none) }
  let unit(f, a, b, body, state: false, t: 99) = if has(f, t: t) {
    rect(a, b, radius: 0.12, stroke: st(f),
      fill: if state { statefill } else if f == stage { accent.lighten(88%) } else { white })
    content((a, 50%, b), align(center, body))
  }
  let mux(f, x, y0, y1, t: 99) = if has(f, t: t) {
    rect((x, y0), (x + 0.5, y1), radius: 0.25, stroke: st(f),
      fill: if f == stage { accent.lighten(88%) } else { white })
  }
  let sig(f, p, body, t: 99, anchor: "center") = if has(f, t: t) {
    content(p, text(size: 6pt, fill: if f == stage { accent } else { accent.darken(25%) }, body), anchor: anchor)
  }
  let lbl(f, p, body, anchor: "south", t: 99) = if has(f, t: t) {
    content(p, text(size: 6pt, fill: col(f), body), anchor: anchor, padding: 0.06)
  }
  let small(body) = text(size: 6pt, body)

  // ===== 阶段标题 =====
  for (x, name) in ((3.2, [取指 IF]), (9.4, [译码 ID]), (18, [执行 EX]), (27, [访存 MEM]), (34.8, [写回 WB])) {
    content((x, 12.9), text(size: 7.5pt, weight: "bold", fill: luma(110), name))
  }

  // ===== 取指级：PC、PC+4、指令存储器 =====
  mux(-1, 0, 3.8, 5.2, t: 4); sig(-1, (0.25, 3.5), [PCSel], t: 4)
  mux(5, 0, 3.8, 6.0); sig(5, (0.25, 3.5), [PCSel])
  wire(-1, (0.5, 4.5), (1.2, 4.5))
  unit(-1, (1.2, 4.0), (2.2, 5.0), [*PC*], state: true)
  wire(-1, (2.2, 4.5), (2.6, 4.5), arrow: false)
  dot(-1, (2.6, 4.5))
  wire(-1, (2.6, 4.5), (3.2, 4.5))
  wire(-1, (2.6, 4.5), (2.6, 7.2), (3.0, 7.2))
  unit(-1, (3.0, 6.8), (4.0, 7.6), [+4])
  wire(-1, (4.0, 7.2), (4.4, 7.2), (4.4, 8.2), (-0.4, 8.2), (-0.4, 4.9), (0, 4.9))
  lbl(-1, (1.8, 8.2), [PC+4])
  unit(-1, (3.2, 2.8), (5.2, 5.2), [IMEM\ #small[指令存储器]], state: true)
  wire(-1, (5.2, 4.0), (7.4, 4.0), arrow: false)
  // PC 一路向后传，供 ASel 和 jal 的 PC+4 使用
  dot(-1, (2.6, 7.2))
  wire(-1, (2.6, 7.2), (2.6, 8.6), (17.5, 8.6), arrow: false)
  dot(-1, (14.6, 8.6)); wire(-1, (14.6, 8.6), (14.6, 7.0), (14.9, 7.0))
  lbl(-1, (9.0, 8.6), [PC])

  // ===== 译码级 =====
  wire(-1, (7.4, 4.0), (7.4, 9.7), arrow: false)
  dot(-1, (7.4, 4.0))
  lbl(-1, (6.95, 3.7), [指令], anchor: "north-east")
  unit(-1, (8.8, 9.2), (11.4, 10.2), [控制存储器\ #small[ROM]])
  wire(-1, (7.4, 9.7), (8.8, 9.7)); dot(-1, (7.4, 9.7)); lbl(-1, (8.1, 9.7), [opcode])
  unit(-1, (8.2, 3.4), (10.6, 6.6), [*RegFile*\ #small[寄存器堆]], state: true)
  wire(-1, (7.4, 6.1), (8.2, 6.1)); dot(-1, (7.4, 6.1)); lbl(-1, (7.8, 6.1), [rs1])
  wire(-1, (7.4, 5.3), (8.2, 5.3)); dot(-1, (7.4, 5.3)); lbl(-1, (7.8, 5.3), [rs2])
  unit(-1, (8.2, 7.0), (10.6, 8.0), [ImmGen\ #small[立即数生成]])
  wire(-1, (7.4, 7.5), (8.2, 7.5)); dot(-1, (7.4, 7.5))
  // 寄存器堆读出的值和立即数一路向后传
  wire(-1, (10.6, 6.3), (14.9, 6.3), t: 1)
  wire(-1, (10.6, 4.3), (14.9, 4.3), t: 1)
  if stage >= 2 {   // 加入前递选择器后，线要先进选择器再出来
    wire(-1, (10.6, 6.3), (13.4, 6.3)); wire(-1, (13.9, 6.3), (14.9, 6.3))
    wire(-1, (10.6, 4.3), (13.4, 4.3)); wire(-1, (13.9, 4.3), (14.9, 4.3))
  }
  wire(-1, (10.6, 7.5), (14.1, 7.5), (14.1, 3.7), (14.9, 3.7))
  // 写回数据从最后一级一直送回寄存器堆的写口
  wire(-1, (31.2, 3.9), (31.8, 3.9), (31.8, 0.0), (8.9, 0.0), (8.9, 3.4))
  lbl(-1, (28.0, 0.0), [写回数据、rd 与 RegWEn 来自 MEM/WB 寄存器], anchor: "south")

  // ===== 执行级 =====
  unit(-1, (17.0, 7.4), (18.0, 8.2), [+4])
  dot(-1, (17.5, 8.6)); wire(-1, (17.5, 8.6), (17.5, 8.2))
  wire(-1, (18.0, 7.8), (18.9, 7.8), (18.9, 5.0), (19.2, 5.0))
  mux(-1, 14.9, 5.7, 7.3); sig(-1, (15.15, 7.6), [ASel])
  mux(-1, 14.9, 3.4, 4.6); sig(-1, (15.15, 3.1), [BSel])
  wire(-1, (15.4, 6.5), (16.2, 6.5))
  wire(-1, (15.4, 4.0), (16.2, 4.0))
  if has(-1) {
    line((16.2, 3.4), (17.4, 4.3), (17.4, 6.3), (16.2, 7.2), (16.2, 5.9), (16.5, 5.4), (16.2, 4.9),
      close: true, stroke: st(-1), fill: white)
    content((16.9, 5.35), [*ALU*])
  }
  wire(-1, (17.4, 5.3), (18.2, 5.3), arrow: false)
  dot(-1, (18.2, 5.3))
  wire(-1, (18.2, 5.3), (18.2, 5.8), (19.2, 5.8))
  mux(-1, 19.2, 4.5, 6.3); sig(-1, (19.45, 6.6), [ResSel])
  wire(-1, (19.7, 5.4), (24.0, 5.4))
  // 分支目标送回 PCSel
  wire(-1, (18.2, 5.3), (18.2, -0.5), (-0.7, -0.5), (-0.7, 4.1), (0, 4.1))
  lbl(-1, (4, -0.5), [分支与 jal 的目标], anchor: "north")
  // 分支比较：两个操作数相等时，BrEq 为真
  dot(-1, (14.45, 6.3)); wire(-1, (14.45, 6.3), (14.45, 2.2), (15.6, 2.2))
  dot(-1, (14.3, 4.3)); wire(-1, (14.3, 4.3), (14.3, 2.9), (25.2, 2.9), (25.2, 3.4), (25.6, 3.4))
  dot(-1, (16.0, 2.9)); wire(-1, (16.0, 2.9), (16.0, 2.5))
  unit(-1, (15.6, 1.9), (17.4, 2.5), [比较器])
  wire(-1, (17.4, 2.2), (18.0, 2.2), arrow: false)
  sig(-1, (18.05, 2.2), [BrEq], anchor: "west")

  // ===== 访存级 =====
  unit(-1, (25.6, 2.8), (27.8, 5.8), [DMEM\ #small[数据存储器]], state: true)
  lbl(-1, (25.65, 5.3), [地址], anchor: "west"); lbl(-1, (25.65, 3.4), [写数据], anchor: "west")
  wire(-1, (24.6, 5.4), (25.6, 5.4))
  sig(-1, (26.7, 6.1), [MemRW])
  dot(-1, (25.0, 5.4)); wire(-1, (25.0, 5.4), (25.0, 1.9), (28.6, 1.9), (28.6, 3.5), (29.0, 3.5))
  wire(-1, (27.8, 4.6), (28.3, 4.6), (28.3, 4.3), (29.0, 4.3))
  mux(-1, 29.0, 3.1, 4.7); sig(-1, (29.25, 5.0), [WBSel])
  wire(-1, (29.5, 3.9), (30.6, 3.9), arrow: false)

  // ===== 第 1 步与第 3 步：冒险检测单元 =====
  let haz = (1, 3)
  for f in haz {
    wire(f, (7.4, 4.0), (7.4, 1.95), (9.9, 1.95), t: if f == 1 { 1 } else { 99 })
    lbl(f, (8.4, 1.95), [rs1 rs2], t: if f == 1 { 1 } else { 99 })
    unit(f, (9.9, 1.3), (11.7, 2.6), [冒险\ 检测], t: if f == 1 { 1 } else { 99 })
    wire(f, (12.0, 2.0), (11.7, 2.0), t: if f == 1 { 1 } else { 99 })
    sig(f, (10.8, 2.95), if f == 1 { [ID/EX 的 rd] } else { [ID/EX 的 rd、lw] }, t: if f == 1 { 1 } else { 99 })
  }
  wire(1, (24.3, 1.7), (24.3, 0.9), (11.2, 0.9), (11.2, 1.3), t: 1)
  lbl(1, (17.5, 0.9), [EX/MEM 的 rd], t: 1, anchor: "north")

  // ===== 第 2 步：前递 =====
  mux(2, 13.4, 5.5, 7.1); sig(2, (13.65, 7.4), [FwdA])
  mux(2, 13.4, 3.5, 4.9); sig(2, (13.65, 3.2), [FwdB])
  // EX/MEM 的结果
  dot(2, (25.0, 1.9)); wire(2, (25.0, 1.9), (25.0, 1.2), (13.15, 1.2), (13.15, 5.95), (13.4, 5.95), arrow: false)
  dot(2, (13.15, 3.95)); wire(2, (13.15, 3.95), (13.4, 3.95))
  wire(2, (13.15, 5.95), (13.4, 5.95), arrow: true)
  // MEM/WB 的写回值
  dot(2, (31.8, 0.7)); wire(2, (31.8, 0.7), (12.85, 0.7), (12.85, 5.7), (13.4, 5.7), arrow: false)
  dot(2, (12.85, 3.7)); wire(2, (12.85, 3.7), (13.4, 3.7))
  wire(2, (12.85, 5.7), (13.4, 5.7), arrow: true)
  lbl(2, (19.5, 1.2), [EX/MEM 的结果], anchor: "south")
  lbl(2, (19.5, 0.7), [MEM/WB 的写回值], anchor: "north")

  // ===== 第 4 步：冲刷 =====
  sig(4, (19.6, 2.2), [成立时冲刷 IF/ID 与 ID/EX], anchor: "west")
  // 停顿、冲刷、异常对各个流水线寄存器的作用，标在寄存器的上方
  let tags(x, ..items) = {
    let k = 0
    for (f, body) in items.pos() {
      if f == 13 {
        if stage == 1 or stage >= 3 { sig(if stage == 1 { 1 } else { 3 }, (x, 10.45 + 0.4 * k), body) }
      } else { sig(f, (x, 10.45 + 0.4 * k), body) }
      if f != 13 or stage == 1 or stage >= 3 { if has(if f == 13 { 1 } else { f }) { k += 1 } }
    }
  }
  if stage == 1 or stage >= 3 { sig(if stage == 1 { 1 } else { 3 }, (2.2, 3.45), [停顿时保持]) }
  tags(6.5, (13, [停顿时保持]), (4, [成立时清空]), (5, [异常时清空]))
  tags(12.3, (13, [停顿时清空]), (4, [成立时清空]), (5, [异常时清空]))
  tags(24.3, (5, [异常时清空]))
  tags(30.9, (5, [异常时清空]))

  // ===== 第 5 步：精确异常 =====
  unit(5, (32.8, 5.6), (37.4, 7.6), [写回级的异常处理\ #small[写 mepc、mcause，选 PC]])
  wire(5, (31.2, 6.6), (32.8, 6.6))
  lbl(5, (32.0, 6.65), [cause、pc], anchor: "south")
  unit(5, (32.8, 2.8), (37.4, 4.4), [CSR\ #small[mtvec mepc mcause]], state: true)
  wire(5, (35.1, 5.6), (35.1, 4.4))
  wire(5, (35.1, 4.4), (35.1, 5.6))
  wire(5, (35.1, 7.6), (35.1, 11.9), (-1.5, 11.9), (-1.5, 5.6), (0, 5.6))
  lbl(5, (16, 11.9), [异常或 mret 时的新 PC，同时清空全部四个流水线寄存器], anchor: "south")

  // ===== 流水线寄存器（线从中穿过） =====
  let reg(x, name, held) = {
    rect((x, 1.7), (x + 0.6, 9.9), radius: 0.1, stroke: st(0), fill: if stage == 0 { accent.lighten(80%) } else { statefill })
    content((x + 0.3, 5.8), angle: 90deg, text(size: 6.5pt, weight: "bold", fill: col(0), name))
    content((x + 0.3, -0.9), anchor: "north", text(size: 5.5pt, align(center, held)))
  }
  let ex(f, body) = if has(f) { text(fill: if f == stage { accent } else { ink }, body) }
  reg(6.2, [IF/ID], [pc\ 指令])
  reg(12.0, [ID/EX], [pc ra rb imm rd 控制\ #ex(2)[rs1 rs2 ]#ex(5)[cause]])
  reg(24.0, [EX/MEM], [结果 写数据 rd 控制\ #ex(5)[pc cause]])
  reg(30.6, [MEM/WB], [写回值 rd 控制\ #ex(5)[pc cause]])
  // 控制信号随指令前进
  wire(-1, (11.4, 9.7), (12.0, 9.7), arrow: false)
  wire(-1, (12.6, 9.7), (24.0, 9.7), arrow: false)
  wire(-1, (24.6, 9.7), (30.6, 9.7), arrow: false)
  lbl(-1, (13.2, 9.75), [EX 的控制信号], anchor: "south-west")
  lbl(-1, (25.0, 9.75), [MEM 的控制信号], anchor: "south-west")
  lbl(-1, (31.4, 9.75), [WB 的控制信号], anchor: "south-west")
})
