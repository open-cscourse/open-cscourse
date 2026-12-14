"""编译并运行本小节各步的测量：python3 test.py

钉死的是确定量：消息条数、字节数、每一轮里有几条链路在工作、各进程算出的结果是否正确。
墙钟时间只在两处用到，都留了很宽的区间：本机的延迟与带宽量级，以及大消息下环形明显快过
递归倍增这一条方向性结论。所有 MPI 运行都带 --oversubscribe 和超时，因为本机只有四个
逻辑处理器。
"""
import os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["mpicc", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror"]
ok = True


def chk(what, cond, detail=""):
    global ok
    print(("PASS" if cond else "FAIL"), what, "" if cond else detail)
    if not cond:
        ok = False


def build(name, extra=()):
    r = subprocess.run(CC + ["-o", name, name + ".c"] + list(extra),
                       capture_output=True, text=True)
    if r.returncode != 0:
        print("FAIL 编译失败", name, r.stderr[-400:])
        sys.exit(1)


def run(prog, np, args=(), mca=(), timeout=900):
    cmd = ["mpirun", "--oversubscribe", "-np", str(np)]
    for k, v in mca:
        cmd += ["--mca", k, str(v)]
    cmd += ["./" + prog] + [str(a) for a in args]
    out = subprocess.run(cmd, capture_output=True, text=True, check=True, timeout=timeout).stdout
    rows = []
    for line in out.strip().split("\n"):
        d = {}
        for tok in line.split():
            if "=" in tok:
                k, v = tok.split("=", 1)
                try:
                    d[k] = float(v) if ("." in v or "e" in v) else int(v)
                except ValueError:
                    d[k] = v
        rows.append(d)
    return rows


for prog in ("r0", "r1", "r2", "r3"):
    build(prog)
build("r4", ["-lm"])

K = 1 << 20                      # 每个进程手里的梯度元素数，8 MiB
BYTES = K * 8

# 第 0 步：集中到 0 号进程。总流量 2(N-1)K，而且整整两份都压在 0 号进程身上
naive = {n: run("r0", n)[0] for n in (2, 4, 8)}
for n, r in naive.items():
    chk(f"r0 {n} 个进程算出的和都对", r["ok"] == 1, r)
    chk(f"r0 {n} 个进程共 2(N-1)={2*(n-1)} 条消息",
        r["msgs"] == 2 * (n - 1) and r["bytes"] == 2 * (n - 1) * BYTES, r)
    chk(f"r0 0 号进程收发各 (N-1)K，倍数等于 {n-1}",
        r["busiest_sent"] == (n - 1) * BYTES and r["busiest_recvd"] == (n - 1) * BYTES
        and abs(r["ratio"] - (n - 1)) < 1e-9, r)

# 第 1 步：二项树。总流量不变，最忙的进程降到 log2(N) 份，但每一轮工作的链路数减半
tree = {n: run("r1", n)[0] for n in (2, 4, 8)}
for n, r in tree.items():
    import math
    d = int(math.ceil(math.log2(n)))
    chk(f"r1 {n} 个进程算出的和都对", r["ok"] == 1, r)
    chk(f"r1 {n} 个进程的总流量与集中式相同", r["bytes"] == naive[n]["bytes"], (r, naive[n]))
    chk(f"r1 {n} 个进程走 2*log2(N)={2*d} 轮", r["steps"] == 2 * d, r)
    chk(f"r1 最忙的进程只经手 log2(N)={d} 份数据",
        abs(r["ratio"] - d) < 1e-9 and r["busiest_msgs"] == d, r)
r = tree[8]
chk("r1 八个进程归约三轮里工作的链路数是 4、2、1",
    (r["s0"], r["s1"], r["s2"]) == (4, 2, 1), r)
chk("r1 八个进程广播三轮里工作的链路数是 1、2、4",
    (r["s3"], r["s4"], r["s5"]) == (1, 2, 4), r)

# 第 2 步：环形。每轮 N 条链路全在工作，每个进程收发 2(N-1)/N 份数据
ring = {n: run("r2", n)[0] for n in (2, 4, 8)}
for n, r in ring.items():
    chk(f"r2 {n} 个进程算出的和都对", r["ok"] == 1, r)
    chk(f"r2 {n} 个进程的总流量仍与集中式相同", r["bytes"] == naive[n]["bytes"], (r, naive[n]))
    chk(f"r2 {n} 个进程走 2(N-1)={2*(n-1)} 轮，每轮每个进程发一段",
        r["steps"] == 2 * (n - 1) and r["msgs"] == n * 2 * (n - 1), r)
    chk(f"r2 每个进程收发 2(N-1)/N={2*(n-1)/n:.2f} 份数据",
        abs(r["ratio"] - 2 * (n - 1) / n) < 1e-9
        and r["busiest_sent"] == 2 * (n - 1) * BYTES // n, r)
    chk(f"r2 {n} 个进程每一轮都有 {n} 条链路在工作",
        all(r[f"s{s}"] == n for s in range(2 * (n - 1))), r)
chk("r2 八个进程时每个进程的收发量正好是集中式的四分之一",
    ring[8]["busiest_sent"] * 4 == naive[8]["busiest_sent"], (ring[8], naive[8]))

# 第 3 步：六种操作的语义，以及两条组合关系
for n in (2, 4, 8):
    rows = run("r3", n, args=(4,))
    got = {r["op"]: r for r in rows}
    for op in ("broadcast", "reduce", "allreduce", "allgather", "reduce_scatter",
               "alltoall", "rs_plus_ag", "gather_plus_bcast"):
        chk(f"r3 {n} 个进程的 {op} 语义与预期一致", got[op]["ok"] == 1, got[op])
    chk(f"r3 {n} 个进程：全收集交出一段收回整段",
        got["allgather"]["out"] == n * got["allgather"]["in"], got["allgather"])
    chk(f"r3 {n} 个进程：归约散播交出整段只留一段",
        got["reduce_scatter"]["in"] == n * got["reduce_scatter"]["out"], got["reduce_scatter"])

# 第 4 步：代价模型。先看本机量出的 α 与 β 是否在合理量级，再核对交叉点的公式
rows = run("r4", 4)
head = rows[0]
chk("r4 本机点对点延迟 0.3 到 20 微秒", 0.3 <= head["alpha_us"] <= 20.0, head)
chk("r4 本机进程间带宽 0.3 到 40 GB/s", 0.3 <= head["bw_gbs"] <= 40.0, head)
cross = {}
for line in rows:
    if set(line) == {"np", "bytes"}:
        cross[line["np"]] = line["bytes"]
import math
a, b = head["alpha_us"] * 1e-6, 1.0 / (head["bw_gbs"] * 1e9)
for n, want in cross.items():
    l = math.ceil(math.log2(n))
    pred = a * (n - 1 - l) / (b * (l - (n - 1) / n))
    chk(f"r4 {n} 个进程的交叉点与公式一致（约 {want:.0f} 字节）",
        abs(pred - want) / want < 0.02, (pred, want))
chk("r4 交叉点随进程数增大", sorted(cross) == list(cross)
    and all(cross[k] < cross[v] for k, v in zip(sorted(cross), sorted(cross)[1:])), cross)
model = {(r["np"], r["bytes"]): r for r in rows if "tree_us" in r}
chk("r4 模型在 1 KiB、128 个进程上判树形更快",
    model[(128, 1024)]["tree_us"] < model[(128, 1024)]["ring_us"], model[(128, 1024)])
chk("r4 模型在 1 MiB、128 个进程上判环形更快",
    model[(128, 1 << 20)]["ring_us"] < model[(128, 1 << 20)]["tree_us"], model[(128, 1 << 20)])
chk("r4 模型里集中式在任何规模上都最慢",
    all(r["naive_us"] > min(r["tree_us"], r["ring_us"]) for r in model.values()))
lib = {r["bytes"]: r for r in rows if "us" in r and "np" in r and "bytes" in r and "ok" in r}
chk("r4 库自己选算法时结果正确", all(r["ok"] == 1 for r in lib.values()), lib)

# 把算法锁死，看库在两端的选择是不是模型说的那一种
forced = {}
for alg in (3, 4):
    best = {}
    for _ in range(2):
        for r in run("r4", 4, mca=[("coll_tuned_use_dynamic_rules", 1),
                                   ("coll_tuned_allreduce_algorithm", alg)]):
            if "ok" in r and "us" in r:
                best[r["bytes"]] = min(best.get(r["bytes"], 1e18), r["us"])
                if r["ok"] != 1:
                    chk(f"锁死算法 {alg} 之后结果仍然正确", False, r)
    forced[alg] = best
print("PASS 锁死算法 3（递归倍增）与 4（环形）之后结果都正确", forced)
chk("r4 8 MiB 的全归约上环形比递归倍增快至少 1.2 倍",
    forced[3][8 << 20] / forced[4][8 << 20] >= 1.2, forced)
print("小消息两种算法的耗时：",
      {alg: forced[alg][8] for alg in forced}, "（本机上这一端在噪声里）")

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
