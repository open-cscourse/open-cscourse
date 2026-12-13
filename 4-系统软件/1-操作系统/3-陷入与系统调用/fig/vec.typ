// 第 1 步：装上陷入入口之后，一次陷入由硬件和软件两边分工完成。
// 左边五样是硬件自动做的，右边蓝色的几样必须由入口代码自己补上。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 5.0), anchor: "south-west", small[硬件自动做的五样])
  let hw(y, a) = unit(draw, (0, y), (4.6, y + 0.62), small(a))
  hw(4.2, [`mepc` ← 出事那条指令的地址])
  hw(3.4, [`mcause` ← 原因编号，最高位区分中断])
  hw(2.6, [`mtval` ← 出错地址或者指令编码])
  hw(1.8, [`mstatus` 里存下陷入前的特权级与中断使能])
  hw(1.0, [`pc` ← `mtvec`，于是控制交给入口代码])
  content((2.3, 0.65), small[32 个通用寄存器一个也不保存])

  content((5.6, 5.0), anchor: "south-west", small[入口代码必须自己补上的几样])
  let sw(y, a) = unit(draw, (5.6, y), (12.6, y + 0.62), small(a), new: true)
  sw(4.2, [先腾出一个寄存器：内核态减 `sp` 开现场，用户态向 `mscratch` 要])
  sw(3.4, [把 31 个通用寄存器逐个存进 `trapframe`])
  sw(2.6, [从现场里取出内核栈换上 `sp`，再装回内核自己的 `gp`])
  sw(1.8, [把 `mtvec` 换成另一个入口，为下一次陷入做准备])
  sw(1.0, [处理完按现场原样装回，最后一条 `mret`])
  content((9.1, 0.65), small[现场的布局由汇编的偏移与 C 的结构体共同约定])
})
