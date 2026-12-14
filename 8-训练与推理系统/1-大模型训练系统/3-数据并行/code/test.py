"""编译并运行本小节各步的测量：python3 test.py

钉死的是确定量：参数量与每步的通信字节数、各进程归约出来的梯度与单进程算出来的是否逐位
相同、分桶之后的桶数与消息条数、梯度累积前后全局批量与损失是否一致、三种精度的字节数之比。
墙钟时间只做很宽的区间检查和方向性比较，因为这台机器只有四个逻辑处理器而且常常被别的进程
占着。所有 MPI 运行都带 --oversubscribe 和超时。
"""
import math, os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["mpicc", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror"]
ALPHA, BW = 1.2, 2.2          # 8.1.2 在同一台机器上实测的 α（微秒）与进程间带宽（GB/s）
ok = True


def chk(what, cond, detail=""):
    global ok
    print(("PASS" if cond else "FAIL"), what, "" if cond else detail)
    if not cond:
        ok = False


def build(name):
    r = subprocess.run(CC + ["-o", name, name + ".c", "-lm"], capture_output=True, text=True)
    if r.returncode != 0:
        print("FAIL 编译失败", name, r.stderr[-500:])
        sys.exit(1)


def run(prog, np_, args=(), timeout=1800):
    cmd = ["mpirun", "--oversubscribe", "-np", str(np_), "./" + prog] + [str(a) for a in args]
    out = subprocess.run(cmd, capture_output=True, text=True, check=True, timeout=timeout).stdout
    rows = []
    for line in out.strip().split("\n"):
        toks = line.split()
        d = {"tag": "" if "=" in toks[0] else toks.pop(0)}
        for tok in toks:
            if "=" in tok:
                k, v = tok.split("=", 1)
                try:
                    d[k] = float(v) if ("." in v or "e" in v) else int(v)
                except ValueError:
                    d[k] = v
        rows.append(d)
    return rows


for p in ("d0", "d1", "d2", "d3", "d4"):
    build(p)

PARAMS = 64 * (128 * 128 + 128)          # 64 层、每层宽 128
BYTES = PARAMS * 8

# 第 0 步：同一个全局批次切给 1、2、4 个进程。损失轨迹必须与进程数无关
base = {}
for n in (1, 2, 4):
    best = None
    for _ in range(3):                   # 机器是共享的，取几次里最快的那次
        r = run("d0", n, args=(64, 12))[0]
        if best is None or r["step_ms"] < best["step_ms"]:
            best = r
    base[n] = best
for n, r in base.items():
    chk(f"d0 {n} 个进程：参数量 {PARAMS}，每进程批量 {64 // n}",
        r["params"] == PARAMS and r["b"] == 64 // n, r)
    chk(f"d0 {n} 个进程算出的损失与单进程逐位相同",
        r["loss0"] == base[1]["loss0"] and r["loss1"] == base[1]["loss1"], (r, base[1]))
    chk(f"d0 {n} 个进程每步 2 到 2000 毫秒", 2.0 <= r["step_ms"] <= 2000.0, r)
sp2 = base[1]["step_ms"] / base[2]["step_ms"]
sp4 = base[1]["step_ms"] / base[4]["step_ms"]
chk(f"d0 两个进程的加速比 1.5 到 2.0（实测 {sp2:.2f}）", 1.5 <= sp2 <= 2.0, base)
chk(f"d0 四个进程的加速比不超过两个物理核能给的 2.4 倍（实测 {sp4:.2f}）",
    sp4 <= 2.4 and sp4 >= sp2 - 0.3, base)
chk("d0 两个进程时真正搬字节的那一段与环形模型相差不到三倍",
    abs(base[2]["comm_ms"] - BYTES / (BW * 1e9) * 1e3) < 2 * BYTES / (BW * 1e9) * 1e3, base[2])

# 第 1 步：数据并行的语义。按进程号次序归约与单进程逐块算出来的必须逐位相同
for n in (2, 4, 8):
    r = run("d1", n, args=(64,))[0]
    chk(f"d1 {n} 个进程：按次序归约的梯度与单进程逐块算的逐位相同",
        r["ordered_bitdiff"] == 0, r)
    chk(f"d1 {n} 个进程：调库归约的差别不超过一两个最低位",
        0.0 <= r["lib_rel"] < 1e-14, r)
    chk(f"d1 {n} 个进程：单进程整批一次算完的差别也只在最低位",
        0.0 < r["whole_rel"] < 1e-14, r)
    chk(f"d1 {n} 个进程更新之后参数仍然逐位相同", r["param_bitdiff"] == 0, r)

# 第 2 步：通信与计算的比。字节数由参数量定死，计算量正比于每进程的批量
rows = run("d2", 2, args=(ALPHA, BW))
head = [r for r in rows if r["tag"] == "head"][0]
tbl = [r for r in rows if r["tag"] == "row2"]
chk("d2 每步的通信字节数等于参数量乘 8", all(r["bytes"] == BYTES for r in tbl), tbl[0])
chk("d2 通信时间与每进程的批量无关：最大最小相差不到三倍",
    max(r["comm_ms"] for r in tbl) < 3 * min(r["comm_ms"] for r in tbl), tbl)
chk("d2 计算时间随批量线性增长：b 从 1 到 64 涨了 30 到 80 倍",
    30.0 <= tbl[-1]["comp_ms"] / tbl[0]["comp_ms"] <= 80.0, (tbl[0], tbl[-1]))
chk("d2 通信占比随批量单调下降",
    all(a["frac"] > b["frac"] for a, b in zip(tbl, tbl[1:]) if a["b"] <= 16), tbl)
chk("d2 实测的通信时间与环形模型相差不到两倍",
    0.5 < tbl[3]["comm_ms"] / tbl[3]["model_comm_ms"] < 2.0, tbl[3])
chk("d2 本机每字节网络带宽配得上 0.3 到 3 次浮点运算",
    0.3 <= head["flops_per_byte"] <= 3.0, head)
bal = {r["np"]: r["bstar"] for r in rows if r["tag"] == "balance"}
chk("d2 通信与计算相等的那个批量在 1 到 10 个样本之间，并随进程数增大",
    all(1.0 <= v <= 10.0 for v in bal.values())
    and all(bal[a] < bal[b] for a, b in zip(sorted(bal), sorted(bal)[1:])), bal)
bf = [r for r in rows if r["tag"] == "balance_bf16"][0]
chk("d2 梯度换成两字节的格式之后，这个批量按比例缩到四分之一",
    abs(bf["bstar"] - bal[64] / 4) < 0.2 * bal[64] / 4, (bf, bal[64]))

# 第 3 步：分桶与重叠。桶数与消息条数是确定量
rows = run("d3", 2, args=(4, 12, ALPHA, BW))
m = {(r["mode"], r["cap_kib"]): r for r in rows if r["tag"] == "row"}
want = {32: 128, 128: 128, 256: 64, 512: 22, 1024: 10, 2048: 5, 4096: 3, 16384: 1}
for cap, nb in want.items():
    for mode in (3, 4):
        r = m[(mode, cap)]
        chk(f"d3 mode {mode} 桶容量 {cap} KiB 装出 {nb} 个桶，发了同样多次",
            r["buckets"] == nb and r["calls"] == nb, r)
chk("d3 每个张量各发一次时消息条数等于张量个数 128", m[(2, 0)]["calls"] == 128, m[(2, 0)])
chk("d3 全部算完再发一次时只有一条消息", m[(1, 0)]["calls"] == 1, m[(1, 0)])
chk("d3 只算不通信的那一种最快", m[(0, 0)]["step_ms"] < min(
    r["step_ms"] for r in rows if r["tag"] == "row" and r["mode"] > 0), m[(0, 0)])
chk("d3 最细的分桶把收尾的等待压到不足十分之一",
    m[(4, 32)]["tail_ms"] < 0.1 * m[(3, 32)]["tail_ms"], (m[(4, 32)], m[(3, 32)]))
chk("d3 同样是非阻塞分桶，边算边发比算完再发每步更快",
    m[(4, 32)]["step_ms"] < m[(3, 32)]["step_ms"], (m[(4, 32)], m[(3, 32)]))
chk("d3 只有一个桶时无从重叠，边算边发省不下什么",
    m[(4, 16384)]["step_ms"] > 0.9 * m[(3, 16384)]["step_ms"], (m[(4, 16384)], m[(3, 16384)]))
bo = {r["np"]: r for r in rows if r["tag"] == "bopt"}
chk("d3 最优桶数随进程数按平方根缩小",
    all(abs(bo[n]["bstar"] / bo[4 * n]["bstar"] - 2.0) < 0.05 for n in (2, 8, 32)), bo)
bm = {(r["np"], r["buckets"]): r["visible_ms"] for r in rows if r["tag"] == "bmodel"}
for n in (2, 8, 32, 128):
    near = min(((abs(math.log(b / bo[n]["bstar"])), b) for (nn, b) in bm if nn == n))[1]
    chk(f"d3 模型里 {n} 个进程的藏不住部分在最优桶数附近最小",
        all(bm[(n, near)] <= bm[(n, b)] for (nn, b) in bm if nn == n),
        {b: bm[(n, b)] for (nn, b) in bm if nn == n})

# 第 4 步：梯度累积与低精度通信
for n in (2, 4):
    rows = run("d4", n, args=(6,))
    acc = [r for r in rows if r["tag"] == "acc"]
    chk(f"d4 {n} 个进程：三种搭配的全局批量都是 mbs×acc×dp",
        all(r["gbs"] == r["mbs"] * r["acc"] * r["dp"] for r in acc)
        and len({r["gbs"] for r in acc}) == 1, acc)
    chk(f"d4 {n} 个进程：累积之后损失与不累积的一致到小数点后十二位",
        len({f"{r['loss']:.12f}" for r in acc}) == 1, acc)
    chk(f"d4 {n} 个进程：累积把每个优化器步骤的通信从 acc 次压到一次",
        all(r["calls"] * r["acc"] == r["naive_calls"] for r in acc), acc)
    pr = {r["name"]: r for r in rows if r["tag"] == "prec"}
    chk(f"d4 {n} 个进程：双精度、单精度、bf16 的通信字节数是 4 比 2 比 1",
        pr["f64"]["bytes"] == BYTES and pr["f32"]["bytes"] == BYTES // 2
        and pr["bf16"]["bytes"] == BYTES // 4, pr)
    chk(f"d4 {n} 个进程：单精度的相对误差在 1e-9 到 1e-6 之间",
        1e-9 < pr["f32"]["rel"] < 1e-6, pr["f32"])
    chk(f"d4 {n} 个进程：bf16 的相对误差在 1e-3 到 1e-2 之间",
        1e-3 < pr["bf16"]["rel"] < 1e-2, pr["bf16"])
    chk(f"d4 {n} 个进程：bf16 的误差比单精度大四个数量级以上",
        pr["bf16"]["rel"] / pr["f32"]["rel"] > 1e4, pr)

# 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中
srcs = [open(f, encoding="utf-8").read() for f in sorted(os.listdir("."))
        if f.endswith((".c", ".h"))]
srcs += [re.sub(r"(\S)[ \t]+(/\*|//).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
