"""编译并测试各步的 SIMT 模型机：python3 test.py

钉死的全是确定量：指令数、活跃通道上的运算次数、周期数、访存事务数、便笺冲突拍数。
本机没有 GPU，这些数字都是模型机算出来的，不是任何一款真实 GPU 的实测值。
"""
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

OPS = "lane_ops=1114112"          # 这个计算在通道上的运算次数，第 1、2、4 步都必须一致
ok = all([
    # 第 1 步：同一个计算，一条指令管的通道数翻多少倍，指令数就少多少倍
    check("g1", ["1"], f"{OPS} insts=1114112 cycles=1114112 width=1 ops/inst=1.00"),
    check("g1", ["8"], f"{OPS} insts=139264 cycles=139264 width=8 ops/inst=8.00"),
    check("g1", ["32"], f"{OPS} insts=34816 cycles=34816 width=32 ops/inst=32.00"),
    # 第 2 步：只有一个线程束驻留时，261 拍里只发得出 17 条指令
    check("g2", ["1"], f"{OPS} insts=34816 cycles=534528 issue=0.065 idle=499712 slots=1"),
    check("g2", ["2"], f"{OPS} cycles=268288 issue=0.130"),
    check("g2", ["4"], f"{OPS} cycles=135168 issue=0.258"),
    check("g2", ["8"], f"{OPS} cycles=83968 issue=0.415"),
    check("g2", ["16"], f"{OPS} cycles=58368 issue=0.596"),
    check("g2", ["32"], f"{OPS} cycles=45568 issue=0.764"),
    # 轮询调度让所有线程束同时发出取数又同时等待，加到 64 个槽位也只有 0.889
    check("g2", ["64"], f"{OPS} cycles=39168 issue=0.889 slots=64 group=64"),
    # 两级调度把线程束分成 4 个一组错开，16 个槽位就能把延迟盖住
    check("g2", ["16", "4"], f"{OPS} cycles=35004 issue=0.995 slots=16 group=4"),
    check("g2", ["8", "4"], f"{OPS} cycles=67652 issue=0.515"),
    check("g2", ["64", "4"], f"{OPS} cycles=34952 issue=0.996"),
    # 第 3 步：整个线程束走同一条路径时，另一条路径一条指令也不发
    check("g3", ["warp"], "insts=30720 lane_ops=983040 cycles=33421 util=1.000"
                          " body=20480 body_util=1.000 tail_util=1.000"),
    # 按通道分路时两条路径先后执行，指令数涨到 1.667 倍，分支体内只有一半通道在算
    check("g3", ["lane"], "insts=51200 lane_ops=983040 cycles=51384 util=0.600"
                          " body=40960 body_util=0.500 tail_util=1.000"),
    # 让 32 条通道全走贵的那条路，有用工作量多一半，周期反而比发散时少
    check("g3", ["all"], "insts=40960 lane_ops=1310720 cycles=41144 util=1.000"),
    # 第 4 步：连续下标时一条访存指令只产生 4 个事务，取回的字节一个不浪费
    check("g4", ["seq"], f"{OPS} insts=34816 cycles=36103 trans=16384 ld_trans=8192"
                         " ld_eff=1.000 eff=1.000"),
    check("g4", ["stride", "2"], f"{OPS} cycles=36594 trans=24576 ld_trans=16384 ld_eff=0.500"),
    check("g4", ["stride", "4"], f"{OPS} cycles=41192 trans=40960 ld_trans=32768 ld_eff=0.250"),
    # 跨步到 8 个元素以后每条通道各占一个事务，有效带宽只剩八分之一，周期翻倍
    check("g4", ["stride", "8"], f"{OPS} cycles=73925 trans=73728 ld_trans=65536 ld_eff=0.125"),
    check("g4", ["stride", "32"], f"{OPS} cycles=73925 ld_trans=65536 ld_eff=0.125"),
    check("g4", ["rand"], f"{OPS} cycles=73795 ld_trans=65406 ld_eff=0.125"),
    # 第 5 步：按列读便笺时 32 个地址全在一个存储体里，一次访问要 32 拍
    check("g5", ["0"], "insts=40960 cycles=90941 bank=67584 pad=0 row=32 wr=2048"
                       " rd=65536 rd_way=32"),
    # 每行多留一个元素，列地址就散到 32 个存储体上，冲突完全消失
    check("g5", ["1"], "insts=40960 cycles=58676 bank=4096 pad=1 row=33 rd=2048 rd_way=1"),
    check("g5", ["2"], "insts=40960 cycles=59558 bank=6144 pad=2 row=34 rd=4096 rd_way=2"),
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
