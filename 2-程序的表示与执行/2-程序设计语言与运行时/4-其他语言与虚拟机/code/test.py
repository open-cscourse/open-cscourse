"""编译并测试本小节的全部代码：python3 test.py

四个版本的栈式虚拟机（vm0 到 vm3）、三个 C++ 例子和三个 Go 例子都在这里跑一遍，
正文和幻灯片里引用的每一个数都钉死在下面。需要 cc、g++、objdump、size 和 go。
"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
ok = True


def note(good, what, detail=""):
    global ok
    if not good:
        ok = False
    print(("PASS" if good else "FAIL"), what, detail if not good else "")


def sh(cmd):
    return subprocess.run(cmd, capture_output=True, text=True, check=True).stdout


def cc(step, extra=()):
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2",
                    "-o", step, step + ".c", *extra], check=True)


def gxx(src, out, extra=()):
    subprocess.run(["g++", "-std=c++20", "-Wall", "-Wextra", "-O2", *extra,
                    "-o", out, src], check=True)


def want(got, expect, what):
    miss = [w for w in expect.split() if w not in got.split()]
    note(not miss, what, f"缺 {miss}，实得 {got.strip()}")


# ---- 第 0 到 3 步：那台栈式虚拟机 ----
for step in ("vm0", "vm1", "vm2", "vm3"):
    cc(step)

want(sh(["./vm0"]), "local0=-18 local1=-1 ins=13 reads=40 writes=32", "vm0 手写的表达式")

want(sh(["./vm1", "20"]),
     "fib=6765 calls=21891 ins=251747 reads=897524 writes=788070 depth=103", "vm1 递归")
want(sh(["./vm1", "1"]), "fib=1 calls=1 ins=12 depth=7", "vm1 一层调用的帧")
want(sh(["./vm1", "5"]), "fib=5 calls=15 depth=28", "vm1 五层递归")

v2 = sh(["./vm2", "100000"])
want(v2, "method=100000 doubler=200000 plain=100000", "vm2 同一条 callv 分派到两个类")
want(v2, "method ins=24.0 reads=75.0 writes=60.0", "vm2 方法调用的代价")
want(v2, "plain  ins=21.0 reads=61.0 writes=54.0", "vm2 普通调用的代价")
want(v2, "extra ins=3.0 reads=14.0 writes=6.0", "vm2 方法调用多出来的代价")

v3 = sh(["./vm3", "20000000"])
sums = re.findall(r"sum=(-?\d+)", v3)
note(len(sums) == 3 and len(set(sums)) == 1, "vm3 三种模式算出同一个和", v3)
want(v3, "ins=300000014 code=145", "vm3 解释了三亿条指令，编出 145 字节机器码")
sp = float(re.search(r"jit/interp=([\d.]+)", v3).group(1))
note(sp >= 4.0, "vm3 即时编译至少快四倍", f"实测 {sp}")
print(f"     （本机实测加速比 {sp:.1f} 倍）")

# ---- C++ ----
gxx("raii.cpp", "raii")
want(sh(["./raii"]), "live_raii=0 live_manual=1 v=100", "C++ RAII 在抛异常时仍然释放")

gxx("vtab.cpp", "vtab")
want(sh(["./vtab"]), "sizeof_plain=8 sizeof_shape=16 sizeof_rect=16 delta=8",
     "C++ 虚函数让对象多出一个指针")
want(sh(["./vtab"]), "plain=42 virtual=48 same_class=1 diff_class=0", "C++ 同类对象共用一张虚表")

subprocess.run(["g++", "-std=c++20", "-O2", "-c", "-o", "vtab.o", "vtab.cpp"], check=True)
dis = sh(["objdump", "-d", "--no-show-raw-insn", "vtab.o"])


def body(text, name):                          # 取出某个函数的反汇编，一行一条指令
    seg = text.split("<" + name + ">:\n")[1].split("\n\n")[0]
    out = [l.split("\t", 1)[1].strip() for l in seg.strip().split("\n")]
    while out and "nop" in out[-1]:            # 函数末尾对齐用的填充指令不算
        out.pop()
    return out


virt = body(dis, "_Z13total_virtualPKP5Shapei")
plain = body(dis, "_Z11total_plainPK5Plaini")
note(any(l.startswith("call   *") for l in virt), "C++ 虚调用在反汇编里是间接调用", str(virt))
note(not any(l.startswith("call") for l in plain) and any("imul" in l for l in plain),
     "C++ 非虚调用被内联成一条 imul", str(plain))

subprocess.run(["g++", "-std=c++20", "-O2", "-c", "-o", "raii.o", "raii.cpp"], check=True)
dis = sh(["objdump", "-d", "--no-show-raw-insn", "raii.o"])
note(body(dis, "_Z7inc_refRi") == body(dis, "_Z7inc_ptrPi"),
     "C++ 引用参数与指针参数编出同样的机器码", str(body(dis, "_Z7inc_refRi")))
print("     （两者都是 " + " / ".join(body(dis, "_Z7inc_refRi")) + "）")

sizes = []
for nt in (1, 6):
    subprocess.run(["g++", "-std=c++20", "-O2", "-c", f"-DNT={nt}", "-o", f"tmpl{nt}.o",
                    "tmpl.cpp"], check=True)
    sizes.append(int(sh(["size", f"tmpl{nt}.o"]).split("\n")[1].split()[0]))
note(sizes == [2804, 16324], "C++ 模板实例化一份与六份的代码段大小", str(sizes))
gxx("tmpl.cpp", "tmpl", ["-DNT=6"])
want(sh(["./tmpl"]), "NT=6 sum=300060", "C++ 模板六个实例都算对")

# ---- Go ----
want(sh(["go", "run", "chan.go"]), "sum=333833500 workers=4 ping=1", "Go 通道上的工作协程")
want(sh(["go", "run", "iface.go"]),
     "sizeof_iface=16 sizeof_any=16 sizeof_ptr=8 sizeof_rect=16", "Go 接口值占两个字")
want(sh(["go", "run", "iface.go"]),
     "data_is_object=true same_type_same_tab=true diff_type_same_tab=false",
     "Go 接口值的后一个字指向数据，前一个字按动态类型分")
want(sh(["go", "run", "iface.go"]), "area=12 assert_rect=true assert_tri=false", "Go 类型断言")

e = sh(["go", "run", "esc.go"])
note("stays=0" in e, "Go 不逃逸的局部数组一次堆分配也没有", e)
n = int(re.search(r"escapes=(\d+)", e).group(1))
note(1000000 <= n <= 1000100, "Go 逃逸的变量每次调用都在堆上分配一次", e)

m = subprocess.run(["go", "build", "-gcflags=-m", "-o", os.devnull, "esc.go"],
                   capture_output=True, text=True, check=True).stderr
note("moved to heap: v" in m, "go build -gcflags=-m 报出 v 被挪到堆上", m)
note("does not escape" in m, "go build -gcflags=-m 也报出哪些没有逃逸", m)

# ---- 正文与幻灯片里的代码必须逐字取自本目录 ----
srcs = [open(f, encoding="utf-8").read()
        for f in glob.glob("*.c") + glob.glob("*.h") + glob.glob("*.cpp") + glob.glob("*.go")]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
bad = 0
for md in ("../content.md", "../slides.md"):
    text = open(md, encoding="utf-8").read()
    for lang, blk in re.findall(r"```(c|cpp|go)\n(.*?)\n```", text, re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            bad += 1
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
note(bad == 0, "正文与幻灯片引用的代码与源文件逐字一致")

sys.exit(0 if ok else 1)
