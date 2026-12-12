// 机器指令的三大类，以及常见的寻址方式。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 5.3), anchor: "west", small[指令按功能分成三类])
  let kinds = (
    ([运算指令], [在寄存器之间做加减、与或非、\ 移位与比较]),
    ([数据移动指令], [在寄存器与存储器之间\ 搬运数据]),
    ([控制指令], [改写 PC，实现分支、循环\ 与过程调用]),
  )
  for (i, (t, d)) in kinds.enumerate() {
    let x = i * 4.4
    unit(draw, (x, 4.1), (x + 4.0, 5.0), align(center, [*#t*\ #small(d)]))
  }
  content((0, 3.65), anchor: "west", small[
    寻址方式说明一条指令到哪里去取操作数。方式越多，一条指令能表达的事情越多，译码与数据通路也越复杂。])

  let col = (0, 3.0, 8.4, 12.0)
  let head = ([寻址方式], [操作数在哪里], [例子], [RISC-V])
  let rows = (
    ([立即数], [就写在指令的某几位里], [`addi x9, x9, -1`], [有]),
    ([寄存器], [在某个通用寄存器里], [`add x8, x8, x11`], [有]),
    ([基址加偏移], [寄存器的值加上指令里的常数就是地址], [`lw x11, 0(x10)`], [有]),
    ([PC 相对], [PC 加上指令里的常数], [`bne`、`jal`、`auipc`], [有]),
    ([基址加变址加比例], [两个寄存器与一个常数相加], [tCISC 的 `addx`], [没有]),
    ([自增], [访存之后基址寄存器自己前进], [tCISC 的 `addp`], [没有]),
    ([间接], [指令给出的地址处放的才是真正的地址], [早期机器与 LC-3], [没有]),
  )
  let y0 = 3.1
  for (j, h) in head.enumerate() { content((col.at(j), y0), anchor: "west", small(strong(h))) }
  line((0, y0 - 0.22), (13.0, y0 - 0.22), stroke: 0.6pt + ink)
  for (i, r) in rows.enumerate() {
    let y = y0 - 0.5 - i * 0.38
    let c = if i >= 4 { accent } else { ink }
    for (j, v) in r.enumerate() { content((col.at(j), y), anchor: "west", text(fill: c, small(v))) }
  }
  content((0, -0.05), anchor: "west", small[
    蓝色的三种 RISC-V 没有，要用几条简单指令凑出来；x86 与 Arm 各自保留了其中一部分。])
})
