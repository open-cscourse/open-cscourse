"""编译并测试本小节的全部程序：python3 test.py"""
import subprocess, os, sys, re, glob
os.chdir(os.path.dirname(os.path.abspath(__file__)))

def build(name):
    subprocess.run(["gcc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", name, f"{name}.c"], check=True)

def run(name, *args):
    return subprocess.run([f"./{name}", *map(str, args)], capture_output=True, text=True, check=True).stdout

def line(out, key):
    """取出形如 key= a b c 的一行，返回整数或浮点数的列表。"""
    for l in out.splitlines():
        if l.startswith(key + "="):
            return [float(t) for t in l.split("=", 1)[1].split()]
    raise KeyError(key)

ok = True
def check(name, cond):
    global ok
    print(("PASS" if cond else "FAIL"), name)
    ok = ok and cond

for n in ["s0", "s1", "s2", "s3", "s4", "s5", "s6", "mm", "sys"]:
    build(n)

# 一、saxpy 的各种写法都应得到 y[i] = 2 * i + 1
check("s0 标量循环", line(run("s0"), "y") == [2 * i + 1 for i in range(10)])
check("s1 打包 SIMD（n=8）", line(run("s1"), "y") == [2 * i + 1 for i in range(8)])
check("s2 带尾部循环（n=10）", line(run("s2"), "y") == [2 * i + 1 for i in range(10)])

# 二、strip-mining：21 个元素在 VLMAX=8 下分成 8、8、5 三轮
out = run("s3")
check("s3 向量长度寄存器", line(out, "y") == [2 * i + 1 for i in range(21)] and line(out, "vl") == [8, 8, 5])

# 三、周期数。设元素分成 G 组（G = ceil(8 / 车道数)），访存、乘法、加法的流水线延迟分别为 4、3、3，
# 存储指令的延迟为 1，三者各用一个功能单元，访存单元只有一个。
#   不链接：vle x 在 0 开始，vle y 在 G 开始；乘法等 x 全部就绪，在 G+4 开始；
#           加法等乘法全部就绪，在 2G+7 开始；存储在 3G+10 开始，在 4G+11 结束。
#   链接：  乘法在 4 开始；加法等 y 的第一组元素（G+4）和乘法的第一组结果（7），在 max(G+4, 7) 开始；
#           存储等加法的第一组结果，且访存单元要先把 vle y 做完（2G），在 max(add+3, 2G) 开始。
def expect(lanes, chained):
    G = -(-8 // lanes)
    if not chained:
        return 4 * G + 11
    add = max(G + 4, 7)
    return max(add + 3, 2 * G) + 1 + G
for lanes in (1, 2, 4, 8):
    for chained in (0, 1):
        out = run("s4", lanes, chained)
        c = int(re.search(r"cycles=(\d+)", out).group(1))
        check(f"s4 车道数 {lanes} 链接 {chained}：{c} 周期", c == expect(lanes, chained) and line(out, "y") == [2 * i + 1 for i in range(8)])
check("s4 图中的数据：2 车道时 27 与 16", (expect(2, 0), expect(2, 1)) == (27, 16))

# 四、掩码与收集、分散
x = [3, -1, 4, -1, 5, -9, 2, -6, 5, 3]
check("s5 掩码", line(run("s5"), "y") == [1 + 2 * v if v > 0 else 1 for v in x])
idx = [7, 2, 9, 0, 4, 1, 8, 3, 6, 5]
y = [i + 2 * (10 * idx[i]) for i in range(10)]
out = run("s6")
want_out = [0] * 10
for i in range(10):
    want_out[idx[i]] = y[i]
check("s6 收集与分散", line(out, "y") == y and line(out, "out") == want_out)

# 五、矩阵乘法与脉动阵列
N = 4
A = [[i + 2 * j + 1 for j in range(N)] for i in range(N)]
B = [[3 * i - j + 2 for j in range(N)] for i in range(N)]
C = [c for i in range(N) for c in [sum(A[i][k] * B[k][j] for k in range(N)) for j in range(N)]]
out = run("mm")
check("mm 数据复用", "uses min=4 max=4" in out and "reads=128 distinct=32" in out and line(out, "C") == C)

out = run("sys")
check("sys 结果与朴素矩阵乘一致", line(out, "C") == C)
cyc = int(re.search(r"cycles=(\d+)", out).group(1))
check(f"sys 周期数 3N-2 = {3 * N - 2}", cyc == 3 * N - 2)
act = [int(m) for m in re.findall(r"active=(\d+)", out)]
want = [sum(1 for i in range(N) for j in range(N) if 0 <= t - i - j < N) for t in range(3 * N - 2)]
check("sys 各周期活跃单元数符合斜带公式", act == want and sum(act) == N ** 3)
# 波前上每个处理单元 (i,j) 在第 t 拍所见的操作数是 A[i][k] 和 B[k][j]，k = t - i - j
good = True
for blk in re.findall(r"cycle (\d+): active=\d+\n((?:[^\n]*\n){%d})" % N, out):
    t = int(blk[0])
    for i, row in enumerate(blk[1].splitlines()):
        for j in range(N):
            cell = row[j * 8:(j + 1) * 8].strip()
            k = t - i - j
            if 0 <= k < N:
                good &= cell == f"{A[i][k]}*{B[k][j]}"
            else:
                good &= cell == "."
check("sys 数据波前与推导一致", good)
check("sys.txt 与程序输出一致", open("sys.txt").read() == out)

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
