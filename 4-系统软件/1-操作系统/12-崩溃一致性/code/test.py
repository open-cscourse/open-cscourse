"""编译并测试各步：python3 test.py

c0 到 c5 只碰自己的镜像文件，它们的每一个数都被钉死在下面；
c6 在本机真文件系统上测量，所以只检查结构性的结论和不随机器变化的量。
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

os.chdir(os.path.dirname(os.path.abspath(__file__)))
WORK = tempfile.mkdtemp(prefix="cfs-")
IMG = os.path.join(WORK, "fs.img")
ok = True


def build(step):
    exe = os.path.join(WORK, step)
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", exe,
                    f"{step}.c"], check=True)
    return exe


def run(step, args):
    out = subprocess.run([build(step), *args], capture_output=True, text=True, timeout=1200)
    if out.returncode != 0:
        return "EXIT%d %s" % (out.returncode, out.stderr.strip())
    return out.stdout.strip()


def check(step, args, want):
    global ok
    got = run(step, args)
    miss = [w for w in want.split() if w not in got.split()]
    print("PASS" if not miss else "FAIL", step, *args, "" if not miss else f"缺 {miss}: {got}")
    ok = ok and not miss
    return got


def num(out, key):
    m = re.search(r"\b" + key + r"=([-\d.]+)", out)
    return float(m.group(1)) if m else float("nan")


def expect(name, cond, detail=""):
    global ok
    print("PASS" if cond else "FAIL", name, "" if cond else detail)
    ok = ok and cond


def strip_comments(lines):
    return [re.sub(r"\s*//.*$", "", ln).rstrip() for ln in lines]


def contains(hay, needle):
    n = len(needle)
    return any(hay[i:i + n] == needle for i in range(len(hay) - n + 1))


# 正文和幻灯片里引用的代码必须与 code/ 下的文件逐字一致，幻灯片允许去掉行尾注释。
def quoted_code_matches():
    srcs = [strip_comments(open(n, encoding="utf-8").read().split("\n"))
            for n in sorted(os.listdir(".")) if n.endswith((".c", ".h"))]
    bad = []
    for doc in ("../content.md", "../slides.md"):
        for block in re.findall(r"```c\n(.*?)```", open(doc, encoding="utf-8").read(), re.S):
            want = strip_comments(block.rstrip("\n").split("\n"))
            if not any(contains(s, want) for s in srcs):
                bad.append(os.path.basename(doc) + ": " + want[0][:60])
    return bad


try:
    # 第 0 步：一次追加要改三处，八种崩溃现场各自留下什么状态。
    check("c0", [IMG],
          "datastart=43 ninode=128"
          " scene=000 scene=001 scene=010 scene=011 scene=100 scene=101 scene=110 scene=111"
          " block=46 size=1024 size=1536 used=0 used=1"
          " verdict=lost verdict=leak verdict=dangling verdict=garbage verdict=ok"
          " shared g_block=46 same=1 f_sees=C")

    # 第 1 步：检查器对八种现场的处置，以及它唯一修不了的那一种。
    out = check("c1", [IMG],
                "scene=000 leak=0 dangling=0 shared=0 nlink_bad=0 fixed=0 after=clean"
                " scene=010 leak=1 fixed=1"
                " scene=100 dangling=1"
                " scene=110"
                " double shared=1 fixed=0 shared_after=1 after=dirty"
                " nlink reported=1 now=1"
                " cost nblock=4096 reads=14"
                " nblock=16384 reads=41"
                " nblock=65536 reads=149")
    # 内容完全相同，磁盘大 16 倍，检查要读的块数涨十倍以上
    reads = [int(m) for m in re.findall(r"reads=(\d+)", out)]
    expect("c1 检查代价随磁盘大小增长", reads[-1] > 10 * reads[0], str(reads))

    # 第 2 步：写前日志对每一个崩溃点都恢复出一致的结构；把提交记录提前就不成立了。
    check("c2", [IMG],
          "txn logged=3 writes=8 flushes=2"
          " wal points=9 consistent=9 broken=0 applied=5 lost=0"
          " commit-first consistent=8 broken=1 lost=3"
          " compare nblock=65536 replayed=3 recover_reads=4 check_reads=149 after=clean")

    # 第 3 步：写放大，以及只记元数据换来的风险。
    check("c3", [IMG],
          "mode=n writes=168 flushes=24 payload=120 amp=1.40 vs_nolog=1.00 after=clean"
          " mode=j writes=384 flushes=48 amp=3.20 vs_nolog=2.29 after=clean"
          " mode=m writes=264 flushes=72 amp=2.20 vs_nolog=1.57 after=clean"
          " risk mode=w reused=1 reads=SECRET check=clean"
          " mode=m reused=1 reads=DDDDDD")

    # 第 4 步：写时复制，崩溃点只通向两个一致状态之一。
    check("c4", [IMG],
          "update writes=5 depth=4"
          " crash points=6 old=5 new=1 mixed=0 gen_after=2"
          " snapshot old=A new=Z gen=6"
          " cost updates=20 payload=20 newblocks=80 amp=4.00"
          " adjacent_before=63 adjacent_after=24 pairs=63")

    # 第 5 步：日志结构的顺序写优势，以及清理代价随占用率上升。
    check("c5", [IMG, "16", "400"],
          "lfs blocks=128 util=0.12 writes=800 jumps=1 cleaned=5 moved=0 move_per_seg=0.0"
          " inplace writes=400 nonsequential=394")
    check("c5", [IMG, "32", "400"],
          "util=0.25 writes=886 jumps=8 cleaned=16 moved=86 move_per_seg=5.4")
    check("c5", [IMG, "64", "400"],
          "util=0.50 writes=1758 jumps=49 cleaned=55 moved=958 move_per_seg=17.4")
    check("c5", [IMG, "88", "400"],
          "util=0.69 writes=10086 jumps=300 cleaned=315 moved=9286 move_per_seg=29.5")

    # 第 6 步：本机真文件系统上的实测。时间随机器变化，只检查结构性的结论。
    d6 = os.path.join(WORK, "d6")
    os.mkdir(d6)
    out = check("c6", [d6], "plain fdatasync fsync overwrite_fdatasync save ext4 data=ordered")
    expect("c6 write 返回远快于 fdatasync 返回", num(out, "ratio") > 20, out)
    expect("c6 不改长度的改写比追加便宜", num(out, "ratio_to_append") < 0.9, out)
    expect("c6 本机 ext4 开着日志且每 5 秒提交一次",
           "commit=5" in out and "journal_checksum=1" in out, out)

    bad = quoted_code_matches()
    expect("正文与幻灯片引用的代码与 code/ 逐字一致", not bad, "; ".join(bad))
finally:
    shutil.rmtree(WORK, ignore_errors=True)

sys.exit(0 if ok else 1)
