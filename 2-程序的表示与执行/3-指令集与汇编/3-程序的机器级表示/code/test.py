"""编译并测试各步：python3 test.py

正文和幻灯片里的每一个数字都在这里钉死。指令条数是用单步计数器实地数出来的，
所以它们随编译器版本而变；本小节记下的那一组由脚本末尾打印的那个编译器版本生成，
换一个版本以后对不上时应当重新测量并同时改掉正文，不要调整测试去迁就旧数字。
"""
import glob, os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror"]
ok = True


def build(name, srcs, flags=()):
    subprocess.run([*CC, "-O1", *flags, "-o", name, *srcs], check=True)
    return f"./{name}"


def run(name, srcs, flags=()):
    """编出一步并跑它，返回它打印的全部内容"""
    return subprocess.run([build(name, srcs, flags)], capture_output=True,
                          text=True, check=True).stdout.strip()


def check(label, got, want):
    """got 里必须出现 want 的每一个词"""
    global ok
    words = got.split()
    good = all(w in words for w in want.split())
    ok = ok and good
    print(("PASS" if good else "FAIL"), label, "" if good else "得到 " + " ".join(words))


def disasm(name, src, flags=()):
    """编一个目标文件，把它反汇编成 {函数名: [(偏移, 指令), ...]}"""
    subprocess.run([*CC, "-O1", *flags, "-c", "-o", f"{name}.o", src], check=True)
    out = subprocess.run(["objdump", "-d", "--no-show-raw-insn", f"{name}.o"],
                         capture_output=True, text=True, check=True).stdout
    fns, cur = {}, None
    for line in out.split("\n"):
        m = re.match(r"^[0-9a-f]+ <(\S+)>:", line)
        if m:
            cur = fns.setdefault(m.group(1), [])
        elif cur is not None:
            m = re.match(r"^\s+([0-9a-f]+):\t(.*?)\s*(?:#.*)?$", line)
            if m:
                cur.append((int(m.group(1), 16), m.group(2)))
    return fns


# 第 0 步：数组下标变成地址算式，内层循环六条指令跑 32 次
check("第 0 步 二维数组的地址算式与逐条指令的执行次数",
      run("s0", ["s0.c", "nn.c", "trace.c"]),
      "sizeof_w1=128 sizeof_row=32 off23=19 h=156,0,260,30 y=135,2 "
      "layer1_insns=248 +32:32 +36:32 +41:32 +43:32 +47:32 +51:32 +53:4 +86:1")

# 第 1 步：连续标号的 switch 与七个连着的 if 编出同样的代码，稀疏标号只能逐个比较
s1 = run("s1", ["s1.c", "act.c", "nn.c", "trace.c"])
check("第 1 步 三种写法的指令条数", s1,
      "kind=0 switch=9 chain=9 sparse=14 kind=1 switch=11 chain=11 sparse=9 "
      "kind=2 switch=14 chain=14 sparse=17 kind=3 switch=11 chain=11 sparse=6 "
      "kind=4 switch=13 chain=13 sparse=18 kind=5 switch=10 chain=10 sparse=8 "
      "kind=6 switch=10 chain=10 sparse=12 same=1 same=1 same=1 same=1")
check("第 1 步 跳转表的调度段与循环的回跳分支", s1,
      "relu_profile: +0 +3 +5 +7 +14 +18 +21 +26 +28 +33 +36 "
      "layer1_insns=248 inner_jne=32 outer_jne=4 cmovs=4")

act = disasm("act", "act.c")
# 跳转的目标写着各自的函数名，比较之前把跳转指令的操作数去掉
norm = lambda ins: [re.sub(r"^(j\w+)\s+.*", r"\1", i) for _, i in ins]
a, c = norm(act["activate"]), norm(act["activate_chain"])
same = a[:7] == c[:7] and sorted(a) == sorted(c)
ok = ok and same
print(("PASS" if same else "FAIL"),
      f"switch 与七个连着的 if 编出同样的 {len(a)} 条指令，调度段也逐条相同")
# 跳转表是七个四字节的相对偏移，放在 .rodata 里，由七条重定位填上
rel = subprocess.run(["objdump", "-r", "-j", ".rodata", "act.o"],
                     capture_output=True, text=True, check=True).stdout
n = len(re.findall(r"R_X86_64_PC32\s+\.text", rel))
ok = ok and n == 14
print(("PASS" if n == 14 else "FAIL"), f"两张跳转表共 {n} 个四字节的相对偏移表项")

# 第 2 步：指针数组少三条指令，却每行多一次访存；行长到运行时才知道就要多两个寄存器
check("第 2 步 三种数组写法", run("s2", ["s2.c", "arr.c", "nn.c", "trace.c"]),
      "same=1 h=156,0,260,30 insns array=248 ptr=245 vla=264 "
      "bytes w1=128 wp=32 wp_and_rows=160 swapped=156,164,0,30")
arr = disasm("arr", "arr.c")
got = [ins for _, ins in arr["layer1p"]]
good = "mov    (%r10,%r9,2),%rdi" in got and not any("add    $0x20" in i for i in got)
ok = ok and good
print(("PASS" if good else "FAIL"), "指针数组那一版从内存里取行首地址，不再有加 32 的那条加法")
good = any(i.startswith("push") for _, i in arr["layer1v"])
ok = ok and good
print(("PASS" if good else "FAIL"), "行长到运行时才知道的那一版要借用被调用者保存寄存器")

# 第 3 步：手写汇编按规范传九个参数、按规范返回三种大小的结构体
check("第 3 步 参数与返回值", run("s3", ["s3.c", "abi.S", "nn.c", "trace.c"]),
      "nine=1,2,3,4,5,6,7,8,9 pair=42,44 quad=42,44,78,80 big=42,44,78,80,114,116 "
      "sizes pair=8 quad=16 big=24 forward_insns=18")
s3 = disasm("s3", "s3.c")
got = [ins for _, ins in s3["nine"]]
good = all(f"mov    {o}(%rsp),%eax" in got for o in ("0x8", "0x10", "0x18"))
ok = ok and good
print(("PASS" if good else "FAIL"), "第七到第九个参数由被调用者从返回地址上方的栈上取")

# 第 4 步：不还寄存器的被调用者让调用者的值凭空消失
check("第 4 步 寄存器保存的双向合同",
      run("s4", ["s4.c", "save.c", "save.S", "nn.c", "trace.c"]),
      "mark=0x1234567812345678 polite=0x1234567812345678 rude=0 polite_same=1 "
      "h=156,0,260,30 insns=19 insns=9 signaled=1 signal=11")
save = disasm("save", "save.c")
pushed = [i.split()[1] for _, i in save["layer1_act"] if i.startswith("push")]
good = sorted(pushed) == sorted(["%r15", "%r14", "%r13", "%r12", "%rbp", "%rbx"])
ok = ok and good
print(("PASS" if good else "FAIL"), "layer1_act 把六个被调用者保存寄存器全用上了")
good = any(i == "sub    $0x8,%rsp" for _, i in save["layer1_act"])
ok = ok and good
print(("PASS" if good else "FAIL"), "序言里那 8 个字节只为把栈凑成 16 字节对齐")

# 第 5 步：一层栈帧 16 字节，帧指针让尾调用那一版的栈帧翻倍
check("第 5 步 栈帧的大小", run("s5", ["s5.c", "rec.c", "nn.c", "trace.c"]),
      "down frame=16 frame8=16 up frame=16 frame8=16 same=1 v12=387 leaf=332 "
      "stack_limit=8388608 max_depth=524288 forward_insns=18")
check("第 5 步 带帧指针重编一次",
      run("s5f", ["s5.c", "rec.c", "nn.c", "trace.c"], ["-fno-omit-frame-pointer"]),
      "down frame=16 up frame=32 forward_insns=22")
rec = disasm("rec", "rec.c")
good = (any("-0x28(%rsp" in i for _, i in rec["leaf_pick"])
        and not any("%rsp" in i and i.startswith(("sub", "add")) for _, i in rec["leaf_pick"]))
ok = ok and good
print(("PASS" if good else "FAIL"), "叶子函数把局部数组放进红区，一条栈指针调整也没有")
norz = disasm("recnorz", "rec.c", ["-mno-red-zone"])
good = any(i == "sub    $0x28,%rsp" for _, i in norz["leaf_pick"])
ok = ok and good
print(("PASS" if good else "FAIL"), "禁掉红区以后同一个叶子函数要自己腾出 40 个字节")

# 第 6 步：尾调用把递归变成跳转，栈就不长了
check("第 6 步 没有尾调用优化", run("s6", ["s6.c", "rec.c", "nn.c", "trace.c"]),
      "up_frame=16 down_frame=16 insns8 up=86 down=78 v=333 same=1 million up=0 down=0")
check("第 6 步 开了尾调用优化",
      run("s6t", ["s6.c", "rec.c", "nn.c", "trace.c"], ["-foptimize-sibling-calls"]),
      "up_frame=0 down_frame=16 insns8 up=49 down=70 v=333 same=1 million up=1 down=0")
sib = disasm("recsib", "rec.c", ["-foptimize-sibling-calls"])
good = not any(i.startswith("call") and "<" not in i for _, i in sib["deep_up"])
ok = ok and good
print(("PASS" if good else "FAIL"), "开了优化以后 deep_up 里的自我递归不再是 call")

# 第 7 步：手写汇编与 C 逐位相同，指令少 43%；破坏列表写不写决定 %rbx 保不保得住
check("第 7 步 手写汇编与内联汇编",
      run("s7", ["s7.c", "kernel.S", "save.S", "nn.c", "trace.c"]),
      "same=1 h=156,0,260,30 insns c=248 asm=142 q8mul_ok=1 q8mul=128 "
      "declared=0x1234567812345678 undeclared=0")
s7 = disasm("s7d", "s7.c")
good = (any(i == "push   %rbx" for _, i in s7["asm_declared"])
        and not any(i.startswith("push") for _, i in s7["asm_undeclared"]))
ok = ok and good
print(("PASS" if good else "FAIL"), "写了破坏列表，编译器就替调用者把 %rbx 存起来")

# 第 8 步：帧指针链走出来的调用栈
check("第 8 步 栈回溯",
      run("s8", ["s8.c", "rec.c", "nn.c", "trace.c"], ["-fno-omit-frame-pointer"]),
      "n=5: bcell bdeep bdeep bdeep main n=4: bcell bdeep bdeep main "
      "n=3: bcell bdeep main v=281 ref=281")
check("第 8 步 省掉帧指针以后同一段代码走不动",
      run("s8n", ["s8.c", "rec.c", "nn.c", "trace.c"]), "n=0: n=0: n=0: v=281 ref=281")

# 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h") + glob.glob("*.S")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+(?://|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for lang, blk in re.findall(r"```(c|asm)\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
        # 截断的片段也能逐字对上，所以再查一遍花括号是否配平
        if lang == "c" and blk.count("{") != blk.count("}"):
            ok = False
            print("FAIL", md, "里的代码花括号不配平，多半截断了：", blk.split("\n")[0])
print("代码一致性检查完成，编译器为",
      subprocess.run(["cc", "--version"], capture_output=True, text=True).stdout.split("\n")[0])
sys.exit(0 if ok else 1)
