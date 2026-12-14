// 第 0 步：把客户机内核降到用户模式上跑，敏感指令自己陷下来，由监控器代劳。
// 蓝色是监控器这一层新加的东西：一份虚拟的特权状态，和把它读写出来的那几段代码。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：三层叠起来的软件
  unit(draw, (0, 3.5), (4.2, 4.2), small[客户机的应用程序（用户模式）])
  unit(draw, (0, 2.5), (4.2, 3.3), small[客户机内核\ 自以为在管理员模式，其实也在用户模式],
    new: true)
  unit(draw, (0, 1.1), (4.2, 2.3), small[虚拟机监控器（管理员模式）\ 真正的 `stvec` 指向它，\ 每台客户机的虚拟特权状态由它持有],
    new: true)
  unit(draw, (0, 0.3), (4.2, 0.9), small[硬件])
  // 两条陷入的路
  line((4.2, 3.85), (5.3, 3.85), stroke: 0.9pt + accent, mark: arrow(accent))
  content((5.4, 3.85), anchor: "west", small[应用的 `ecall` 也先陷到监控器])
  line((4.2, 2.9), (5.3, 2.9), stroke: 0.9pt + accent, mark: arrow(accent))
  content((5.4, 2.9), anchor: "west", small[客户机内核读写 `satp` 或 `sepc`，\ 在用户模式上是非法指令，陷入])
  // 虚拟状态
  unit(draw, (5.3, 1.1), (9.6, 2.3),
    small[监控器里的那一份虚拟特权状态\ 虚拟 `sepc`、`scause`、`stvec`、`satp`\ 与虚拟的当前特权级\ 监控器译出指令、改这一份、再返回], new: true)
  line((5.3, 1.7), (4.2, 1.7), stroke: 0.9pt + accent, mark: arrow(accent))
})
