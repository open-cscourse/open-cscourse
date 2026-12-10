"""编译并测试各阶段的模拟器：python3 test.py"""
import subprocess, os, sys
from asm import *
os.chdir(os.path.dirname(os.path.abspath(__file__)))

def run(stage, cycles, prog, regs=()):
    exe = f"./{stage}"
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1", "-o", exe,
                    f"{stage}.c", "main.c"], check=True)
    args = [exe, str(cycles), *[f"x{r}={v}" for r, v in regs], *[f"{i & 0xffffffff:08x}" for i in prog]]
    return subprocess.run(args, capture_output=True, text=True, check=True).stdout.strip()

def check(stage, cycles, prog, want, regs=()):
    got = run(stage, cycles, prog, regs)
    ok = all(w in got.split() for w in want.split())
    print(("PASS" if ok else "FAIL"), stage, got if not ok else "")
    return ok

# 求 10+9+...+1，结果存到地址 512
SUM = [addi(1, 0, 0), addi(2, 0, 10),
       add(1, 1, 2), addi(2, 2, -1), beq(2, 0, 8), beq(0, 0, -12),
       sw(1, 512, 0), lw(3, 512, 0)]
SUM_CYCLES = 2 + 10 * 4 - 1 + 2          # 最后一轮循环 beq 成立后跳过回跳
CALL = [addi(5, 0, 3), jal(1, 12), addi(6, 0, 99), addi(6, 0, 98),
        add(7, 5, 5), sub(8, 0, 5), jal(0, -12)]  # 跳过两条，再往回跳到 addi x6,98

ok = all([
    check("s0", 3, [], "pc=12"),
    check("s1", 3, [], "pc=12"),
    check("s2", 2, [add(3, 1, 2), add(4, 3, 3)], "pc=8 x3=12 x4=24", regs=[(1, 5), (2, 7)]),
    check("s3", 4, [addi(1, 0, 5), addi(2, 0, 7), add(3, 1, 2), addi(4, 3, -13)],
          "pc=16 x1=5 x2=7 x3=12 x4=-1"),
    check("s4", 6, [addi(1, 0, 12), addi(2, 0, 520), sw(1, -8, 2), lw(3, 512, 0),
                    add(4, 3, 3), sw(4, 4, 0)],
          "pc=24 x3=12 x4=24 M[512]=12 M[4]=24"),
    check("s5", SUM_CYCLES, SUM, "pc=32 x1=55 x3=55 M[512]=55"),
    check("s6", 6, CALL, "pc=16 x1=8 x5=3 x6=98 x7=6 x8=3"),   # s6 还没有 sub，按 add 执行
    check("s7", SUM_CYCLES, SUM, "pc=32 x1=55 x3=55 M[512]=55"),
    check("s7", 6, CALL, "pc=16 x1=8 x5=3 x6=98 x7=6 x8=-3"),
    # 异常：设置 mtvec=64；ecall 进入处理程序，处理程序把 mepc 加 4 后 mret；
    # 回来后执行一条非法指令（全 0），处理程序再次跳过它。
    check("s8", 16, [addi(5, 0, 64), csrrw(0, 0x305, 5), ecall, addi(10, 0, 1), 0,
                     addi(11, 0, 2)] + [0] * 10 +
          [addi(20, 20, 1), csrrw(6, 0x341, 0), addi(6, 6, 4), csrrw(0, 0x341, 6), mret],
          "pc=24 x10=1 x11=2 x20=2"),
])
# 多周期：程序与数据在同一块存储器里，数据放在地址 512。
# 各指令的周期数：add/addi/sw 4，lw 5，beq/jal 3。
MC = [addi(1, 0, 0), addi(2, 0, 10),
      add(1, 1, 2), addi(2, 2, -1), beq(2, 0, 8), beq(0, 0, -12),
      sw(1, 512, 0), lw(3, 512, 0), jal(9, 8), addi(4, 0, 1), sub(5, 0, 3)]
MC_CYCLES = 4 + 4 + 10 * (4 + 4 + 3) + 9 * 3 + 4 + 5 + 3 + 4
ok &= check("s9", MC_CYCLES, MC, "pc=44 x1=55 x3=55 x5=-55 x9=36")
ok &= check("s9", MC_CYCLES - 1, MC, "pc=44 x1=55 x3=55 x9=36")   # 少一拍，sub 还没写回

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中（单行示意除外）
import re, glob
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
