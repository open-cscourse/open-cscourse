"""编译并测试 7.1.4 华为昇腾达芬奇微架构模型与正文代码一致性。"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]

subprocess.run(CC + ["-o", "ascend_sim", "ascend_sim.c", "-lm"], check=True)
out = subprocess.run(["./ascend_sim"], capture_output=True, text=True, check=True).stdout.strip()
lines = out.splitlines()


def check_line(prefix, want):
    hit = [l for l in lines if l.startswith(prefix)]
    ok = bool(hit) and all(w in hit[0].split() for w in want.split())
    print("PASS" if ok else "FAIL", prefix, "" if ok else (hit[0] if hit else "MISSING"))
    return ok


ok = all([
    check_line("array_2d ", "ok=1 cyc=6016 mac_per_cyc=174.3 util=68.1 in_bits_per_cyc=256"),
    check_line("cube_3d ", "ok=1 cyc=256 mac_per_cyc=4096.0 util=100.0 in_bits_per_cyc=4096"),
    check_line("ascend910 ", "tflops=256.1 l0c_blocks=256 max_tile=256"),
    check_line("queues mode=serial", "ok=1 cyc=2368 cube_busy=1024 cube_util=43.2"),
    check_line("queues mode=event_async", "ok=1 cyc=1096 cube_busy=1024 cube_util=93.4"),
])

srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```c\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "代码与 code/ 不一致", blk.split("\n")[0])
print("7.1.4 测试完成")
sys.exit(0 if ok else 1)
