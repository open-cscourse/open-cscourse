// 解释器维护的架构状态，按第 0、1、2 步依次扩充。蓝色是这一步新加入的部分。
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))
#canvas(length: 1cm, {
  import draw: *
  // 取指、译码、执行、更新 PC 这一圈
  unit(draw, (0, 4.0), (2.5, 4.7), [取指])
  unit(draw, (2.8, 4.0), (5.3, 4.7), [译码])
  unit(draw, (5.6, 4.0), (8.1, 4.7), [执行])
  unit(draw, (8.4, 4.0), (10.9, 4.7), [更新 PC])
  for x in (2.5, 5.3, 8.1) { line((x, 4.35), (x + 0.3, 4.35), stroke: 0.9pt + ink, mark: arrow(ink)) }
  line((10.9, 4.35), (11.4, 4.35), (11.4, 5.2), (1.25, 5.2), (1.25, 4.7),
    stroke: 0.9pt + ink, mark: arrow(ink))
  content((6.3, 5.37), align(center, small[一条指令做完，回到取指]))

  // 架构状态
  rect((0, 0.3), (11.4, 3.3), radius: 0.1, stroke: 0.8pt + ink, fill: white)
  content((0.15, 3.1), anchor: "west", small[架构状态，也就是指令集向程序承诺的全部可见状态])
  unit(draw, (0.25, 2.0), (2.1, 2.75), [PC])
  unit(draw, (2.35, 2.0), (5.6, 2.75), [通用寄存器 x0 到 x31])
  unit(draw, (5.85, 2.0), (11.15, 2.75), [存储器 4 KiB，指令与数据放在一起])
  line((6.85, 4.0), (6.85, 3.3), stroke: 0.9pt + ink, mark: both(ink))
  content((7.0, 3.65), anchor: "west", small[读写])

  if stage == 0 {
    content((0, -0.05), anchor: "west", text(fill: warn, small[
      执行到一条不认识的指令，解释器只能就地停下来，它后面的代码再也没有机会执行]))
    content((0.25, 1.2), anchor: "west", small[
      这台机器的全部状态就是上面这三样，程序出了错也没有地方记下来])
  } else {
    unit(draw, (0.25, 0.55), (11.15, 1.75), [], new: true, bg: accent.lighten(94%))
    content((0.4, 1.57), anchor: "west", text(fill: accent, small[控制状态寄存器，用 csrrw、csrrs、csrrc 读写]))
    let names = (
      [mstatus\ 当前的使能位], [mtvec\ 处理程序入口],
      [mepc\ 出事指令的地址], [mcause\ 出事的原因],
    )
    for (i, n) in names.enumerate() {
      let x = 0.45 + i * 2.65
      unit(draw, (x, 0.7), (x + 2.4, 1.4), align(center, small(n)), new: true, bg: white)
    }
    line((4.3, 2.0), (4.3, 1.75), stroke: 0.9pt + accent, mark: both(accent))
  }

  if stage == 2 {
    line((7.5, 4.0), (7.5, 3.55), (12.0, 3.55), (12.0, 1.05), (11.15, 1.05),
      stroke: 0.9pt + accent, mark: arrow(accent))
    content((7.65, 3.73), anchor: "west", text(fill: accent, small[出事时硬件自己写 mepc、mcause 和 mstatus]))
    line((0.25, 1.05), (-0.6, 1.05), (-0.6, 2.38), (0.25, 2.38),
      stroke: 0.9pt + accent, mark: arrow(accent))
    content((0, -0.05), anchor: "west", text(fill: accent, small[
      硬件把出事指令的地址写进 mepc、原因写进 mcause，再把 PC 换成 mtvec；mret 把 PC 送回 mepc]))
  }
})
