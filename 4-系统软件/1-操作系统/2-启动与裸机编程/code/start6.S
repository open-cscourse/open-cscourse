# 第 6 步的入口：多核机器上每个 hart 都从这里开始执行，必须先把它们分开。
.section .text.entry
.globl _start
_start:
  bnez  a0, park                  # 只有 0 号 hart 往下走，其余的原地等着
  la    sp, _stack_top
.option push
.option norelax                   # la gp 自己不能再借助 gp 来算，必须关掉链接器松弛
  la    gp, __global_pointer$     # 小数据区的基准寄存器，编译器默认它已经装好了
.option pop
  la    t0, _data_lma             # 搬运有初值的全局变量
  la    t1, _data_start
  la    t2, _data_end
1:
  bgeu  t1, t2, 2f
  ld    t3, 0(t0)
  sd    t3, 0(t1)
  addi  t0, t0, 8
  addi  t1, t1, 8
  j     1b
2:
  la    t0, _bss_start            # 清零 .bss
  la    t1, _bss_end
3:
  bgeu  t0, t1, 4f
  sd    zero, 0(t0)
  addi  t0, t0, 8
  j     3b
4:
  call  kmain
  li    a0, 0
  tail  halt

park:
  # 还没有栈、没有中断、也没有锁，这些 hart 能做的只有停在这里。
  # 把它们叫起来要等下一小节讲完陷入，用核间中断或 SBI 的 HSM 扩展。
  wfi
  j     park
