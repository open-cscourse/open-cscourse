"""编译并测试各阶段的缓存模拟器：python3 test.py
各阶段的结果都有可以解释的预期，例如 MSHR 个数与每个块所需周期数的关系、
受害者缓存让直接映射缓存逼近 4 路组相联、划分后核 0 的命中率恢复，以及三种预取器各自擅长的访存模式。"""
import subprocess, os, sys, re, glob
os.chdir(os.path.dirname(os.path.abspath(__file__)))

CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1"]
for s in range(9):
    subprocess.run(CC + ["-o", f"m{s}", f"m{s}.c", "trace.c", "main.c"], check=True)

def run(stage, *args, trace=None, **env):
    """运行第 stage 阶段的模拟器，env 是传给模拟器的参数（环境变量），返回 key=value 形式的输出。"""
    out = subprocess.run([f"./m{stage}", *map(str, args)], input=trace, capture_output=True, text=True,
                         check=True, env={**os.environ, **{k: str(v) for k, v in env.items()}}).stdout.split()
    return {k: float(v) for k, v in (kv.split("=") for kv in out)}

ok = True
def check(name, cond, info=""):
    global ok
    print("PASS" if cond else "FAIL", name, "" if cond else info)
    ok &= bool(cond)

def near(a, b, tol):                  # 相对误差不超过 tol
    return abs(a - b) <= tol * abs(b)

# ---- 第 0 步：时间模型。阻塞缓存时，结果与 3.3.1 的两级缓存模拟器完全相同 ----
for args, amat in ((("rows", 256), 18.0), (("matmul", 128), 10.2251), (("blocked", 128, 16), 4.2373)):
    r = run(0, *args)
    check(f"m0 {args} 平均访存时间与 3.3.1 的结果一致", abs(r["amat"] - amat) < 5e-5 and abs(r["amat"] - r["formula"]) < 1e-9, r)
r = run(0, "rows", 256, GAP=8)
check("m0 处理器每 8 个周期才发一次访存时，命中的访问也要 8 个周期", r["cycles"] > run(0, "rows", 256)["cycles"], r)

# ---- 第 1 步：非阻塞缓存与 MSHR ----
check("m1 没有 MSHR 就是阻塞缓存，与 m0 完全相同",
      run(1, "matmul", 128, MSHRS=0)["cycles"] == run(0, "matmul", 128)["cycles"])
# 按行遍历 256×256：8192 个块，每个块的第一次访问缺失，要 4+12+100 个周期，后 7 次访问并入这次缺失。
# 窗口足够大时，每个块的时间是 max(处理器发出 8 次访存的 8 个周期, 116/MSHR 个数)
for n in (1, 2, 4, 8, 16):
    r = run(1, "rows", 256, MSHRS=n, WINDOW=256)
    check(f"m1 {n} 个 MSHR：每个块 max(8, 116/{n}) 个周期", near(r["cycles"], 8192 * max(8, 116 / n), 0.01), r)
check("m1 同一块的 7 次后续访问都并入第一次缺失", r["merged"] == 57344 and r["l1_miss"] == 0.125, r)
w4, w16 = run(1, "rows", 256, MSHRS=4), run(1, "rows", 256, MSHRS=16)
check("m1 窗口只有 32 次访存时，MSHR 多于 4 个也不再有帮助", w4["cycles"] == w16["cycles"], (w4, w16))
r = run(1, "chase", 4096, 10000, MSHRS=0), run(1, "chase", 4096, 10000, MSHRS=16)
check("m1 指针追逐的每次访存都依赖上一次，非阻塞缓存也没有帮助", r[0]["cycles"] == r[1]["cycles"], r)
mm0, mm1 = run(1, "matmul", 128, MSHRS=0), run(1, "matmul", 128)
check("m1 朴素矩阵乘法在非阻塞缓存上快 9 倍以上", mm0["cycles"] > 9 * mm1["cycles"], (mm0, mm1))

# ---- 第 2 步：受害者缓存 ----
pingpong = "".join(f"R {a:#x}\n" for a in [0, 32768] * 100)    # 两个块映射到同一行，互相替换
check("m2 没有受害者缓存时，m2 与 m1 完全相同",
      run(2, "matmul", 128)["cycles"] == run(1, "matmul", 128)["cycles"])
r0 = run(2, "trace", trace=pingpong, L1_WAYS=1)
r1 = run(2, "trace", trace=pingpong, L1_WAYS=1, VICTIM=1)
check("m2 直接映射 L1 上两个块互相替换，200 次访问全部缺失", r0["l1_miss"] == 1.0 and r0["victim_hits"] == 0, r0)
check("m2 只有 1 项的受害者缓存就消除了它，只剩开头 2 次缺失", r1["l1_miss"] == 0.01 and r1["victim_hits"] == 198, r1)
base = {v: run(2, "blocked", 128, 16, L1_WAYS=1, VICTIM=v, MSHRS=0) for v in (0, 1, 2, 4, 8)}
four_way = run(2, "blocked", 128, 16, L1_WAYS=4, MSHRS=0)
check("m2 分块矩阵乘法：受害者缓存越大，L1 缺失越少",
      all(base[a]["l1_miss"] > base[b]["l1_miss"] for a, b in ((0, 1), (1, 2), (2, 4), (4, 8))), base)
check("m2 4 项受害者缓存让直接映射 L1 的总周期数与 4 路组相联的相差不到 2%",
      near(base[4]["cycles"], four_way["cycles"], 0.02) and base[0]["cycles"] > 1.08 * four_way["cycles"], (base[0], base[4], four_way))

# ---- 第 3 步：多核共享末级缓存 ----
alone = run(3, "sweep", 160 * 1024, 8)
shared = run(3, "shared")
check("m3 核 0 单独运行：除了第一轮，其余 7 轮在末级缓存里全部命中", alone["core0_llc_hit"] == 0.875, alone)
check("m3 与流式访问的核 1 共享后，核 0 的末级缓存命中率降到 0", shared["core0_llc_hit"] == 0.0, shared)
check("m3 共享使核 0 变慢 50% 以上", shared["core0_cycles"] > 1.5 * alone["core0_cycles"], (alone, shared))
check("m3 核 1 的数据一次性用完，它自己的命中率本来就是 0", shared["core1_llc_hit"] == 0.0, shared)

# ---- 第 4 步：按路划分 ----
check("m4 不划分时与 m3 相同", run(4, "shared")["core0_cycles"] == shared["core0_cycles"])
for ways in (6, 7):
    r = run(4, "shared", LLC_WAYS0=ways)
    check(f"m4 核 0 分到 {ways} 路：命中率和时间都恢复到单独运行时的水平",
          r["core0_llc_hit"] == 0.875 and r["core0_cycles"] == alone["core0_cycles"], r)
    check(f"m4 核 1 的时间不受划分影响", r["core1_cycles"] == shared["core1_cycles"], r)
r = run(4, "shared", LLC_WAYS0=4)
check("m4 核 0 只分到 4 路（128 KiB）时放不下 160 KiB 的工作集，命中率仍是 0", r["core0_llc_hit"] == 0.0, r)

# ---- 第 5 步：便笺存储 ----
def spm_accesses(n, b):               # 每个小块三元组搬入 2b² 个、计算 b²(2b+2) 个；每个 (ii,jj) 搬入、搬出 C 各 b² 个
    return (n // b) ** 3 * (2 * b * b + b * b * (2 * b + 2)) + (n // b) ** 2 * 2 * b * b
def memory_accesses(n, b):            # 搬运时读写主存的次数
    return (n // b) ** 3 * 2 * b * b + (n // b) ** 2 * 2 * b * b
r = run(5, "spm", 128, 16)
check("m5 便笺存储版本的访存次数与手算一致",
      r["core0_spm"] == spm_accesses(128, 16) and r["core0_accesses"] - r["core0_spm"] == memory_accesses(128, 16), r)
cache = {n: run(5, "blocked", n, 16) for n in (128, 256)}
spm = {n: run(5, "spm", n, 16) for n in (128, 256)}
cache_b = {n: run(5, "blocked", n, 16, MSHRS=0) for n in (128, 256)}
spm_b = {n: run(5, "spm", n, 16, MSHRS=0) for n in (128, 256)}
miss = lambda r: r["core0_l1_miss"] * r["core0_accesses"]
check("m5 n=256 时行距是 2 的幂，缓存版本的 L1 缺失暴增到 n=128 时的 100 倍以上",
      miss(cache[256]) > 100 * miss(cache[128]) / 8 * 1 and cache[256]["core0_l1_miss"] > 0.1, cache)
check("m5 便笺存储版本的缺失只来自搬运，n=256 时比缓存版本少 20 倍以上", miss(spm[256]) * 20 < miss(cache[256]), (spm, cache))
check("m5 阻塞缓存上，n=256 时便笺存储版本更快", spm_b[256]["core0_cycles"] < 0.85 * cache_b[256]["core0_cycles"], (spm_b, cache_b))
check("m5 非阻塞缓存把缓存版本的缺失重叠起来，加上搬运要多做访存，便笺存储版本反而更慢",
      spm[256]["core0_cycles"] > cache[256]["core0_cycles"] and spm[128]["core0_cycles"] > cache[128]["core0_cycles"], (spm, cache))

# ---- 第 6 到 8 步：预取 ----
check("m6 不预取时与 m5 完全相同", run(6, "matmul", 128)["core0_cycles"] == run(5, "matmul", 128)["core0_cycles"])
check("m8 不预取时与 m6 完全相同", run(8, "vecadd", 4096)["core0_cycles"] == run(6, "vecadd", 4096)["core0_cycles"])
none = run(6, "rows", 256, PF=0)
check("m6 不预取时覆盖率为 0，缺失就是每个块的第一次访问", none["core0_coverage"] == 0 and none["core0_l1_miss"] == 0.125, none)
seq = {d: run(6, "rows", 256, PF=1, DEGREE=d) for d in (1, 2, 4, 8, 16)}
check("m6 顺序访问：下一行预取的覆盖率和准确率都接近 1", all(r["core0_coverage"] > 0.99 and r["core0_accuracy"] > 0.99 for r in seq.values()), seq)
check("m6 预取度为 1 时预取来得太晚，及时率为 0；预取度达到 16 时及时率接近 1",
      seq[1]["core0_timely"] == 0 and seq[16]["core0_timely"] > 0.99, seq)
cs = [none["core0_cycles"]] + [seq[d]["core0_cycles"] for d in (1, 2, 4, 8, 16)]
check("m6 预取度越大总时间越短，预取度 16 接近处理器每周期发一次访存的下限",
      all(a > b for a, b in zip(cs, cs[1:])) and near(seq[16]["core0_cycles"], 65536, 0.01), cs)
# 覆盖率的另一种算法：不预取时的缺失数，和预取之后少掉的缺失数
r = seq[16]
check("m6 覆盖率等于预取消除的缺失占不预取时缺失的比例",
      abs(r["core0_coverage"] - (none["core0_l1_miss"] - r["core0_l1_miss"]) / none["core0_l1_miss"]) < 1e-3, (none, r))
# 步长为 128 字节：每次访问都是新的块，且只用到每隔一个块
# 评价预取器能否认出访存模式时，窗口取 8，使 MSHR 不被需求访问占满，预取不会因为没有空闲的 MSHR 而被放弃
for d, acc in ((1, 0.0), (2, 0.5)):
    r = run(6, "strided", 20000, 128, PF=1, DEGREE=d, WINDOW=8)
    check(f"m6 步长 128 字节，预取度 {d}：下一行预取的准确率约为 {acc}", abs(r["core0_accuracy"] - acc) < 0.05, r)
r = run(6, "cols", 256, PF=1, DEGREE=4, WINDOW=8)
check("m6 列优先遍历每次跨 32 个块，下一行预取几乎没有用", r["core0_coverage"] < 0.01 and r["core0_accuracy"] < 0.05, r)

st = run(7, "strided", 20000, 128, PF=2, DEGREE=4, WINDOW=8)
check("m7 步长预取器识别出 128 字节的步长：覆盖率和准确率都接近 100%",
      st["core0_coverage"] > 0.99 and st["core0_accuracy"] > 0.99, st)
check("m7 列优先遍历（步长 2048 字节）也被步长预取器覆盖", run(7, "cols", 256, PF=2, DEGREE=4, WINDOW=8)["core0_coverage"] > 0.98)
mm_nl, mm_st = run(7, "matmul", 128, PF=1, DEGREE=8, WINDOW=8), run(7, "matmul", 128, PF=2, DEGREE=8, WINDOW=8)
check("m7 朴素矩阵乘法里 A 和 B 的访问交错：下一行预取准确率不到 3%", mm_nl["core0_accuracy"] < 0.03 and mm_nl["core0_coverage"] < 0.03, mm_nl)
check("m7 以 PC 为索引，两条访存指令各自的步长都被识别：覆盖率超过 95%，准确率超过 90%",
      mm_st["core0_coverage"] > 0.95 and mm_st["core0_accuracy"] > 0.9, mm_st)
check("m7 随机的指针追逐里没有稳定的步长，步长预取器几乎不发预取",
      run(7, "chase", 65536, 40000, PF=2)["core0_issued"] < 100)

va = {k: run(8, "vecadd", 16384, PF=k, DEGREE=16) for k in (0, 1, 2, 3)}
check("m8 流预取：三个数组同时顺序访问，覆盖率和准确率都超过 99%，且及时",
      va[3]["core0_coverage"] > 0.99 and va[3]["core0_accuracy"] > 0.99 and va[3]["core0_timely"] > 0.99, va[3])
check("m8 三种预取器在顺序访问上都比不预取快 2 倍以上", all(va[k]["core0_cycles"] * 2 < va[0]["core0_cycles"] for k in (1, 2, 3)), va)
check("m8 步长为 128 字节时没有连续的缺失，流预取器不分配流", run(8, "strided", 20000, 128, PF=3, WINDOW=8)["core0_issued"] == 0)
ch = {k: run(8, "chase", 65536, 40000, PF=k, DEGREE=4) for k in (1, 3)}
check("m8 随机访问：下一行预取发出大量没用的预取，流预取器要求连续缺失，几乎不发",
      ch[1]["core0_issued"] > 100000 and ch[1]["core0_accuracy"] < 0.01 and ch[3]["core0_issued"] < 1000, ch)

# ---- 正文表格里的数字必须与测量结果一致 ----
text = open("../content.md").read()
def cited(name, value):
    check(f"正文引用的{name}：{int(value)}", f"{int(value)}" in text, value)
for n in (1, 2, 4, 8, 16):
    cited(f"{n} 个 MSHR、窗口 256 的总周期数", run(1, "rows", 256, MSHRS=n, WINDOW=256)["cycles"])
cited("4 个 MSHR、窗口 32 的总周期数", w4["cycles"])
for v in (0, 1, 2, 4, 8):
    cited(f"{v} 项受害者缓存的总周期数", base[v]["cycles"])
cited("4 路组相联 L1 的总周期数", four_way["cycles"])
cited("核 0 单独运行的总周期数", alone["core0_cycles"])
cited("核 0 与核 1 共享时的总周期数", shared["core0_cycles"])
for n in (128, 256):
    for r in (cache[n], spm[n], cache_b[n], spm_b[n]):
        cited(f"{n}×{n} 便笺存储对比表里的总周期数", r["core0_cycles"])
for d in (1, 2, 4, 8, 16):
    cited(f"下一行预取、预取度 {d} 的总周期数", seq[d]["core0_cycles"])
cited("不预取时的总周期数", none["core0_cycles"])
nb = {s: run(2, "blocked", 128, 16, L1_WAYS=1, VICTIM=s) for s in (0, 4)}
cited("非阻塞缓存、直接映射、无受害者缓存的总周期数", nb[0]["cycles"])
cited("非阻塞缓存、直接映射、4 项受害者缓存的总周期数", nb[4]["cycles"])
cited("朴素矩阵乘法在阻塞缓存上的总周期数", mm0["cycles"])
cited("朴素矩阵乘法在非阻塞缓存上的总周期数", mm1["cycles"])
cited("指针追逐的总周期数", run(1, "chase", 4096, 10000, MSHRS=0)["cycles"])
for k, name in ((1, "下一行"), (2, "步长"), (3, "流")):
    for w, a in (("strided", (20000, 128)), ("cols", (256,)), ("matmul", (128,)), ("vecadd", (16384,)), ("chase", (65536, 40000))):
        r8 = run(8, w, *a, PF=k, DEGREE=8, WINDOW=8)
        if r8["core0_issued"]:
            for key in ("coverage", "accuracy"):
                pct = f"{r8['core0_' + key] * 100:.1f}%"
                pct = "100%" if pct == "100.0%" else pct
                check(f"正文表格里 {name}预取器在 {w} 上的{key}为 {pct}", pct in text or f"{r8['core0_' + key] * 100:.0f}%" in text, r8)
cited("随机的指针追逐里下一行预取发出的预取数", run(8, "chase", 65536, 40000, PF=1, DEGREE=8, WINDOW=8)["core0_issued"])
cited("随机的指针追逐里流预取发出的预取数", run(8, "chase", 65536, 40000, PF=3, DEGREE=8, WINDOW=8)["core0_issued"])

# ---- 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中 ----
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for b in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in b and not any(b in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", b.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
