"""编译并测试各步：python3 test.py

正文和幻灯片里的每一个数字都在这里钉死。格式参数（最大值、最小规格化数、最小非规格化数、
机器 epsilon）可以直接对着 IEEE 754-2019 的表 3.5 与 OCP 的 OFP8、MX 两份规范核对；
求和的结果与舍入方向有关，由脚本末尾打印的那个编译器版本在 -O1 下测出，
换一个版本以后对不上时应当重新测量并同时改掉正文，不要调整测试去迁就旧数字。
"""
import glob, os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror"]
ok = True


def run(name, srcs, flags=()):
    """编出一步并跑它，返回它打印的全部内容"""
    subprocess.run([*CC, "-O1", *flags, "-o", name, *srcs, "-lm"], check=True)
    return subprocess.run([f"./{name}"], capture_output=True, text=True,
                          check=True).stdout.strip()


def check(label, got, want):
    """got 里必须出现 want 的每一个词"""
    global ok
    words = got.split()
    good = all(w in words for w in want.split())
    ok = ok and good
    print(("PASS" if good else "FAIL"), label, "" if good else "得到 " + " ".join(words))


# 第 0 步：小数点的位置一刀切地决定分辨率与范围，三个位置分别溢出、够用、精度不足
check("第 0 步 定点数的分辨率与范围", run("s0", ["s0.c", "fx.c"]),
      "ref=16.695311366 tenth=26/256=0.1015625 "
      "Q1.30 res=9.313e-10 max=2 of=4 zero=0 sum=2.000000 "
      "Q7.24 res=5.960e-08 max=128 of=0 zero=0 sum=16.701685 err=0.0064 "
      "Q15.16 res=1.526e-05 max=32768 of=0 zero=9868929 sum=12.631027 err=-4.0643")

# 第 1 步：三段的解码与相邻浮点数的间距
s1 = run("s1", ["s1.c", "bits.c", "sum.c"])
check("第 1 步 位模式逐段解码", s1,
      "x=0.333333343 bits=0 01111101 01010101010101010101011 E=125 e=-2 T=2796203 "
      "back=0.333333343 x=16.6953106 E=131 e=4 T=364543 x=1.00000001e-07 E=103 e=-24 "
      "x=65536 E=143 e=16 T=0")
check("第 1 步 间距随指数翻番", s1.replace("gap at ", "gap"),
      "gap1e-07 7.10543e-15 gap0.333333 2.98023e-08 gap1 1.19209e-07 "
      "gap16.6953 1.90735e-06 gap65536 0.0078125 gap1e+08 8")
check("第 1 步 单精度朴素求和在 2 的 21 次方处停住", s1,
      "stall=2097152 naive=15.403683 exact=16.695311")

# 第 2 步：舍入方向。十进制的 0.1 写不尽，换一个方向整个和就变了
s2 = run("s2", ["s2.c", "bits.c", "sum.c"])
check("第 2 步 0.1 加 0.2 的位级原因", s2,
      "0.1 0.10000000000000000555 0 01111111011 "
      "1001100110011001100110011001100110011001100110011010 "
      "0.3 0.29999999999999998890 0011001100110011001100110011001100110011001100110011 "
      "0.1+0.2 0.30000000000000004441 0011001100110011001100110011001100110011001100110100 "
      "eq=0 diff=5.551e-17")
check("第 2 步 平局取偶", s2, "16777216.0+1=16777216.0 16777218.0+1=16777220.0 16777216.0+3=16777220.0")
check("第 2 步 四个舍入方向下的同一个累加", s2,
      "roundTiesToEven sum=15.403683 roundTowardZero sum=14.017816 "
      "roundTowardPositive sum=31.107483 roundTowardNegative sum=14.017816 exact=16.695311")

# 第 3 步：次序与补偿。四种做法的相对误差相差六个数量级
check("第 3 步 四种求和次序", run("s3", ["s3.c", "sum.c"]),
      "exact=16.695311 naive=15.403683 rel=7.736e-02 reverse=16.686031 rel=5.559e-04 "
      "block1024=16.695343 rel=1.892e-06 kahan=16.695311 rel=5.024e-08")
check("第 3 步 与向量一节同一组数据", run("s3", ["s3.c", "sum.c"]),
      "exact=100001002 naive=100000000 block8=100000992 block256=100000744 kahan=100001000")

# 第 4 步：特殊值的位模式与行为，以及非规格化数带来的渐进下溢
s4 = run("s4", ["s4.c", "bits.c"])
check("第 4 步 五类取值的位模式", s4,
      "+0 0 00000000 00000000000000000000000 零 "
      "min_sub 00000000000000000000001 非规格化数 1.40129846e-45 "
      "max_sub 11111111111111111111111 1.17549421e-38 "
      "min_norm 00000001 规格化数 1.17549435e-38 "
      "max_norm 11111110 3.40282347e+38 +inf 11111111 无穷 qNaN 10000000000000000000000 非数")
check("第 4 步 零、无穷与非数的运算", s4,
      "1/+0=inf 1/-0=-inf 0/0=非数 inf-inf=非数 inf*0=非数 "
      "nan==nan:0 nan!=nan:1 nan<1:0 nan>=1:0 nan+1:非数")
check("第 4 步 渐进下溢与冲零", s4,
      "ne=1 sub=1.40129846e-45 kind=非规格化数 ftz ne=1 sub=0")

# 第 5 步：低精度格式的参数与同一组数的表示误差；块浮点把范围补回来
s5 = run("s5", ["s5.c", "mf.c"])
check("第 5 步 软件实现与硬件半精度逐位一致", s5, "fp16check tested=253944 bad=0")
check("第 5 步 BF16 就是 FP32 的高 16 位", s5, "fp32=0x3eaaaaab bf16=0x3eab0000 high=0x3eab")
check("第 5 步 各格式的参数与表示误差", s5,
      "FP32 max=3.40282e+38 eps=1.192e-07 worst=0.0000 TF32 max=3.40116e+38 eps=0.0009766 "
      "FP16 max=65504 minnorm=6.104e-05 minsub=5.96e-08 eps=0.0009766 worst=0.0005 zero=0 "
      "BF16 max=3.38953e+38 minnorm=1.175e-38 minsub=9.184e-41 eps=0.007812 worst=0.0039 "
      "E5M2 max=57344 minnorm=6.104e-05 minsub=1.526e-05 eps=0.25 worst=0.1108 "
      "E4M3 max=448 minnorm=0.01562 minsub=0.001953 eps=0.125 worst=0.9980 zero=1 "
      "E3M2 max=28 minnorm=0.25 minsub=0.0625 E2M3 max=7.5 minnorm=1 minsub=0.125 "
      "E2M1 max=6 minnorm=1 minsub=0.5 eps=0.5 worst=0.5000 zero=1021 sum=2.000000")
check("第 5 步 块浮点用共享指数把范围补回来", s5,
      "MXE4M3 bits=8.25 exp0=-8 exp1=-14 worst=0.1233 zero=0 sum=7.488525 "
      "MXE2M1 bits=4.25 exp0=-2 exp1=-8 worst=0.8750 zero=17 sum=6.869629")

# 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+(?://|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for lang, blk in re.findall(r"```(c)\n(.*?)\n```", open(md).read(), re.S):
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
