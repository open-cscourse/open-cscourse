// 第 1 步：一次切换做的三件事。左右两栏是两条执行流各自的栈，中间是 sw.S 的指令序列。
// 蓝色是真正改变执行流归属的那一条指令，它换掉栈指针。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let regs = ([`%r15`], [`%r14`], [`%r13`], [`%r12`], [`%rbx`], [`%rbp`], [返回地址])
  // 左栏与右栏：两条执行流各自的栈
  for i in range(7) {
    unit(draw, (0, 0.5 + i * 0.5), (1.7, 0.5 + i * 0.5 + 0.42), small(regs.at(i)), bg: white)
    unit(draw, (7.9, 0.5 + i * 0.5), (9.6, 0.5 + i * 0.5 + 0.42), small(regs.at(i)), bg: white)
  }
  content((0.85, 4.15), anchor: "south", small[执行流 A 的栈])
  content((8.75, 4.15), anchor: "south", small[执行流 B 的栈])
  line((0.85, 0.45), (0.85, 0.1), stroke: 0.9pt + accent, mark: arrow(accent))
  content((0.85, 0.05), anchor: "north", small(text(fill: accent, [切换前的 `%rsp`])))
  line((8.75, 0.45), (8.75, 0.1), stroke: 0.9pt + accent, mark: arrow(accent))
  content((8.75, 0.05), anchor: "north", small(text(fill: accent, [切换后的 `%rsp`])))

  // 中间：指令序列
  unit(draw, (2.1, 0.9), (7.5, 3.9), none)
  content((4.8, 4.02), anchor: "south", small[`sw(&A->sp, &B->sp)` 的四段])
  let step(y, h, body, new: false) = unit(draw, (2.3, y), (7.3, y + h), small(body),
    new: new, bg: white)
  step(3.2, 0.5, [六条 `pushq`，存六个被调用者保存寄存器])
  step(2.6, 0.5, [`movq %rsp, (%rdi)`，记下 A 的栈指针])
  step(2.0, 0.5, [`movq (%rsi), %rsp`，装入 B 的栈指针], new: true)
  step(1.4, 0.5, [六条 `popq` 与一条 `ret`，回到 B 让出处])
  for y in (3.2, 2.6, 2.0) { line((4.8, y), (4.8, y - 0.1), stroke: 0.7pt + ink, mark: arrow(ink)) }
  content((4.8, 1.3), anchor: "north", small(text(fill: accent,
    [一共动 56 个字节，实测 12 个周期])))
})
