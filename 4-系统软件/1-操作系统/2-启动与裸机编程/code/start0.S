# 第 0 步：一条指令都不借别人的。复位后处理器从 0x80000000 取第一条指令，
# 往 virt 机器的串口寄存器写一个字节就是往终端输出一个字符。
.section .text
.globl _start
_start:
  li    t0, 0x10000000          # virt 机器的 16550 串口，写它的第 0 个寄存器就是发送
  la    t1, msg
1:
  lbu   t2, 0(t1)               # 取一个字符
  beqz  t2, 2f                  # 遇到字符串结尾就停下
  sb    t2, 0(t0)               # 写进串口的发送保持寄存器
  addi  t1, t1, 1
  j     1b
2:
  wfi                           # 处理器自己不会停，只能在这里空等
  j     2b
msg:
  .asciz "hello, bare metal\n"
