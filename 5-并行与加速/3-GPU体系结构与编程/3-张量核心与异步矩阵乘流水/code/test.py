"""编译并测试各步的核函数：python3 test.py

钉死的全是确定量：乘加次数、指令条数、矩阵乘累加指令条数、周期数、访存事务数、共享存储
占住端口的拍数、常驻块数与占用率。本机没有 GPU，这些数字都是模型机算出来的，不是任何一款
真实 GPU 的实测值；模型机的参数与 5.3.1、5.3.2 相同，两小节的数可以直接对照。
"""
import subprocess, os, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))

def run(step, args):
    exe = f"./{step}"
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", exe,
                    f"{step}.c", "tcsim.c", "main.c"], check=True)
    return subprocess.run([exe, *args], capture_output=True, text=True, check=True).stdout.strip()

def check(step, args, want):
    got = run(step, args)
    ok = all(w in got.split() for w in want.split())
    print(("PASS" if ok else "FAIL"), step, *args, "" if ok else got)
    return ok

MACS = "macs=2097152"             # 128 阶矩阵乘的乘加次数，每一步都必须一样
ok = all([
    # 第 1 步：512 条矩阵乘累加指令做完全部乘加，指令数由 5.3.2 分块版的 209408 降到 19520，
    # 周期数由 217538 降到 35715；共享存储端口被占住 33280 拍，九成以上是在拼片段
    check("t1", [], f"{MACS} insts=19520 mma=512 cycles=35715 trans=18432 gld=16384"
                    " bank=33280 resident=7 occ=0.438 ai=3.556 mac/cyc=58.7"),
    # 第 2 步：片段装载指令把拼片段的 16 条读压成 2 条，端口拍数降到 20992
    check("t2", [], f"{MACS} insts=12352 mma=512 cycles=22450 trans=18432 bank=20992"
                    " resident=8 occ=0.500 mac/cyc=93.4 pad=0"),
    # 尾声不经共享存储重排、每条通道直接写回：回写事务从 2048 涨到 4096，
    # 却省掉尾声那 4096 拍共享存储端口，在这台模型机上反而更快
    check("t2", ["0", "1"], f"{MACS} insts=11264 cycles=18789 trans=20480 bank=16384"
                            " ai=3.200 mac/cyc=111.6 direct=1"),
    # sB 每行多留两个元素，B 的片段装载从 16 拍回到 8 拍，端口省下 4096 拍，
    # 可是多出来的 128 字节把常驻块数从 8 压到 7，净亏 1180 拍
    check("t2", ["2"], f"{MACS} cycles=23630 bank=16896 resident=7 occ=0.438 pad=2"),
    # 每行只多留一个元素不行：片段读的是一块 16×16 的方块而不是一列，行宽 33 时
    # 第 r 行第 c 列落在第 r+c 个存储体上，r+c=15 的那条反对角线仍然是 16 路冲突
    check("t2", ["1"], f"{MACS} cycles=24533 bank=20992 resident=7 pad=1"),
    # 第 3 步：双缓冲只省下 4 拍。两行都占住两份分块的容量，所以差别只剩重叠本身
    check("t3", ["1"], f"{MACS} insts=12416 cycles=23536 bank=20992 resident=4 occ=0.250"
                       " nbuf=1"),
    check("t3", ["2"], f"{MACS} insts=11904 cycles=23532 bank=20992 resident=4 occ=0.250"
                       " nbuf=2"),
    # 真正在藏延迟的是常驻的那些线程束：把共享存储占满、常驻块数压到 1，周期数涨 2.3 倍
    check("t3", ["1", "8192"], f"{MACS} cycles=54732 resident=1 occ=0.062 nbuf=1"),
    check("t3", ["2", "8192"], f"{MACS} cycles=54556 resident=1 occ=0.062 nbuf=2"),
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
