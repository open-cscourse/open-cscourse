# 第 2 步起的入口。比第 1 步多出两段：uservec 是用户态陷进来时走的入口，
# userret 是回到用户态的出口。两者都不能动用户的栈，内核栈的地址藏在现场里。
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
  bnez  a0, park
  la    sp, _stack_top
.option push
.option norelax
  la    gp, __global_pointer$
.option pop
  la    t0, _bss_start
  la    t1, _bss_end
1:
  bgeu  t0, t1, 2f
  sd    zero, 0(t0)
  addi  t0, t0, 8
  j     1b
2:
  la    t0, kernelvec
  csrw  mtvec, t0
  call  kmain
  li    a0, 0
  tail  halt

park:
  wfi
  j     park

.align 4
.globl kernelvec
kernelvec:                        # 内核自己出事：现场就开在内核当前的栈上
  addi  sp, sp, -272
  sd    a0, 80(sp)
  mv    a0, sp
  SAVEALL a0
  addi  t0, a0, 272
  sd    t0, 16(a0)
  csrr  t0, mepc
  sd    t0, 264(a0)
  call  kerneltrap                # 处理程序把现场的地址原样返回，a0 于是还是基址
  ld    t0, 264(a0)
  csrw  mepc, t0
  LOADALL a0
  ld    a0, 80(a0)
  mret

.align 4
.globl uservec
uservec:                          # 用户态出事：此刻一个寄存器也不能碰，先去 mscratch 要一个
  csrrw a0, mscratch, a0          # a0 换成现场的地址，用户的 a0 暂存进 mscratch
  SAVEALL a0
  csrrw t0, mscratch, zero        # 取回用户的 a0，顺手把 mscratch 清零
  sd    t0, 80(a0)                # 它属于 x10 这一格
  csrr  t0, mepc
  sd    t0, 264(a0)
  la    t0, kernelvec
  csrw  mtvec, t0                 # 从这一行起，内核自己出事走另一个入口
  ld    sp, 256(a0)               # 换到内核栈，用户的 sp 已经存进现场了
.option push
.option norelax
  la    gp, __global_pointer$     # 用户的 gp 一样不可信，内核得把自己那一个装回来
.option pop
  call  usertrap                  # 它可以不返回：下一次回用户态由它自己安排

.globl userret
userret:                          # a0 指向要恢复的现场，这一段之后就是用户态了
  la    t0, uservec
  csrw  mtvec, t0                 # 用户再出事要走用户入口
  csrw  mscratch, a0              # 现场的地址留在 mscratch 里，给下一次陷入用
  ld    t0, 264(a0)
  csrw  mepc, t0                  # 回到现场里记着的那条指令
  LOADALL a0
  ld    a0, 80(a0)
  mret
