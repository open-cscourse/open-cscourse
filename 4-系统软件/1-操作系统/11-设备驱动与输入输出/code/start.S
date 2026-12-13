# 入口与陷入向量。内核跑在机器模式，没有用户态，所以只需要一个向量，
# 现场就开在被打断的那个栈上。保存恢复的做法与“陷入与系统调用”小节相同。
.altmacro
.macro SAVEGP n
  sd  x\n, \n*8(sp)
.endm
.macro LOADGP n
  ld  x\n, \n*8(sp)
.endm

.section .text.entry
.globl _start
_start:
  bnez  a0, park                  # 只让 0 号 hart 往下走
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
  la    t0, trapvec
  csrw  mtvec, t0                 # 入口地址必须四字节对齐，低两位是模式字段
  call  kmain
  li    a0, 0
  tail  halt

park:
  wfi
  j     park

.align 4
.globl trapvec
trapvec:                          # 31 个通用寄存器进栈，处理完原样装回，mret 回到被打断处
  addi  sp, sp, -256
  .set i, 1
  .rept 31
    SAVEGP %i
    .set i, i + 1
  .endr
  call  trap_handler
  .set i, 1
  .rept 31
    LOADGP %i
    .set i, i + 1
  .endr
  addi  sp, sp, 256
  mret
