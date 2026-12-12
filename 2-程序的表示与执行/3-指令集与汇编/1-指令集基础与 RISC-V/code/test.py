"""编译并测试各步：python3 test.py"""
import re, glob, subprocess, os, sys
from asm import *
os.chdir(os.path.dirname(os.path.abspath(__file__)))

ELEMS = [f"M[{ARRAY + 4 * i}]={i + 1}" for i in range(10)]     # 数组里是 1 到 10，和为 55

def run(step, n, prog, args=()):
    exe = f"./{step}"
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", exe,
                    f"{step}.c", "main.c"], check=True)
    argv = [exe, str(n), *args, *[f"{i & 0xffffffff:08x}" for i in prog]]
    return subprocess.run(argv, capture_output=True, text=True, check=True).stdout.strip()

def check(step, n, prog, want, args=(), absent=""):
    got = run(step, n, prog, args).split()
    ok = all(w in got for w in want.split()) and not any(w in got for w in absent.split())
    shown = [a for a in args if not a.startswith("M[")]      # 数组的初值太长，不必打印
    print(("PASS" if ok else "FAIL"), step, *shown, "" if ok else " ".join(got))
    return ok

def ns(step, n, prog, args=()):
    """同一个程序跑三遍取最快的一遍，减小机器负载带来的波动。"""
    return min(float(re.search(r"ns/inst=([\d.]+)", run(step, n, prog, args)).group(1))
               for _ in range(3))

# 求 10+9+...+1，结果存到地址 0x300，算完以后停在原地
SUM = [addi(1, 0, 0), addi(2, 0, 10),
       "loop", add(1, 1, 2), addi(2, 2, -1), (lambda o: bne(2, 0, o), "loop"),
       addi(3, 0, DATA), sw(1, 0, 3), "end", (lambda o: beq(0, 0, o), "end")]
# 同一个程序，但在存回结果之前插进一条机器不认识的指令
SUM_BAD = SUM[:-3] + [BAD, addi(10, 0, 1)] + SUM[-3:]
# 计时用的程序：x2 的初值由命令行给出，循环把它累加到 x1 上，每一轮三条指令
LOOP = ["loop", add(1, 1, 2), addi(2, 2, -1), (lambda o: bne(2, 0, o), "loop"),
        "end", (lambda o: beq(0, 0, o), "end")]

def asum(s, n, p, t):
    """数组求和：s 放和，n 放剩下的个数，p 是指针，t 是装元素的临时寄存器。"""
    return [addi(s, 0, 0), addi(n, 0, 10), *li(p, ARRAY),
            "loop", lw(t, 0, p), add(s, s, t), addi(p, p, 4), addi(n, n, -1),
            (lambda o: bne(n, 0, o), "loop"),
            sw(s, DATA, 0), "end", (lambda o: beq(0, 0, o), "end")]
ASUM = assemble(asum(8, 9, 10, 11))        # 只用 x8 到 x15，压缩指令的三位寄存器字段装得下
ASUM_WIDE = assemble(asum(18, 19, 20, 6))  # 同样的计算，换成压缩形式装不下的寄存器编号

# 同一段计算的两个 tCISC 版本，一个用自增寻址，一个用基址加变址加偏移
TC_P = tc_assemble([tc_ldi(0, 0), tc_ldi(1, 10), tc_ldi(2, ARRAY), tc_ldi(3, 0),
                    "loop", tc_addp(0, 2), (lambda o: tc_dbnz(1, o), "loop"),
                    tc_st(0, 3, DATA), tc_halt])
TC_X = tc_assemble([tc_ldi(0, 0), tc_ldi(1, 10), tc_ldi(3, 0),
                    "loop", tc_addx(0, 3, 1, ARRAY - 4), (lambda o: tc_dbnz(1, o), "loop"),
                    tc_st(0, 3, DATA), tc_halt])

ok = all([
    # 第 0 步：34 条指令算出 55 并存进 0x300，这个解释器就是指令集的一份可执行的定义
    check("s0", 40, assemble(SUM), "insts=40 pc=28 x1=55 x3=768 M[768]=55"),
    # 取到一条状态转移规则没有规定的指令，解释器只能就地停下来
    check("s0", 40, assemble(SUM_BAD), "insts=34 pc=28 stopped=illegal x1=55",
          absent="x10=1 M[768]=55"),
    # 第 1 步：换一种实现，每执行一条指令之后的 PC 与全部寄存器逐位相同，校验和因此相同
    check("s0", 40, assemble(SUM), "trace=709090bfad336bc1 state=da5c5e1412627f4b",
          args=["trace"]),
    check("s1", 40, assemble(SUM), "trace=709090bfad336bc1 state=da5c5e1412627f4b decoded=8",
          args=["trace"]),
    # 三千万条指令只译码三次，循环体译出的内部形式一直留在缓存里
    check("s1", 30000000, assemble(LOOP), "insts=30000000 decoded=3 x1=-2004260032",
          args=["x2=10000000"]),
    check("s0", 30000000, assemble(LOOP), "insts=30000000 x1=-2004260032", args=["x2=10000000"]),
    # 第 2 步：把 tCISC 程序翻译成本机指令再执行，算出同一个 55
    check("s2", 56, TC_P, "insts=56 src=8 srcbytes=27 out=12 outbytes=48 x8=55 M[768]=55",
          args=ELEMS),
    # 一条带变址寻址的 tCISC 指令要用八条本机指令才做得出来
    check("s2", 104, TC_X, "insts=104 src=7 srcbytes=26 out=15 outbytes=60 x8=55 M[768]=55",
          args=ELEMS),
    # 第 3 步：同一段 tCISC 程序直接解释，数清指令条数与取指字节数
    check("s3", 100, TC_P, "insts=26 stopped=halt fetched=81 x8=55 M[768]=55", args=ELEMS),
    check("s3", 100, TC_X, "insts=25 stopped=halt fetched=107 x8=55 M[768]=55", args=ELEMS),
    # 手写的本机程序算同一段计算：静态 11 条指令 44 字节，动态 55 条指令 220 字节
    check("s0", 55, assemble(asum(8, 9, 10, 11)), "insts=55 x8=55 M[768]=55", args=ELEMS),
    # 第 4 步：寄存器字段每宽一位立即数就窄两位，同一段程序于是要多花指令
    check("s4", 0, ASUM, "nprog=11 regs8=10/40 regs32=11/44 regs64=12/48 comp=8/11 cbytes=28"),
    # 同一段计算换成压缩形式装不下的寄存器编号，可压缩的条数从 8 条降到 6 条
    check("s4", 0, ASUM_WIDE, "nprog=11 comp=6/11 cbytes=32"),
])

# 预译码的实现比每条指令都重新译码的实现快，这个倍数与机器有关，这里只检查方向
fast, slow = ns("s1", 30000000, assemble(LOOP), ["x2=10000000"]), \
             ns("s0", 30000000, assemble(LOOP), ["x2=10000000"])
print(f"{'PASS' if fast < slow else 'FAIL'} 预译码 {fast:.2f} ns/条，直接解释 {slow:.2f} ns/条，"
      f"快 {slow / fast:.2f} 倍")
ok = ok and fast < slow

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中（单行示意除外）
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
