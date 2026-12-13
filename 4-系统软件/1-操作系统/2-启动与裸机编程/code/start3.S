# 第 3 步的入口：栈顶、.bss 的两端、数据的装载地址与运行地址，六个符号全由链接脚本给出。
.section .text.entry
.globl _start
_start:
  la    sp, _stack_top
.option push
.option norelax                   # la gp 自己不能再借助 gp 来算，必须关掉链接器松弛
  la    gp, __global_pointer$     # 小数据区的基准寄存器，编译器默认它已经装好了
.option pop
  la    t0, _data_lma             # 把有初值的全局变量从装载地址搬到运行地址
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
