// 第 1 步的副产品：机器不认得的那条指令，由陷入处理程序做出它该有的效果。
// 蓝色是处理程序比“报一笔再跳过去”多做的三件事。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let step(x, y, w, a, new: false) = unit(draw, (x, y), (x + w, y + 0.8), small(a), new: new)
  content((0, 4.4), anchor: "south-west", small[一次指令模拟的来回])
  step(0.0, 3.5, 2.9, [`.insn r 0x0b, ...`\ 机器不认得这个操作码])
  line((2.9, 3.9), (3.5, 3.9), stroke: 1pt + ink, mark: arrow(ink))
  step(3.5, 3.5, 3.5, [硬件：`mcause` 置 2（非法指令）\ `mepc` 记下它，`pc` ← `mtvec`])
  line((7.0, 3.9), (7.6, 3.9), stroke: 1pt + ink, mark: arrow(ink))
  step(7.6, 3.5, 2.9, [`kernelvec`：31 个\ 通用寄存器存进现场])
  line((9.05, 3.5), (9.05, 3.0), stroke: 1pt + accent, mark: arrow(accent))
  step(7.6, 2.2, 2.9, [读 `*(u32 *)tf->epc`\ 取回那条指令的编码], new: true)
  line((7.6, 2.6), (7.0, 2.6), stroke: 1pt + accent, mark: arrow(accent))
  step(3.5, 2.2, 3.5, [按编码自己译出 `rd` 与 `rs1`\ 算好结果写进 `tf->x[rd]`], new: true)
  line((3.5, 2.6), (2.9, 2.6), stroke: 1pt + accent, mark: arrow(accent))
  step(0.0, 2.2, 2.9, [`tf->epc += 4`\ 回到它的下一条], new: true)
  line((1.45, 2.2), (1.45, 1.7), stroke: 1pt + accent, mark: arrow(accent))
  step(0.0, 0.9, 2.9, [装回现场，`mret`])

  content((3.5, 1.72), anchor: "west", small[一千次的实测周期数])
  unit(draw, (3.5, 0.85), (10.5, 1.45), small[靠陷入模拟 354010 拍], bad: true)
  unit(draw, (3.5, 0.1), (8.18, 0.7), small[直接在本地算 236775 拍])
  content((8.4, 0.4), anchor: "west", small[每次多出 117 拍])
})
