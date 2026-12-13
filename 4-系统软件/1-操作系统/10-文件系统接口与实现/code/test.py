"""编译并测试各步：python3 test.py

f0 与 f6 在本机真文件系统上测量，所以它们只检查结构性的结论和不随机器变化的量；
f1 到 f5 只碰自己的镜像文件，它们的每一个数都被钉死在下面。
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

os.chdir(os.path.dirname(os.path.abspath(__file__)))
WORK = tempfile.mkdtemp(prefix="mfs-")
IMG = os.path.join(WORK, "fs.img")
ok = True


def build(step, extra=()):
    exe = os.path.join(WORK, step)
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", exe,
                    f"{step}.c", *extra], check=True)
    return exe


def run(step, args, extra=()):
    out = subprocess.run([build(step, extra), *args], capture_output=True, text=True,
                         timeout=1200)
    if out.returncode != 0:
        return "EXIT%d %s" % (out.returncode, out.stderr.strip())
    return out.stdout.strip()


def check(step, args, want, extra=()):
    global ok
    got = run(step, args, extra)
    miss = [w for w in want.split() if w not in got.split()]
    print("PASS" if not miss else "FAIL", step, *args, "" if not miss else f"缺 {miss}: {got}")
    ok = ok and not miss
    return got


# 正文和幻灯片里引用的代码必须与 code/ 下的文件逐字一致，幻灯片允许去掉行尾注释。
def quoted_code_matches():
    srcs = []
    for name in sorted(os.listdir(".")):
        if name.endswith((".c", ".h")):
            srcs.append(strip_comments(open(name, encoding="utf-8").read().split("\n")))
    bad = []
    for doc in ("../content.md", "../slides.md"):
        text = open(doc, encoding="utf-8").read()
        for block in re.findall(r"```c\n(.*?)```", text, re.S):
            want = strip_comments(block.rstrip("\n").split("\n"))
            if not any(contains(s, want) for s in srcs):
                bad.append(os.path.basename(doc) + ": " + want[0][:60])
    return bad


def strip_comments(lines):
    return [re.sub(r"\s*//.*$", "", ln).rstrip() for ln in lines]


def contains(hay, needle):
    n = len(needle)
    return any(hay[i:i + n] == needle for i in range(len(hay) - n + 1))


def num(out, key):
    m = re.search(r"\b" + key + r"=([-\d.]+)", out)
    return float(m.group(1)) if m else float("nan")


def expect(name, cond, detail=""):
    global ok
    print("PASS" if cond else "FAIL", name, "" if cond else detail)
    ok = ok and cond


# 另找一个在别的文件系统上的目录，用来测跨文件系统的硬链接。
def other_fs():
    here = os.stat(WORK).st_dev
    for cand in ("/dev/shm", "/tmp", os.path.expanduser("~")):
        try:
            if os.path.isdir(cand) and os.access(cand, os.W_OK) and os.stat(cand).st_dev != here:
                d = tempfile.mkdtemp(prefix="mfs-", dir=cand)
                return d
        except OSError:
            pass
    return None


try:
    # 第 0 步：两次 open 各有自己的偏移，dup 出来的两个描述符共享偏移；
    # 删除一个仍被打开的文件，名字立刻消失而空间要等描述符关掉才回来。
    d0 = os.path.join(WORK, "d0")
    os.mkdir(d0)
    out = check("f0", [d0, "64"],
                "a=abc b=abc a_off=3 b_off=3 c=def c_off=6"
                " nlink_before=1 nlink_after=0 size_after=67108864 read_after_unlink=ok"
                " exists=0 wrote_mib=64")
    expect("f0 释放的空间约等于文件大小", 56 <= num(out, "freed_mib") <= 72,
           f"freed_mib={num(out, 'freed_mib')}")

    # 第 1 步：格式化与挂载之后的布局与可用块数。
    check("f1", [IMG],
          "bsize=512 nblock=4096 bytes=2097152 super=1 imap=1 bmap=1 inodes=8 data=4085"
          " magic=4d465331 datastart=11 used=11 free=4085 meta_pct=0.27 mount_reads=2"
          " dinode=32 dirent=32 inodes_per_block=16")

    # 第 2 步：只有直接块时文件上限是 5 个块，加一个一级间接块就跳到 133 个块。
    check("f2", [IMG, "direct"],
          "direct ndirect=5 nindirect=0 maxbytes=2560 maxblocks=5 readback=ok"
          " data=5 index=0 index_pct=0.00 maps_first=1 maps_last=1")
    check("f2", [IMG, "indirect"],
          "indirect ndirect=5 nindirect=128 maxbytes=68096 maxblocks=133 readback=ok"
          " data=133 index=1 index_pct=0.75 maps_first=1 maps_last=2")

    # 第 3 步：路径逐级解析，硬链接与符号链接，以及定长目录项的线性扫描代价。
    check("f3", [IMG, "100"],
          "path=/a/b/c inum=4 root=1 reads=12 levels=3"
          " same_inum=1 nlink=2 via_new=hello gone=1 still=hello type=1"
          " type=3 size=2 target=/d follows_to=1 via_link=hello"
          " dangling=1 loop=1 maxsym=8"
          " entries=100 per_block=16 reads_first=3 reads_last=17")
    check("f3", [IMG, "500"], "entries=500 reads_first=3 reads_last=92")
    check("f3", [IMG, "2000"], "entries=2000 reads_first=3 reads_last=374")

    # 第 4 步：同一串交错追加下，连续分配被迫反复搬家，而链式与索引分配各自的随机访问代价。
    check("f4", [IMG, "64", "20"],
          "contiguous files=64 blocks=20 moves=1216 copied=12160 failed=0"
          " linked frag_per_file=20.0 seeks_per_file=19.0 last_block_reads=1280"
          " payload_per_block=508"
          " indexed last_block_reads=128 index_blocks=64 index_pct=4.76"
          " dinode=32 per_small_file_bytes=32.25 pct_of_one_block=6.30")
    check("f4", [IMG, "200", "20"],
          "contiguous moves=3697 copied=36043 failed=103"
          " free=2085 largest_run=85 need=20 fits_contiguous=4 fits_indexed=104")

    # 第 5 步：缓冲区缓存的命中、写回与直写的差别，以及位图加不加锁的差别。
    check("f5", [IMG, "256", "wb"],
          "nbuf=256 reads_after_first=1 reads_after_second=1 hits=1 misses=1"
          " pass1_reads=133 pass2_reads=0 hit_rate=0.50"
          " mode=wb writes_before_flush=0 writes_total=22 evict_writes=0"
          " threads=4 each=200 broken=racy locked=clean locked_dup=0", ["-pthread"])
    check("f5", [IMG, "16", "wb"],
          "nbuf=16 pass1_reads=133 pass2_reads=133 hit_rate=0.00", ["-pthread"])
    check("f5", [IMG, "256", "wt"],
          "mode=wt writes_before_flush=60 writes_total=60", ["-pthread"])

    # 第 6 步：本机真文件系统上的对应物。时间随机器变化，只检查结构性的结论。
    d6 = os.path.join(WORK, "d6")
    os.mkdir(d6)
    far = other_fs()
    out = check("f6", [d6] + ([far] if far else []),
                "nlink=1 size=4096 blocks=8 bytes=4096 blksize=4096 mode=0644"
                " same_ino=1 nlink=2 is_link=1"
                " apparent=67108865 actual=4096"
                " events=3 create=1 modify=1 delete=1")
    if far:
        expect("f6 跨文件系统的硬链接失败于 EXDEV", "errno=EXDEV" in out, out)
        shutil.rmtree(far, ignore_errors=True)
    expect("f6 稀疏文件的表观大小远大于实际占用", num(out, "ratio") > 1000, out)
    big = re.findall(r"bigdir entries=(\d+) lookup_ns=(\d+)", out)
    if len(big) >= 2:
        first, last = float(big[0][1]), float(big[-1][1])
        expect("f6 条目数增加 16 倍而查找时间几乎不变", last < 3 * first,
               f"{big[0]} -> {big[-1]}")
    expect("f6 第二遍读比第一遍快一个数量级以上", num(out, "speedup") > 5, out)

    bad = quoted_code_matches()
    expect("正文与幻灯片引用的代码与 code/ 逐字一致", not bad, "; ".join(bad))
finally:
    shutil.rmtree(WORK, ignore_errors=True)

sys.exit(0 if ok else 1)
