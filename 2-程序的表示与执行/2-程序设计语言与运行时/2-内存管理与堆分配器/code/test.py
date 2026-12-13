"""编译并测试各步的分配器：python3 test.py

吞吐随机器与负载波动，所以这里只钉住确定的量：同一组分配序列上的峰值有效载荷、
堆的高水位、各项开销的占比、查找时探查的块数，以及垃圾回收的次数与存活对象数。
"""
import subprocess, os, re, sys, glob
os.chdir(os.path.dirname(os.path.abspath(__file__)))

CFLAGS = ["-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]

def build(exe, srcs):
    subprocess.run(["cc", *CFLAGS, "-o", exe, *srcs], check=True)

def run(exe, args):
    return subprocess.run([f"./{exe}", *args], capture_output=True, text=True,
                          check=True).stdout.strip()

def check(exe, args, want):
    got = run(exe, args)
    toks = got.split()
    ok = all(w in toks for w in want.split())
    print(("PASS" if ok else "FAIL"), exe, *args, "" if ok else "\n  实际：" + got)
    return ok

for step in ("a0", "a1", "a2", "a3"):
    build(step, [f"{step}.c", "main.c", "heap.c"])
build("a4", ["a4.c", "heap.c"])
build("layout", ["layout.c"])
build("tcache", ["tcache.c"])

SEQ = "ops=200000 malloc=100000 free=100000 bad=0 peak_payload=3613669 live=8192"
ok = all([
    # 第 0 步：只往前推的分配器把堆推到 37.6 MiB，而同时活着的最多只有 3.45 MiB
    check("a0", [], f"{SEQ} heap=39425568 util=0.092 probes=0 alloc=bump"),
    # 第 1 步：隐式链表加边界标记合并，堆降到 4.22 MiB，代价是每次分配要走两千多个块
    check("a1", [], f"{SEQ} blocks=3822432 heap=4428144 util=0.816"
                    " tag=0.030 pad=0.018 rest=0.137 probes=241369080"),
    # 第 2 步：只遍历空闲块，探查数降到个位数，但后进先出丢掉了地址顺序，利用率掉下来
    check("a2", ["first", "now", "lifo"], f"{SEQ} heap=6931200 util=0.521 probes=823717"),
    check("a2", ["first", "now", "fifo"], f"{SEQ} heap=4976160 util=0.726 probes=1462783"),
    # 把链表保持成地址有序，堆的大小与第 1 步逐字节相同：隐式链表的首次适配就是地址有序的
    check("a2", ["first", "now", "addr"], f"{SEQ} heap=4428144 util=0.816"
                                          " insert_probes=24285755"),
    check("a2", ["best", "now", "lifo"], f"{SEQ} heap=4285600 util=0.843 probes=3827712"),
    # 延迟合并省下了释放时的工作，却让首次适配找不到大块，堆涨到 8.65 MiB
    check("a2", ["first", "defer", "lifo"], f"{SEQ} heap=9065840 util=0.399 sweeps=441"),
    check("a2", ["best", "defer", "lifo"], f"{SEQ} heap=4418496 util=0.818 sweeps=247"),
    # 第 3 步：分桶之后每次分配平均只探查一个块，桶内只看第一个时利用率 0.789
    check("a3", ["1"], f"{SEQ} heap=4577840 util=0.789 probes=89649 fast=49159"),
    # 桶内多看四个，堆的大小与整条链表上的最佳适配逐字节相同，探查数却只有它的三十分之一
    check("a3", ["4"], f"{SEQ} heap=4285600 util=0.843 probes=109510 fast=50009 slow=49760"),
    # 第 4 步：同一块堆上的标记清除。标记的时间随存活对象数涨，清除的时间随堆的大小走
    check("a4", ["mark", "8", "32", "7843"], "alloc=1999965 gc=3 live=16320"
                                             " heap=33488912 live_ratio=0.023"),
    check("a4", ["mark", "10", "32", "1955"], "alloc=1999965 gc=3 live=65472"
                                              " live_ratio=0.094"),
    check("a4", ["mark", "11", "32", "977"], "alloc=1999919 gc=3 live=131008"
                                             " live_ratio=0.188"),
    check("a4", ["mark", "12", "32", "488"], "alloc=1998360 gc=4 live=262080"
                                             " live_ratio=0.376"),
    # 引用计数：链回收得干干净净，环一个字节也收不回来，而标记清除把它们全收了
    check("a4", ["rc", "1000"], "chain_live=0 cycle_live=1000 leaked=48000"
                                " gc_live=0 gc_freed=48000"),
    check("a4", ["rc", "200"], "chain_live=0 cycle_live=200 leaked=9600 gc_freed=9600"),
    # 地址空间的各区域在 Linux x86-64 上的先后次序
    check("layout", [], "order 1 1 1 1 1 1"),
    # 真实 glibc 的每线程缓存：每个大小类最多存 7 个块，覆盖到 1032 字节的请求
    check("tcache", [], "lifo48=7 lifo1032=7 lifo1033=1 lifo4096=1"),
])
print("实测所用的编译器与库：", subprocess.run(["cc", "--version"], capture_output=True,
      text=True).stdout.split("\n")[0], "/", run("tcache", []).split()[0])

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+(//|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
