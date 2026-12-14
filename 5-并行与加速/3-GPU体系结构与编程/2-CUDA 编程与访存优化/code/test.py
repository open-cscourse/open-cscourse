"""编译并测试各步的核函数：python3 test.py

钉死的全是确定量：乘加次数、指令条数、周期数、访存事务数、共享存储占住端口的拍数、
常驻块数与占用率。本机没有 GPU，这些数字都是模型机算出来的，不是任何一款真实 GPU 的实测值。
"""
import subprocess, os, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))

def run(step, args):
    exe = f"./{step}"
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", exe,
                    f"{step}.c", "sim.c", "main.c"], check=True)
    return subprocess.run([exe, *args], capture_output=True, text=True, check=True).stdout.strip()

def check(step, args, want):
    got = run(step, args)
    ok = all(w in got.split() for w in want.split())
    print(("PASS" if ok else "FAIL"), step, *args, "" if ok else got)
    return ok

MACS = "macs=2097152"             # 128 阶矩阵乘的乘加次数，每一步都必须一样
ok = all([
    # 第 1 步：行下标接在 x 上，一条取 A 的指令散成 32 个事务，整个核函数 2162688 个取数事务
    check("c1", [], f"{MACS} insts=197120 cycles=2177229 issue=0.091 trans=2179072"
                    " gld=2162688 resident=2 occ=1.000 ai=0.030"),
    # 块大小只改常驻块数与占用率：槽位、线程、每个流多处理器的块数上限里最紧的一个说了算
    check("c1", ["32", "4"], f"{MACS} warps/blk=4 resident=16 occ=1.000 cycles=2177229"),
    check("c1", ["32", "2"], f"{MACS} warps/blk=2 resident=16 occ=0.500"),
    check("c1", ["16", "16"], f"{MACS} warps/blk=8 resident=8 occ=1.000"),
    # 块大小不是 32 的倍数时最后一个线程束只有 16 条通道有活干，指令数因此多出 13%
    check("c1", ["20", "20"], f"{MACS} insts=223685 warps/blk=13 resident=4 occ=0.812"),
    # 第 2 步：只换下标的接法，取数事务从 2162688 降到 327680，周期数降到 6.6 分之一
    check("c2", [], f"{MACS} insts=197120 cycles=329677 issue=0.598 trans=329728"
                    " gld=327680 occ=1.000 ai=0.199"),
    # 事务数一个不差，只有占用率从 1.0 掉到 0.5，周期数就多出 28%
    check("c2", ["32", "4"], f"{MACS} cycles=329677 trans=329728 warps/blk=4 occ=1.000"),
    check("c2", ["32", "2"], f"{MACS} cycles=423401 trans=329728 warps/blk=2 occ=0.500"),
    # 第 3 步：分块把取数事务再降 20 倍，算术强度从 0.199 升到 3.556 个乘加每字节
    check("c3", [], f"{MACS} insts=209408 cycles=217538 issue=0.963 trans=18432"
                    " gld=16384 bank=135168 smem=8192 ai=3.556"),
    # 第 4 步：A 换成列主序，按列写共享存储，2048 次写各要 32 拍，端口被拖掉 63488 拍
    check("c4", ["0"], f"{MACS} insts=209408 cycles=266060 trans=18432 bank=198656"
                       " pad=0 row=32"),
    # 每行多留一个元素，32 条通道重新散到 32 个存储体上，周期数回到与第 3 步相同
    check("c4", ["1"], f"{MACS} insts=209408 cycles=217538 bank=135168 pad=1 row=33"),
    check("c4", ["2"], f"{MACS} insts=209408 cycles=219424 bank=137216 pad=2 row=34"),
])

# 正文和幻灯片里的每一段代码，必须逐字出现在某个代码文件中（单行示意除外）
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
