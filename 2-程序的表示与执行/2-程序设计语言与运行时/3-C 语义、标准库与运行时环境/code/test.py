"""编译并测试各步：python3 test.py

正文和幻灯片里的每一个数字都在这里钉死。其中二进制文件的大小与 glibc 的版本有关，
每字节的耗时与机器有关，所以这两类只检查量级与比值；其余都是确定的，对不上时应当
重新测量并同时改掉正文，不要调整测试去迁就旧数字。本小节记下的那一组由脚本末尾打印
的编译器与 libc 版本生成。
"""
import glob
import os
import pty
import re
import select
import subprocess
import sys
import time

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror"]
ok = True


def note(good, label, extra=""):
    global ok
    ok = ok and good
    print(("PASS" if good else "FAIL"), label, extra if not good else "")


def build(name, srcs, flags=("-O1",), libs=()):
    subprocess.run([*CC, *flags, "-o", name, *srcs, *libs], check=True)
    return f"./{name}"


def run(name, srcs, flags=("-O1",), libs=(), args=(), stderr=False):
    """编出一步并跑它，返回它打印的全部内容"""
    r = subprocess.run([build(name, srcs, flags, libs), *args],
                       capture_output=True, text=True, check=True)
    return (r.stdout + ("\n" + r.stderr if stderr else "")).strip()


def check(label, got, want):
    """got 里必须出现 want 的每一个词"""
    words = got.split()
    note(all(w in words for w in want.split()), label, "得到 " + " ".join(words))


def text_size(path):
    out = subprocess.run(["size", path], capture_output=True, text=True, check=True).stdout
    return int(out.split("\n")[1].split()[0])


def entry(path):
    out = subprocess.run(["readelf", "-hW", path], capture_output=True, text=True,
                         check=True).stdout
    return int(re.search(r"Entry point address:\s+0x([0-9a-f]+)", out).group(1), 16)


def symbol(path, name):
    out = subprocess.run(["nm", path], capture_output=True, text=True, check=True).stdout
    m = re.search(r"^([0-9a-f]+) \S+ " + name + r"$", out, re.M)
    return int(m.group(1), 16) if m else None


def array_entries(path, section):
    """读出 .init_array 一类小节里的那串函数指针"""
    out = subprocess.run(["readelf", "-x", section, path], capture_output=True, text=True,
                         check=True).stdout
    words = []
    for line in out.split("\n"):
        m = re.match(r"^  0x[0-9a-f]+ ((?:[0-9a-f]{8} ?){1,4})", line)
        if m:
            words += m.group(1).split()
    return [int.from_bytes(bytes.fromhex(words[i] + words[i + 1]), "little")
            for i in range(0, len(words), 2)]


# ---------------------------------------------------------------- 第 0 步
# 不链接标准库的程序：入口是自己定义的 _start，正文段只有一百多个字节
s0 = build("s0", ["s0.c"], ("-nostdlib", "-ffreestanding", "-static", "-O2"))
out = subprocess.run([s0], capture_output=True, text=True, check=True).stdout.strip()
note(out == "这一行没有经过标准库", "第 0 步 不用标准库也能写一行字并退出", out)
note(entry("s0") == symbol("s0", "_start"), "第 0 步 ELF 的入口地址正是 _start",
     f"{entry('s0'):#x} != {symbol('s0', '_start'):#x}")
note(symbol("s0", "main") is None, "第 0 步 这个程序里根本没有 main")
t0 = text_size("s0")
note(t0 == 165, f"第 0 步 正文段 {t0} 字节")

# 同一句 hello 交给标准库来写，动态链接和静态链接各多出多少
build("hello", ["hello.c"], ("-O2",))
build("hellos", ["hello.c"], ("-O2", "-static"))
th, ts = text_size("hello"), text_size("hellos")
note(1200 <= th <= 1500, f"第 0 步 动态链接的 hello 正文段 {th} 字节")
note(600000 <= ts <= 700000, f"第 0 步 静态链接的 hello 正文段 {ts} 字节")
note(entry("hello") == symbol("hello", "_start"), "第 0 步 hello 的入口同样是 _start 而不是 main")
# 真正的 _start 只做参数搬运，一共十来条指令
asm = subprocess.run(["objdump", "-d", "-j", ".text", "hello"], capture_output=True,
                     text=True, check=True).stdout
body = re.search(r"<_start>:\n(.*?)\n\n", asm, re.S).group(1).split("\n")
insns = [l.split("\t")[-1].split()[0] for l in body if "\t" in l]
upto = insns[:insns.index("hlt")] if "hlt" in insns else insns
note(len(upto) == 11 and upto[-1] == "call", f"第 0 步 _start 共 {len(upto)} 条指令，最后一条是 {upto[-1]}")
note("__libc_start_main" in asm, "第 0 步 _start 的最后一条指令调用 __libc_start_main")

# ---------------------------------------------------------------- 第 1 步
s1 = run("s1", ["s1.c"], ("-O1", "-g", "-rdynamic"))
check("第 1 步 main 之前与之后各自执行了什么", s1,
      "ctor-101 ctor-默认 main atexit-后注册 atexit-先注册 dtor")
note(s1.index("ctor-101") < s1.index("ctor-默认") < s1.index("main")
     < s1.index("atexit-后注册") < s1.index("atexit-先注册") < s1.index("dtor"),
     "第 1 步 六件事的先后次序")
note("4 层" in s1 and "_start" in s1 and "__libc_start_main" in s1,
     "第 1 步 从 main 往回数到入口共四层", s1)
# 构造函数的地址确实躺在 .init_array 里，优先级小的排在前面
init = array_entries("s1", ".init_array")
fini = array_entries("s1", ".fini_array")
note(len(init) == 3 and init[0] == symbol("s1", "early") and symbol("s1", "ctor") in init,
     f"第 1 步 .init_array 有 {len(init)} 项，优先级 101 的那个排在最前")
note(len(fini) == 2 and symbol("s1", "dtor") in fini,
     f"第 1 步 .fini_array 有 {len(fini)} 项，析构函数在里面")
# exit 冲刷缓冲区并执行清理，_exit 两样都不做
got = subprocess.run(["./s1", "exit"], capture_output=True, text=True, check=True).stdout
note(got.count("[这一行还在缓冲区里]") == 1 and got.count("dtor") == 2,
     "第 1 步 子进程用 exit 结束：缓冲区里的那一行出来了，清理也跑了一遍", got)
got = subprocess.run(["./s1", "_exit"], capture_output=True, text=True, check=True).stdout
note(got.count("[这一行还在缓冲区里]") == 0 and got.count("dtor") == 1,
     "第 1 步 子进程用 _exit 结束：那一行丢了，清理也没跑", got)

# ---------------------------------------------------------------- 第 2 步
s2 = run("s2", ["s2.c", "cnt.c"])
check("第 2 步 三种缓冲模式各自产生多少次 write", s2,
      "full line=1 char=1 bytes=140 line line=10 char=10 none line=10 char=140")
check("第 2 步 缓冲区大小决定系统调用次数", s2,
      "size=64 writes=63 size=256 writes=16 size=1024 writes=4 size=4096 writes=1 default=1")
check("第 2 步 库按 st_blksize 选默认缓冲区", s2, "isatty=0 blksize=4096")
check("第 2 步 读写函数都返回一个要检查的计数", s2,
      "fprintf=11 fscanf=3 word=pi int=3 double=3.142 fread=11 eof=1 err=0")
m = re.search(r"ns/byte full=(\d+) none=(\d+) ratio=(\d+)", s2)
note(m and int(m.group(3)) >= 50, f"第 2 步 无缓冲比全缓冲慢 {m.group(3) if m else '?'} 倍，"
     f"一次 write 约 {m.group(2) if m else '?'} 纳秒")
# 默认缓冲方式取决于标准输出连着什么：终端是行缓冲，管道是全缓冲
build("s2b", ["s2b.c"])


def first_line_arrives(kind):
    if kind == "pty":
        master, slave = pty.openpty()
        p = subprocess.Popen(["./s2b"], stdout=slave)
        os.close(slave)
        rd = master
    else:
        rd, wr = os.pipe()
        p = subprocess.Popen(["./s2b"], stdout=wr)
        os.close(wr)
    t = time.time()
    ready = bool(select.select([rd], [], [], 0.15)[0])
    dt = time.time() - t
    os.read(rd, 100) if ready else None
    p.wait()
    os.close(rd)
    return ready, dt


ready, dt = first_line_arrives("pty")
note(ready and dt < 0.1, f"第 2 步 标准输出接终端时换行就写出（{dt * 1000:.0f} 毫秒）")
ready, dt = first_line_arrives("pipe")
note(not ready, "第 2 步 标准输出接管道时换行不写出，要等到退出")

# ---------------------------------------------------------------- 第 3 步
build("s3", ["s3.c"], ("-O1",), ("-lpthread",))
# 两个流合到同一个管道里，才看得出 perror 与 printf 到达的先后
s3 = subprocess.run(["./s3"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                    text=True, check=True).stdout.strip()
check("第 3 步 返回值说失败、errno 说原因", s3,
      "fopen=NULL errno=2 name=No such file or directory")
note("成功之后 errno 仍是 2" in s3, "第 3 步 成功的调用不会把 errno 清零", s3)
check("第 3 步 无法用返回值区分出错的函数要先清零 errno", s3,
      "strtol=9223372036854775807 errno=34 erange=1")
addrs = re.findall(r"&errno=(0x[0-9a-f]+)", s3)
note(len(addrs) == 3 and len(set(addrs)) == 3,
     f"第 3 步 三个线程的 &errno 互不相同：{addrs}")
note("errno=2(No such file or directory)" in s3 and "errno=21(Is a directory)" in s3,
     "第 3 步 两个线程同时持有不同的 errno", s3)
note(s3.split("\n")[0].startswith("s3: No such file or directory"),
     "第 3 步 perror 写向无缓冲的标准错误，所以它排在全缓冲的标准输出前面", s3)

# ---------------------------------------------------------------- 第 4 步
for flags, plain in ((("-O0",), 1), (("-O1",), 0), (("-O2",), 0)):
    s4 = run("s4" + flags[0][-1], ["s4.c"], flags)
    check("第 4 步 " + flags[0] + " 从深层调用跳回来", s4,
          "12,30 => 42 第 3 类错误（缺少逗号） 第 2 类错误（不是数字） 第 1 类错误（空的数字）")
    check("第 4 步 " + flags[0] + " 跳回之后四个变量的值", s4,
          f"plain={plain} kept=1 persistent=1 untouched=7")
# -Wclobbered 点名的正是那一类变量
w = subprocess.run(["cc", "-std=c11", "-O1", "-Wall", "-Wextra", "-DVOL=", "-c", "-o",
                    "/dev/null", "s4.c"], capture_output=True, text=True)
note("might be clobbered by" in w.stderr, "第 4 步 GCC 的 -Wclobbered 点名了非 volatile 的那个",
     w.stderr)

# ---------------------------------------------------------------- 第 5 步
check("第 5 步 开启严格别名：函数说 1，内存里是 0",
      run("s5", ["s5.c"], ("-O2",)), "alias=1 memory=0 bitcast=1")
check("第 5 步 关掉严格别名：两者一致",
      run("s5n", ["s5.c"], ("-O2", "-fno-strict-aliasing")), "alias=0 memory=0 bitcast=1")
check("第 5 步 不开优化：两者也一致", run("s5z", ["s5.c"], ("-O0",)), "alias=0 memory=0")

# ---------------------------------------------------------------- 第 6 步
s6 = run("s6", ["s6.c"], ("-O1",), (), ("一个参数",))
check("第 6 步 envp 与 environ 是同一个数组", s6, "argc=2 argv_end=NULL envp==environ=1")
check("第 6 步 argv 与 envp 在初始栈上紧挨着", s6, "相差=3 项")
check("第 6 步 自己遍历 environ 与 getenv 结果相同", s6, "自己遍历environ找到的PATH与getenv一致=1")
check("第 6 步 退出状态只有低八位出得去", s6,
      "exit(0)=0 exit(2)=2 exit(300)=44 exit(-1)=255 EXIT_SUCCESS=0 EXIT_FAILURE=1")
note(300 % 256 == 44 and (-1) % 256 == 255, "第 6 步 44 与 255 正是 300 与 -1 的低八位")

# ---------------------------------------------------------------- 一致性
# 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+(?://|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for lang, blk in re.findall(r"```(c|asm)\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            note(False, md + " 里的代码与 code/ 不一致：" + blk.split("\n")[0])
        if lang == "c" and blk.count("{") != blk.count("}"):
            note(False, md + " 里的代码花括号不配平，多半截断了：" + blk.split("\n")[0])
print("代码一致性检查完成，编译器为",
      subprocess.run(["cc", "--version"], capture_output=True, text=True).stdout.split("\n")[0])
sys.exit(0 if ok else 1)
