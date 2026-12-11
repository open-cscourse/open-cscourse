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

MACS = "macs=7225344"            # 这个卷积层的乘加次数，批量为 1 的各步都必须一致
ok = all([
    # 第 0 步：边长 16 的那台机器就是上一小节第 4 步，周期数与访存量逐字节相同
    check("t0", ["16"], f"{MACS} cycles=37204 mac/cyc=194.21 bytes=399360 intensity=18.09"
                        " peak=256 shape=1.0000 flow=0.867 dma=24960 mac=33120 util=0.7586"),
    # 阵列边长每翻一倍，用得上的列数减半、填充与排空的拍数翻倍，利用率掉得比峰值涨得快
    check("t0", ["32"], f"{MACS} cycles=27044 mac/cyc=267.17 peak=1024 shape=0.5000 flow=0.760"
                        " util=0.2609"),
    check("t0", ["64"], f"{MACS} cycles=28706 peak=4096 shape=0.1250 flow=0.609 util=0.0615"),
    check("t0", ["128"], f"{MACS} cycles=36772 peak=16384 shape=0.0312 flow=0.436 util=0.0120"),
    # 256×256 的阵列有 256 倍的乘加单元，跑同一个层反而比 16×16 慢
    check("t0", ["256"], f"{MACS} cycles=59464 mac/cyc=121.51 peak=65536 shape=0.0078"
                         " flow=0.278 mac=55380 fill=36720 shift=4260 util=0.0019"),
    # 第 1 步：权重队列只能顺序读出，输出驻留的次序会把同一块权重取四遍
    check("t1", ["o", "4"], f"{MACS} cycles=63592 bytes=509952 shifts=72 shift=4260 wstall=128"
                            " mac=55380"),
    # 队列只有一级时取数无法提前发出，阵列为等权重停了 30050 拍
    check("t1", ["o", "1"], f"{MACS} cycles=88362 shifts=72 wstall=30050"),
    # 权重驻留把移入阵列的次数降到 18 次、拍数降到 1020，但部分和被赶到片外，访存涨了十倍
    check("t1", ["w", "4"], f"{MACS} cycles=256836 mac/cyc=28.13 bytes=4102144 intensity=1.76"
                            " shifts=18 shift=1020 psum=903168 dma=256384 mac=52140 roof=28.2"),
    check("t1", ["w", "1"], f"{MACS} cycles=272010 shifts=18 wstall=65040"),
    # 第 2 步：统一缓冲区装下整个层的激活值，三个张量各过片外一次，强度回到最小值 28.62
    check("t2", ["1", "16"], f"{MACS} cycles=26358 mac/cyc=274.12 bytes=252416 intensity=28.62"
                             " grp=2 wbytes=36864 wint=196 flow=0.606 useful=0.0156 shift=0"
                             " util=0.0042"),
    # 带宽从 16 字节每周期换到 48，也就是 TPU v1 自己的算力带宽比
    check("t2", ["1", "48"], f"{MACS} cycles=17205 mac/cyc=419.96 dma=5255 mac=11646"
                             " roof=1374 util=0.0064"),
    # 激活值留在统一缓冲区里（真实网络里前后层都这样），片外只剩权重
    check("t2", ["1", "48", "r"], f"{MACS} cycles=12615 mac/cyc=572.76 bytes=36864"
                                  " intensity=196.00 util=0.0087"),
    # 批量把一条指令的流式长度从 784 拉到 1568，填充排空的占比从 39% 降到 25%
    check("t2", ["2", "48", "r"], "macs=14450688 cycles=20455 mac/cyc=706.46 wint=392"
                                  " flow=0.755 util=0.0108"),
    check("t2", ["2", "48"], "macs=14450688 cycles=29536 mac/cyc=489.26 bytes=467968"
                             " intensity=30.88"),
    # 累加器只装得下两张特征图的部分和，批量再大也只是把同一组重复几遍
    check("t2", ["8", "48", "r"], "macs=57802752 cycles=76561 mac/cyc=754.99 wint=392"
                                  " flow=0.755 util=0.0115"),
    # 第 3 步：整个层由 21 条粗粒度指令完成，编译期排出的时序与运行时逐拍相同
    check("t3", [], "macs=14450688 cycles=29436 insts=21 predicted=29436 ctrl=0 cpi=1402"),
    # 一次装入晚到 5000 拍，硬件没有任何补救手段，整条流水线整体推后
    check("t3", ["5000"], "cycles=34351 predicted=29436"),
    # 第 4 步：云端配置与第 2 步的同一组参数逐拍相同
    check("t4", ["cloud"], f"{MACS} cycles=17205 mac/cyc=419.96 n=256 bw=48 stream=2048"
                           " shape=0.0156 util=0.0064"),
    # 端侧配置的阵列正好被这个层填满，但 4 字节每周期的带宽把它按在屋顶线的斜线上
    check("t4", ["edge"], f"{MACS} cycles=93068 mac/cyc=77.64 bytes=363008 n=32 bw=4"
                          " stream=256 peak=1024 shape=1.0000 roof=80 util=0.0758"),
    # 换成 8 位，字节数降到四分之一
    check("t4", ["edge", "8"], f"{MACS} cycles=23520 mac/cyc=307.20 bytes=90752 util=0.3000"),
    # 再把激活值留在片上，端侧的小阵列就跑到了 72% 的利用率
    check("t4", ["edge", "8", "f"], f"{MACS} cycles=9840 mac/cyc=734.28 bytes=36864"
                                    " intensity=196.00 dma=9216 mac=9288 util=0.7171"),
    # 同样的量化与融合给云端配置的收益小得多：乘加单元多 64 倍，这个层反而算得更慢
    check("t4", ["cloud", "8", "f"], f"{MACS} cycles=12551 mac/cyc=575.68 bytes=9216"
                                     " util=0.0088"),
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
