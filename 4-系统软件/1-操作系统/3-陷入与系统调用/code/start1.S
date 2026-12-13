# 第 1 步的入口。多出来的是 kernelvec：内核自己出事时走的那个陷入入口。
# 硬件只写 mepc、mcause、mstatus 并把 PC 换成 mtvec，32 个通用寄存器一个也不替我们保存，
# 所以入口的第一件事必须是腾出一个可用的寄存器，再把现场原样存进内存。
.altmacro
.macro SAVEGP n, b
  sd  x\n, \n*8(\b)
.endm
.macro LOADGP n, b
  ld  x\n, \n*8(\b)
.endm
.macro SAVEALL b                # x1 到 x31 存进现场，跳过充当基址的 x10，它另外存
  .set i, 1
  .rept 31
    .if i != 10
      SAVEGP %i, \b
    .endif
    .set i, i + 1
  .endr
.endm
.macro LOADALL b                # 原样装回去。x2 也在里面，sp 在这里就回到了原值
  .set i, 1
  .rept 31
    .if i != 10
      LOADGP %i, \b
    .endif
    .set i, i + 1
  .endr
.endm

.section .text.entry
.globl _start
_start:
  bnez  a0, park                  # 只有 0 号 hart 往下走，其余的原地等着
  la    sp, _stack_top
.option push
.option norelax
  la    gp, __global_pointer$
.option pop
  la    t0, _bss_start            # 清零 .bss
  la    t1, _bss_end
1:
  bgeu  t0, t1, 2f
  sd    zero, 0(t0)
  addi  t0, t0, 8
  j     1b
2:
  la    t0, kernelvec
  csrw  mtvec, t0                 # 装上陷入入口，从这一行起机器出了事有人接
  call  kmain
  li    a0, 0
  tail  halt

park:
  wfi
  j     park

.align 4                          # mtvec 的低两位是模式字段，入口必须按四字节对齐
.globl kernelvec
kernelvec:
  addi  sp, sp, -272              # 现场就开在内核当前的栈上
  sd    a0, 80(sp)                # 先腾出 a0，后面拿它当现场的基址
  mv    a0, sp
  SAVEALL a0
  addi  t0, a0, 272
  sd    t0, 16(a0)                # x2 这一格存被打断时的 sp，而不是减过的这个
  csrr  t0, mepc
  sd    t0, 264(a0)               # 返回地址也放进现场，由处理程序决定要不要改它
  call  kerneltrap                # 处理程序把现场的地址原样返回，a0 于是还是基址
  ld    t0, 264(a0)
  csrw  mepc, t0
  LOADALL a0
  ld    a0, 80(a0)                # 基址自己最后装回来
  mret
