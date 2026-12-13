# 第 0 步的入口，与上一小节最后那个最小内核的入口一样：分流多核、摆好栈与 gp、
# 清零 .bss，然后进入 C 代码。这一步还没有陷入入口，mtvec 一直是零。
.section .text.entry
.globl _start
_start:
  bnez  a0, park                  # 只有 0 号 hart 往下走，其余的原地等着
  la    sp, _stack_top
.option push
.option norelax
  la    gp, __global_pointer$     # 小数据区的基准寄存器
.option pop
  la    t0, _bss_start            # 清零 .bss
  la    t1, _bss_end
1:
  bgeu  t0, t1, 2f
  sd    zero, 0(t0)
  addi  t0, t0, 8
  j     1b
2:
  call  kmain
  li    a0, 0
  tail  halt

park:
  wfi
  j     park
