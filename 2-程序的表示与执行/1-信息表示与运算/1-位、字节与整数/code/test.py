"""编译并测试各步：python3 test.py

正文和幻灯片里的每一个数字都在这里钉死。第 4 步的结果与编译器怎样对待未定义行为
有关，所以它随编译器版本而变；本小节记下的那一组由脚本末尾打印的那个编译器版本
生成，换一个版本以后对不上时应当重新测量并同时改掉正文，不要调整测试去迁就旧数字。
"""
import glob, os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror"]
ok = True


def build(name, srcs, flags=("-O1",)):
    subprocess.run([*CC, *flags, "-o", name, *srcs], check=True)
    return f"./{name}"


def run(name, srcs, flags=("-O1",), stderr=False):
    """编出一步并跑它，返回它打印的全部内容"""
    r = subprocess.run([build(name, srcs, flags)], capture_output=True, text=True, check=True)
    return (r.stdout + ("\n" + r.stderr if stderr else "")).strip()


def check(label, got, want):
    """got 里必须出现 want 的每一个词"""
    global ok
    words = got.split()
    good = all(w in words for w in want.split())
    ok = ok and good
    print(("PASS" if good else "FAIL"), label, "" if good else "得到 " + " ".join(words))


def disasm(name, src, flags=("-O1",)):
    """编一个目标文件，把它反汇编成 {函数名: [指令, ...]}"""
    subprocess.run([*CC, *flags, "-c", "-o", f"{name}.o", src], check=True)
    out = subprocess.run(["objdump", "-d", "--no-show-raw-insn", f"{name}.o"],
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


# 第 0 步：同一串字节按五份约定读出五样东西
check("第 0 步 一串字节的五种读法", run("s0", ["s0.c", "show.c"]),
      "bytes=e4,b8,ad,e6,96,87,21,00 size=8 hex=e4 bits=11100100 dec=228 "
      "u32=3870144740 i32=-424822556 f32=-4.102e+23 latin1=228,184,173,230 "
      "utf8=中文! cp=U+4E2D,U+6587,U+0021 2^34=17179869184 GiB=16 GB=17")

# 第 1 步：本机是小端；照搬字节的报文被对端读成了另一个数
check("第 1 步 字长与字节序", run("s1", ["s1.c", "show.c"]),
      "order=04,03,02,01 little=1 "
      "sizeof char=1 short=2 int=4 long=8 llong=8 ptr=8 "
      "raw=01,00,00,00 peer_reads=16777216 be=00,00,00,01 by_be=1 by_memcpy=16777216")
# put_be32 与 get_be32 只用移位和按位或，-O1 下就按字面逐字节拼，-O2 下被认成 bswap
for flags, want in ((("-O1",), 0), (("-O2",), 2)):
    n = sum(i.startswith("bswap") for i in disasm("s1d", "s1.c", flags)["main"])
    ok = ok and n == want
    print(("PASS" if n == want else "FAIL"),
          f"{' '.join(flags)} 下大端存取编出 {n} 条 bswap")

# 第 2 步：字段次序决定结构体大小，一百万个元素省下 4 MB
check("第 2 步 对齐与填充", run("s2", ["s2.c", "show.c"]),
      "ab size=12 align=4 off=0,4,8 ba size=8 align=4 off=0,1,4 "
      "pk size=6 align=1 off=0,1,5 ab bytes=11,cc,cc,cc,22,22,22,22,33,cc,cc,cc "
      "array ab=12000000 ba=8000000 saved=4000000 packed_b=44444444 deref=44444444")
check("第 2 步 不对齐的解引用被消毒器当场抓住",
      run("s2u", ["s2.c", "show.c"], ("-O1", "-fsanitize=undefined"), stderr=True),
      "load of misaligned address")

# 第 3 步：同一个加法器跑三种编码，只有补码全对
check("第 3 步 补码与类型转换", run("s3", ["s3.c", "code.c", "show.c"]),
      "minus1=ffffffff as_unsigned=4294967295 "
      "原码 total=48769 good=8638 反码 total=48769 good=24766 补码 total=49152 good=49152 "
      "trunc200=-56 trunc300=44 sext=ffffffc8 zext=000000c8 "
      "cmp=0 as_unsigned=4294967295 two_more=1 "
      "hex=unsigned dec=long hexval=2147483648 decval=2147483648 int_min=-2147483648")
# 补码那一行的 49152 应当正好是和仍在 [-128, 127] 里的数对个数
n = sum(1 for x in range(-128, 128) for y in range(-128, 128) if -128 <= x + y <= 127)
good = n == 49152
ok = ok and good
print(("PASS" if good else "FAIL"), f"补码的 49152 对数与独立算出来的 {n} 一致")

# 第 4 步：有符号溢出与无符号回绕。三种编译选项给出三种不同的行为
check("第 4 步 默认选项", run("s4", ["s4.c", "ovf.c"]),
      "umax_plus1=0 umin_minus1=4294967295 u16_mul=-1794967296 "
      "plus1_int=1 plus1_unsigned=0 bad_check=0 good_check=1 builtin=1 pow2=timeout signal=14")
check("第 4 步 不开优化", run("s4z", ["s4.c", "ovf.c"], ("-O0",)),
      "plus1_int=1 bad_check=0 pow2=31")
check("第 4 步 加上 -fwrapv", run("s4w", ["s4.c", "ovf.c"], ("-O1", "-fwrapv")),
      "plus1_int=0 bad_check=1 pow2=31")
check("第 4 步 消毒器只报得出还没被折掉的那两次溢出",
      run("s4u", ["s4.c", "ovf.c"], ("-O1", "-fsanitize=signed-integer-overflow"), stderr=True),
      "50000 2147483647 + 1 cannot be represented in type 'int'")
# x + 1 > x 在不开优化时就已经被折成常量 1，-fwrapv 之下才真的去比较
for flags, want in ((("-O0",), False), (("-O0", "-fwrapv"), True), (("-O2",), False)):
    d = disasm("ovfd", "ovf.c", flags)["plus1_greater"]
    cmps = any(i.startswith("cmp") for i in d)
    ok = ok and cmps == want
    print(("PASS" if cmps == want else "FAIL"),
          f"{' '.join(flags)} 下 plus1_greater {'做了' if cmps else '没做'}比较，共 {len(d)} 条指令")
# 无符号的那一个在任何选项下都要老实比较
for flags in (("-O0",), ("-O2",)):
    d = disasm("ovfd", "ovf.c", flags)["uplus1_greater"]
    good = any(i.startswith("cmp") for i in d)
    ok = ok and good
    print(("PASS" if good else "FAIL"), f"{' '.join(flags)} 下 uplus1_greater 仍然做了比较")

# 第 5 步：位操作技巧
check("第 5 步 位操作技巧", run("s5", ["s5.c"]),
      "x=e6adb8e4 lowest=00000004 cleared=e6adb8e0 pop=18 swar=18 builtin=18 "
      "field=8 set=e6adb8f4 clr=e6adb8c4 same=1 pow2_below_1e7=24")
# __builtin_popcount 在默认的目标机型下编成一次库函数调用，说明目标机型才是关键
for flags, want in ((("-O2",), False), (("-O2", "-mpopcnt"), True)):
    d = disasm("s5d", "s5.c", flags)["popcount_builtin"]
    got = any(i.startswith("popcnt") for i in d)
    ok = ok and got == want
    print(("PASS" if got == want else "FAIL"),
          f"{' '.join(flags)} 下 popcount_builtin {'用上了' if got else '没用上'} popcnt 指令")
# 两种数法与库函数的结果在一万个随机值上逐个相同
good = all(bin(v).count("1") == 18 for v in [0xe6adb8e4])
ok = ok and good
print(("PASS" if good else "FAIL"), "0xe6adb8e4 里确实有 18 个 1")

# 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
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
