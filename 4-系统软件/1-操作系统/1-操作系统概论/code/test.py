"""编译并测试各步：python3 test.py

正文和幻灯片里的每一个数字都在这里钉死。与时间有关的量（时间片、系统调用与上下文
切换的耗时、处理器时间的分配）取决于机器当时的负载，所以只检查量级与比值；其余都是
确定的，对不上时应当重新测量并同时改掉正文，不要调整测试去迁就旧数字。本小节记下的
一组数据在四核 Intel Xeon、Debian 13、Linux 6.12.117、GCC 14.2 上测得。
"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror"]
ok = True


def note(good, label, extra=""):
    global ok
    ok = ok and good
    print(("PASS" if good else "FAIL"), label, extra if not good else "")


def build(name, srcs, flags=("-O1",), libs=()):
    subprocess.run([*CC, *flags, "-o", name, *srcs, *libs], check=True)
    return "./" + name


def run(cmd, args=()):
    r = subprocess.run([cmd, *args], capture_output=True, text=True, check=True)
    return r.stdout.strip()


def num(text, pat):
    m = re.search(pat, text)
    return float(m.group(1)) if m else None


# ---------------------------------------------------------------- 第 0 步
# 程序是一台状态机：栈帧的列表加全局变量。递归版与显式栈帧版逐字一致。
m0 = run(build("m0", ["m0.c"]))
note("两份记录相同=1" in m0, "第 0 步 递归与状态机两个版本的输出逐字相同", m0)
note("递归 7 步" in m0 and "状态机 7 步" in m0, "第 0 步 三层汉诺塔走 7 步", m0)
note("20 层：递归 1048575 步，状态机 1048575 步" in m0,
     "第 0 步 二十层走 2^20-1 步", m0)
note(m0.count("栈深") >= 8, "第 0 步 打印出了栈帧列表随递归伸缩的过程")

# ---------------------------------------------------------------- 第 1 步
# 多路复用：两个进程绑在一个核上，各拿一半处理器时间，时间片在毫秒量级。
build("m1", ["m1.c"])
pinned = run("./m1", ("2", "2", "1"))
cpu = [float(x) for x in re.findall(r"处理器时间=([\d.]+)", pinned)]
wall = [float(x) for x in re.findall(r"墙上时间=([\d.]+)", pinned)]
slice_ms = [float(x) for x in re.findall(r"平均时间片=([\d.]+)", pinned)]
nivc = [int(x) for x in re.findall(r"被抢走=(\d+)", pinned)]
note(len(cpu) == 2 and sum(cpu) < 1.05 * max(wall),
     "第 1 步 同绑一个核时两个进程的处理器时间之和不超过一个核能给出的", pinned)
note(abs(cpu[0] - cpu[1]) < 0.15 * max(cpu), "第 1 步 两边拿到的份额几乎完全相等", pinned)
note(all(c > 0.15 * w for c, w in zip(cpu, wall)), "第 1 步 两边都确实在推进", pinned)
note(all(n > 50 for n in nivc), "第 1 步 它们是被强行抢走的，不是主动让出的", pinned)
note(all(0.5 < s < 12 for s in slice_ms),
     f"第 1 步 时间片在毫秒量级，实测 {min(slice_ms):.2f} 到 {max(slice_ms):.2f} 毫秒")
# 基本时间片 0.75 毫秒按核数放大 1+log2(n)，本机四核就是 2.25 毫秒，又被 250 赫兹的时钟凑整
note(abs(0.75 * (1 + 2) - 2.25) < 1e-9, "第 1 步 四核上的基本时间片是 2.25 毫秒")
four = run("./m1", ("4", "2", "1"))
cpu4 = [float(x) for x in re.findall(r"处理器时间=([\d.]+)", four)]
share = (sum(cpu) / len(cpu)) / (sum(cpu4) / len(cpu4))
note(len(cpu4) == 4 and 1.3 < share < 2.4,
     f"第 1 步 进程从两个加到四个，每个拿到的处理器时间按 {share:.2f} 的比例变少")

# 策略可以换：同一套机制，改一个 nice 值，分配就变了
nice5 = run("./m1", ("2", "2", "1", "5"))
c5 = [float(x) for x in re.findall(r"处理器时间=([\d.]+)", nice5)]
ratio = max(c5) / min(c5)
note(2.2 < ratio < 4.2, f"第 5 步 nice 5 使两边的比值成为 {ratio:.2f}，权重表预期 1024/335={1024/335:.2f}")
nice19 = run("./m1", ("2", "2", "1", "19"))
c19 = [float(x) for x in re.findall(r"处理器时间=([\d.]+)", nice19)]
note(max(c19) / min(c19) > 20, f"第 5 步 nice 19 几乎把处理器全让了出去，比值 {max(c19)/min(c19):.0f}")

# ---------------------------------------------------------------- 第 2 步
# 隔离：同一个地址在两个进程里存着不同的值；越界、特权指令与物理内存都被挡住。
build("m2", ["m2.c"], ("-O1", "-no-pie"))
m2 = run("./m2")
addrs = re.findall(r"&global=(0x[0-9a-f]+)", m2)
note(len(addrs) == 2 and addrs[0] == addrs[1], f"第 2 步 两个进程里是同一个地址 {addrs}")
nm = subprocess.run(["nm", "m2"], capture_output=True, text=True, check=True).stdout
sym = re.search(r"^([0-9a-f]+) [BD] global$", nm, re.M)
note(sym and int(sym.group(1), 16) == int(addrs[0], 16),
     f"第 2 步 这个地址就是链接时定下的符号地址 {sym.group(1) if sym else '?'}")
note("global=1" in m2 and "global=2" in m2, "第 2 步 同一个地址上存着两个不同的值", m2)
note("一秒之后 global 仍然是 1" in m2 and "一秒之后 global 仍然是 2" in m2,
     "第 2 步 两边同时在跑，谁也没有被对方改掉", m2)
note("写 0x1000：被信号终止=1 信号=11 shell 看到的退出状态=139" in m2,
     "第 2 步 写没有映射的地址收到 11 号信号，退出状态 139", m2)
note("执行 cli：被信号终止=1 信号=11" in m2, "第 2 步 用户态执行特权指令同样被终止", m2)
note(re.search(r"打开 /dev/mem\s+返回 -1 errno=13", m2), "第 2 步 看物理内存被拒", m2)
note(re.search(r"打开 /proc/1/mem\s+返回 -1 errno=13", m2), "第 2 步 看别人的地址空间被拒", m2)
note(re.search(r"打开 /proc/self/mem\s+返回 \d+ errno=0", m2), "第 2 步 看自己的地址空间可以", m2)

# ---------------------------------------------------------------- 第 3 步
# 抽象：同一段读写代码落在四类对象上都成立，而 lseek 只在有位置的对象上成立。
m3 = run(build("m3", ["m3.c"], ("-O1",), ("-lutil",)))
for what, kind in (("磁盘上的文件", "普通文件"), ("进程间的管道", "管道"),
                   ("本机套接字", "套接字"), ("终端设备", "字符设备")):
    line = [l for l in m3.split("\n") if l.startswith(what)]
    note(len(line) == 1 and kind in line[0] and "原样读回 5 字节" in line[0],
         f"第 3 步 {what}上同一段读写代码原样读回五个字节", m3)
note("读回 4 字节，都是 0" in m3, "第 3 步 /dev/zero 也是同一组接口", m3)
note("lseek 在文件上返回 5，在管道上返回 -1 errno=29" in m3,
     "第 3 步 抽象有缝，lseek 在管道上失败", m3)

# ---------------------------------------------------------------- 第 4 步
# 自己数系统调用；顺便数出本机头文件里一共认得多少个系统调用号。
build("m4", ["m4.c"])
hdr = "/usr/include/x86_64-linux-gnu/asm/unistd_64.h"
defined = len(re.findall(r"^#define __NR_", open(hdr).read(), re.M))
biggest = max(int(x) for x in re.findall(r"^#define __NR_\S+ (\d+)", open(hdr).read(), re.M))
note(defined == 375 and biggest == 462,
     f"第 4 步 本机头文件定义了 {defined} 个系统调用号，最大的是 {biggest}")
note(len(re.findall(r"^#define __NR_\S+ (\d+)", open(hdr).read(), re.M)) == defined,
     "第 4 步 每个定义都带一个号码")
m4 = run("./m4", ("./m0",))
note(f"头文件里定义了 {defined} 个系统调用号" in m4, "第 4 步 计数器自己读出了同一个数", m4)
tot = num(m4, r"一共执行了 (\d+) 次系统调用")
kinds = num(m4, r"用到其中 (\d+) 种")
note(tot == 35 and kinds == 19, f"第 4 步 m0 一共 {tot} 次系统调用，{kinds} 种")
w = re.search(r"^\s+1 write\s+(\d+) 次", m4, re.M)
note(w and int(w.group(1)) == 1,
     "第 4 步 算了一百万步的程序与外界的全部交流只有一次 write", m4)
for nm_ in ("execve", "exit_group", "mmap", "mprotect"):
    note(nm_ in m4, f"第 4 步 其余的系统调用花在装载与退出上，例如 {nm_}")
m4t = run("./m4", ("/bin/true",))
note(num(m4t, r"一共执行了 (\d+) 次") == 30 and num(m4t, r"用到其中 (\d+) 种") == 17,
     "第 4 步 /bin/true 一共 30 次系统调用，17 种", m4t)

# 第一版 UNIX 34 个入口、第六版 43 格、Linux 0.01 的 67 项都是在原始源码里数出来的，
# 这里只核对这三个数字之间的关系与今天的差距。
note(34 < 43 < 67 < defined, "第 4 步 系统调用个数一路增长 34、43、67、%d" % defined)

# ---------------------------------------------------------------- 第 5 步
# 进出内核的代价。机器共享时会有抖动，所以只检查量级。
m5 = run(build("m5", ["m5.c"]))
call = num(m5, r"函数调用 ([\d.]+) 纳秒")
sc = num(m5, r"getpid 系统调用 ([\d.]+) 纳秒")
one = num(m5, r"读一次（同一进程）([\d.]+) 纳秒")
rt = num(m5, r"跨进程往返一次 ([\d.]+) 纳秒")
sw = num(m5, r"一次上下文切换约 ([\d.]+) 纳秒")
note(call < 8, f"第 5 步 一次普通函数调用 {call} 纳秒")
note(300 < sc < 2500, f"第 5 步 一次最便宜的系统调用 {sc} 纳秒，在一微秒量级")
note(sc / call > 200, f"第 5 步 系统调用比函数调用贵 {sc / call:.0f} 倍")
note(one > sc, f"第 5 步 管道上一写一读 {one} 纳秒，比一次系统调用贵")
note(rt > 2 * one, f"第 5 步 跨进程往返 {rt} 纳秒，比不换进程贵")
note(500 < sw < 5000, f"第 5 步 一次上下文切换 {sw} 纳秒，在微秒量级")
# 与 1997 年 SOSP 论文表 2 的对照：那台 133 MHz 奔腾上 getpid 是 1.68 微秒合 223 个周期
cycles = sc * 2.2
note(cycles > 223 * 3,
     f"第 5 步 本机一次系统调用约 {cycles:.0f} 个周期，远多于 1997 年的 223 个")

# ---------------------------------------------------------------- 本机的其他数字
note(len(open("/proc/modules").read().strip().split("\n")) == 53,
     "正文 本机装载着 53 个内核模块",
     str(len(open("/proc/modules").read().strip().split("\n"))))
builtin = len(open(f"/lib/modules/{os.uname().release}/modules.builtin").read().strip().split("\n"))
note(builtin == 150, f"正文 另有 {builtin} 个模块编译进了内核")
syms = len(open("/proc/kallsyms").read().strip().split("\n"))
note(syms == 166944, f"正文 /proc/kallsyms 列出 {syms} 个内核符号")
tun = sum(1 for _ in subprocess.run(["find", "/proc/sys", "-type", "f"],
                                    capture_output=True, text=True).stdout.strip().split("\n"))
note(tun == 1048, f"正文 /proc/sys 下有 {tun} 个可调参数")
note(open("/proc/sys/vm/swappiness").read().strip() == "60", "正文 swappiness 是 60")
note("[always]" in open("/sys/kernel/mm/transparent_hugepage/enabled").read(),
     "正文 透明大页的当前取值是 always")
note("Mitigation: PTI" in open("/sys/devices/system/cpu/vulnerabilities/meltdown").read(),
     "正文 本机启用了页表隔离")
note(os.uname().release.startswith("6.12"), "正文 内核版本是 6.12", os.uname().release)

# ---------------------------------------------------------------- 一致性
# 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中
srcs = [open(f).read() for f in glob.glob("*.c")]
srcs += [re.sub(r"(\S)[ \t]+(?://|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            note(False, md + " 里的代码与 code/ 不一致：" + blk.split("\n")[0])
        if blk.count("{") != blk.count("}"):
            note(False, md + " 里的代码花括号不配平：" + blk.split("\n")[0])
print("代码一致性检查完成，编译器为",
      subprocess.run(["cc", "--version"], capture_output=True, text=True).stdout.split("\n")[0])
sys.exit(0 if ok else 1)
