# 第 2 步的入口：摆好栈，再清零 .bss。__bss_start 与 _end 是链接器的默认脚本
# 自己定义的两个符号，这一步先借用它们，第 3 步换成我们自己写的脚本。
.section .text
.globl _start
_start:
  la    sp, stack_top
.option push
.option norelax                   # la gp 自己不能再借助 gp 来算，必须关掉链接器松弛
  la    gp, __global_pointer$     # 小数据区的基准寄存器，编译器默认它已经装好了
.option pop
  la    t0, __bss_start         # 没有初值的全局变量，按 C 的规定必须是零
  la    t1, _end
1:
  bgeu  t0, t1, 2f
  sd    zero, 0(t0)
  addi  t0, t0, 8
  j     1b
2:
  call  kmain

.section .bss
.align 12
stack:
  .space 16384
stack_top:
