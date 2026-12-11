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
    # 第 0 步：操作数全部来自片外时，搬运占掉 375552 个周期，阵列只有 7% 的时间在算
    check("d0", [], f"{MACS} cycles=406080 mac/cyc=17.79 bytes=6008832 intensity=1.20"
                    " mem=375552 mac=28224 roof=19.2 util=0.070"),
    # 第 1 步：向量乘加单元有 6 级流水，只有一个累加器时每 6 拍才发得出一条指令
    check("d1", ["1"], f"{MACS} cycles=2709505 mac/cyc=2.67 peak=16 util=0.167 lat=6"
                       " stall=2257915"),
    check("d1", ["2"], f"{MACS} cycles=1354754 mac/cyc=5.33 util=0.333 stall=903164"),
    check("d1", ["4"], f"{MACS} cycles=677380 mac/cyc=10.67 util=0.667 stall=225790"),
    # 累加器个数达到流水线级数就不再停顿，单元每拍都在做 16 次乘加
    check("d1", ["8"], f"{MACS} cycles=451590 mac/cyc=16.00 util=1.000 stall=0"),
    # 第 2 步：16×16 脉动阵列每条矩阵指令要多走 2n−2 = 30 拍填充与排空
    check("d2", ["16", "7"], f"{MACS} cycles=57024 mac/cyc=126.71 peak=256 util=0.495"
                             " stream=49 fill=30 share=0.380"),
    check("d2", ["16", "14"], f"{MACS} cycles=35424 mac/cyc=203.97 util=0.797"
                              " stream=196 share=0.133"),
    check("d2", ["16", "28"], f"{MACS} cycles=30024 mac/cyc=240.65 util=0.940"
                              " stream=784 share=0.037"),
    # 阵列边长减半，填充排空的占比也减半，但峰值算力只剩四分之一
    check("d2", ["8", "14"], f"{MACS} cycles=127872 mac/cyc=56.50 peak=64 util=0.883 fill=14"),
    check("d2", ["4", "28"], f"{MACS} cycles=459648 mac/cyc=15.72 peak=16 util=0.982 fill=6"),
    # 第 3 步：输出驻留且整个输入通道维度放进一块时，片外访存与小节 1 第 5 步测得的一致
    check("d3", ["c", "p", "i", "32"], f"{MACS} cycles=62184 mac/cyc=116.19 bytes=399360"
                                       " intensity=18.09 spad=18432/32768/12544 moves=18"
                                       " dma=26760 compute=34848 roof=256.0"),
    check("d3", ["c", "p", "i", "16"], f"{MACS} cycles=71296 bytes=509952 intensity=14.17"
                                       " moves=40 dma=35872 compute=34848 roof=226.7"),
    check("d3", ["c", "i", "p", "16"], f"{MACS} cycles=77328 bytes=600064 intensity=12.04"
                                       " moves=44 dma=41904 roof=192.7"),
    check("d3", ["p", "i", "c", "16"], f"{MACS} cycles=76448 bytes=579584 intensity=12.47"
                                       " moves=48 dma=41024 roof=199.5"),
    # 第 4 步：单缓冲时搬运与计算仍然轮流进行，时间与第 3 步相当
    check("d4", ["c", "p", "i", "32", "1"], f"{MACS} cycles=61184 mac/cyc=118.09"
                                            " dma=24960 mac=35424 util=0.461"),
    # 双缓冲把 24960 个搬运周期藏进 33120 个计算周期里，时间降到 37204
    check("d4", ["c", "p", "i", "32", "2"], f"{MACS} cycles=37204 mac/cyc=194.21 bytes=399360"
                                            " intensity=18.09 moves=18 dma=24960 mac=33120"
                                            " roof=256.0 util=0.759"),
    check("d4", ["c", "p", "i", "16", "2"], f"{MACS} cycles=38502 bytes=509952 dma=31872"
                                            " mac=33120 util=0.733"),
    check("d4", ["c", "i", "p", "16", "2"], f"{MACS} cycles=40870 bytes=600064 dma=37504"
                                            " util=0.691"),
    # 第 5 步：单核的结果与第 4 步逐位相同，多核在它之上扩展
    check("d5", ["1", "p"], f"{MACS} cycles=37204 mac/cyc=194.21 bytes=399360 dma=24960"
                            " mac=33120 peak=256 util=0.759"),
    # 算力翻倍、带宽不变时，端口占用 85% 的时间，扩展比只有 1.27
    check("d5", ["2", "c"], f"{MACS} cycles=29340 bytes=399360 intensity=18.09 dma=24960"
                            " mac=16560 peak=512"),
    check("d5", ["2", "p"], f"{MACS} cycles=31232 bytes=436224 intensity=16.56 dma=27264"),
    check("d5", ["4", "p"], f"{MACS} cycles=29708 bytes=378880 intensity=19.07 dma=23680"
                            " mac=8280 peak=1024 util=0.238"),
    # 按输出通道划分到四个核：每核只剩 8 个输出通道，而且每个核都要读一遍全部输入
    check("d5", ["4", "c"], f"{MACS} TCO=8 cycles=45456 bytes=661504 intensity=10.92"
                            " dma=41344 mac=15984 util=0.155"),
    # 片外带宽也跟着加到四倍，四个核才真正跑得动
    check("d5", ["4", "p", "4"], f"{MACS} cycles=12640 mac/cyc=571.63 dma=5920 util=0.558"),
    check("d5", ["2", "p", "2"], f"{MACS} cycles=21276 mac/cyc=339.60 dma=13632 util=0.663"),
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
