// 硬件控制权归属如何直接投影为三类截然不同的编程范式（GPU / TPU / 显式多队列 NPU）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cols = (
    (0.0, c_comp, [CUDA（NVIDIA GPU）], [硬件线程束动态调度], [单线程视角写网格代码\ 仅显式管共享内存与块屏障\ 新代经 TMA 显式异步化]),
    (4.3, c_ctrl, [XLA / Pallas（Google TPU）], [编译期静态全局排程], [高层写整图数组表达\ Pallas 以块规格显式切分\ 无需手管单条标量线程]),
    (8.6, c_mem,  [Ascend C / BANG C（NPU）], [多队列软件事件同步], [显式声明多级片上缓冲\ 按硬件块尺寸对齐切分\ 手动编排三段双缓冲流水]),
  )
  for (x, role, title, hw, sw) in cols {
    box_role(draw, (x, 2.85), (x + 3.9, 3.65), align(center)[#tiny[*#hw*]], role: c_inter, dashed: true)
    line((x + 1.95, 2.85), (x + 1.95, 2.32), stroke: 1.0pt + role, mark: arrow(role))
    content((x + 2.55, 2.58), tiny[投影])
    box_role(draw, (x, 0.45), (x + 3.9, 2.3), align(center)[#small[*#title*] \ #tiny(sw)], role: role)
  }
})
