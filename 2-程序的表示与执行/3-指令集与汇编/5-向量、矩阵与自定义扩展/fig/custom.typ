// 给一个指令集添加自定义指令要走的五步，以及两条常见的自定义指令省掉了什么。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // ===== 上：五步流程 =====
  let steps = (
    [找出热点里\ 反复出现的指令序列],
    [定下新指令的\ 语义、操作数与编码],
    [在汇编器和编译器\ 里加上这条指令],
    [在译码器里认它，\ 配上功能单元],
    [与原来的指令序列\ 逐一对照验证],
  )
  for (i, s) in steps.enumerate() {
    let x = i * 2.84
    unit(draw, (x, 6.0), (x + 2.54, 7.0), align(center, text(size: 6.5pt, s)),
      new: i == 1 or i == 3)
    if i < 4 {
      line((x + 2.54, 6.5), (x + 2.82, 6.5), stroke: 0.9pt + ink, mark: arrow(ink))
    }
  }
  // ===== 中：一条自定义指令占用的编码 =====
  content((0, 5.6), anchor: "west", small[RISC-V 为自定义指令预留了四段操作码，下面是其中的 custom-0])
  let fields = (("funct7", 7), ("rs2", 5), ("rs1", 5), ("funct3", 3), ("rd", 5),
                ("0001011", 7))
  let bw = 12.0 / 32.0
  let x = 0.0
  for (i, (f, b)) in fields.enumerate() {
    let w = b * bw
    rect((x, 4.4), (x + w, 5.0), stroke: 0.9pt + if i == 5 { accent } else { ink },
      fill: if i == 5 { accent.lighten(85%) } else { grey })
    content((x + w / 2, 4.7), mono(f))
    content((x + w / 2, 4.3), anchor: "north", text(size: 5.5pt)[#b 位])
    x += w
  }
  content((12.2, 4.7), anchor: "west", text(size: 6.5pt, fill: accent)[这一段\ 留给用户])
  // ===== 下：两个例子 =====
  let example(x0, title, before, after, saved) = {
    content((x0, 3.4), anchor: "west", small(strong(title)))
    for (i, t) in before.enumerate() {
      rect((x0, 2.6 - i * 0.56), (x0 + 3.3, 3.08 - i * 0.56), radius: 0.06,
        stroke: 0.8pt + ink, fill: grey)
      content((x0 + 0.15, 2.84 - i * 0.56), anchor: "west", mono(t))
    }
    line((x0 + 3.5, 2.6), (x0 + 4.1, 2.6), stroke: 0.9pt + accent, mark: arrow(accent))
    rect((x0 + 4.3, 2.36), (x0 + 4.3 + 3.3, 2.84), radius: 0.06,
      stroke: 0.9pt + accent, fill: accent.lighten(88%))
    content((x0 + 4.45, 2.6), anchor: "west", mono(after))
    content((x0, 1.35), anchor: "west", text(size: 6.5pt, fill: accent, saved))
  }
  example(0, [自增寻址的访存指令], ("flw  ft0, 0(a1)", "addi a1, a1, 4"),
    "flw.post ft0, (a1), 4", [装入与指针递增并成一条，每个元素少发两条指令])
  content((0, 0.75), anchor: "west", small(strong[硬件循环]))
  for (i, t) in ("addi t0, t0, 1", "bne  t0, t1, loop").enumerate() {
    rect((0, 0.0 - i * 0.56), (3.3, 0.48 - i * 0.56), radius: 0.06,
      stroke: 0.8pt + ink, fill: grey)
    content((0.15, 0.24 - i * 0.56), anchor: "west", mono(t))
  }
  line((3.5, 0.0), (4.1, 0.0), stroke: 0.9pt + accent, mark: arrow(accent))
  rect((4.3, -0.24), (7.6, 0.24), radius: 0.06, stroke: 0.9pt + accent,
    fill: accent.lighten(88%))
  content((4.45, 0.0), anchor: "west", mono("setloop t1, end"))
  content((7.8, 0.0), anchor: "west",
    text(size: 6.5pt, fill: accent)[循环的回边由硬件产生，指令流里不再有跳转])
})
