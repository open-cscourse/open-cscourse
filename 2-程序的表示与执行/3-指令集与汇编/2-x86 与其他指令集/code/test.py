"""编译并测试各步：python3 test.py

正文和幻灯片里的每一个数字都在这里钉死。prog.c 与 fp.c 的统计数字取自实地编译的产物，
所以它们随编译器版本而变；本小节记下的那一组由脚本末尾打印的那个编译器版本生成，
换一个版本以后对不上时应当重新测量并同时改掉正文，不要调整测试去迁就旧数字。
"""
import glob, os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror"]
ok = True


def build(step):
    subprocess.run([*CC, "-O2", "-o", step, f"{step}.c", "main.c"], check=True)
    return f"./{step}"


def run(step, args):
    """跑一步，返回它打印的全部内容。解不出长度时返回码非零，这里照样把输出取回来。"""
    return subprocess.run([build(step), *args], capture_output=True, text=True).stdout.strip()


def check(step, args, want, absent=""):
    global ok
    got = run(step, args).split()
    good = all(w in got for w in want.split()) and not any(w in got for w in absent.split())
    ok = ok and good
    print(("PASS" if good else "FAIL"), step, *args, "" if good else "得到 " + " ".join(got))


def obj(name, src, flags):
    """编译出一个目标文件，再把它的 .text 段单独取出来交给解码器扫。"""
    subprocess.run([*CC, "-O2", *flags, "-c", "-o", f"{name}.o", src], check=True)
    subprocess.run(["objcopy", "-O", "binary", "--only-section=.text",
                    f"{name}.o", f"{name}.text"], check=True)
    return name


def objdump_lens(name, *flags):
    """用 objdump 数出每条指令的起始偏移与字节数，作为解码器的参照答案。"""
    out = subprocess.run(["objdump", "-d", "--insn-width=16", *flags, f"{name}.o"],
                         capture_output=True, text=True, check=True).stdout
    return [(int(m.group(1), 16), len(m.group(2).split()))
            for m in re.finditer(r"^\s+([0-9a-f]+):\t([0-9a-f ]+?)\t", out, re.M)]


def decoded_lens(step, name, args=()):
    at, res = 0, []
    for m in re.finditer(r"#\d+ len=(\d+)", run(step, ["v", *args, f"file={name}.text"])):
        res.append((at, int(m.group(1))))
        at += int(m.group(1))
    return res


def same_as_objdump(step, name, args=()):
    global ok
    want, got = objdump_lens(name), decoded_lens(step, name, args)
    good = want == got
    ok = ok and good
    first = next((f"首个分歧在偏移 {hex(a[0])}：objdump {a[1]} 字节，解码器 {b[1]} 字节"
                  for a, b in zip(want, got) if a != b), "条数不同")
    print(("PASS" if good else "FAIL"), f"{name} 的 {len(want)} 条指令与 objdump 逐条一致",
          "" if good else first)


def fnsize(name, fn):
    """取出目标文件里某个函数占的字节数。"""
    out = subprocess.run(["nm", "--print-size", f"{name}.o"],
                         capture_output=True, text=True, check=True).stdout
    return int(re.search(rf"^\S+ (\S+) T {fn}$", out, re.M).group(1), 16)


# 第 0 步：只认前缀、操作码与立即数三段
check("s0", ["v", "c3"], "#0 len=1 opc=1 imm=0")                  # ret 只有一个操作码字节
check("s0", ["v", "b82a000000"], "#0 len=5 opc=1 imm=4")          # mov $0x2a,%eax
check("s0", ["v", "6a05", "eb10", "e900000000"],
      "#0 len=2 #1 len=2 #2 len=5 n=3 bytes=9")                   # push、jmp 短、jmp 长
# 48 是 REX 前缀，而第 0 步还把 40 到 4f 当成 64 位模式下作废的那 16 个编码
check("s0", ["v", "4889e5"], "stopped=这个编码不是 at=0 byte=48", absent="#0")
check("s0", ["v", "8b4510"], "stopped=这条指令要读 ModRM，第 at=0 byte=8b", absent="#0")

# 第 1 步：加上 ModRM 与 SIB，位移的宽度由它们决定
check("s1", ["v", "8b4510"], "#0 len=3 modrm=1 sib=0 disp=1")     # mov 0x10(%rbp),%eax
check("s1", ["v", "8b0488"], "#0 len=3 modrm=1 sib=1 disp=0")     # mov (%rax,%rcx,4),%eax
check("s1", ["v", "8b84880000ffff"], "#0 len=7 modrm=1 sib=1 disp=4")
check("s1", ["v", "8b05deadbeef"], "#0 len=6 modrm=1 sib=0 disp=4")   # 位移 4 字节的那一格
check("s1", ["v", "488b05deadbeef"], "stopped=这个编码不是 at=0 byte=48", absent="#0")

# 第 2 步：加上 REX 前缀，同一条 mov 带 REX 是 3 字节，不带是 2 字节
check("s2", ["v", "4889e5", "89e5"], "#0 len=3 rex=1 #1 len=2 rex=0 n=2 bytes=5")
# W 位把立即数从 4 字节变成 8 字节的只有 b8 到 bf 这一族，c7 那一族仍然是 4 字节
check("s2", ["v", "48c7c02a000000"], "#0 len=7 rex=1 imm=4")
check("s2", ["v", "48b82a00000000000000"], "#0 len=10 rex=1 imm=8")
check("s2", ["v", "488b0511223344"], "#0 len=7 rex=1 modrm=1 disp=4")   # RIP 相对寻址
check("s2", ["v", "488d0cb7", "8d0cb7"], "#0 len=4 #1 len=3 n=2 bytes=7")   # lea 的两种宽度

# 第 3 步：扫一段真实的编译产物。整数程序 prog.c 由 115 条指令、305 字节组成，
# 另有 23 条多字节 nop 共 154 字节是编译器填进来对齐函数入口的。
obj("prog", "prog.c", [])
check("s3", ["file=prog.text"],
      "n=138 bytes=459 real=115 pad=23 padbytes=154 avg=2.65 decide=2.38 "
      "L1=15 L2=33 L3=49 L4=14 L5=3 L6=1 "
      "pfx=0 rex=58 esc=11 modrm=83 sib=7 disp=2 imm=23")
same_as_objdump("s3", "prog")

# 第 4 步：同一个浮点程序编译两次，一次走 x87 的栈，一次走 SSE 的寄存器
obj("fp387", "fp.c", ["-mfpmath=387"])
obj("fpsse", "fp.c", [])
check("s4", ["file=fp387.text"],
      "n=41 bytes=151 real=38 avg=3.29 sib=17 disp=16 "
      "x87=21 x87bytes=60 sse=7 ssebytes=42 other=10")
check("s4", ["file=fpsse.text"],
      "n=25 bytes=89 real=21 avg=3.24 sib=1 disp=1 "
      "x87=0 x87bytes=0 sse=11 ssebytes=45 other=10")
same_as_objdump("s4", "fp387")
same_as_objdump("s4", "fpsse")

# AVX 把前缀与转义字节压进 VEX，c5 与 c4 这两个编码因此换了用途，解码器就在这里停下
obj("fpavx", "fp.c", ["-mavx"])
check("s4", ["v", "f20f58c1"], "#0 len=4 pfx=1 opc=2 modrm=1")          # addsd %xmm1,%xmm0
check("s4", ["v", "c5fb58d9"], "stopped=这个编码不是 at=0 byte=c5", absent="#0")
check("s4", ["file=fpavx.text"], "stopped=这个编码不是 byte=c5", absent="real=")
# 三操作数的 vaddsd 与两操作数的 addsd 一样长，省下的是那条保命用的 movapd
print(("PASS" if (fnsize("fpsse", "mix"), fnsize("fpavx", "mix")) == (25, 21) else "FAIL"),
      f"mix 在 SSE 下 {fnsize('fpsse', 'mix')} 字节，在 AVX 下 {fnsize('fpavx', 'mix')} 字节")
ok = ok and (fnsize("fpsse", "mix"), fnsize("fpavx", "mix")) == (25, 21)

# 同一个 prog.c 编译成 32 位代码：没有 REX，却要多花 84 条指令与 245 字节
obj("prog32", "prog.c", ["-m32"])
check("s4", ["m32", "file=prog32.text"],
      "n=206 bytes=562 real=199 pad=7 padbytes=12 avg=2.76 decide=2.08 "
      "L1=46 L2=74 L3=29 L4=29 L5=3 L6=1 L7=4 L8=13 "
      "pfx=14 rex=0 esc=12 modrm=134 sib=55 disp=50 imm=29")
same_as_objdump("s4", "prog32", ["m32"])

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成，编译器为",
      subprocess.run(["cc", "--version"], capture_output=True, text=True).stdout.split("\n")[0])
sys.exit(0 if ok else 1)
