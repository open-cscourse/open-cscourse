// 第 3 步：一次系统调用的完整往返，自上而下读。竖虚线是特权级的分界，
// 左边是用户态，右边是内核态。蓝色是这一步新开出来的那条合法通路。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  line((5.2, -1.0), (5.2, 5.5), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"))
  content((2.4, 5.65), small[用户态])
  content((9.0, 5.65), small[内核态（机器模式）])
  let L(y, a, new: false) = unit(draw, (0, y), (4.8, y + 0.95), small(a), new: new)
  let R(y, a, new: false) = unit(draw, (5.6, y), (12.4, y + 0.95), small(a), new: new)
  let down(x, y, c) = line((x, y), (x, y - 0.3), stroke: 1pt + c, mark: arrow(c))

  L(4.35, [`a7` ← 调用号\ `a0` 与 `a1` ← 参数])
  down(2.4, 4.35, ink)
  L(3.1, [`ecall`], new: true)
  line((4.8, 3.58), (5.6, 3.58), stroke: 1.2pt + accent, mark: arrow(accent))
  R(3.1, [硬件：`mcause` ← 8（来自用户态的环境调用）\ `mepc` ← 这条 `ecall`，`pc` ← `mtvec`], new: true)
  down(9.0, 3.1, accent)
  R(1.85, [`uservec`：向 `mscratch` 要一个寄存器，存下 31 个\ 换到内核栈，装回内核自己的 `gp`], new: true)
  down(9.0, 1.85, accent)
  R(0.6, [`usertrap`：取出 `tf->x[a7]` 当调用号，查 `systab[nr]`\ 并执行，越界的号返回 $-38$], new: true)
  down(9.0, 0.6, accent)
  R(-0.65, [返回值写回 `tf->x[a0]`，`tf->epc += 4`\ `userret` 装回 31 个寄存器，再 `mret`], new: true)
  line((5.6, -0.18), (4.8, -0.18), stroke: 1.2pt + accent, mark: arrow(accent))
  L(-0.65, [回到 `ecall` 的下一条\ 返回值在 `a0` 里])

  content((0, -0.95), anchor: "north-west",
    small[实测一次往返 133 拍，同样壳子里不陷入的普通函数调用 6 拍])
})
