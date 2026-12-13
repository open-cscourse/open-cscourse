"""编译并测试各步的词频统计器：python3 test.py

正文和幻灯片里的每一个数字都钉在这里。语料由下面的 corpus 函数按一个固定的线性同余
发生器生成，任何机器上都一样；各步读到的计数还要与 Python 独立数出来的结果逐项核对。
第 3 步的 used 一列来自 glibc 的 malloc_usable_size，换一套 C 库就可能不同；第 2 步和
第 4 步的反汇编断言与编译器版本有关，脚本末尾打印本次用的编译器。
"""
import collections, glob, os, re, subprocess, sys, time

os.chdir(os.path.dirname(os.path.abspath(__file__)))
os.makedirs("build", exist_ok=True)   # 编出来的东西都放这里，仓库里不留临时文件
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror"]
ok = True

WORDS = ("the of and to that the a in is the it for the of and to "
         "pointer structure function compiler memory array string integer "
         "the of to and that a program language standard behaviour").split()


def corpus(n=200000, seed=1):
    """固定的语料：第 i 个单词由一个线性同余发生器选出，与机器和 Python 版本无关"""
    x, out = seed, []
    for _ in range(n):
        x = (x * 1103515245 + 12345) % (1 << 31)
        out.append(WORDS[(x >> 8) % len(WORDS)])
    return (" ".join(out) + "\n").encode()


TEXT = corpus()
FREQ = collections.Counter(TEXT.decode().split())


def build(name, srcs, flags=("-O2",)):
    subprocess.run([*CC, *flags, "-o", f"build/{name}", *srcs], check=True)
    return f"./build/{name}"


def run(name, srcs, args=(), flags=("-O2",), stdin=TEXT, stderr=False):
    exe = build(name, srcs, flags)
    r = subprocess.run([exe, *args], input=stdin, capture_output=True, check=False)
    return (r.stdout.decode() + ("\n" + r.stderr.decode() if stderr else "")).strip(), r.returncode


def check(label, got, want):
    """got 里必须出现 want 的每一个词"""
    global ok
    words = got.split()
    good = all(w in words for w in want.split())
    ok = ok and good
    print(("PASS" if good else "FAIL"), label, "" if good else "得到 " + " ".join(words))


def expect(label, cond, note=""):
    global ok
    ok = ok and cond
    print(("PASS" if cond else "FAIL"), label, "" if cond else note)


def disasm(name, srcs, flags=("-O2",)):
    """编一个目标文件，把它反汇编成 {函数名: [指令, ...]}"""
    subprocess.run([*CC, *flags, "-c", "-o", f"build/{name}.o", *srcs], check=True)
    out = subprocess.run(["objdump", "-d", "--no-show-raw-insn", f"build/{name}.o"],
                         capture_output=True, text=True, check=True).stdout
    fns, cur = {}, None
    for line in out.split("\n"):
        m = re.match(r"^[0-9a-f]+ <(\S+)>:", line)
        if m:
            cur = fns.setdefault(m.group(1), [])
        elif cur is not None:
            m = re.match(r"^\s+[0-9a-f]+:\t(.*?)\s*(?:#.*)?$", line)
            if m:
                cur.append(m.group(1))
    return fns


def best_ms(exe, args):
    """跑七遍取最短的一遍，单位毫秒"""
    t = min(_timed(exe, args) for _ in range(7))
    return round(t * 1000, 2)


def _timed(exe, args):
    t0 = time.perf_counter()
    subprocess.run([exe, *args], input=TEXT, stdout=subprocess.DEVNULL, check=False)
    return time.perf_counter() - t0


# ---- 第 0 步：定宽整数的固定数组加线性查找 ----
long_words = sum(v for k, v in FREQ.items() if len(k) > 4)
out, _ = run("w0", ["w0.c"])
check("第 0 步 四字节键的固定表", out,
      "words=200000 dropped=70679 k0=29723 k1=17604 k2=17573 k3=17506 k4=11568 "
      "CHAR_BIT=8 char=1 short=2 int=4 long=8 llong=8 ptr=8 "
      "int_bits=32 INT_MAX=2147483647 standard_min_INT_MAX=32767")
expect("放弃的 70679 个长单词与 Python 独立数出来的一致",
       long_words == 70679, f"Python 数出 {long_words}")
expect("前五个键的计数与 Python 独立数出来的一致",
       [FREQ[k] for k in ("the", "of", "and", "to", "that")] == [29723, 17604, 17573, 17506, 11568])

# ---- 第 1 步：键变成以零结尾的字节序列 ----
counts = " ".join(f"{k}={FREQ[k]}" for k in
                  ("the", "of", "and", "to", "that", "pointer", "structure", "compiler"))
out, _ = run("w1", ["w1.c"], ("fast",))
check("第 1 步 长度数一遍存起来", out,
      "mode=fast words=200000 startup=46 scanned=0 " + counts +
      " sizeof arr=32 ptr=8 param=8 step char=1 int32=4 ptr=8 strlen=9 bytes=10 same=1 decay=1")
out, _ = run("w1", ["w1.c"], ("slow",))
check("第 1 步 每查一次表就重数一遍", out, "mode=slow scanned=5613577 " + counts)
# 长键上同一件事的两种写法：扫过的字节数正好差 len+1 倍
out, _ = run("w1", ["w1.c"], ("qfast",))
check("第 1 步 长键上长度只数一遍", out, "mode=qfast len=4096 sum=448428 scanned=4097")
out, _ = run("w1", ["w1.c"], ("qslow",))
check("第 1 步 长键上把 strlen 放进循环条件", out, "mode=qslow scanned=16785409")
expect("16785409 正好是 (4096+1) 的平方", 4097 * 4097 == 16785409)
t_fast, t_slow = best_ms("./build/w1", ["qfast"]), best_ms("./build/w1", ["qslow"])
expect(f"长键上平方的写法确实更慢（{t_fast} 比 {t_slow} 毫秒）", t_slow > t_fast * 2)

# ---- 第 2 步：存储类别、限定符与 volatile ----
out, _ = run("w2", ["w2.c", "w2tab.c", "dev.c"])
check("第 2 步 表挪进另一个源文件", out,
      "report#1 done words=200000 probes=1076156 " +
      " ".join(f"{k}={FREQ[k]}" for k in
               ("the", "of", "and", "to", "that", "pointer", "structure", "compiler")) +
      " p1=of p3=the p2_first=T same=1")
out, _ = run("w2", ["w2.c", "w2tab.c", "dev.c"], ("v",))
expect("局部静态变量让表头只打印一次", out.count("report#") == 1, out)
check("第 2 步 每十万个单词报告一次", out, "tick words=100000 probes=538854")
# 符号表直接显示链接属性：大写是外部链接，小写是内部链接
subprocess.run([*CC, "-O2", "-c", "-o", "build/w2tab.o", "w2tab.c"], check=True)
subprocess.run([*CC, "-O2", "-c", "-o", "build/w2main.o", "w2.c"], check=True)
syms = {}
for o in ("build/w2tab.o", "build/w2main.o"):
    syms[o] = {}
    for line in subprocess.run(["nm", o], capture_output=True, text=True, check=True).stdout.split("\n"):
        f = line.split()
        if len(f) >= 2:
            syms[o][f[-1]] = f[-2]
want_syms = [("build/w2tab.o", "wf_lookup", "T"), ("build/w2tab.o", "wf_probes", "T"),
             ("build/w2tab.o", "wf_count", "B"), ("build/w2tab.o", "wf_verbose", "B"),
             ("build/w2tab.o", "probes", "b"), ("build/w2tab.o", "ready", "b"), ("build/w2tab.o", "wf_len", "b"),
             ("build/w2main.o", "report", "t"), ("build/w2main.o", "shown.0", "b"),
             ("build/w2main.o", "wf_lookup", "U"), ("build/w2main.o", "wf_len", None)]
for obj, name, kind in want_syms:
    expect(f"{obj} 里符号 {name} 的链接属性是 {kind}", syms[obj].get(name) == kind,
           f"得到 {syms[obj].get(name)}")
# volatile 的那个轮询循环：加与不加，-O2 下编出来完全是两样东西
drop_nop = lambda d: [i for i in d if not i.startswith("nop")]   # 去掉对齐用的空操作
vol = drop_nop(disasm("devv", ["dev.c"])["dev_kick"])
nov = drop_nop(disasm("devn", ["dev.c"], ("-O2", "-DNOVOL"))["dev_kick"])
expect(f"加 volatile 编出 {len(vol)} 条指令，循环里每轮都去读一次",
       len(vol) == 8 and sum(i.startswith("mov") for i in vol) == 5
       and any(i.startswith("jne") for i in vol), " ".join(vol))
expect("加 volatile 时三条命令一条不少地写了出去",
       sum(i.startswith("movl   $0x") for i in vol) == 4, " ".join(vol))
expect(f"去掉 volatile 只剩 {len(nov)} 条指令：原地死循环，四次写全被删掉",
       nov == ["jmp    0 <dev_kick>"], " ".join(nov))

# ---- 第 3 步：表项打成结构体，柔性数组成员 ----
distinct = len(FREQ)
out, _ = run("w3", ["w3.c"], ("fam",))
check("第 3 步 键与表项一次分配", out,
      "mode=fam words=200000 distinct=22 probes=2084448 cmps=199978 "
      "allocs=22 asked=398 used=528 "
      "sizeof fam=12 off_key=10 sizeof split=24 sizeof summary=32 ptr=8")
out, _ = run("w3", ["w3.c"], ("split",))
check("第 3 步 键与表项分开两次分配", out,
      "mode=split distinct=22 allocs=44 asked=662 used=1056")
expect(f"不同的键确实有 {distinct} 个", distinct == 22)
expect("按值传参改不动调用者的结构体，否则 words 会是 400000 而不是 200000", "words=200000" in out)
expect("asked 的 398 字节正好是 22 个头部加各自的键",
       398 == sum(12 + len(k) + 1 for k in FREQ), sum(12 + len(k) + 1 for k in FREQ))
expect("分开分配时 asked 多出来的正是 22 个指针与填充",
       662 - 398 == sum(24 - 12 for _ in FREQ), 662 - 398)

# ---- 第 4 步：函数指针 ----
top5 = " ".join(f"{k}:{v}" for k, v in sorted(FREQ.items(), key=lambda kv: (-kv[1], kv[0]))[:5])
out, _ = run("w4", ["w4.c"], ("words",))
check("第 4 步 容器只认一组函数指针", out,
      "words=200000 generic distinct=22 probes=2084448 cmps=199978 top=" + top5)
out, _ = run("w4", ["w4.c"], ("direct",))
check("第 4 步 直接调用的对照版本结果逐项相同", out,
      "words=200000 direct distinct=22 probes=2084448 cmps=199978 top=" + top5)
lens = collections.Counter(len(w) for w in TEXT.decode().split())
out, _ = run("w4", ["w4.c"], ("lens",))
check("第 4 步 同一套容器装整数键", out,
      "lens distinct=9 top=" + " ".join(
          f"{k}:{v}" for k, v in sorted(lens.items(), key=lambda kv: (-kv[1], kv[0]))[:5]))
expect("单词长度确实只有 9 种", len(lens) == 9)
d = disasm("w4d", ["w4.c"])
ind = [i for i in d["map_slot"] if i.startswith("call   *")]
expect(f"通用版本留下 {len(ind)} 条间接调用，正好对应 ops 里的三个指针", len(ind) == 3, " ".join(ind))
expect("通用版本里找不到 FNV 的那个乘数，哈希没有被内联",
       not any("1000193" in i for i in d["map_slot"]))
expect("直接调用的版本没有间接调用，哈希被内联了进来",
       not any(i.startswith("call   *") for i in d["direct_slot"])
       and any("1000193" in i for i in d["direct_slot"]))
# 这三条间接调用在整个程序里值多少时间：两者都以读入为主，差别只有百分之几，
# 所以这里只断言一个很松的上界，正文里给的那个毫秒数要当作同一量级的估计看。
t_gen, t_dir = best_ms("./build/w4", ["words"]), best_ms("./build/w4", ["direct"])
expect(f"间接调用的代价远小于读入的代价（{t_gen} 比 {t_dir} 毫秒）", t_gen < t_dir * 1.5)

# ---- 第 5 步：命令行参数 ----
out, _ = run("w5", ["w5.c"], ("-n", "3"))
check("第 5 步 取前三名", out, "words=200000 distinct=22 the 29723 of 17604 and 17573")
out2, _ = run("w5", ["w5.c"], ("-vn3",), stderr=True)
check("第 5 步 -vn3 与 -v -n 3 等价", out2, "argc=2 optind=2 n=3 m=1 l=0 rest=0")
out3, _ = run("w5", ["w5.c"], ("-vn3",))
expect("两种写法给出同样的报告", out3 == out, out3)
out, _ = run("w5", ["w5.c"], ("-l", "-n", "3"))
check("第 5 步 改用整数键统计单词长度", out, "distinct=9 3 53086 2 52936 8 23741")
out, _ = run("w5", ["w5.c"], ("the", "of", "zzz"))
check("第 5 步 选项之后的普通参数当成要查的词", out, "the=29723 of=17604 zzz=0")
out, code = run("w5", ["w5.c"], ("-z",), stderr=True)
expect("不认识的选项让 getopt 报错，程序以非零状态退出", code == 2 and "invalid option" in out, out)
out, _ = run("w5", ["w5.c"], ("-m", "7", "-n", "3"))
check("第 5 步 只统计长单词", out, "distinct=9 compiler 5962 language 5931 function 5927")

# ---- 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中 ----
srcs = [open(f, encoding="utf-8").read() for f in sorted(glob.glob("*.c") + glob.glob("*.h"))]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for lang, blk in re.findall(r"```(c|asm|text)\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if lang != "c" or "\n" not in blk:
            continue
        if not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
        if blk.count("{") != blk.count("}"):
            ok = False
            print("FAIL", md, "里的代码花括号不配平，多半截断了：", blk.split("\n")[0])
print("代码一致性检查完成，编译器为",
      subprocess.run(["cc", "--version"], capture_output=True, text=True).stdout.split("\n")[0])
sys.exit(0 if ok else 1)
