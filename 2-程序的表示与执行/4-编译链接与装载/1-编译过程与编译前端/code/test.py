"""编译并测试本小节的各步：python3 test.py

正文和幻灯片里的每一个数字都钉在这里。第 0 步的数字来自本机的 gcc 与 glibc 头文件，
换一个版本就会变（预处理后的行数尤其如此），脚本末尾打印本次用的工具版本。第 1 步到
第 5 步的数字只取决于我们自己的编译器，与机器无关。最要紧的一项是：m4 与 m5 编出来的
程序，输出必须与同一算法的 C 版本逐字节相同。
"""
import os
import re
import shutil
import subprocess
import time

os.chdir(os.path.dirname(os.path.abspath(__file__)))
os.makedirs("build", exist_ok=True)
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]
ok = True


def expect(label, cond, note=""):
    global ok
    ok = ok and bool(cond)
    print(("PASS" if cond else "FAIL"), label, "" if cond else note)


def eq(label, got, want):
    expect(label, got == want, "得到 %r，应为 %r" % (got, want))


def sh(*args, **kw):
    r = subprocess.run(args, capture_output=True, text=True, **kw)
    return r.stdout + r.stderr, r.returncode


def build(name, *srcs):
    subprocess.run([*CC, "-o", "build/" + name, *srcs], check=True)
    return "./build/" + name


# ---- 第 0 步：用本机的 gcc 走完四个阶段 ----
for f in ("demo.i", "demo.s", "demo.o", "demo"):
    if os.path.exists("build/" + f):
        os.remove("build/" + f)
subprocess.run(["gcc", "-E", "demo.c", "-o", "build/demo.i"], check=True)
subprocess.run(["gcc", "-S", "build/demo.i", "-o", "build/demo.s"], check=True)
subprocess.run(["gcc", "-c", "build/demo.s", "-o", "build/demo.o"], check=True)
subprocess.run(["gcc", "build/demo.o", "-o", "build/demo"], check=True)


def lines_bytes(p):
    b = open(p, "rb").read()
    return b.count(b"\n"), len(b)


c_lines, c_bytes = lines_bytes("demo.c")
i_lines, i_bytes = lines_bytes("build/demo.i")
s_lines, _ = lines_bytes("build/demo.s")
eq("源文件 17 行 290 字节", (c_lines, c_bytes), (17, 290))
eq("预处理后 1934 行 48753 字节", (i_lines, i_bytes), (1934, 48753))
eq("预处理把源文件撑大 168 倍", round(i_bytes / c_bytes), 168)
eq("汇编 61 行", s_lines, 61)

hdrs = set(re.findall(r'^# \d+ "([^"]+)"', open("build/demo.i").read(), re.M))
eq("预处理读了 57 个文件", len(hdrs), 57)
expect("其中有 stdio.h", "/usr/include/stdio.h" in hdrs)


def sections(p):
    out, _ = sh("readelf", "-S", p)
    return len(re.findall(r"^\s*\[\s*\d+\]", out, re.M))


eq("目标文件 13 个节表项", sections("build/demo.o"), 13)
eq("可执行文件 31 个节表项", sections("build/demo"), 31)
out, _ = sh("nm", "build/demo.o")
expect("目标文件里 printf 还是未定义的", "U printf" in out, out)
out, _ = sh("readelf", "-r", "build/demo.o")
text_rela = out.split(".rela.text")[1].split("Relocation section")[0]
eq("代码节里有 2 条重定位", len(re.findall(r"^[0-9a-f]{12}\s", text_rela, re.M)), 2)
expect("一条指向字符串常量，一条指向 printf",
       "R_X86_64_PC32" in text_rela and "R_X86_64_PLT32" in text_rela and "printf" in text_rela)
out, _ = sh("readelf", "-l", "build/demo")
expect("可执行文件给出了程序解释器", "ld-linux-x86-64.so.2" in out, "")
out, _ = sh("./build/demo")
eq("程序算出 1496", out.strip(), "1496")

# 宏只是文本替换：带副作用的实参被求值两次
build("macro", "macro.c")
out, _ = sh("./build/macro")
eq("宏把实参求值两次", out.strip().split("\n"),
   ["函数版 square(next()) = 1，next 被调用 1 次",
    "宏版 SQUARE(next()) = 2，next 被调用 2 次"])

# 交叉编译：同一份源文件编到 RISC-V
if shutil.which("riscv64-linux-gnu-gcc"):
    subprocess.run(["riscv64-linux-gnu-gcc", "-c", "demo.c", "-o", "build/demo-rv.o"], check=True)
    out, _ = sh("readelf", "-h", "build/demo-rv.o")
    expect("交叉编译出来的目标文件机器类型是 RISC-V", "RISC-V" in out, out)
    a, _ = sh("bash", "-c", "gcc -dM -E - </dev/null | sort")
    b, _ = sh("bash", "-c", "riscv64-linux-gnu-gcc -dM -E - </dev/null | sort")
    expect("x86-64 的编译器预定义 __x86_64__", "#define __x86_64__ 1" in a, "")
    expect("RISC-V 的编译器预定义 __riscv_xlen 64", "#define __riscv_xlen 64" in b, "")
    eq("两边的预定义宏分别有 400 条和 365 条",
       (len(a.strip().split("\n")), len(b.strip().split("\n"))), (400, 365))
else:
    print("PASS 交叉编译（跳过：本机没有 riscv64-linux-gnu-gcc）")

# ---- 第 1 步：词法分析 ----
m1 = build("m1", "m1.c")
out, _ = sh(m1, "fib.mc")
eq("fib.mc 切出 284 个记号", out.strip().split("\n")[-1],
   "# 共 284 个记号：整数 25，标识符 65，关键字 44，运算符与分隔符 150")
eq("fib.mc 是 60 行", lines_bytes("fib.mc")[0], 60)
expect("记号带着行列位置", "  4:4   ident    fact" in out, "")
open("build/bad1.mc", "w").write("fn main(): int { var x@: int; }\n")
out, rc = sh(m1, "build/bad1.mc")
expect("词法分析器拒绝不认识的字符", rc != 0 and "无法识别的字符 '@'" in out, out)

# ---- 第 2 步：语法分析与抽象语法树 ----
m2 = build("m2", "m2.c")
out, _ = sh(m2, "fib.mc")
eq("284 个记号建成 123 个结点", out.strip().split("\n")[-1], "# 284 个记号建成 123 个结点，5 个函数")
open("build/e.mc", "w").write("fn main(): int {\n  print(2 + 3 * 4 - 10 / 5);\n  return 0;\n}\n")
out, _ = sh(m2, "build/e.mc")
eq("优先级落在树的形状上", [l.strip() for l in out.strip().split("\n")[1:12]],
   ["print", "bin -", "bin +", "int 2", "bin *", "int 3", "int 4", "bin /", "int 10", "int 5",
    "return"])
open("build/bad2.mc", "w").write("fn main(): int { return 1 + ; }\n")
out, rc = sh(m2, "build/bad2.mc")
expect("语法分析器指出期待什么", rc != 0 and "期待 一个表达式，读到 ';'" in out, out)

# ---- 第 3 步：语义分析与诊断 ----
m3 = build("m3", "m3.c")
out, rc = sh(m3, "bad.mc")
want = [
    "bad.mc:13: 错误：未声明的变量 total",
    "bad.mc:14: 错误：if 的条件要求 bool，得到 int",
    "bad.mc:15: 错误：print 的参数要求 int，得到 bool",
    "bad.mc:17: 错误：函数 add 要 2 个参数，给了 1 个",
    "bad.mc:18: 错误：运算符 + 的两边要求 int，得到 bool 和 int",
    "bad.mc:19: 错误：变量 n 在同一个块里声明了两次",
]
eq("bad.mc 报出六条带行号的诊断", [l for l in out.split("\n") if l.startswith("bad.mc:")], want)
expect("报完才退出", rc != 0 and "# 共 6 条错误" in out, "")
expect("语法分析对 bad.mc 毫无怨言", sh(m2, "bad.mc")[1] == 0, "")
out, rc = sh(m3, "fib.mc")
expect("fib.mc 通过语义检查", rc == 0 and "# 语义检查通过：5 个函数" in out, out)
expect("fib_iter 的栈帧是 5 个槽", "fn fib_iter(): int  栈帧 5 槽" in out, "")
expect("内层块里的 t 在深度 2 上", "槽 4  深度 2  t        int" in out, "")

# ---- 第 4 步：代码生成 ----
m4 = build("m4", "m4.c")
out, rc = sh(m4, "fib.mc", "build/fib.s")
expect("m4 为 fib.mc 生成 245 条指令", "# 生成 245 条指令" in out, out)
subprocess.run(["as", "-o", "build/fib_mc.o", "build/fib.s"], check=True)
subprocess.run(["gcc", "-o", "build/fib_mc", "build/fib_mc.o", "rt.c"], check=True)
subprocess.run(["gcc", "-std=c11", "-O0", "-o", "build/fib_c", "fib.c"], check=True)
mine, rc1 = sh("./build/fib_mc")
theirs, rc2 = sh("./build/fib_c")
expect("自制编译器与 C 版本的输出逐字节相同", mine == theirs and rc1 == rc2 == 0,
       "%r != %r" % (mine[:80], theirs[:80]))
eq("输出 32 行，第一行是 1", (len(mine.strip().split("\n")), mine.split("\n")[0]), (32, "1"))


def insts(obj):
    out, _ = sh("objdump", "-d", "--no-show-raw-insn", obj)
    return len(re.findall(r"^\s+[0-9a-f]+:", out, re.M))


subprocess.run(["gcc", "-std=c11", "-O0", "-c", "-o", "build/fib_c.o", "fib.c"], check=True)
a, b = insts("build/fib_mc.o"), insts("build/fib_c.o")
eq("静态指令 245 条对 gcc -O0 的 130 条", (a, b), (245, 130))
eq("是 gcc -O0 的 1.88 倍", round(a / b, 2), 1.88)

subprocess.run([m4, "bench.mc", "build/bench.s"], check=True, capture_output=True)
subprocess.run(["as", "-o", "build/bench_mc.o", "build/bench.s"], check=True)
subprocess.run(["gcc", "-o", "build/bench_mc", "build/bench_mc.o", "rt.c"], check=True)
subprocess.run(["gcc", "-std=c11", "-O0", "-o", "build/bench_c0", "bench.c"], check=True)
subprocess.run(["gcc", "-std=c11", "-O2", "-o", "build/bench_c2", "bench.c"], check=True)
subprocess.run(["gcc", "-std=c11", "-O0", "-c", "-o", "build/bench_c0.o", "bench.c"], check=True)
eq("bench 的静态指令 56 条对 34 条", (insts("build/bench_mc.o"), insts("build/bench_c0.o")), (56, 34))


def best_ms(exe):
    ts = []
    for _ in range(7):
        t = time.perf_counter()
        subprocess.run([exe], capture_output=True, check=True)
        ts.append(time.perf_counter() - t)
    return min(ts) * 1000


t_mc, t_c0, t_c2 = best_ms("./build/bench_mc"), best_ms("./build/bench_c0"), best_ms("./build/bench_c2")
expect("自制编译器比 gcc -O0 慢，但在两倍以内", 1.0 < t_mc / t_c0 < 2.0,
       "mc %.1f ms, O0 %.1f ms" % (t_mc, t_c0))
expect("gcc -O2 比自制编译器快两到六倍", 2.0 < t_mc / t_c2 < 6.0,
       "mc %.1f ms, O2 %.1f ms" % (t_mc, t_c2))
expect("三个版本算出同一个数",
       len({sh("./build/" + e)[0].strip() for e in ("bench_mc", "bench_c0", "bench_c2")}) == 1, "")
eq("第 32 个斐波那契数", sh("./build/bench_mc")[0].strip(), "2178309")

# ---- 第 5 步：数组 ----
m5 = build("m5", "m5.c")
out, _ = sh(m5, "fib.mc", "build/fib5.s")
expect("m5 对 fib.mc 生成的汇编与 m4 的一模一样",
       open("build/fib.s").read() == open("build/fib5.s").read(), "")
out, _ = sh(m5, "arr.mc", "build/arr.s")
expect("m5 为 arr.mc 生成 295 条指令", "# 生成 295 条指令" in out, out)
subprocess.run(["as", "-o", "build/arr_mc.o", "build/arr.s"], check=True)
subprocess.run(["gcc", "-o", "build/arr_mc", "build/arr_mc.o", "rt.c"], check=True)
subprocess.run(["gcc", "-std=c11", "-O0", "-o", "build/arr_c", "arr.c"], check=True)
mine, theirs = sh("./build/arr_mc")[0], sh("./build/arr_c")[0]
expect("筛法与冒泡排序的输出也逐字节相同", mine == theirs, "%r != %r" % (mine[:60], theirs[:60]))
eq("筛出 15 个素数，再排好 8 个数", mine.strip().split("\n")[:3] + mine.strip().split("\n")[-3:],
   ["2", "3", "5", "25", "33", "42"])
asm = open("build/arr.s").read()
expect("50 个元素的数组加三个标量，栈帧 496 字节", "subq $496, %rsp" in asm, "")
expect("取元素用带比例因子 8 的寻址模式", "movq (%rcx,%rax,8), %rax" in asm, "")
out, rc = sh(m3, "arr.mc")
expect("第 3 步的编译器还不认得数组类型", rc != 0 and "期待 一个类型，读到 '['" in out, out)
open("build/bad3.mc", "w").write(
    "fn main(): int { var a: [int; 4]; var b: int; b = a[true]; return 0; }\n")
out, rc = sh(m5, "build/bad3.mc", "build/x.s")
expect("下标必须是 int", rc != 0 and "下标要求 int，得到 bool" in out, out)

eq("最后一版编译器 793 行", len(open("m5.c").read().split("\n")) - 1, 793)

for tool in ("gcc --version", "as --version", "ld --version"):
    print("#", sh(*tool.split())[0].split("\n")[0])
print("# 测量：mc %.1f ms, gcc -O0 %.1f ms, gcc -O2 %.1f ms" % (t_mc, t_c0, t_c2))
raise SystemExit(0 if ok else 1)
