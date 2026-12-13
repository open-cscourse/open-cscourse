// 第 2 步：把应用放到用户模式上去跑。蓝色是这一步新加的两样，
// 红色是用户程序的四次试探，它们全被硬件挡了回来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.7), anchor: "south-west", small[`mret` 回到 `mstatus` 的 MPP 字段指出的那一级])
  unit(draw, (0, 3.9), (3.0, 4.6), small[`MPP` ← 00], new: true)
  line((3.0, 4.25), (3.7, 4.25), stroke: 1pt + accent, mark: arrow(accent))
  unit(draw, (3.7, 3.9), (5.9, 4.6), small[`mret`], new: true)
  line((5.9, 4.25), (6.6, 4.25), stroke: 1pt + accent, mark: arrow(accent))
  unit(draw, (6.6, 3.9), (11.6, 4.6), small[用户模式下的 `u_poke`，它再碰什么都要陷入], new: true)

  content((0, 3.4), anchor: "south-west", small[物理内存保护的窗口只开在用户那一段上])
  unit(draw, (0, 2.3), (3.6, 3.2), small[0x80000000 起\ 内核的代码与数据], bad: true)
  unit(draw, (3.6, 2.3), (7.4, 3.2), small[`_user_start` 起\ 用户的代码、数据与栈], new: true)
  unit(draw, (7.4, 2.3), (11.6, 3.2), small[串口 0x10000000\ 复位设备 0x100000], bad: true)
  content((5.8, 2.05), small[窗口之外的地址不被任何一项命中，用户态一概访问不得])

  content((0, 1.5), anchor: "south-west", small[四次试探与硬件给出的回答])
  let row(y, a, b) = {
    unit(draw, (0, y), (3.0, y + 0.62), small(a), bad: true)
    line((3.0, y + 0.31), (3.6, y + 0.31), stroke: 0.9pt + warn, mark: arrow(warn))
    unit(draw, (3.6, y), (11.6, y + 0.62), small(b), bad: true)
  }
  row(0.7, [`sd` 写 `ktab`], [`mcause` 7（存数访问故障），`mtval` 正是 `ktab` 的地址])
  row(-0.05, [`csrr mstatus`], [`mcause` 2（非法指令），特权寄存器只有高特权级读得])
  row(-0.8, [`sb` 写串口], [`mcause` 7，`mtval` 0x10000000，设备寄存器也在窗口之外])
  row(-1.55, [`rdcycle`], [`mcause` 2，`mcounteren` 没有把这一位放给用户态])
})
