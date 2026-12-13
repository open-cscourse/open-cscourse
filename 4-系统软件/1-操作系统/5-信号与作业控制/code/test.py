"""编译并测试本小节各步的程序：python3 test.py
   每一项都带超时，没有任何一步会无限等待一个信号。"""
import os, sys, select, subprocess, time, fcntl, termios, pty

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=gnu11", "-Wall", "-Wextra", "-Werror"]
ok = []

def build(step, out=None, opt="-O1"):
    exe = out or step
    subprocess.run(CC + [opt, "-o", exe, step + ".c"], check=True)
    return exe

def run(exe, args=(), timeout=30):
    p = subprocess.run(["./" + exe, *args], capture_output=True, text=True, timeout=timeout)
    return p.stdout, p.returncode

def check(name, got, want, rc=None, gotrc=0):
    bad = [w for w in want if w not in got]
    good = not bad and (rc is None or rc == gotrc)
    print(("PASS" if good else "FAIL"), name, "" if good else (bad, gotrc, got))
    ok.append(good)

# 第 0 步：默认动作分终止、终止并转储、忽略、暂停与继续四类，退出状态按 128 加信号号编码。
build("s0")
out, _ = run("s0")
check("s0 默认动作", out, [
    "term   signaled=15(TERM) core=0 shell=143",   # 终止，不转储
    "core   signaled=3(QUIT) core=1 shell=131",    # 终止并转储
    "ign    exited=0 shell=0",                     # SIGCHLD 与 SIGURG 默认被忽略
    "fpe    signaled=8(FPE) core=1 shell=136",     # 整数除零
    "segv   signaled=11(SEGV) core=1 shell=139",   # 访问未映射的地址
    "ill    signaled=4(ILL) core=1 shell=132",     # 非法指令
    "ignsegv signaled=11(SEGV) core=1 shell=139",  # 把它忽略掉也挡不住，内核强行送达
    "pipe   signaled=13(PIPE) core=0 shell=141",   # 写一个没有读端的管道
    "stop   stopped=19(STOP)", "cont   continued", "after  exited=0",
    "kill9 r=-1 errno=22 stop r=-1 errno=22 blocked_kill=0 blocked_stop=0",
    "nsig=65 sigrtmin=34 sigrtmax=64 sigatomic=4"])

# 第 1 步：处理函数在被打断的那个栈上执行，返回后主流程接着走；同种信号在处理期间被屏蔽且不排队。
build("s1")
out, _ = run("s1")
check("s1 处理函数", out, [
    "runs=1 resumed=1 onalt=0 samestack=1",        # 与主流程同一个栈，相隔两千字节上下
    "blocked_self=1 pending_self=0",               # 处理期间自己这一种被屏蔽着
    "onalt=1", "altsize=65536",                    # 加上 SA_ONSTACK 就换到备用栈
    "sent=5 pending=1 delivered=1"])               # 送五次只送达一次

# 第 2 步：处理函数里调不可重入的函数会坏掉主流程；慢系统调用被打断后或返回 EINTR 或自动重启。
build("s2")
out, _ = run("s2")
check("s2 安全性", out, [
    "step2 tokens=a\n",                            # 五个词只遍历出一个，游标被处理函数抢走
    "[handler]",                                   # 处理函数的输出抢在主程序的缓冲之前
    "[safe sig=10]",
    "norestart n=-1 errno=4(EINTR) wait=0.10",     # 不带 SA_RESTART：读失败
    "restart n=1 wait=0.40",                       # 带 SA_RESTART：读被重发，等到了数据
    "nanosleep r=-1 errno=4(EINTR) wait=0.10 left=0.40"])   # 这一类调用从不重启

# 第 3 步：不加修饰的标志会被提到寄存器里，循环因此出不来；一对变量会被看到中间状态。
build("s3", out="s3-O0", opt="-O0")
build("s3", out="s3-O2", opt="-O2")
for opt, want, rc in (("O0", "step3 plain left=1 spun=1", 0), ("O2", "step3 stuck", 7)):
    out, got = run("s3-" + opt, ["plain"], timeout=10)
    check("s3 " + opt + " 裸标志", out, [want], rc, got)
for opt in ("O0", "O2"):
    out, got = run("s3-" + opt, ["atomic"], timeout=10)
    check("s3 " + opt + " 原子标志", out, ["step3 atomic left=1 spun=1"], 0, got)
    out, _ = run("s3-" + opt, ["pair"], timeout=10)
    check("s3 " + opt + " 中间状态", out, ["step3 pair seen=(1,0) broken=1"])
    out, _ = run("s3-" + opt, ["blocked"], timeout=10)
    check("s3 " + opt + " 屏蔽保护", out, ["step3 blocked seen=(1,10) broken=0"])

# 第 4 步：五种等法的墙上时间与处理器时间，以及屏蔽与挂起之间那个会丢信号的窗口。
build("s4")
for mode, want in (("busy", ["step4 busy wall=0.20 cpu=0.2"]),
                   ("poll", ["step4 poll wall=0.20 cpu=0.00"]),
                   ("pollpid", ["step4 pollpid wall=1.00 cpu=0.00"]),
                   ("pause", ["step4 pause got=1 rescued=1 wall=1.00"]),
                   ("suspend", ["step4 suspend got=1 rescued=0 wall=0.00"]),
                   ("sigwait", ["step4 sigwait sig=10 wall=0.20 cpu=0.00"]),
                   ("fdloop", ["step4 fdloop signal=10", "step4 fdloop byte=z at=0.40"])):
    out, _ = run("s4", [mode], timeout=20)
    check("s4 " + mode, out, want)

# 第 5 步：信号定向到一个进程组；终端产生的信号只落到前台进程组，后台读终端被 SIGTTIN 停住。
build("s5")
out, _ = run("s5", timeout=20)
check("s5 进程组", out, ["step5 killpg=2 alive_a=1"])
out, _ = run("s5", ["tty"], timeout=20)
check("s5 终端", out, ["step5 intr=0x03 isig=1", "step5 bg stop=21", "step5 fg sig=2"])

# 第 6 步：在伪终端里驱动这个小 shell，不依赖任何交互。
def drive(script, args=(), budget=30.0):
    master, slave = pty.openpty()
    def setup():
        os.setsid()
        fcntl.ioctl(slave, termios.TIOCSCTTY, 0)
    p = subprocess.Popen(["./s6", *args], stdin=slave, stdout=slave, stderr=slave,
                         preexec_fn=setup, close_fds=True)
    os.close(slave)
    buf, deadline = b"", time.time() + budget
    def pump(upto):
        nonlocal buf
        end = min(time.time() + upto, deadline)
        while time.time() < end:
            r, _, _ = select.select([master], [], [], max(0.0, end - time.time()))
            if not r:
                return
            try:
                d = os.read(master, 4096)
            except OSError:
                return
            if not d:
                return
            buf += d
    for item in script:
        pump(item) if isinstance(item, float) else os.write(master, item)
    pump(1.5)
    try:
        p.wait(timeout=3)
    except subprocess.TimeoutExpired:
        p.kill()
        p.wait(timeout=3)
    os.close(master)
    return buf.decode(errors="replace")

out = drive([0.3, b"echo hello\n", 0.4, b"sleep 60 &\n", 0.4, b"jobs\n", 0.3,
             b"fg 1\n", 0.4, b"\x1a", 0.5, b"jobs\n", 0.3, b"bg 1\n", 0.5,
             b"\x03", 0.3, b"fg 1\n", 0.4, b"\x03", 0.5, b"jobs\n", 0.3,
             b"cat &\n", 0.6, b"jobs\n", 0.3, b"exit\n", 0.5])
check("s6 作业控制", out, [
    "fg fgpgrp=",                   # 前台作业持有终端
    "hello", "[1] exited 0",
    "bg fgpgrp=",                   # 后台作业不持有终端，终端仍在 shell 手里
    "[1] running", "jsh: fg job 1",
    "[1] stopped sig=20",           # Ctrl-Z 把前台作业停住，shell 自己不受影响
    "[1] stopped pgid=", "[1] continued",
    "[1] killed sig=2",             # Ctrl-C 打中的是前台作业
    "stopped sig=21",               # 后台的 cat 去读终端，被 SIGTTIN 停下
    " cat\r\n",                     # 停下之后它还挂在作业表里
    "jsh: bye"])

# 孩子若不恢复被 shell 忽略掉的那几种动作，execve 之后它们仍然是忽略，Ctrl-C 与 Ctrl-Z 都失效。
out = drive([0.3, b"sleep 60\n", 0.4, b"\x03", 0.6, b"\x1a", 0.6, b"exit\n", 0.5],
            args=["-inherit"])
check("s6 继承忽略动作", out, ["jsh: started 1"])
check("s6 继承后 Ctrl-C 无效", out, [] if "killed sig=2" not in out and "stopped sig=20" not in out
      else ["不应出现终止或暂停"])

print("%d/%d" % (sum(ok), len(ok)))
sys.exit(0 if all(ok) else 1)
