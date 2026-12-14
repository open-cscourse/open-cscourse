"""编译并测试各步：python3 test.py"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))

CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]


def run(step, extra, args):
    subprocess.run(CC + ["-o", step, f"{step}.c", *extra, "-lm"], check=True)
    return subprocess.run([f"./{step}"], capture_output=True, text=True,
                          check=True).stdout.strip()


def check(step, extra, args, want):
    got = run(step, extra, args)
    words = got.split()
    ok = all(w in words for w in want.split())
    print(("PASS" if ok else "FAIL"), step, *args, "" if ok else got)
    return ok


T = ["tensor.c"]
N = ["net.c", "tensor.c"]
ok = all([
    # 第 0 步：直接用数组和循环写的两层网络，一千步之后学会异或
    check("t0", [], [], "loss0=0.688540 maxerr=0.0000 converged=yes"),
    # 第 1 步：转置、切片、广播各自只改了形状、步长与偏移，缓冲区一个元素也没有搬
    check("t1", T, [], "stride=[4,1] stride=[1,4] offset=1 stride=[0,1]"
                       " views_ok=yes broadcast_ok=yes elems_moved=0"),
    # 第 2 步：非连续视图上的按元素加法慢了数倍，紧凑化一次不到一遍就赚回来
    check("t2", T, [], "n=2048 slow=yes copy_ok=yes"),
    # 第 3 步：手写的反向通过数值微分检查，训练循环的起点损失与第 0 步逐位相同
    check("t3", N, [], "ok=yes loss0=0.688540 maxerr=0.0000 converged=yes"),
    # 第 4 步：换一台设备只是换一张分派表的一列，损失逐位相同，第三轮缓冲区全部来自池子
    check("t4", N, [], "acc_add_before=no acc_add_after=yes same=yes calls_cpu=6000"
                       " calls_acc=3000 acc_elems=68000 alloc_cpu=18 alloc_3rd=0"
                       " reuse=yes repeat=yes"),
])

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```c\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
