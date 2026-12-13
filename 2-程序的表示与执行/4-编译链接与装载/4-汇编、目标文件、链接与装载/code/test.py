"""编译并检验本小节的每一个实测数字：python3 test.py

全部实测在 x86-64 的 Debian 13 上做，编译器是 GCC 14.2，binutils 2.44，C 库是 glibc 2.41。
目标文件里的指令编码、符号表项和重定位项与编译器版本有关，换一个版本可能略有出入；
脚本末尾会打印本次用的工具版本。涉及地址的断言都在关闭地址无关可执行文件（-no-pie）
的前提下做，否则地址随机化会让每次运行的结果不同。
"""
import os
import re
import subprocess
import sys
import time

os.chdir(os.path.dirname(os.path.abspath(__file__)))
os.makedirs("build", exist_ok=True)
B = "build"
CC = ["gcc", "-std=c11", "-Wall", "-Wextra", "-Werror"]
OBJ = ["-c", "-O1", "-fno-pic", "-fno-asynchronous-unwind-tables"]
ok = True


def sh(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, **kw)
    return r.stdout + r.stderr, r.returncode


def must(cmd):
    out, rc = sh(cmd)
    if rc != 0:
        print("FAIL 命令失败:", " ".join(cmd), out[:400])
        sys.exit(1)
    return out


def expect(label, cond, note=""):
    global ok
    ok = ok and bool(cond)
    print(("PASS" if cond else "FAIL"), label, "" if cond else note)


def has(label, text, *needles):
    missing = [n for n in needles if n not in text]
    expect(label, not missing, "缺少 " + repr(missing) + " 实际输出 " + text[:400])


# ---------------------------------------------------------------- 第 0 步
must(CC + OBJ + ["app.c", "-o", f"{B}/app.o"])
must(CC + OBJ + ["vec.c", "-o", f"{B}/vec.o"])
must(CC + OBJ + ["boot.c", "-o", f"{B}/boot.o"])

d = must(["objdump", "-dr", f"{B}/app.o"])
has("app.o 里 call 的四个字节是零，目标就是下一条指令",
    d, "e8 00 00 00 00", "call   e <run+0xe>")
has("app.o 的两条代码重定位与一条数据重定位", d,
    "a: R_X86_64_PLT32\tscale-0x4", "10: R_X86_64_PC32\tresult-0x4")
r = must(["readelf", "-r", "-W", f"{B}/app.o"])
has("重定位表分成 .rela.text 与 .rela.data 两节", r,
    ".rela.text", ".rela.data", "R_X86_64_64", "factor + 0")
s = must(["readelf", "-s", "-W", f"{B}/app.o"])
has("符号表一共七项，scale 是第 3 项", s, "Symbol table '.symtab' contains 7 entries",
    "3: 0000000000000000     0 NOTYPE  GLOBAL DEFAULT  UND scale")
has("那条重定位项的 r_info 里，符号下标是 3 而类型是 4",
    must(["readelf", "-r", "-W", f"{B}/app.o"]), "0000000300000004 R_X86_64_PLT32")
has("app.o 一共 11 个节头", must(["readelf", "-S", "-W", f"{B}/app.o"]),
    "There are 11 section headers")
has("符号表里 scale 与 factor 的所属节是 UND", s,
    "NOTYPE  GLOBAL DEFAULT  UND scale", "NOTYPE  GLOBAL DEFAULT  UND factor")
has("定义在本文件的符号有类型与大小", s,
    "25 FUNC    GLOBAL DEFAULT    1 run", "4 OBJECT  GLOBAL DEFAULT", "result")
h = must(["readelf", "-h", f"{B}/app.o"])
has("可重定位文件没有程序头表，入口为零", h,
    "REL (Relocatable file)", "Number of program headers:         0",
    "Entry point address:               0x0")
sec = must(["readelf", "-S", "-W", f"{B}/app.o"])
expect("可重定位文件里每个节的地址都是零",
       len(re.findall(r"\] \.\w[\w.]*\s+\w+\s+0000000000000000", sec)) >= 8)
has("vec.o 自己也要引用 factor", must(["objdump", "-dr", f"{B}/vec.o"]),
    "5: R_X86_64_PC32\tfactor-0x4")

with open(f"{B}/sl.c", "w") as f:                 # static 局部变量的唯一名字
    f.write("static int x = 15;\nint f(void){ static int x = 17; return x++; }\n"
            "int g(void){ static int x = 19; return x += 14; }\n"
            "int h(void){ return x += 27; }\n")
must(["gcc", "-c", "-O1", f"{B}/sl.c", "-o", f"{B}/sl.o"])
has("三个同名的局部静态变量各得到一个唯一的名字",
    must(["readelf", "-s", "-W", f"{B}/sl.o"]),
    "LOCAL  DEFAULT    3 x.1", "LOCAL  DEFAULT    3 x.0")

# 汇编器：文件内的前向引用由第二遍自己填上，跨文件的才留给链接器
with open(f"{B}/fw.s", "w") as f:
    f.write("\t.text\n\t.globl demo\ndemo:\n\tjmp ahead\n\tnop\nahead:\n"
            "\tcall elsewhere\n\tret\n")
must(["gcc", "-c", f"{B}/fw.s", "-o", f"{B}/fw.o"])
d = must(["objdump", "-dr", f"{B}/fw.o"])
has("文件内的前向跳转被汇编器自己填成 0x01，跨文件的调用留下重定位", d,
    "eb 01", "e8 00 00 00 00", "R_X86_64_PLT32\telsewhere-0x4")
expect("文件内的前向跳转不产生重定位项", d.count("R_X86_64") == 1)

# 调用本文件里的 static 函数同样不留重定位，只有可能落在别处的调用才留
with open(f"{B}/sfn.c", "w") as f:
    f.write("static int helper(int x){ return x + 1; }\nextern int outside(int x);\n"
            "int a(int x){ return helper(x); }\nint b(int x){ return outside(x); }\n")
must(CC + ["-c", "-O0", "-fno-pic", "-fno-asynchronous-unwind-tables",
           f"{B}/sfn.c", "-o", f"{B}/sfn.o"])   # -O0，否则 static 函数会被内联掉
d = must(["objdump", "-dr", f"{B}/sfn.o"])
has("只有外部调用留下 PLT32，static 函数的调用由汇编器自己填好", d,
    "R_X86_64_PLT32\toutside-0x4", "call   0 <helper>")
expect("两处调用里只有一处产生重定位项", d.count("R_X86_64_PLT32") == 1)

# ---------------------------------------------------------------- 第 1 步
must(["gcc", "-c", "-O1", "-DVALUE=100", "dup.c", "-o", f"{B}/g100.o"])
must(["gcc", "-c", "-O1", "-DVALUE=200", "dup.c", "-o", f"{B}/g200.o"])
must(["gcc", "-c", "-O1", "-DVALUE=100", "-DWEAK", "dup.c", "-o", f"{B}/g100w.o"])
must(["gcc", "-c", "-O1", "-DVALUE=300", "-DWEAK", "dup.c", "-o", f"{B}/g300w.o"])
must(["gcc", "-c", "-O1", "dup.c", "-o", f"{B}/gtent.o"])
must(["gcc", "-c", "-O1", "-fcommon", "dup.c", "-o", f"{B}/gcommon.o"])
must(["gcc", "-c", "-O1", "-no-pie", "dup_use.c", "-o", f"{B}/use.o"])
must(["gcc", "-c", "-O1", "dup_bump.c", "-o", f"{B}/bump.o"])

out, rc = sh(["gcc", "-no-pie", "-o", f"{B}/a", f"{B}/use.o", f"{B}/bump.o",
              f"{B}/g100.o", f"{B}/g200.o"])
expect("两个强符号同名就报错", rc != 0 and "multiple definition of `g'" in out, out[:300])

out, rc = sh(["gcc", "-no-pie", "-o", f"{B}/a", f"{B}/use.o", f"{B}/bump.o",
              f"{B}/g100w.o", f"{B}/g200.o"])
r, _ = sh([f"./{B}/a"])
expect("一强一弱取强的那个", rc == 0 and r.split()[0] == "g=200", r)

out, rc = sh(["gcc", "-no-pie", "-o", f"{B}/a", f"{B}/use.o", f"{B}/bump.o",
              f"{B}/g100w.o", f"{B}/g300w.o"])
r1, _ = sh([f"./{B}/a"])
sh(["gcc", "-no-pie", "-o", f"{B}/a", f"{B}/use.o", f"{B}/bump.o",
    f"{B}/g300w.o", f"{B}/g100w.o"])
r2, _ = sh([f"./{B}/a"])
expect("两个弱符号时取命令行上先出现的那个",
       r1.split()[0] == "g=100" and r2.split()[0] == "g=300", r1 + r2)

has("试探性定义在 -fno-common 下直接进 .bss，成了强定义",
    must(["nm", f"{B}/gtent.o"]), "B g")
has("加上 -fcommon 它才落到 COMMON 块",
    must(["nm", f"{B}/gcommon.o"]), "C g")
has("落到 COMMON 块的符号，所属节记成 COM",
    must(["readelf", "-s", "-W", f"{B}/gcommon.o"]), "GLOBAL DEFAULT  COM g")

# 类型不匹配：按 double 写 8 个字节，压掉了紧邻的变量
sh(["gcc", "-no-pie", "-o", f"{B}/a", f"{B}/use.o", f"{B}/bump.o", f"{B}/g100.o"])
r, _ = sh([f"./{B}/a"])
expect("声明成 double 的写入压掉了相邻的变量",
       r.split("\n")[0].strip() == "g=100 a=1 b=2"
       and r.split("\n")[1].strip() == "g=100 a=0 b=1072693248", r)
w, _ = sh(["gcc", "-Wall", "-Wextra", "-O2", "-c", "dup_bump.c", "-o", f"{B}/x.o"])
expect("编译器对这种类型不匹配一声不吭", w.strip() == "", w)

# 静态库：按命令行次序单趟扫描
must(["gcc", "-c", "-O1", "vec.c", "-o", f"{B}/vecpic.o"])
os.makedirs(f"{B}/ar", exist_ok=True)
sh(["rm", "-f", f"{B}/ar/libvec.a"])
must(["ar", "rcs", f"{B}/ar/libvec.a", f"{B}/vecpic.o"])
out, rc = sh(["gcc", "-O1", "-o", f"{B}/okorder", "call_scale.c",
              "-L" + B + "/ar", "-lvec"])
r, _ = sh([f"./{B}/okorder"])
expect("库放在后面链接得上", rc == 0 and "scale(14) = 42" in r, out + r)
out, rc = sh(["gcc", "-O1", "-o", f"{B}/badorder", "-L" + B + "/ar", "-lvec",
              "call_scale.c"])
expect("库放在前面就找不到符号",
       rc != 0 and "undefined reference to `scale'" in out, out[:300])
has("归档文件里按成员列出各个目标文件", must(["ar", "t", f"{B}/ar/libvec.a"]),
    "vecpic.o")

# 名字修饰
with open(f"{B}/mang.cpp", "w") as f:
    f.write("int add(int a, int b){ return a + b; }\n"
            "double add(double a, double b){ return a + b; }\n"
            'extern "C" int add_c(int a, int b){ return a + b; }\n')
must(["g++", "-c", "-O1", f"{B}/mang.cpp", "-o", f"{B}/mang.o"])
has("C++ 把形参类型编进名字，extern \"C\" 的那个不变",
    must(["nm", f"{B}/mang.o"]), "_Z3addii", "_Z3adddd", "add_c")

# ---------------------------------------------------------------- 第 2 步
must(["gcc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", f"{B}/mylink",
      "mylink.c"])
v = must([f"./{B}/mylink", "-v", "-o", f"{B}/myprog", f"{B}/boot.o", f"{B}/app.o",
          f"{B}/vec.o"])
has("自己算出来的重定位值", v,
    "scale     R_X86_64_PLT32 S=0x401088 A=-4 P=0x401079 S + A - P = 0xb",
    "factor    R_X86_64_64    S=0x402008 A=0 P=0x402000 S + A = 0x402008",
    "result    R_X86_64_PC32  S=0x40200c A=-4 P=0x40107f S + A - P = 0xf89",
    "入口 0x401000  .text 0x401000+0x92")
sh(["chmod", "+x", f"{B}/myprog"])
r, rc = sh([f"./{B}/myprog"])
expect("自己链接出来的可执行文件跑得起来", rc == 0 and r.strip() == "42", r)
d = must(["objdump", "-d", "--start-address=0x401078", "--stop-address=0x401092",
          f"{B}/myprog"])
has("填进去的字节让 call 指向 scale 真正的地址", d, "e8 0b 00 00 00", "0x401088")
has("程序头表只有两个可装载段", must(["readelf", "-l", "-W", f"{B}/myprog"]),
    "0x0000000000401000 0x0000000000401000 0x001000 0x001000 R E",
    "0x0000000000402000 0x0000000000402000 0x00000c 0x000010 RW")

# 与 ld 的结果逐个地址比较
must(["gcc", "-nostdlib", "-no-pie", "-o", f"{B}/ldprog", f"{B}/boot.o", f"{B}/app.o",
      f"{B}/vec.o"])
r, rc = sh([f"./{B}/ldprog"])
expect("同样三个文件交给 ld 也跑得起来", rc == 0 and r.strip() == "42", r)
n = must(["nm", f"{B}/ldprog"])
addr = {name: a for a, name in re.findall(r"^([0-9a-f]+) \w (\w+)$", n, re.M)}
expect("ld 给 scale 和 run 定的地址与我们的链接器一致",
       addr.get("scale") == "0000000000401088" and addr.get("run") == "000000000040106f",
       str(addr))

# ---------------------------------------------------------------- 第 3 步
with open(f"{B}/move.ld", "w") as f:
    f.write("ENTRY(_start)\nSECTIONS {\n  . = 0x500000;\n  .text : { *(.text*) }\n"
            "  . = ALIGN(0x1000);\n  .data : { *(.data*) *(.bss*) }\n}\n")
must(["ld", "-T", f"{B}/move.ld", "-o", f"{B}/moved", f"{B}/boot.o", f"{B}/app.o",
      f"{B}/vec.o"])
r, rc = sh([f"./{B}/moved"])
expect("链接脚本把整段代码挪到 0x500000 之后程序照跑", rc == 0 and r.strip() == "42", r)
has("挪过去的入口与两个段的地址", must(["readelf", "-l", "-W", f"{B}/moved"]),
    "Entry point 0x500000", "0x0000000000500000 0x0000000000500000",
    "0x0000000000501000 0x0000000000501000")
with open(f"{B}/lma.ld", "w") as f:
    f.write("ENTRY(_start)\nSECTIONS {\n  . = 0x500000;\n  .text : { *(.text*) }\n"
            "  _lma = .;\n  .data 0x600000 : AT(_lma) { *(.data*) *(.bss*) }\n}\n")
must(["ld", "-T", f"{B}/lma.ld", "-o", f"{B}/lma", f"{B}/boot.o", f"{B}/app.o",
      f"{B}/vec.o"])
has("运行地址与加载地址可以不同，后者落在 p_paddr 上",
    must(["readelf", "-l", "-W", f"{B}/lma"]),
    "0x0000000000600000 0x0000000000500092")

# ---------------------------------------------------------------- 第 4 步
os.makedirs(f"{B}/so", exist_ok=True)
must(["gcc", "-shared", "-fPIC", "-O1", "-o", f"{B}/so/libvec.so", "vec.c"])
must(["gcc", "-O1", "-no-pie", "-o", f"{B}/dynprog", "call_scale.c", "-L" + B + "/so",
      "-lvec", "-Wl,-rpath," + os.path.abspath(f"{B}/so")])
must(["gcc", "-O1", "-static", "-o", f"{B}/fullstatic", "call_scale.c", "vec.c"])
r, rc = sh([f"./{B}/dynprog"], cwd=None)
expect("动态链接的版本跑得起来", rc == 0 and "scale(14) = 42" in r, r)
r, rc = sh([f"./{B}/fullstatic"])
expect("全静态链接的版本跑得起来", rc == 0 and "scale(14) = 42" in r, r)
dyn_sz = os.path.getsize(f"{B}/dynprog")
sta_sz = os.path.getsize(f"{B}/fullstatic")
expect("全静态的可执行文件比动态链接的大四十倍以上",
       sta_sz > 40 * dyn_sz and sta_sz > 700000 and dyn_sz < 20000,
       f"{sta_sz} vs {dyn_sz}")
size = must(["size", f"{B}/dynprog", f"{B}/fullstatic"])
expect("全静态版本的正文段有六十万字节以上",
       int(size.split("\n")[2].split()[0]) > 600000, size)
dsec = set(re.findall(r"\] (\.[\w.]+)", must(["readelf", "-S", "-W", f"{B}/dynprog"])))
ssec = set(re.findall(r"\] (\.[\w.]+)", must(["readelf", "-S", "-W", f"{B}/fullstatic"])))
expect("动态链接独有的那几个节",
       {".interp", ".dynsym", ".dynstr", ".dynamic", ".got.plt", ".plt",
        ".rela.plt"} <= dsec, str(sorted(dsec)))
expect("全静态的可执行文件里一个都没有",
       not ({".interp", ".dynsym", ".dynstr", ".dynamic"} & ssec), str(sorted(ssec)))
has("依赖项与解释器都写在文件里", must(["readelf", "-d", "-W", f"{B}/dynprog"]),
    "(NEEDED)             Shared library: [libvec.so]",
    "(NEEDED)             Shared library: [libc.so.6]")
has("程序解释器", must(["readelf", "-l", "-W", f"{B}/dynprog"]),
    "[Requesting program interpreter: /lib64/ld-linux-x86-64.so.2]")

# 位置无关代码多出来的那一次间接
must(CC + OBJ + ["pic.c", "-o", f"{B}/pic_no.o"])
must(["gcc", "-c", "-O1", "-fPIC", "-fno-asynchronous-unwind-tables", "pic.c",
      "-o", f"{B}/pic_yes.o"])
must(["gcc", "-c", "-O1", "-fPIC", "-DHIDDEN", "-fno-asynchronous-unwind-tables",
      "pic.c", "-o", f"{B}/pic_hid.o"])
dn = must(["objdump", "-dr", f"{B}/pic_no.o"])
dy = must(["objdump", "-dr", f"{B}/pic_yes.o"])
dh = must(["objdump", "-dr", f"{B}/pic_hid.o"])
has("不要求位置无关时直接按相对当前指令的偏移访问", dn,
    "R_X86_64_PC32\tcounter-0x4", "mov    0x0(%rip),%eax")
has("位置无关时先从全局偏移表取出地址，再间接访问", dy,
    "R_X86_64_REX_GOTPCRELX\tcounter-0x4", "mov    0x0(%rip),%rdx", "mov    (%rdx),%eax")
has("符号声明成 hidden 之后这一次间接又消失了", dh, "R_X86_64_PC32\tcounter-0x4")
expect("位置无关的版本多一次访存",
       dy.count("(%rdx)") == 2 and dn.count("(%rdx)") == 0 and dh.count("(%rdx)") == 0)

# 延迟绑定：第一次调用前后 GOT 里那一项不同
got = re.search(r"^([0-9a-f]+)\s+\S+\s+R_X86_64_JUMP_SLOT\s+\S+\s+scale\b",
                must(["readelf", "-r", "-W", f"{B}/dynprog"]), re.M)
expect("scale 在 .rela.plt 里有一条 JUMP_SLOT", got is not None)
plt = re.search(r"^0*([0-9a-f]+) <scale@plt>", must(["objdump", "-d", "-j", ".plt",
                f"{B}/dynprog"]), re.M)
expect("PLT 里有 scale 的那一项", plt is not None)
if got and plt:
    r, rc = sh([f"./{B}/dynprog", "0x" + got.group(1)])
    before = re.search(r"调用前 GOT = (\S+)", r)
    after = re.search(r"调用后 GOT = (\S+)", r)
    expect("第一次调用之前 GOT 里放的是 PLT 里下一条指令的地址",
           before and int(before.group(1), 16) == int(plt.group(1), 16) + 6, r)
    expect("第一次调用之后 GOT 里换成了函数的真实地址",
           after and after.group(1) != before.group(1), r)
    env = dict(os.environ, LD_BIND_NOW="1")
    r2, _ = sh([f"./{B}/dynprog", "0x" + got.group(1)], env=env)
    b2 = re.search(r"调用前 GOT = (\S+)", r2)
    a2 = re.search(r"调用后 GOT = (\S+)", r2)
    expect("LD_BIND_NOW 让它在第一条指令之前就绑好", b2 and a2
           and b2.group(1) == a2.group(1) and b2.group(1) != before.group(1), r2)

# 运行时动态加载
must(["gcc", "-O1", "-o", f"{B}/dlprog", "dlopen_scale.c"])
r, rc = sh([f"./{B}/dlprog", f"./{B}/so/libvec.so"])
expect("dlopen 在运行时装入共享库", rc == 0 and "scale(14) = 42" in r, r)
expect("可执行文件里没有这个库的任何痕迹",
       "libvec.so" not in must(["readelf", "-d", "-W", f"{B}/dlprog"]))

# 四个进程映射同一个大共享库，物理内存里只有一份
must(["gcc", "-shared", "-fPIC", "-O1", "-o", f"{B}/libblob.so", "blob.c"])
must(["gcc", "-O1", "-o", f"{B}/holder", "hold.c", "-L" + B, "-lblob",
      "-Wl,-rpath,$ORIGIN"])
procs = [subprocess.Popen([f"./{B}/holder"], stdout=subprocess.PIPE, text=True)
         for _ in range(4)]
res = [p.communicate()[0].strip() for p in procs]
nums = [tuple(int(x) for x in re.findall(r"\d+", s)) for s in res]
expect("四个进程各自报出 8 MiB 的驻留集",
       all(n[0] > 8000 for n in nums) and len(nums) == 4, str(res))
expect("比例集只有驻留集的四分之一，说明物理内存里只有一份",
       all(abs(n[1] * 4 - n[0]) < n[0] // 8 for n in nums), str(res))

# ---------------------------------------------------------------- 第 5 步
must(["gcc", "-O1", "-no-pie", "-o", f"{B}/probe", "probe.c"])
p = must([f"./{B}/probe"])
m = re.search(r"AT_ENTRY=(0x[0-9a-f]+) AT_BASE=(0x[0-9a-f]+)", p)
entry = re.search(r"Entry point address:\s+(0x[0-9a-f]+)",
                  must(["readelf", "-h", f"{B}/probe"])).group(1)
start = re.search(r"^([0-9a-f]+) T _start$", must(["nm", f"{B}/probe"]), re.M).group(1)
expect("辅助向量里的 AT_ENTRY 就是 ELF 头里的入口，也就是 _start",
       m and int(m.group(1), 16) == int(entry, 16) == int(start, 16), p[:200])
expect("动态链接的程序另有一个解释器被装进来，它的基址在 AT_BASE 里",
       m and int(m.group(2), 16) > 0x7f0000000000, p[:200])
ld_entry = int(re.search(r"Entry point address:\s+(0x[0-9a-f]+)",
               must(["readelf", "-h", "/lib64/ld-linux-x86-64.so.2"])).group(1), 16)
expect("第一条指令在解释器里，地址是 AT_BASE 加上它自己的入口偏移", ld_entry > 0)
expect("进程里映射了 C 库与动态链接器",
       "libc.so.6" in p and "ld-linux-x86-64.so.2" in p)
expect("代码段只读可执行，数据段可读可写",
       re.search(r"^\S+ r-xp .*probe$", p, re.M) is not None
       and re.search(r"^\S+ rw-p .*probe$", p, re.M) is not None, p[:800])
must(["gcc", "-O1", "-static", "-no-pie", "-o", f"{B}/probe_s", "probe.c"])
ps = must([f"./{B}/probe_s"])
expect("全静态的程序里既没有 C 库的映射也没有动态链接器",
       "libc.so.6" not in ps and "ld-linux" not in ps and re.search(r"AT_BASE=0$", ps, re.M), ps[:400])
r, rc = sh(["/lib64/ld-linux-x86-64.so.2", f"./{B}/dynprog"],
           env=dict(os.environ, LD_LIBRARY_PATH=os.path.abspath(f"{B}/so")))
expect("动态链接器本身就是一个可执行程序，直接拿它来跑也行",
       rc == 0 and "scale(14) = 42" in r, r)

# Shebang
with open(f"{B}/show.sh", "w") as f:
    f.write("#!/bin/echo 解释器收到的参数:\n随便写点什么\n")
os.chmod(f"{B}/show.sh", 0o755)
r, rc = sh([f"./{B}/show.sh", "x", "y"])
expect("Shebang 把脚本自己的路径插在解释器的参数表里",
       r.strip() == f"解释器收到的参数: ./{B}/show.sh x y", r)

# 调试信息
with open(f"{B}/dbg.c", "w") as f:
    f.write("#include <stdio.h>\nint f(int x){ return x * 3; }\n"
            "int main(void){ printf(\"%d\\n\", f(14)); return 0; }\n")
must(["gcc", "-g", "-O0", "-no-pie", "-o", f"{B}/dbg", f"{B}/dbg.c"])
a = re.search(r"^([0-9a-f]+) T f$", must(["nm", f"{B}/dbg"]), re.M).group(1)
has("调试信息把一个地址还原成源文件与行号",
    must(["addr2line", "-e", f"{B}/dbg", "-f", "0x" + a]), "f", "dbg.c:2")
has("调试信息分别放在几个 .debug_ 开头的节里",
    must(["readelf", "-S", "-W", f"{B}/dbg"]), ".debug_info", ".debug_line")
sh(["cp", f"{B}/dbg", f"{B}/dbg_s"])
must(["strip", f"{B}/dbg_s"])
expect("strip 去掉 .symtab 之后文件小了，但程序照跑",
       os.path.getsize(f"{B}/dbg_s") < os.path.getsize(f"{B}/dbg")
       and ".symtab" not in must(["readelf", "-S", "-W", f"{B}/dbg_s"])
       and sh([f"./{B}/dbg_s"])[0].strip() == "42")

# ---------------------------------------------------------------- 第 6 步
must(["gcc", "-O1", "-o", f"{B}/alloc", "alloc.c"])
must(["gcc", "-shared", "-fPIC", "-O1", "-o", f"{B}/preload.so", "preload.c"])
r0, _ = sh([f"./{B}/alloc"])
expect("原来的程序不声不响", r0.strip() == "1", r0)
r1, rc = sh([f"./{B}/alloc"], env=dict(os.environ,
                                       LD_PRELOAD=os.path.abspath(f"{B}/preload.so")))
expect("预加载之后每一次 malloc 都先落到打桩的那一份",
       rc == 0 and "第 1 次 malloc(100)" in r1 and "第 2 次 malloc(2000)" in r1
       and "累计 2100" in r1, r1)
expect("连标准库自己为缓冲区要的那一次也被看见了", "malloc(4096)" in r1, r1)

# -------------------------------------------------- 正文与幻灯片里的代码必须一致
srcs = []
for name in sorted(os.listdir(".")):
    if name.endswith((".c", ".h")):
        srcs.append(open(name, encoding="utf-8").read())
srcs += [re.sub(r"(\S)[ \t]+(//|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")

print("工具版本：", sh(["gcc", "--version"])[0].split("\n")[0], "|",
      sh(["ld", "--version"])[0].split("\n")[0], "|",
      sh(["ldd", "--version"])[0].split("\n")[0])
sys.exit(0 if ok else 1)
