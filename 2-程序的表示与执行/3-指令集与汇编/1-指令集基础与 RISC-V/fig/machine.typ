// 指令集的状态机模型：状态是 PC、寄存器与存储器，一条指令是状态到状态的一个函数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 取指、译码、执行、更新 PC 这一圈
  unit(draw, (0, 4.3), (2.4, 5.0), [取指])
  unit(draw, (2.7, 4.3), (5.1, 5.0), [译码])
  unit(draw, (5.4, 4.3), (7.8, 5.0), [执行])
  unit(draw, (8.1, 4.3), (10.5, 5.0), [更新 PC])
  for x in (2.4, 5.1, 7.8) { line((x, 4.65), (x + 0.3, 4.65), stroke: 0.9pt + ink, mark: arrow(ink)) }
  line((10.5, 4.65), (11.0, 4.65), (11.0, 5.5), (1.2, 5.5), (1.2, 5.0),
    stroke: 0.9pt + ink, mark: arrow(ink))
  content((6.1, 5.67), anchor: "south", small[一条指令做完，回到取指])

  // 架构状态
  rect((0, 2.4), (11.0, 3.9), radius: 0.1, stroke: 0.8pt + ink, fill: white)
  content((0.15, 3.72), anchor: "west", small[架构状态，也就是指令集向程序承诺的全部可见状态])
  unit(draw, (0.25, 2.6), (2.0, 3.3), [PC])
  unit(draw, (2.25, 2.6), (5.5, 3.3), [通用寄存器 x0 到 x31])
  unit(draw, (5.75, 2.6), (10.75, 3.3), [存储器 8 KiB，指令与数据放在一起])
  line((6.6, 4.3), (6.6, 3.9), stroke: 0.9pt + ink, mark: both(ink))
  content((6.75, 4.1), anchor: "west", small[读写])

  // 状态轨迹
  content((0, 1.85), anchor: "west", text(fill: accent, small[
    同一台机器执行求和程序的前三步，括号里依次是 PC、x1 与 x2]))
  let st(x, body) = {
    rect((x, 0.7), (x + 1.5, 1.3), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(88%))
    content((x + 0.75, 1.0), align(center, text(fill: accent, mono(body))))
  }
  let xs = (0, 3.7, 7.4, 11.1)
  let states = ("(0,–,–)", "(4,0,–)", "(8,0,10)", "(12,10,10)")
  let insts = ("addi x1,x0,0", "addi x2,x0,10", "add x1,x1,x2")
  for (i, s) in states.enumerate() { st(xs.at(i), s) }
  for (i, ins) in insts.enumerate() {
    line((xs.at(i) + 1.5, 1.0), (xs.at(i + 1), 1.0), stroke: 0.9pt + accent, mark: arrow(accent))
    content((xs.at(i) + 2.6, 1.08), anchor: "south", text(fill: accent, mono(ins)))
  }
  content((12.75, 1.0), anchor: "west", text(fill: accent, mono("…")))
  content((0, 0.25), anchor: "west", small[
    状态转移规则就是每条指令的语义，指令集手册逐条规定它；取到规则没有规定的那个字，机器只能停下来])
})
