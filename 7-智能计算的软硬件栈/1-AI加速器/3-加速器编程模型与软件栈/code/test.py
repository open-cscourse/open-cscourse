"""编译并测试各步的程序：python3 test.py"""
import subprocess, os, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))

CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]

def run(step, args, extra=()):
    exe = f"./{step}"
    subprocess.run([*CC, *extra, "-o", exe, f"{step}.c", "machine.c", "main.c"], check=True)
    return subprocess.run([exe, *args], capture_output=True, text=True, check=True).stdout.strip()

def check(step, args, want, extra=()):
    got = run(step, args, extra)
    ok = all(w in got.split() for w in want.split())
    print(("PASS" if ok else "FAIL"), step, *args, "" if ok else got)
    return ok

MACS = "macs=7225344"            # 这个卷积层的乘加次数，各步都必须一致
ok = all([
    # 第 0 步：换成内建函数以后，核函数的 62184 拍与小节 2 第 3 步逐拍相同
    check("p0", [], f"{MACS} cycles=64184 kernel=62184 bytes=399360 intensity=18.09"
                    " moves=122 mma=144 dma=24960 mac=33120 wload=2304"),
    # 第 1 步：任务规模取 1 时划分那一行不起作用，核函数退回第 0 步
    check("p1", ["1", "1", "p"], f"{MACS} kernel=62184 bytes=399360 dma=24960 mac=33120"),
    # 同一份核函数跑在两个核、四个核上，访存量由划分方式决定，与核数无关
    check("p1", ["2", "2", "c"], f"{MACS} kernel=34392 bytes=399360 dma=24960 mac=16560"),
    check("p1", ["2", "2", "p"], f"{MACS} kernel=36528 bytes=436224 dma=27264 mac=16560"),
    check("p1", ["4", "4", "p"], f"{MACS} kernel=32500 bytes=378880 dma=23680 mac=8280"),
    # 任务规模可以大于核数，多出来的任务在同一个核上串行做完，访存量一点没变
    check("p1", ["4", "2", "p"], f"{MACS} kernel=35800 bytes=378880 mac=16560"),
    check("p1", ["4", "1", "p"], f"{MACS} kernel=61104 bytes=378880 mac=33120"),
    # 第 2 步：加上地址空间限定符，周期数与第 1 步逐拍相同
    check("p2", ["1", "1", "p"], f"{MACS} kernel=62184 spad=32768/18432/12544 stream=196"),
    check("p2", ["4", "4", "p"], f"{MACS} kernel=32500 bytes=378880"),
    # 分块改小，便笺宽松了，可是一条矩阵指令只流 49 个位置，填充排空摊不薄
    check("p2", ["4", "4", "p"], f"{MACS} kernel=59238 spad=10368/18432/3136 stream=49"
                                 " bytes=579584", ("-DTP=7",)),
    # 第 3 步：双缓冲加软件流水，37332 拍里只比小节 2 第 4 步多出 8 次没藏住的权重移入
    check("p3", ["1", "1", "p"], f"{MACS} cycles=39332 kernel=37332 bytes=399360"
                                 " dma=24960 mac=33120 wload=2304 util=0.756"),
    check("p3", ["4", "4", "p"], f"{MACS} kernel=31512 bytes=378880 dma=23680 mac=8280"),
    check("p3", ["4", "1", "p"], f"{MACS} kernel=49584 bytes=378880 mac=33120"),
    # 第 4 步：同一个映射用可配置的程序再测一遍，与第 3 步逐拍相同
    check("p4", ["cpi", "16", "14", "32"], f"{MACS} kernel=37332 bytes=399360 blocks=8"
                                           " dma=24960 mac=33120"),
    # 换几种映射，片外访存与小节 1 第 5 步、小节 2 第 3 步测得的逐字节相同
    check("p4", ["cpi", "16", "14", "16"], f"{MACS} kernel=38646 bytes=509952 blocks=16"),
    check("p4", ["cip", "16", "14", "16"], f"{MACS} kernel=42258 bytes=600064"),
    check("p4", ["pic", "16", "14", "16"], f"{MACS} kernel=42414 bytes=579584"),
    check("p4", ["cpi", "8", "14", "32"], f"{MACS} kernel=67308 bytes=661504"),
    # 第 5 步：三个算子三次启动，中间结果在片外走一个来回
    check("p5", ["u"], f"{MACS} cycles=69084 bytes=705024 launches=3 dma=44064 vec=3388"),
    # 融合成一个核函数，片外访存降到 303616 字节，时间快了 2.26 倍
    check("p5", ["f"], f"{MACS} cycles=30532 bytes=303616 launches=1 dma=18976 vec=3232"),
    # 两条队列各算一半，再用事件等另一条队列：并行的机会有了，可是端口只有一个
    check("p5", ["q"], f"{MACS} cycles=72588 bytes=762368 launches=5 dma=47648"),
])

# 便笺装不下的分块在编译期就被挡住，不必等到跑出错
bad = subprocess.run([*CC, "-DTP=28", "-o", "/dev/null", "p2.c", "machine.c", "main.c"],
                     capture_output=True, text=True)
want = ['static assertion failed: "input tile does not fit in NRAM"',
        'static assertion failed: "output tile does not fit in ORAM"']
hit = bad.returncode != 0 and all(w in bad.stderr for w in want)
print(("PASS" if hit else "FAIL"), "p2 -DTP=28 编译期容量检查")
ok = ok and hit

# 自动调优器扫完配置空间，挑出来的应当就是手工选的那一个映射
import tune
rows = tune.sweep()
best = [r for r in rows if r[1] == rows[0][1]]
hit = (len(rows) == 72 and rows[0][1] == 37332 and rows[-1][1] == 217226
       and all(c[1:] == (16, 14, 32) for c, _, _ in best))
print(("PASS" if hit else "FAIL"), "tune.py 扫 72 个配置，最优 37332 最差 217226",
      "" if hit else rows[:3] + rows[-1:])
ok = ok and hit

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
