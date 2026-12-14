#!/usr/bin/env python3
"""把正文里的每一个数字钉死一遍。受机器负载影响的那几项只检查量级与次序。
要特权的实验在普通用户下一律报成跳过并说明缺什么。"""
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ok = True


def note(good, msg):
    global ok
    print(("PASS  " if good else "FAIL  ") + msg)
    if not good:
        ok = False


def skip(msg):
    print("SKIP  " + msg)


def build(name):
    exe = os.path.join(HERE, name)
    cmd = ["gcc", "-O2", "-Wall", "-Wextra", "-o", exe, os.path.join(HERE, name + ".c")]
    r = subprocess.run(cmd, capture_output=True, text=True)
    note(r.returncode == 0, f"{name}.c 编译：{r.stderr.strip()[:120] or '无警告'}")
    return exe


def run(exe):
    r = subprocess.run([exe], capture_output=True, text=True, cwd=HERE, timeout=600)
    note(r.returncode == 0, f"{os.path.basename(exe)} 运行完成")
    return r.stdout


def num(out, pat):
    m = re.search(pat, out)
    return float(m.group(1)) if m else None


if not shutil.which("gcc"):
    print("FAIL  没有 gcc")
    sys.exit(1)

# ---- 一台最小的内核内虚拟机 ----
out = run(build("vm"))
note("验证过滤程序：通过" in out, "验证器放过了那个合法的过滤程序")
note("这条记录的判定：1" in out, "合法记录被收下")
note("等级降到 1 之后：0" in out and "末字节改掉之后：0" in out,
     "改一个字段之后两种情形都被丢掉")
for name, why in [("不以返回结尾", "最后一条不是返回"), ("定长访问越界", "定长访问越界"),
                  ("跳转越过末尾", "跳转越过程序末尾"), ("便笺下标越界", "便笺下标越界")]:
    note(f"坏程序 {name}：{why}" in out, f"验证器拦住了“{name}”")
slow = num(out, r"逐条检查的解释器 ([\d.]+) 纳秒")
fast = num(out, r"验证后不检查的解释器 ([\d.]+) 纳秒")
note(slow is not None and 10 < slow < 200, f"逐条检查的解释器 {slow} 纳秒，落在几十纳秒的量级")
note(fast is not None and fast < slow, f"把检查提前到装载时更快：{fast} 对 {slow} 纳秒")
note("程序 11 条指令" in out, "过滤程序一共 11 条指令，执行次数因此有上界")

# ---- 本机的观测设施与 seccomp ----
out = run(build("obs"))
note(re.search(r"/proc/self/stat 的次缺页 \d+ 主缺页 0", out) is not None,
     "/proc/self/stat 读出两类缺页的计数")
note(num(out, r"每秒 (\d+) 次中断") is not None, "/proc/stat 采样两次得出中断速率")
par = num(out, r"perf_event_paranoid = (-?\d+)")
if par is not None and par >= 2:
    note("perf_event_open 自己这个进程：返回 -1，errno 13" in out,
         f"perf_event_paranoid 是 {par:.0f}，perf_event_open 被拒（EACCES）")
    skip("本机 perf 事件要降低 perf_event_paranoid 或 CAP_PERFMON，实验跳过")
else:
    note("perf_event_open 自己这个进程：返回 0" in out or "成功" in out,
         "perf_event_paranoid 允许，perf_event_open 成功")
note("打开 tracefs 的 trace_pipe：返回 -1，errno 13" in out,
     "tracefs 挂着但只有 root 进得去（EACCES）")
unp = num(out, r"unprivileged_bpf_disabled = (\d+)")
if unp is not None and unp >= 1:
    note("bpf 装入一个两条指令的程序：返回 -1，errno 1" in out,
         f"unprivileged_bpf_disabled 是 {unp:.0f}，bpf 装入被拒（EPERM）")
    skip("本机装入 eBPF 程序要 CAP_BPF，实验跳过")
else:
    skip("本机允许非特权 eBPF，正文按被拒的情形写")

base = num(out, r"过滤器 0 条指令，不读参数：一次 getppid (\d+) 纳秒")
one = num(out, r"过滤器 5 条指令，不读参数：一次 getppid (\d+) 纳秒")
cached = [num(out, rf"过滤器 {n} 条指令，不读参数：一次 getppid (\d+) 纳秒")
          for n in (65, 605, 2005)]
real = [num(out, rf"过滤器 {n} 条指令，读参数：一次 getppid (\d+) 纳秒")
        for n in (67, 607, 2007)]
note(base is not None and 300 < base < 3000, f"不装过滤器一次 getppid {base} 纳秒")
note(one is not None and one > base, f"装上过滤器之后每次系统调用多付 {one - base:.0f} 纳秒")
note(all(c is not None for c in cached) and max(cached) - min(cached) < 60,
     f"判定只取决于调用号时，过滤器长到两千条也不变贵：{cached}")
note(all(r is not None for r in real) and real[0] < real[1] < real[2],
     f"一旦读了参数就真的逐条执行，越长越慢：{real}")
per = (real[2] - real[0]) / (2000 - 60)
note(0.05 < per < 5, f"每多一次比较约 {per:.2f} 纳秒，是编译成本机代码的量级")
note("装上过滤器之后 mkdir：返回 -1，errno 1" in out, "过滤器把 mkdir 拦成 EPERM")
note("同一个过滤器下 getppid：返回 正常" in out, "同一个过滤器放过 getppid")
for name in ("跳转越过末尾", "不以返回结尾", "读取越界的偏移"):
    note(f"坏过滤器 {name}：返回 -1，errno 22" in out,
         f"内核的验证器拦住了“{name}”（EINVAL）")


# ---- 正文与幻灯片里引用的代码必须与 code/ 下的文件逐字一致 ----
def strip_comment(line):
    out, q, esc = [], None, False
    for i, c in enumerate(line):
        if esc:
            esc = False
        elif q:
            if c == "\\":
                esc = True
            elif c == q:
                q = None
        elif c in "\"'":
            q = c
        elif c == "/" and line[i + 1:i + 2] == "/":
            break
        out.append(c)
    return "".join(out).rstrip()


src = ""
for name in sorted(os.listdir(HERE)):
    if name.endswith(".c"):
        src += open(os.path.join(HERE, name), encoding="utf-8").read() + "\n"
src_stripped = "\n".join(strip_comment(l) for l in src.split("\n"))

for doc in ("content.md", "slides.md"):
    path = os.path.join(os.path.dirname(HERE), doc)
    text = open(path, encoding="utf-8").read()
    blocks = re.findall(r"```c\n(.*?)```", text, re.S)
    note(len(blocks) > 0, f"{doc} 里引用了 {len(blocks)} 段 C 代码")
    for i, b in enumerate(blocks):
        body = b.rstrip("\n")
        ok_here = body in src
        if not ok_here:
            ok_here = "\n".join(strip_comment(l) for l in body.split("\n")) in src_stripped
        note(ok_here, f"{doc} 第 {i + 1} 段代码与 code/ 下的文件逐字一致")

print("全部通过" if ok else "有项目未通过")
sys.exit(0 if ok else 1)
