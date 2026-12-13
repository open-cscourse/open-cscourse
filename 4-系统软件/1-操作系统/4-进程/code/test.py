"""编译并测试各步：python3 test.py

正文和幻灯片里的每一个数字都在这里钉死。与时间有关的量（fork 与各种创建方式的耗时、
管道上的等待）取决于机器当时的负载，所以只检查量级与比值；其余都是确定的，对不上时
应当重新测量并同时改掉正文，不要调整测试去迁就旧数字。本小节记下的一组数据在四核
Intel Xeon、Debian 13、Linux 6.12.117、GCC 14.2、页面 4096 字节的机器上测得。

每一项都带超时，任何一步卡住都会判为失败而不是挂着。
"""
import os
import re
import subprocess
import sys
import tempfile

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1"]
ok = True


def note(good, label, extra=""):
    global ok
    ok = ok and good
    print(("PASS" if good else "FAIL"), label, extra if not good else "")


def build(name):
    subprocess.run([*CC, "-o", name, name + ".c"], check=True)
    return "./" + name


def run(cmd, args=(), stdin=None, timeout=300):
    r = subprocess.run([cmd, *args], capture_output=True, text=True,
                       input=stdin, timeout=timeout)
    return r.stdout + r.stderr


def num(text, pat):
    m = re.search(pat, text)
    return float(m.group(1)) if m else None


tmp = tempfile.mkdtemp(prefix="p414-")

# ---------------------------------------------------------------- 第 0 步
# 进程由一份地址空间加一套内核里的记账构成，两半都能在 /proc 下读出来。
p0 = build("p0")
out = run(p0, stdin="")
note("线程数 1" in out, "第 0 步 单线程进程的线程数是 1", out)
note(len(re.findall(r"映射 .* r-xp .*p0$", out, re.M)) == 1,
     "第 0 步 可执行文件有且只有一段可执行映射", out)
note(out.count("映射 ") >= 7 and num(out, r"地址空间共 (\d+) 段映射") > 15,
     "第 0 步 地址空间里有二十来段映射，含可执行文件各段与堆栈", out)
note("描述符 0 指向" in out and "描述符 3 指向 /proc/" in out,
     "第 0 步 /proc/self/fd 列出了打开的文件，含刚打开的那个目录", out)
note(re.search(r"\n *1 systemd", out) is not None,
     "第 0 步 顺着父进程号一路往上走停在 1 号进程", out)
rss = [float(x) for x in re.findall(r"常驻 (\d+) KiB，按份额摊", out)]
pss = [float(x) for x in re.findall(r"按份额摊 (\d+) KiB", out)]
shared = [float(x) for x in re.findall(r"共享的干净页 (\d+) KiB", out)]
note(len(rss) == 2 and all(1200 < r < 2600 for r in rss),
     "第 0 步 两份实例各自的常驻内存都在 1700 KiB 上下", out)
note(len(pss) == 2 and all(p * 5 < r for p, r in zip(pss, rss)),
     "第 0 步 按份额摊下来不到常驻的五分之一，代码与只读数据是共享的", out)
note(all(s > 0.85 * r for s, r in zip(shared, rss)),
     "第 0 步 常驻里八成五以上是与别人共享的干净页", out)

# ---------------------------------------------------------------- 第 1 步
# fork 一次调用两次返回；地址空间整份复制，打开文件描述却只有一个。
p1 = build("p1")
out = run(p1, ["two"])
kid = num(out, r"子进程 fork 返回 0，自己的进程号 (\d+)")
note(num(out, r"父进程 fork 返回 (\d+)") == kid,
     "第 1 步 父进程拿到的返回值正是子进程的进程号，子进程拿到 0", out)
addrs = re.findall(r"在 (0x[0-9a-f]+)", out)
note(len(addrs) == 2 and addrs[0] == addrs[1],
     "第 1 步 同一个全局变量在父子两边的地址完全相同", out)
note(out.count("global=2") == 2,
     "第 1 步 父子各把自己那一份加了一次，两边都是 2", out)

shared_path, own_path = os.path.join(tmp, "s.txt"), os.path.join(tmp, "o.txt")
run(p1, ["fd", shared_path, own_path])
note(open(shared_path).read() == "HelloWorld",
     "第 1 步 fork 之前打开的描述符父子共享偏移，两次写首尾相接")
note(open(own_path).read() == "World",
     "第 1 步 fork 之后各自 open 则偏移各一份，后写的把先写的盖掉")

small = run(p1, ["cow", "1"])
big = run(p1, ["cow", "512"])
flat = run(p1, ["cow", "512", "nohuge"])
note(num(big, r"写过 (\d+) 页") == 131072 and
     num(big, r"次缺页 (\d+) 次") == 131072,
     "第 1 步 512 MiB 是 131072 页，逐页写一次就有 131072 次次缺页", big)
note(num(big, r"共享的脏页 (\d+) KiB") > 500000 and
     num(big, r"之后共享的脏页 (\d+) KiB") < 1000 and
     num(big, r"之后共享的脏页 \d+ KiB，自己的脏页 (\d+) KiB") == 524332,
     "第 1 步 写之前这半吉字节记在共享的脏页上，写之后全部变成自己的", big)
note(num(big, r"大页 (\d+) KiB") == 524288 and num(flat, r"大页 (\d+) KiB") == 0,
     "第 1 步 本机透明大页是 always，这 512 MiB 整块由大页支撑，madvise 之后一个也不剩", big + flat)
note(num(big, r"页表项约 (\d+) 个") == 256 and num(flat, r"页表项约 (\d+) 个") == 131072,
     "第 1 步 同样 512 MiB，页表项从 256 个变成 131072 个", big + flat)
note(num(flat, r"次缺页 (\d+) 次") == 131072,
     "第 1 步 不论开不开大页，逐页写一遍都是 131072 次次缺页", flat)
t_small = num(small, r"用了 ([0-9.]+) 毫秒")
t_big = num(big, r"用了 ([0-9.]+) 毫秒")
t_flat = num(flat, r"用了 ([0-9.]+) 毫秒")
note(t_small < 1.0 and t_big < 3.0 and t_big < 10 * t_small,
     "第 1 步 内存差五百倍而 fork 的耗时只差几倍，复制的不是数据",
     f"{t_small} {t_big}")
note(t_flat > 5 * t_big,
     "第 1 步 同样的数据量，页表项多 512 倍就慢一个数量级，付账的是页表",
     f"{t_big} {t_flat}")

# ---------------------------------------------------------------- 第 2 步
# execve 换掉地址空间，内核里的记账留着。
p2 = build("p2")
out = run(p2)
pids = re.findall(r"进程号 (\d+) 父进程号 (\d+)", out)
note(len(pids) == 2 and pids[0] == pids[1],
     "第 2 步 进程号与父进程号跨过 execve 不变", out)
note(out.count("工作目录 /tmp") == 2, "第 2 步 工作目录跨过 execve 不变", out)
note("换之后 描述符 10 还开着，描述符 11 已关闭" in out,
     "第 2 步 普通描述符留着，带 O_CLOEXEC 的被关掉", out)
note("换之前 捕获的信号 0000000000000200" in out and
     "换之后 捕获的信号 0000000000000000" in out,
     "第 2 步 被捕获的信号回到默认", out)
note(out.count("忽略的信号 0000000000000800") == 2,
     "第 2 步 被忽略的信号按 POSIX.1 保持不变", out)
note("换之前 global=99" in out and "换之后 global=7" in out,
     "第 2 步 全局变量回到可执行文件里写着的初值", out)
rss_before = num(out, r"换之前.*常驻 (\d+) kB")
rss_after = num(out, r"换之后.*常驻 (\d+) kB")
note(rss_before > 60000 and rss_after < 3000,
     "第 2 步 换之前占着 64 MiB 的堆，换之后整个地址空间都没了", out)

out = run(p2, ["args"])
arg_max = num(out, r"ARG_MAX = (\d+)")
stack = num(out, r"栈的软限制 (\d+)")
note(arg_max == stack / 4,
     "第 2 步 ARG_MAX 正是栈软限制的四分之一", out)
total = num(out, r"合计 (\d+) 字节")
note(total < arg_max and total > arg_max * 0.99,
     "第 2 步 二分出来的边界紧贴 ARG_MAX", out)

# ---------------------------------------------------------------- 第 3 步
# 退出状态字的编码，僵尸与孤儿。
p3 = build("p3")
out = run(p3, ["status"])
for pat in ("_exit(0)：wait 取回 0x0000，正常退出，退出码 0",
            "_exit(42)：wait 取回 0x2a00，正常退出，退出码 42",
            "_exit(-1)：wait 取回 0xff00，正常退出，退出码 255",
            "_exit(258)：wait 取回 0x0200，正常退出，退出码 2"):
    note(pat in out, "第 3 步 " + pat.split("：")[0] + " 的状态字与退出码", out)
note("自己给自己发 SIGKILL：wait 取回 0x0009，被 9 号信号终止" in out,
     "第 3 步 被信号终止时低七位是信号编号", out)
note("写一个没有映射的地址：wait 取回 0x000b，被 11 号信号终止" in out,
     "第 3 步 越界访问被 11 号信号终止", out)

out = run(p3, ["zombie"])
note("状态是 Z" in out, "第 3 步 结束而未被回收的子进程处在僵死状态", out)
note("回收之后：/proc/" in out and "状态是 ?，退出码 3" in out,
     "第 3 步 回收之后 /proc 下那一项整个消失，退出码被取回", out)
note("再等一次：wait 返回 -1" in out,
     "第 3 步 没有孩子可等时 wait 返回 -1", out)

out = run(p3, ["orphan"])
note(num(out, r"现在是 (\d+)") == 1,
     "第 3 步 父进程先死，孙子进程被 1 号进程收养", out)

# ---------------------------------------------------------------- 第 4 步
# 小 shell：fork、execve、wait 加重定向。
sh1 = build("sh1")
f = os.path.join(tmp, "out.txt")
out = run(sh1, stdin=f"echo 你好 小 shell > {f}\ncat < {f}\nls /nonexistent\nstatus\n")
note(out.splitlines()[0] == "你好 小 shell",
     "第 4 步 重定向写出去再读回来，内容一样", out)
note(open(f).read() == "你好 小 shell\n", "第 4 步 文件里就是那三个词")
note("2" in [l.strip() for l in out.splitlines()],
     "第 4 步 父进程取回的退出码正是那条命令的退出码", out)
out = run(sh1, stdin=f"cd /\npwd\n")
note("/" in out.splitlines()[0], "第 4 步 cd 由 shell 自己执行，不能 fork", out)

# ---------------------------------------------------------------- 第 5 步
# 管道：容量、写满时的阻塞、关闭规则。
p5 = build("p5")
out = run(p5, ["cap"], timeout=60)
note("F_GETPIPE_SZ = 65536 字节" in out and "PIPE_BUF = 4096 字节" in out,
     "第 5 步 管道默认容量 16 页，PIPE_BUF 是一页", out)
note(num(out, r"写进 (\d+) 个之后") == 65536 and num(out, r"errno=(\d+)") == 11,
     "第 5 步 灌满 65536 字节之后写返回 EAGAIN", out)
note(num(out, r"看到 (\d+) 个字节待读") == 65536,
     "第 5 步 读端看到的待读字节数正是容量", out)
note("调成 4096 之后容量 4096" in out and "调成 1048576 之后容量 1048576" in out,
     "第 5 步 空管道的容量可以用 F_SETPIPE_SZ 改", out)

out = run(p5, ["block"], timeout=60)
note(num(out, r"管道里有 (\d+) 字节") == 65536,
     "第 5 步 读端一直不读，管道就停在满的状态", out)
note(num(out, r"已经写进 (\d+) 字节") == 69632,
     "第 5 步 写端卡住时已写进容量再加手里那 4096 字节", out)
note(num(out, r"读到 (\d+) 字节") == 262144,
     "第 5 步 读端一开始读，256 KiB 一个字节不差地传完", out)
note(num(out, r"用了 (\d+) 毫秒") >= 250,
     "第 5 步 写端被读端晾着的那 300 毫秒确实在等", out)

out = run(p5, ["eof"], timeout=60)
note("先读到 2 字节" in out, "第 5 步 写进去的两个字节读得出来", out)
note("poll 等 200 毫秒的结果是 0x0" in out,
     "第 5 步 父进程手里还留着写端副本时，读端等不到文件结束", out)
note("poll 结果 0x10，read 返回 0" in out,
     "第 5 步 最后一份写端关掉之后 poll 报 POLLHUP，read 返回 0", out)

out = run(p5, ["sigpipe"], timeout=60)
note("子进程被 13 号信号终止" in out,
     "第 5 步 读端全部关闭之后再写会收到 SIGPIPE", out)
note("errno=32（EPIPE 是 32）" in out,
     "第 5 步 挡掉这个信号之后 write 返回 EPIPE", out)

sh2 = build("sh2")
t = os.path.join(tmp, "t.txt")
out = run(sh2, stdin=f"seq 1 100 > {t}\nwc -l < {t}\ncat {t} | grep 7 | wc -l\n"
                     "seq 1 1000000 | head -3\nstatus\n", timeout=60)
lines = [l.strip() for l in out.splitlines() if l.strip()]
note(lines[0] == "100", "第 5 步 重定向仍然照旧", out)
note(lines[1] == "19", "第 5 步 三段流水线接对了，1 到 100 里含 7 的有 19 个", out)
note(lines[2:5] == ["1", "2", "3"],
     "第 5 步 head 退出之后前一段挨 SIGPIPE，流水线立刻结束", out)

# ---------------------------------------------------------------- 第 6 步
# 别的创建方式：fork 加 execve 的代价随进程变大，另外两种不变。
p6 = build("p6")
small = run(p6, ["1", "40"], timeout=300)
big = run(p6, ["1024", "40"], timeout=600)
f_small = num(small, r"fork\+execve ([0-9.]+) 毫秒")
f_big = num(big, r"fork\+execve ([0-9.]+) 毫秒")
s_small = num(small, r"posix_spawn ([0-9.]+) 毫秒")
s_big = num(big, r"posix_spawn ([0-9.]+) 毫秒")
v_big = num(big, r"vfork\+execve ([0-9.]+) 毫秒")
note(f_big > 1.4 * f_small,
     "第 6 步 进程从 1 MiB 涨到 1 GiB，fork 加 execve 明显变慢",
     f"{f_small} {f_big}")
note(abs(s_big - s_small) < 0.5 * s_small,
     "第 6 步 posix_spawn 的耗时与进程多大无关", f"{s_small} {s_big}")
note(v_big < f_big and s_big < f_big,
     "第 6 步 1 GiB 时 vfork 与 posix_spawn 都比 fork 加 execve 快",
     f"{v_big} {s_big} {f_big}")

for f in os.listdir(tmp):
    os.unlink(os.path.join(tmp, f))
os.rmdir(tmp)
sys.exit(0 if ok else 1)
