# 第 1 步：为 C 代码准备一个栈，然后跳进 kmain。栈是 .bss 里的一个数组，
# la sp, stack_top 这一条在两种编译方式下会被编成完全不同的代码。
.section .text.entry
.globl _start
_start:
  la    sp, stack_top           # 取栈顶地址，这一条是本步的主角
  call  kmain
1:
  wfi
  j     1b

.section .bss
.align 12
stack:
  .space 4096
stack_top:
