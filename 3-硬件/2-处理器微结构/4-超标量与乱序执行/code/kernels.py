"""本小节用到的测试程序。KERNEL 是贯穿各阶段的例子，其余程序在 test.py 里使用。"""
from asm import *

# 四个互不相关的“取数、平方、加常数”，每一组都用 x1 当临时寄存器，最后三个 add 把结果合在一起。
# 数据放在 M[0]、M[4]、M[8]、M[12]，值依次为 3、5、7、9。
KERNEL = [lw(10, 0, 0), mul(1, 10, 10), addi(2, 1, 1),
          lw(11, 4, 0), mul(1, 11, 11), addi(3, 1, 2),
          lw(12, 8, 0), mul(1, 12, 12), addi(4, 1, 3),
          lw(13, 12, 0), mul(1, 13, 13), addi(5, 1, 4),
          add(6, 2, 3), add(7, 4, 5), add(8, 6, 7)]
KERNEL_DATA = {0: 3, 4: 5, 8: 7, 12: 9}

# 数一数数组里有多少个元素不等于 x9。数据与 x9 相等时，向前的 beq 成立，而静态预测认为它不成立，
# 所以每遇到一个相等的元素就预测错误一次。x5 是计数结果。
BRANCHY = [addi(1, 0, 0), addi(2, 0, 8), addi(9, 0, 1), addi(5, 0, 0),
           lw(3, 0, 1), beq(3, 9, 8), addi(5, 5, 1), addi(1, 1, 4), addi(2, 2, -1),
           beq(2, 0, 8), beq(0, 0, -24)]
BRANCHY_DATA = dict(zip(range(0, 32, 4), [1, 0, 1, 0, 1, 0, 1, 1]))

# 乘法的结果要过很久才能提交；sw 在这段时间里就已经算好了地址和数据，后面的 lw 读同一个地址。
# x10 的初值由第一条指令给出，M[104] 的初值是 11。
FORWARD = [addi(10, 0, 3), mul(1, 10, 10), addi(2, 0, 7), sw(2, 100, 0), lw(3, 100, 0), addi(4, 3, 1),
           lw(5, 104, 0), addi(6, 5, 2), add(7, 4, 6), sw(1, 108, 0)]
FORWARD_DATA = {104: 11}

# 10 + 9 + ... + 1，结果存到 M[512] 再读回来。
SUM = [addi(1, 0, 0), addi(2, 0, 10), add(1, 1, 2), addi(2, 2, -1), beq(2, 0, 8), beq(0, 0, -12),
       sw(1, 512, 0), lw(3, 512, 0)]

# 异常测试：程序一开始跳过放在地址 4 的处理程序，主程序先设置 mtvec，之后有一条 mul，
# 紧接着是一条非法指令（全 0），再往后是 sw、ecall 等。处理程序把 mepc 加上 skip 后用 mret 返回，
# skip 为 4 时每次异常只是跳过出错的那一条指令。
def handler(skip):
    return [addi(20, 20, 1), csrrw(6, 0x341, 0), addi(6, 6, skip), csrrw(0, 0x341, 6), mret]
HANDLER = handler(4)
def with_handler(main, h=HANDLER):
    return [jal(0, 4 * (1 + len(h)))] + h + [addi(5, 0, 4), csrrw(0, 0x305, 5)] + main
TRAP = with_handler([addi(1, 0, 9), mul(2, 1, 1), 0, sw(1, 600, 0), addi(10, 2, 1), ecall, addi(11, 0, 2)])
# 处理程序多跳一条指令，于是非法指令后面的 sw 永远不会执行，它虽然早就算好了地址和数据，也不能改写内存。
TRAP_SKIP = with_handler([addi(1, 0, 9), mul(2, 1, 1), 0, sw(1, 600, 0), addi(10, 2, 1)], handler(8))
