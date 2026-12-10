"""本小节用来评测分支预测器的四个小程序，用 asm.py 里的汇编器翻译成机器码。"""
import random
from asm import assemble

# 嵌套循环：外层循环 30 次，内层循环每次 4 趟。内层的回跳分支成立 3 次、不成立 1 次，周而复始。
NEST = assemble("""
        addi s0, zero, 0         # 外层计数
        addi s1, zero, 30
        addi s2, zero, 0         # 累加和
outer:  addi t0, zero, 0         # 内层计数
        addi t1, zero, 4
inner:  add  s2, s2, t0
        addi t0, t0, 1
        blt  t0, t1, inner       # 内层回跳
        addi s0, s0, 1
        blt  s0, s1, outer       # 外层回跳
        sw   s2, 512(zero)
""")

# 相关的分支：对数组里每个元素 a，先后判断三次。第二次与第一次判断的是同一个条件，
# 因此第二个分支的结果完全由第一个分支的结果决定；第三个分支只有 10% 的概率跳转。
CORR = assemble("""
        addi s0, zero, 1024      # 数组首地址
        addi s1, s0, 1600        # 数组末尾，共 400 个元素
        addi s2, zero, 0
        addi t3, zero, 50
        addi t4, zero, 90
loop:   lw   t0, 0(s0)
        bge  t0, t3, skip1       # 分支一：a >= 50 时跳过
        addi s2, s2, 1
skip1:  bge  t0, t3, skip2       # 分支二：条件与分支一相同
        addi s2, s2, 2
skip2:  bge  t0, t4, skip3       # 分支三：a >= 90 时跳过
        addi s2, s2, 4
skip3:  addi s0, s0, 4
        bne  s0, s1, loop        # 循环的回跳
        sw   s2, 512(zero)
""")
rng = random.Random(2024)
CORR_DATA = {1024 + 4 * i: rng.randrange(100) for i in range(400)}

# 冒泡排序：对 16 个数做 15 趟，每趟比较相邻的两个数，逆序就交换。分支是否成立取决于数据。
SORT = assemble("""
        addi s1, zero, 1024
        addi s2, zero, 1084      # 比较的下标上限，共 15 对
        addi s3, zero, 15        # 趟数
pass:   addi s0, s1, 0
inner:  lw   t0, 0(s0)
        lw   t1, 4(s0)
        bge  t1, t0, noswap      # 已经有序就不交换
        sw   t1, 0(s0)
        sw   t0, 4(s0)
noswap: addi s0, s0, 4
        bne  s0, s2, inner
        addi s3, s3, -1
        bne  s3, zero, pass
""")
SORT_DATA = {1024 + 4 * i: rng.randrange(100) for i in range(16)}

# 函数调用与返回：主循环在两个不同的地方调用 double，再递归地求 1 加到 5。
# 同一条 ret 指令要返回到不同的地方，上一次的目标帮不上忙。
CALLS_SRC = """
        addi sp, zero, 1900
        addi s0, zero, 0
        addi s1, zero, 20
        addi s2, zero, 0
loop:   addi a0, zero, 3
        call double              # 调用点一
        add  s2, s2, a0
        addi a0, zero, 5
        call double              # 调用点二
        add  s2, s2, a0
        addi a0, zero, 5
        call sumto
        add  s2, s2, a0
        addi s0, s0, 1
        blt  s0, s1, loop
        sw   s2, 512(zero)
        j    end
double: add  a0, a0, a0
        ret
sumto:  beq  a0, zero, base      # sumto(n) 返回 n 加上 sumto(n-1)
        addi sp, sp, -8
        sw   ra, 4(sp)
        sw   a0, 0(sp)
        addi a0, a0, -1
        call sumto
        lw   t0, 0(sp)
        lw   ra, 4(sp)
        addi sp, sp, 8
        add  a0, a0, t0
base:   ret
end:    nop
"""
CALLS = assemble(CALLS_SRC)
# 同一个程序，但递归的深度是 12：超过了返回地址栈的 8 项
CALLS_DEEP = assemble(CALLS_SRC.replace("addi a0, zero, 5\n        call sumto", "addi a0, zero, 12\n        call sumto"))

PROGS = {"NEST": (NEST, {}), "CORR": (CORR, CORR_DATA), "SORT": (SORT, SORT_DATA), "CALLS": (CALLS, {})}
