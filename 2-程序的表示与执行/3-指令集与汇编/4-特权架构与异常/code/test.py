"""编译并测试各步的模拟器：python3 test.py"""
import subprocess, os, sys
from asm import *
os.chdir(os.path.dirname(os.path.abspath(__file__)))

HANDLER = 0x100          # 各步的陷入处理程序都放在这个地址
DATA = 0x300             # 测试程序存放数据的地址
MTIMECMP = 0x208         # 计时器的比较值，按字节地址映射在存储器里

def run(step, n, prog, args=()):
    exe = f"./{step}"
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1", "-o", exe,
                    f"{step}.c", "main.c"], check=True)
    argv = [exe, str(n), *args, *[f"{i & 0xffffffff:08x}" for i in prog]]
    return subprocess.run(argv, capture_output=True, text=True, check=True).stdout.strip()

def check(step, n, prog, want, args=(), absent=""):
    got = run(step, n, prog, args).split()
    ok = all(w in got for w in want.split()) and not any(w in got for w in absent.split())
    print(("PASS" if ok else "FAIL"), step, *args, "" if ok else " ".join(got))
    return ok

# 求 10+9+...+1，结果存到地址 0x300，算完以后停在原地
SUM = [addi(1, 0, 0), addi(2, 0, 10),
       "loop", add(1, 1, 2), addi(2, 2, -1), (lambda o: bne(2, 0, o), "loop"),
       addi(3, 0, DATA), sw(1, 0, 3), "end", (lambda o: beq(0, 0, o), "end")]
# 同一个程序，但在存回结果之前插进一条机器不认识的指令
SUM_BAD = SUM[:-3] + [BAD, addi(10, 0, 1)] + SUM[-3:]

# 第 1 步：先写一个 CSR 再读回来，用 csrrs 置位、csrrc 清零，最后读一个只读的 CSR
CSR_DEMO = [addi(5, 0, HANDLER), csrrw(0, MTVEC, 5), csrrs(6, MTVEC, 0),
            addi(7, 0, 8), csrrs(0, MSTATUS, 7), csrrs(8, MSTATUS, 0),
            csrrc(0, MSTATUS, 7), csrrs(9, MSTATUS, 0), addi(9, 9, 1),
            csrrs(10, MHARTID, 0), addi(10, 10, 7),
            "end", (lambda o: beq(0, 0, o), "end")]
# 往只读的 mhartid 里写，这是一条非法指令
CSR_BAD = [addi(5, 0, 1), csrrw(0, MHARTID, 5), addi(11, 0, 1),
           "end", (lambda o: beq(0, 0, o), "end")]

# 第 2 步：装上处理程序，让它把 mepc 加 4，于是那条非法指令被跳过，程序照样算完
SKIP = [addi(5, 0, HANDLER), csrrw(0, MTVEC, 5)] + SUM_BAD + [org(HANDLER),
        addi(20, 20, 1),            # 数一次陷入
        csrrs(21, MCAUSE, 0),       # 记下原因
        csrrs(6, MEPC, 0), addi(6, 6, 4), csrrw(0, MEPC, 6), mret]

# 第 3 步：一个最小的系统调用处理程序，按 mcause 区分 ecall、ebreak 和非法指令
SYS = [addi(5, 0, HANDLER), csrrw(0, MTVEC, 5),
       addi(17, 0, 1),              # a7 是系统调用号，1 号的服务是把 a1 加到 a0 上
       addi(10, 0, 7), addi(11, 0, 9),
       ecall, fence, ebreak,
       addi(12, 0, 1),              # 断点之后程序继续往下走
       "end", (lambda o: beq(0, 0, o), "end"), org(HANDLER),
       csrrs(28, MCAUSE, 0), addi(29, 0, 11), (lambda o: bne(28, 29, o), "other"),
       add(10, 10, 11), addi(20, 20, 1), (lambda o: beq(0, 0, o), "ret"),
       "other", addi(21, 21, 1),
       "ret", csrrs(30, MEPC, 0), addi(30, 30, 4), csrrw(0, MEPC, 30), mret]

# 第 4 步：打开计时器中断，然后在一个两条指令的循环里等它到来
def timer(cmp_, body):
    return [addi(5, 0, HANDLER), csrrw(0, MTVEC, 5),
            addi(6, 0, cmp_), addi(7, 0, MTIMECMP), sw(6, 0, 7),
            addi(6, 0, 0x80), csrrs(0, MIE_CSR, 6),        # 允许计时器中断
            addi(6, 0, 8), csrrs(0, MSTATUS, 6)] + body + [org(HANDLER),
            addi(20, 20, 1),                               # 数一次中断
            csrrs(21, MEPC, 0),                            # 记下中断是在哪条指令之前被接受的
            addi(22, 0, MTIMECMP), lw(23, 0, 22), addi(23, 23, 40), sw(23, 0, 22),
            mret]                                          # 中断不由指令引起，mepc 不加 4
TIMER = timer(40, ["loop", addi(1, 1, 1), addi(2, 2, 1), (lambda o: beq(0, 0, o), "loop")])
# 关中断的临界区：中断在第 15 条指令时挂起，要等临界区结束、MIE 重新置起来才被接受
CRIT = timer(15, [csrrc(0, MSTATUS, 6)] + [addi(1, 1, 1)] * 10 +
             [csrrs(0, MSTATUS, 6), addi(2, 2, 1), "end", (lambda o: beq(0, 0, o), "end")])

# 第 5 步：一条未实现的指令由软件模拟，它的作用是把 x12 加 5
EMU = [addi(5, 0, HANDLER), csrrw(0, MTVEC, 5), BAD, addi(11, 11, 1),
       "end", (lambda o: beq(0, 0, o), "end"), org(HANDLER),
       addi(20, 20, 1), addi(12, 12, 5),
       csrrs(6, MEPC, 0), addi(6, 6, 4), csrrw(0, MEPC, 6), mret]

ok = all([
    # 第 0 步：只有用户态指令的解释器，34 条指令算出 55 并存进 0x300
    check("s0", 40, assemble(SUM), "insts=40 pc=28 x1=55 x3=768 M[768]=55"),
    # 同一个程序插进一条不认识的指令，解释器走到第 34 条、也就是那条不认识的指令时停下，后面的代码再也没有机会跑
    check("s0", 40, assemble(SUM_BAD), "insts=34 pc=28 stopped=illegal x1=55",
          absent="x10=1 M[768]=55"),
    # 第 1 步：csrrw 写入再读回，csrrs 置位、csrrc 清零，mhartid 读出 0
    check("s1", 14, assemble(CSR_DEMO),
          "insts=14 pc=44 x5=256 x6=256 x7=8 x8=8 x9=1 x10=7 mstatus=0x0 mtvec=256"),
    # 往只读的 CSR 里写是非法指令，而这一步还没有陷入，机器只能停下
    check("s1", 10, assemble(CSR_BAD), "insts=2 pc=8 stopped=illegal", absent="x11=1"),
    # 第 2 步：非法指令触发陷入的那一刻，mepc 是它自己的地址，mcause 是 2，PC 换成 mtvec
    check("s2", 36, assemble(SKIP), "insts=36 pc=256 x1=55 mepc=32 mcause=0x2",
          absent="x20=1 x10=1"),
    # 处理程序把 mepc 加 4 再 mret，于是非法指令被跳过，整个程序照样算完
    check("s2", 48, assemble(SKIP),
          "insts=48 pc=44 x1=55 x10=1 x20=1 x21=2 x6=36 mepc=36 mstatus=0x80 M[768]=55"),
    # 第 3 步：ecall 的 mepc 指向 ecall 自己，所以处理程序必须自己把它加 4
    check("s3", 6, assemble(SYS), "insts=6 pc=256 x10=7 x11=9 mepc=20 mcause=0xb"),
    # 系统调用、断点和非法指令走同一条路径，由 mcause 分开：a0 得到 16，断点只被数了一次
    check("s3", 30, assemble(SYS),
          "insts=30 pc=36 x10=16 x12=1 x20=1 x21=1 x28=3 x29=11 x30=32 mcause=0x3"),
    # 第 4 步：计时器在第 40 条指令上触发中断，mepc 指向循环里还没有开始执行的那条指令
    check("s4", 40, assemble(TIMER),
          "insts=40 pc=256 x1=10 x2=10 mepc=36 mcause=0x80000007 mstatus=0x80 M[512]=40"),
    # 处理程序把比较值推后 40，挂起位随之清掉，mret 直接回到 mepc
    check("s4", 47, assemble(TIMER),
          "insts=47 pc=36 x1=10 x2=10 x20=1 x21=36 x23=80 mstatus=0x88 M[520]=80"),
    # 第二次中断落在循环的另一条指令之前，可见它与程序执行到哪里无关
    check("s4", 80, assemble(TIMER), "insts=80 pc=256 x1=21 x2=21 mepc=44"),
    # 临界区里中断被挂起了 7 条指令，重新开中断的那条指令之后立刻被接受
    check("s4", 22, assemble(CRIT), "insts=22 pc=256 x1=10 mepc=84 mcause=0x80000007",
          absent="x2=1"),
    # 第 5 步：异常精确时，软件模拟那条未实现的指令，后面那条加一只执行一次
    check("s5", 13, assemble(EMU), "insts=13 pc=16 x11=1 x12=5 x20=1 mepc=12"),
    # 异常推迟一条指令才被接受时，mepc 之后的那条指令已经生效，重新执行它就多加了一次
    check("s5", 13, assemble(EMU), "insts=13 pc=16 x11=2 x12=5 x20=1 mepc=12", args=["late"]),
])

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
