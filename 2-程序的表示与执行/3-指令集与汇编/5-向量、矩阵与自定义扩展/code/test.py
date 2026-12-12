"""编译并测试各步的点积程序：python3 test.py"""
import subprocess, os, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))

# -ffp-contract=off 禁止编译器自己把 a*b+c 合成一条乘加，以免第 1、2 步算出第 3 步的结果
FLAGS = ["-std=c11", "-Wall", "-Wextra", "-Werror", "-ffp-contract=off", "-O2"]

def run(step, args):
    exe = f"./{step}"
    subprocess.run(["cc", *FLAGS, "-o", exe, f"{step}.c", "main.c", "-lm"], check=True)
    return subprocess.run([exe, *args], capture_output=True, text=True, check=True).stdout.strip()

def check(step, args, want):
    got = run(step, args)
    ok = all(w in got.split() for w in want.split())
    print(("PASS" if ok else "FAIL"), step, *args, "" if ok else got)
    return ok

MACS = "macs=1003 dot=12011 ref=12011 match=1"   # 各步都必须算出同一个点积
ok = all([
    # 第 0 步：每个元素 7 条指令，其中 2 条在做运算，3 条在算地址和控制循环
    check("s0", [], f"{MACS} mem=2006 arith=2006 ctrl=3009 insts=7021"
                    " inst/elem=7.000 cycles=7021"),
    # 第 1 步：打包成 4 个元素，每个元素降到 1.772 条指令，不到标量的四分之一
    check("s1", [], f"{MACS} mem=506 arith=512 ctrl=759 insts=1777"
                    " inst/elem=1.772 cycles=1777"),
    # 第 2 步：宽度加到 8 个元素，每个元素 0.901 条指令
    check("s2", [], f"{MACS} mem=256 arith=264 ctrl=384 insts=904"
                    " inst/elem=0.901 cycles=904"),
    # 第 3 步：乘加融合把运算指令从 264 条减到 136 条
    check("s3", [], f"{MACS} mem=256 arith=136 ctrl=384 insts=776"
                    " inst/elem=0.774 cycles=776"),
    # 第 4 步：同一份程序在三种宽度的硬件上运行，宽度翻倍指令数几乎减半
    check("s4", ["8"], f"{MACS} vlmax=8 mem=252 arith=128 ctrl=630 cfg=127"
                       " insts=1137 inst/elem=1.134"),
    check("s4", ["16"], f"{MACS} vlmax=16 insts=570 inst/elem=0.568"),
    check("s4", ["32"], f"{MACS} vlmax=32 insts=291 inst/elem=0.290"),
    # 把循环控制交给硬件循环之后，标量版本每个元素只剩 4 条指令
    check("s0", ["hwloop"], f"{MACS} ctrl=0 insts=4012 inst/elem=4.000"),
    # 第 3 步省掉循环控制之后发射只要 392 个周期，瓶颈换成了 131 步的累加依赖链
    check("s3", ["hwloop"], f"{MACS} ctrl=0 insts=392 chain=131 cycles=524"),
    # 同一个点积按不同的次序归约，得到五个互不相同的结果，参考值是双精度算出的 100001002
    check("s0", ["order"], "dot=100000000 ref=100001002 match=0"),
    check("s1", ["order"], "dot=100000752 ref=100001002 match=0"),
    check("s2", ["order"], "dot=100000880 ref=100001002 match=0"),
    check("s4", ["8", "order"], "dot=100000896 ref=100001002 match=0"),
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
