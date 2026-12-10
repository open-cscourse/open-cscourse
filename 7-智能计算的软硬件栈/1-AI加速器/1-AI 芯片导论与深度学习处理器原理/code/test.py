"""编译并测试各步的模拟器：python3 test.py"""
import subprocess, os, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))

def run(step, args):
    exe = f"./{step}"
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", exe,
                    f"{step}.c", "main.c"], check=True)
    return subprocess.run([exe, *args], capture_output=True, text=True, check=True).stdout.strip()

def check(step, args, want):
    got = run(step, args)
    ok = all(w in got.split() for w in want.split())
    print(("PASS" if ok else "FAIL"), step, *args, "" if ok else got)
    return ok

MACS = "macs=7225344"            # 这个卷积层的乘加次数，各步都必须一致
ok = all([
    # 第 0 步：朴素的访存量是最少访存量的 229 倍，算术强度相差同样的倍数
    check("s0", [], f"{MACS} bytes=57903104 intensity=0.125 least=252416 least_intensity=28.6"),
    # 第 1 步：标量处理器每次乘加花 207 个周期，其中 202 个在等主存
    check("s1", [], f"{MACS} cycles=1498280448 mem=1462053376 mac=7225344 ctrl=29001728"
                    " mac/cyc=0.0048 per_mac=207.4"),
    # 第 2 步：一级缓存把命中率提到 99.4%，每次乘加降到 16.2 个周期
    check("s2", [], f"{MACS} cycles=116932352 bytes=6934528 intensity=1.042"
                    " hit=0.9942 mac/cyc=0.0618 per_mac=16.18"),
    # 第 3 步：分块把片外访存减少到八分之一，周期数几乎不变
    check("s3", [], f"{MACS} cycles=109797652 bytes=863040 intensity=8.372"
                    " hit=0.9992 mac/cyc=0.0658 per_mac=15.20"),
    # 访存不花时间时仍要 7 个周期，可见其中 6 个是指令本身的开销
    check("s3", ["ideal"], f"{MACS} cycles=50702848 mac/cyc=0.1425 per_mac=7.02"),
    # 第 4 步：向量指令把算力提高 16 倍，利用率与每次乘加的操作数都没有改善
    check("s4", ["scalar"], f"{MACS} cycles=50702848 mac/cyc=0.14 peak=1 util=0.143"
                            " inst/mac=7.0174 elem/mac=2.0035 intensity=0.125"),
    check("s4", ["vector"], f"{MACS} cycles=3286528 mac/cyc=2.20 peak=16 util=0.137"
                            " inst/mac=0.4549 elem/mac=2.0035 intensity=0.125"),
    # 矩阵指令让 256 个运算单元共用 16 条数据通路，每次乘加的操作数降到 0.083 个
    check("s4", ["matrix"], f"{MACS} cycles=39744 mac/cyc=181.80 peak=256 util=0.710"
                            " inst/mac=0.0005 elem/mac=0.0829 intensity=3.015"),
    # 第 5 步：片上只放得下每个张量的一块时，累加维度在最内层（输出驻留）的片外访存最少
    check("s5", ["c", "p", "i", "8"], f"{MACS} spad=25344/65536 moves=72 bytes=509952"
                                      " intensity=14.17 mac/cyc=226.7 util=0.886"),
    check("s5", ["c", "i", "p", "8"], f"{MACS} spad=25344/65536 moves=96 bytes=1001472"
                                      " intensity=7.21 mac/cyc=115.4 util=0.451"),
    check("s5", ["p", "i", "c", "8"], f"{MACS} spad=25344/65536 moves=104 bytes=980992"
                                      " intensity=7.37 mac/cyc=117.8 util=0.460"),
    # 整个输入通道维度放进一块（片上用到 62 KiB）就不必再搬运部分和，运算单元跑满
    check("s5", ["c", "p", "i", "32"], f"{MACS} spad=63744/65536 moves=18 bytes=399360"
                                       " intensity=18.09 mac/cyc=256.0 util=1.000"),
    check("s5", ["p", "i", "c", "32"], f"{MACS} spad=63744/65536 moves=20 bytes=378880"
                                       " intensity=19.07 mac/cyc=256.0 util=1.000"),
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
